-- Orders, approved refunds, share, rank and reasons for each month and product, from October 2026.
-- A refund counts in the month of approved_on, an order in the month of ordered_on. Waiting refunds (empty approved_on) are left out.
-- An order with an empty ordered_on is left out. A refund or order with no order or product counts as 'Unknown', with an empty product_id.
-- An empty or unlisted reason counts in other_reason.
-- Refunds and orders are counted each by themselves and then joined, so that nothing counts twice.
-- A month and product with orders only has 0 refunds. With refunds only, it has 0 orders and an empty share and rank.
CREATE OR REPLACE TABLE trellen_demo.ledger.refunds_by_product_month
COMMENT 'One row for each month and product. share_pct is the refunds approved in the month divided by the orders placed in the month. Some of those refunds belong to orders of earlier months, so it is not the share of that month\'s orders that was refunded.'
AS
WITH refunded AS (
  SELECT
    trunc(r.approved_on, 'MM') AS month,
    p.product_id AS product_id,
    coalesce(p.name, 'Unknown') AS product,
    count(*) AS refunds,
    count_if(r.reason = 'Arrived damaged') AS arrived_damaged,
    count_if(r.reason = 'Wrong size') AS wrong_size,
    count_if(r.reason = 'Arrived late') AS arrived_late,
    count_if(r.reason IS NULL OR r.reason NOT IN ('Arrived damaged', 'Wrong size', 'Arrived late')) AS other_reason
  FROM trellen_demo.ledger.refunds AS r
  LEFT JOIN trellen_demo.ledger.orders AS o ON o.order_id = r.order_id
  LEFT JOIN trellen_demo.ledger.products AS p ON p.product_id = o.product_id
  WHERE r.approved_on >= DATE '2026-10-01'
  GROUP BY trunc(r.approved_on, 'MM'), p.product_id, coalesce(p.name, 'Unknown')
),
ordered AS (
  SELECT
    trunc(o.ordered_on, 'MM') AS month,
    p.product_id AS product_id,
    coalesce(p.name, 'Unknown') AS product,
    count(*) AS orders
  FROM trellen_demo.ledger.orders AS o
  LEFT JOIN trellen_demo.ledger.products AS p ON p.product_id = o.product_id
  WHERE o.ordered_on >= DATE '2026-10-01'
  GROUP BY trunc(o.ordered_on, 'MM'), p.product_id, coalesce(p.name, 'Unknown')
),
joined AS (
  SELECT
    coalesce(r.month, o.month) AS month,
    coalesce(r.product_id, o.product_id) AS product_id,
    coalesce(r.product, o.product) AS product,
    coalesce(o.orders, 0) AS orders,
    coalesce(r.refunds, 0) AS refunds,
    100 * coalesce(r.refunds, 0) / nullif(o.orders, 0) AS share,
    coalesce(r.arrived_damaged, 0) AS arrived_damaged,
    coalesce(r.wrong_size, 0) AS wrong_size,
    coalesce(r.arrived_late, 0) AS arrived_late,
    coalesce(r.other_reason, 0) AS other_reason
  FROM refunded AS r
  FULL OUTER JOIN ordered AS o ON o.month = r.month AND o.product_id <=> r.product_id
)
SELECT
  month,
  product_id,
  product,
  orders,
  refunds,
  CAST(round(share, 1) AS DECIMAL(20, 1)) AS share_pct,
  CASE WHEN share IS NOT NULL THEN rank() OVER (PARTITION BY month ORDER BY share DESC NULLS LAST) END AS `rank`,
  arrived_damaged,
  wrong_size,
  arrived_late,
  other_reason,
  month < trunc(current_date(), 'MM') AS month_finished,
  current_date() AS built_on
FROM joined
ORDER BY month, `rank` NULLS LAST, product;

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN month COMMENT 'First day of the month in which finance approved the refunds and customers placed the orders';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN product_id COMMENT 'Number of the product. Empty for Unknown';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN product COMMENT 'Name of the product today, taken at the build. Unknown if there is none';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN orders COMMENT 'Number of orders for the product placed in the month, refunded or not';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN refunds COMMENT 'Number of approved refunds with approved_on in the month. Waiting ones are left out';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN share_pct COMMENT 'Percent with 1 decimal. 100 x refunds / orders. Some refunds belong to orders of earlier months. Empty if there are no orders';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN `rank` COMMENT '1 is the highest share in the month, on the unrounded share. Equal shares have the same rank and the next rank is skipped. Empty if the share is empty';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN arrived_damaged COMMENT 'Approved refunds with the reason Arrived damaged';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN wrong_size COMMENT 'Approved refunds with the reason Wrong size';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN arrived_late COMMENT 'Approved refunds with the reason Arrived late';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN other_reason COMMENT 'Approved refunds with an empty or any other reason';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN month_finished COMMENT 'False for the month in which the table was built, true for earlier months';

ALTER TABLE trellen_demo.ledger.refunds_by_product_month ALTER COLUMN built_on COMMENT 'The day the table was built';
