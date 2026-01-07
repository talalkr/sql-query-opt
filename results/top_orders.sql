-- This query pulls the top 50 unique + bulk orders per user


WITH user_order_summary AS (
    -- Summarize each user's orders
    SELECT
        u.user_id,
        u.name,
        u.email,
        COUNT(o.order_id) AS total_orders,
        SUM(o.quantity * o.price) AS total_spent,
        AVG(o.price) AS avg_order_price,
        MAX(o.order_date) AS last_order_date,
        MIN(o.order_date) AS first_order_date
    FROM users u
    LEFT JOIN orders o
        ON u.user_id = o.user_id
    GROUP BY u.user_id, u.name, u.email
),
top_users AS (
    -- Rank users by total spending
    SELECT
        *,
        RANK() OVER (ORDER BY total_spent DESC NULLS LAST) AS spend_rank
    FROM user_order_summary
)
SELECT
    t.spend_rank,
    t.user_id,
    t.name,
    t.email,
    t.total_orders,
    t.total_spent,
    t.avg_order_price,
    t.first_order_date,
    t.last_order_date,
    COUNT(DISTINCT o.product) AS unique_products_ordered,
    SUM(CASE WHEN o.quantity >= 5 THEN 1 ELSE 0 END) AS bulk_orders_count
FROM top_users t
LEFT JOIN orders o
    ON t.user_id = o.user_id
WHERE t.total_orders > 0
GROUP BY
    t.spend_rank,
    t.user_id,
    t.name,
    t.email,
    t.total_orders,
    t.total_spent,
    t.avg_order_price,
    t.first_order_date,
    t.last_order_date
ORDER BY t.spend_rank
LIMIT 50;


-- Results: EXPLAIN
Limit  (cost=2868353.32..2868414.02 rows=50 width=172)
  ->  GroupAggregate  (cost=2868353.32..2958560.80 rows=74310 width=172)
        Group Key: t.spend_rank, t.user_id, t.name, t.email, t.total_orders, t.total_spent, t.avg_order_price, t.first_order_date, t.last_order_date
        ->  Sort  (cost=2868353.32..2875235.20 rows=2752750 width=170)
              Sort Key: t.spend_rank, t.user_id, t.name, t.email, t.total_orders, t.total_spent, t.avg_order_price, t.first_order_date, t.last_order_date
              ->  Hash Left Join  (cost=1979241.95..2103471.10 rows=2752750 width=170)
                    Hash Cond: (t.user_id = o.user_id)
                    ->  Subquery Scan on t  (cost=1612311.15..1634997.63 rows=252072 width=156)
                          Filter: (t.total_orders > 0)
                          ->  WindowAgg  (cost=1612311.15..1625544.93 rows=756216 width=156)
                                ->  Sort  (cost=1612311.15..1614201.69 rows=756216 width=148)
                                      Sort Key: user_order_summary.total_spent DESC NULLS LAST
                                      ->  Subquery Scan on user_order_summary  (cost=1199126.80..1424743.56 rows=756216 width=148)
                                            ->  Finalize GroupAggregate  (cost=1199126.80..1417181.40 rows=756216 width=148)
                                                  Group Key: u.user_id
                                                  ->  Gather Merge  (cost=1199126.80..1375589.52 rows=1512432 width=148)
                                                        Workers Planned: 2
                                                        ->  Sort  (cost=1198126.77..1200017.31 rows=756216 width=148)
                                                              Sort Key: u.user_id
                                                              ->  Partial HashAggregate  (cost=885282.74..1010559.18 rows=756216 width=148)
                                                                    Group Key: u.user_id
                                                                    Planned Partitions: 64
                                                                    ->  Parallel Hash Left Join  (cost=201499.75..262881.93 rows=4166700 width=86)
                                                                          Hash Cond: (u.user_id = o_1.user_id)
                                                                          ->  Parallel Seq Scan on users u  (cost=0.00..12486.90 rows=315090 width=68)
                                                                          ->  Parallel Hash  (cost=125001.00..125001.00 rows=4166700 width=22)
                                                                                ->  Parallel Seq Scan on orders o_1  (cost=0.00..125001.00 rows=4166700 width=22)
                    ->  Hash  (cost=183334.80..183334.80 rows=10000080 width=18)
                          ->  Seq Scan on orders o  (cost=0.00..183334.80 rows=10000080 width=18)
JIT:
  Functions: 35
  Options: Inlining true, Optimization true, Expressions true, Deforming true

-- Results: EXPLAIN ANALYZE

