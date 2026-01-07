-- Query: Get total orders spent per users

SELECT
	u.user_id,
	COUNT(o.order_id) AS total_orders,
	SUM(o.quantity * o.price) AS total_spent
FROM
	users u
JOIN orders o
    ON
	u.user_id = o.user_id
GROUP BY
	u.user_id;

-- EXPLAIN

Finalize GroupAggregate  (cost=690772.31..891812.05 rows=756216 width=44)
  Group Key: u.user_id
  ->  Gather Merge  (cost=690772.31..867235.03 rows=1512432 width=44)
        Workers Planned: 2
        ->  Sort  (cost=689772.29..691662.83 rows=756216 width=44)
              Sort Key: u.user_id
              ->  Partial HashAggregate  (cost=534387.98..592669.20 rows=756216 width=44)
                    Group Key: u.user_id
                    Planned Partitions: 32
                    ->  Parallel Hash Join  (cost=17656.53..203656.17 rows=4166700 width=18)
                          Hash Cond: (o.user_id = u.user_id)
                          ->  Parallel Seq Scan on orders o  (cost=0.00..125001.00 rows=4166700 width=18)
                          ->  Parallel Hash  (cost=12486.90..12486.90 rows=315090 width=4)
                                ->  Parallel Seq Scan on users u  (cost=0.00..12486.90 rows=315090 width=4)
JIT:
  Functions: 15
  Options: Inlining true, Optimization true, Expressions true, Deforming true

-- EXPLAIN ANALYZE

