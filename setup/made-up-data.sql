-- Made-up customers, products, orders and refunds, 1 October to 24 December 2026. The same rows every time.
CREATE CATALOG IF NOT EXISTS trellen_demo;

CREATE SCHEMA IF NOT EXISTS trellen_demo.ledger;

CREATE OR REPLACE TABLE trellen_demo.ledger.customers
COMMENT 'Made-up customers, one row for each' AS
SELECT
  id AS customer_id,
  concat('customer', id, '@example.com') AS email,
  element_at(array('Germany', 'France', 'Netherlands', 'Spain'), CAST(id % 4 AS INT) + 1) AS country
FROM range(1, 201);

ALTER TABLE trellen_demo.ledger.customers ALTER COLUMN email COMMENT 'Personal. Never in a report';

CREATE OR REPLACE TABLE trellen_demo.ledger.products
COMMENT 'Products of the made-up shop, one row for each' AS
SELECT * FROM VALUES
  (1, 'Rain jacket', 'Jackets'),
  (2, 'Winter coat', 'Jackets'),
  (3, 'Running shoes', 'Shoes'),
  (4, 'Leather boots', 'Shoes'),
  (5, 'Canvas sneakers', 'Shoes'),
  (6, 'Wool sweater', 'Tops'),
  (7, 'Linen shirt', 'Tops'),
  (8, 'Hiking backpack', 'Bags')
AS t(product_id, name, category);

CREATE OR REPLACE TABLE trellen_demo.ledger.orders
COMMENT 'Made-up orders, one row for each' AS
SELECT
  id AS order_id,
  date_add(DATE '2026-10-01', CAST(floor(CASE WHEN id <= 900 THEN id * 85 / 901 ELSE (id - 900) * 85 / 1801 END) AS INT)) AS ordered_on,
  1 + (id * 53) % 200 AS customer_id,
  -- Shoes come back most often
  CASE WHEN id <= 900 AND id % 5 IN (1, 3)
    THEN element_at(array(3, 3, 3, 4, 4, 5, 5, 1, 2, 6, 7, 8), CAST(id * 7 % 12 AS INT) + 1)
    ELSE 1 + CAST(id * 5 % 8 AS INT)
  END AS product_id,
  CAST(15 + (id * 37) % 180 + (id % 2) * 0.5 AS DECIMAL(10, 2)) AS amount_eur
FROM range(1, 2701);

CREATE OR REPLACE TABLE trellen_demo.ledger.refunds
COMMENT 'Made-up refunds, one row for each' AS
WITH asked AS (
  SELECT
    order_id,
    CASE WHEN order_id % 4 = 1 THEN CAST(amount_eur / 2 AS DECIMAL(10, 2)) ELSE amount_eur END AS amount_eur,
    element_at(array('Arrived damaged', 'Wrong size', 'Arrived late'), CAST(order_id % 5 % 3 AS INT) + 1) AS reason,
    date_add(ordered_on, CAST(2 + (order_id * 7) % 11 AS INT)) AS requested_on,
    order_id % 17 = 3 AS waits
  FROM trellen_demo.ledger.orders
  WHERE order_id <= 900 AND order_id % 5 IN (1, 3)
),
looked_at AS (
  SELECT *, date_add(requested_on, CAST((order_id * 5) % 6 AS INT)) AS seen_on
  FROM asked
),
-- Nobody approves on a weekend: Saturday and Sunday go to the Monday after.
answered AS (
  SELECT *, CASE dayofweek(seen_on) WHEN 7 THEN date_add(seen_on, 2) WHEN 1 THEN date_add(seen_on, 1) ELSE seen_on END AS worked_on
  FROM looked_at
)
SELECT
  row_number() OVER (ORDER BY requested_on, order_id) AS refund_id,
  order_id,
  amount_eur,
  reason,
  requested_on,
  CASE WHEN NOT waits AND worked_on <= DATE '2026-12-24' THEN worked_on END AS approved_on
FROM answered
WHERE requested_on <= DATE '2026-12-24';

ALTER TABLE trellen_demo.ledger.refunds ALTER COLUMN requested_on COMMENT 'The day the customer asked';

ALTER TABLE trellen_demo.ledger.refunds ALTER COLUMN approved_on COMMENT 'The day somebody said yes. Empty while the refund waits';