Limit  (cost=2868353.32..2868414.02 rows=50 width=172) (actual time=15569.149..15584.089 rows=50 loops=1)
  ->  GroupAggregate  (cost=2868353.32..2958560.80 rows=74310 width=172) (actual time=15351.612..15366.550 rows=50 loops=1)
        Group Key: t.spend_rank, t.user_id, t.name, t.email, t.total_orders, t.total_spent, t.avg_order_price, t.first_order_date, t.last_order_date
        ->  Sort  (cost=2868353.32..2875235.20 rows=2752750 width=170) (actual time=15351.521..15365.919 rows=1080 loops=1)
              Sort Key: t.spend_rank, t.user_id, t.name, t.email, t.total_orders, t.total_spent, t.avg_order_price, t.first_order_date, t.last_order_date
              Sort Method: external merge  Disk: 1082192kB
              ->  Hash Left Join  (cost=1979241.95..2103471.10 rows=2752750 width=170) (actual time=6203.536..7834.757 rows=10000000 loops=1)
                    Hash Cond: (t.user_id = o.user_id)
                    ->  Subquery Scan on t  (cost=1612311.15..1634997.63 rows=252072 width=156) (actual time=4568.084..4998.876 rows=999960 loops=1)
                          Filter: (t.total_orders > 0)
                          Rows Removed by Filter: 40
                          ->  WindowAgg  (cost=1612311.15..1625544.93 rows=756216 width=156) (actual time=4568.080..4947.385 rows=1000000 loops=1)
                                ->  Sort  (cost=1612311.15..1614201.69 rows=756216 width=148) (actual time=4568.034..4679.210 rows=1000000 loops=1)
                                      Sort Key: user_order_summary.total_spent DESC NULLS LAST
                                      Sort Method: external merge  Disk: 90528kB
                                      ->  Subquery Scan on user_order_summary  (cost=1199126.80..1424743.56 rows=756216 width=148) (actual time=3453.481..4164.927 rows=1000000 loops=1)
                                            ->  Finalize GroupAggregate  (cost=1199126.80..1417181.40 rows=756216 width=148) (actual time=3453.479..4112.758 rows=1000000 loops=1)
                                                  Group Key: u.user_id
                                                  ->  Gather Merge  (cost=1199126.80..1375589.52 rows=1512432 width=148) (actual time=3453.443..3613.495 rows=1000000 loops=1)
                                                        Workers Planned: 2
                                                        Workers Launched: 2
                                                        ->  Sort  (cost=1198126.77..1200017.31 rows=756216 width=148) (actual time=3418.068..3445.113 rows=333333 loops=3)
                                                              Sort Key: u.user_id
                                                              Sort Method: external merge  Disk: 64984kB
                                                              Worker 0:  Sort Method: external merge  Disk: 64320kB
                                                              Worker 1:  Sort Method: external merge  Disk: 64440kB
                                                              ->  Partial HashAggregate  (cost=885282.74..1010559.18 rows=756216 width=148) (actual time=2578.265..3265.755 rows=333333 loops=3)
                                                                    Group Key: u.user_id
                                                                    Planned Partitions: 64  Batches: 65  Memory Usage: 8337kB  Disk Usage: 276488kB
                                                                    Worker 0:  Batches: 65  Memory Usage: 8337kB  Disk Usage: 261136kB
                                                                    Worker 1:  Batches: 65  Memory Usage: 8337kB  Disk Usage: 263176kB
                                                                    ->  Parallel Hash Left Join  (cost=201499.75..262881.93 rows=4166700 width=86) (actual time=1077.703..1577.561 rows=3333347 loops=3)
                                                                          Hash Cond: (u.user_id = o_1.user_id)
                                                                          ->  Parallel Seq Scan on users u  (cost=0.00..12486.90 rows=315090 width=68) (actual time=0.093..44.093 rows=333333 loops=3)
                                                                          ->  Parallel Hash  (cost=125001.00..125001.00 rows=4166700 width=22) (actual time=934.639..934.639 rows=3333333 loops=3)
                                                                                Buckets: 131072  Batches: 128  Memory Usage: 5440kB
                                                                                ->  Parallel Seq Scan on orders o_1  (cost=0.00..125001.00 rows=4166700 width=22) (actual time=62.937..449.225 rows=3333333 loops=3)
                    ->  Hash  (cost=183334.80..183334.80 rows=10000080 width=18) (actual time=1634.845..1634.846 rows=10000000 loops=1)
                          Buckets: 131072  Batches: 128  Memory Usage: 4994kB
                          ->  Seq Scan on orders o  (cost=0.00..183334.80 rows=10000080 width=18) (actual time=0.055..879.602 rows=10000000 loops=1)
Planning Time: 2.042 ms
JIT:
  Functions: 74
  Options: Inlining true, Optimization true, Expressions true, Deforming true
  Timing: Generation 6.818 ms, Inlining 197.148 ms, Optimization 177.247 ms, Emission 164.156 ms, Total 545.369 ms
Execution Time: 15620.507 ms