Finalize GroupAggregate  (cost=690772.31..891812.05 rows=756216 width=44) (actual time=2771.306..3247.113 rows=999960 loops=1)
  Group Key: u.user_id
  ->  Gather Merge  (cost=690772.31..867235.03 rows=1512432 width=44) (actual time=2771.262..2939.560 rows=1331035 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Sort  (cost=689772.29..691662.83 rows=756216 width=44) (actual time=2702.545..2731.544 rows=443678 loops=3)
              Sort Key: u.user_id
              Sort Method: external merge  Disk: 43024kB
              Worker 0:  Sort Method: external merge  Disk: 33880kB
              Worker 1:  Sort Method: external merge  Disk: 43080kB
              ->  Partial HashAggregate  (cost=534387.98..592669.20 rows=756216 width=44) (actual time=2029.754..2594.379 rows=443678 loops=3)
                    Group Key: u.user_id
                    Planned Partitions: 32  Batches: 33  Memory Usage: 8209kB  Disk Usage: 128712kB
                    Worker 0:  Batches: 33  Memory Usage: 8209kB  Disk Usage: 128600kB
                    Worker 1:  Batches: 33  Memory Usage: 8209kB  Disk Usage: 128672kB
                    ->  Parallel Hash Join  (cost=17656.53..203656.17 rows=4166700 width=18) (actual time=602.432..1284.568 rows=3333333 loops=3)
                          Hash Cond: (o.user_id = u.user_id)
                          ->  Parallel Seq Scan on orders o  (cost=0.00..125001.00 rows=4166700 width=18) (actual time=0.091..202.588 rows=3333333 loops=3)
                          ->  Parallel Hash  (cost=12486.90..12486.90 rows=315090 width=4) (actual time=122.143..122.144 rows=333333 loops=3)
                                Buckets: 262144  Batches: 8  Memory Usage: 6976kB
                                ->  Parallel Seq Scan on users u  (cost=0.00..12486.90 rows=315090 width=4) (actual time=78.471..97.584 rows=333333 loops=3)
Planning Time: 0.613 ms
JIT:
  Functions: 54
  Options: Inlining true, Optimization true, Expressions true, Deforming true
  Timing: Generation 3.494 ms, Inlining 130.958 ms, Optimization 102.810 ms, Emission 77.006 ms, Total 314.268 ms
Execution Time: 3273.378 ms

-- Analysis:
--   12ms for users seq scan.
--   125ms for orders seq scan.
--   ~66ms overhead for Parallel HashJoin (causing a total 203ms).
--   ~330ms for Partial HashAggregate after the parallel HashJoin
--   ~100ms for sorting due to GroupBy
--   Assume everything above sorting is irrelavant because it's just merging the already computed results

------------------------------------------------------------------ Optimization Plan 1 ------------------------------------------------------------------
--   Use B-TREE index on oders.user_id to cut 125ms start_time for orders seq scan.

-- EXPLAIN 
Finalize GroupAggregate  (cost=1000.88..707102.21 rows=756216 width=44)
  Group Key: u.user_id
  ->  Gather Merge  (cost=1000.88..682525.19 rows=1512432 width=44)
        Workers Planned: 2
        ->  Partial GroupAggregate  (cost=0.86..506952.98 rows=756216 width=44)
              Group Key: u.user_id
              ->  Nested Loop  (cost=0.86..445416.95 rows=4166667 width=18)
                    ->  Parallel Index Only Scan using users_pkey on users u  (cost=0.42..55256.41 rows=315090 width=4)
                    ->  Index Scan using orders_user_id_idx on orders o  (cost=0.43..1.13 rows=11 width=18)  -- This assumption broke the planner `rows per user ≈ 11`, in reality we get 1 million index traversals
                          Index Cond: (user_id = u.user_id)
JIT:
  Functions: 10
  Options: Inlining true, Optimization true, Expressions true, Deforming true

-- EXPLAIN ANALYZE

Finalize GroupAggregate  (cost=1000.88..707102.21 rows=756216 width=44) (actual time=108.297..11847.884 rows=999960 loops=1)
  Group Key: u.user_id
  ->  Gather Merge  (cost=1000.88..682525.19 rows=1512432 width=44) (actual time=108.079..11561.740 rows=999960 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial GroupAggregate  (cost=0.86..506952.98 rows=756216 width=44) (actual time=75.904..9864.950 rows=333320 loops=3)
              Group Key: u.user_id
              ->  Nested Loop  (cost=0.86..445416.95 rows=4166667 width=18) (actual time=75.678..9319.505 rows=3333333 loops=3) -- As explained below, this is becoming SERIAL work, instead of parallel
                    ->  Parallel Index Only Scan using users_pkey on users u  (cost=0.42..55256.41 rows=315090 width=4) (actual time=0.104..75.987 rows=333333 loops=3)
                          Heap Fetches: 1000000 -- PROBLEM IS ALSO HERE! 333,333 * 3 is also a million rows being ieterated 
                    ->  Index Scan using orders_user_id_idx on orders o  (cost=0.43..1.13 rows=11 width=18) (actual time=0.003..0.027 rows=10 loops=1000000). -- PROBLEM IS HERE! 1M separate index probes!
                          Index Cond: (user_id = u.user_id)
Planning Time: 4.259 ms
JIT:
  Functions: 27
  Options: Inlining true, Optimization true, Expressions true, Deforming true
  Timing: Generation 1.744 ms, Inlining 136.592 ms, Optimization 44.518 ms, Emission 45.435 ms, Total 228.290 ms
Execution Time: 11906.179 ms

-- Conclusion
--  GROUP BY forces full consumption of the join result so every user must fully probe orders
--  Indexes speed up selective queries.
--  They do NOT speed up full joins + full aggregation.

------------------------------------------------------------------ Optimization Plan 2 ------------------------------------------------------------------
--  Globally increase work_mem from '4MB' to '256MB' to see how the execution plan changes (Experiment)
--  This sort of thing wouldn't be used in prod.

-- EXPLAIN 
HashAggregate  (cost=360934.98..370387.68 rows=756216 width=44)
  Group Key: u.user_id
  ->  Hash Join  (cost=26350.86..235934.98 rows=10000000 width=18)
        Hash Cond: (o.user_id = u.user_id)
        ->  Seq Scan on orders o  (cost=0.00..183334.00 rows=10000000 width=18). -- This is becoming SERIAL work, instead of parallel which significantly slows down execution
        ->  Hash  (cost=16898.16..16898.16 rows=756216 width=4)
              ->  Seq Scan on users u  (cost=0.00..16898.16 rows=756216 width=4)
JIT:
  Functions: 13
  Options: Inlining false, Optimization false, Expressions true, Deforming true

-- EXPLAIN ANALYZE

HashAggregate  (cost=360934.98..370387.68 rows=756216 width=44) (actual time=9623.612..9947.361 rows=999960 loops=1)
  Group Key: u.user_id
  Batches: 1  Memory Usage: 475153kB
  ->  Hash Join  (cost=26350.86..235934.98 rows=10000000 width=18) (actual time=160.022..4693.377 rows=10000000 loops=1)
        Hash Cond: (o.user_id = u.user_id)
        ->  Seq Scan on orders o  (cost=0.00..183334.00 rows=10000000 width=18) (actual time=0.212..494.792 rows=10000000 loops=1)
        ->  Hash  (cost=16898.16..16898.16 rows=756216 width=4) (actual time=156.186..156.187 rows=1000000 loops=1)
              Buckets: 1048576  Batches: 1  Memory Usage: 43349kB
              ->  Seq Scan on users u  (cost=0.00..16898.16 rows=756216 width=4) (actual time=9.731..70.355 rows=1000000 loops=1)
Planning Time: 0.304 ms
JIT:
  Functions: 15
  Options: Inlining false, Optimization false, Expressions true, Deforming true
  Timing: Generation 1.856 ms, Inlining 0.000 ms, Optimization 0.894 ms, Emission 8.773 ms, Total 11.523 ms
Execution Time: 9993.615 ms

-- Conclusion
--  Eliminating disk spill made the plan worse because it killed parallelism.
--  The DB is now optimizing for memory but under-optimizing for CPU parallelism

------------------------------------------------------------------ Optimization Plan 3 ------------------------------------------------------------------
--  Use Materialized Views to physically store results on disk. See how long refreshing the Materialized View takes.

-- EXPLAIN 
Seq Scan on top_orders_spent_mview  (cost=0.00..15114.48 rows=801848 width=44)

-- EXPLAIN ANALYZE
Seq Scan on top_orders_spent_mview  (cost=0.00..15114.48 rows=801848 width=44) (actual time=0.175..86.728 rows=999960 loops=1)
Planning Time: 0.103 ms
Execution Time: 114.111 ms

-- Conclusion
--  Instantanuous results due to Materialized View creation
--  Obviously, refreshing the view is as fast as the original query's speed. This will block reads until all rows are fully replaced!
        Updated Rows	0
        Execute time	3.407s
        Start time	Wed Jan 07 13:00:44 AST 2026
        Finish time	Wed Jan 07 13:00:47 AST 2026
        Query	REFRESH MATERIALIZED VIEW top_orders_spent_mview
--  Refresh can be scheulded via pg_cron. Using the concurrency flag avoids locking the rows on readers so old data can be utilized by them.
--  PostgreSQL needs a way to match rows when a refresh happens concurrently so we need the UNIQUE INDEX on all rows to achieve correctness of the refresh: 
        CREATE UNIQUE INDEX ON top_orders_spent_mview (user_id);

        SELECT cron.schedule(
        'refresh_top_orders',
        '*/5 * * * *',
        $$REFRESH MATERIALIZED VIEW CONCURRENTLY top_orders_spent_mv$$
        );
--  Refresh can be triggered after **batch** updates
        REFRESH MATERIALIZED VIEW CONCURRENTLY top_orders_spent_mv;
--  Avoid refreshes on single row updates or inside heavy transactions 


------------------------------------------------------------------ Optimization Plan 4 ------------------------------------------------------------------
-- Use Materialized Views to physically store results on disk. See how long refreshing the Materialized View takes.
-- https://readyset.io/blog/demystifying-explain-and-explain-analyze

-- EXPLAIN 

-- EXPLAIN ANALYZE


-- Conclusion
--  
