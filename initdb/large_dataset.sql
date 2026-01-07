-- Create tables
CREATE TABLE users (
    user_id SERIAL PRIMARY KEY,
    name TEXT,
    email TEXT,
    signup_date DATE
);

CREATE TABLE orders (
    order_id SERIAL PRIMARY KEY,
    user_id INT REFERENCES users(user_id),
    product TEXT,
    quantity INT,
    price NUMERIC(10,2),
    order_date DATE
);

-- Populate users (1 million rows)
INSERT INTO users (name, email, signup_date)
SELECT
    'User ' || g,
    'user' || g || '@example.com',
    CURRENT_DATE - (g % 365)
FROM generate_series(1, 1000000) AS g;

-- Populate orders (10 million rows) safely
-- Each order is assigned to a user_id from 1 to 1,000,000
INSERT INTO orders (user_id, product, quantity, price, order_date)
SELECT
    floor(random() * 1000000 + 1)::int,
    'Product ' || (1 + floor(random() * 100)::int),
    1 + floor(random() * 10)::int,
    round((random() * 500)::numeric, 2),
    CURRENT_DATE - floor(random() * 365)::int
FROM generate_series(1, 10000000) AS g;
