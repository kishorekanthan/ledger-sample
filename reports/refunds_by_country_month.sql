-- Approved refunds, ordered amount and refund rate for each month and customer country, in euros, from October 2026.
-- A refund counts in the month of approved_on, an order in the month of ordered_on. Waiting refunds (empty approved_on) are left out.
-- An order with an empty ordered_on is left out. A refund or order with no order, customer or country counts as 'Unknown'.
-- Refunds and orders are summed each by themselves and then joined, so that nothing counts twice.
-- A month and country with orders only has 0 refunds. With refunds only, it has 0.00 ordered and an empty rate.
CREATE OR REPLACE TABLE trellen_demo.ledger.refunds_by_country_month
COMMENT 'One row for each month and customer country that has orders or approved refunds.'
AS
WITH refunded AS (
  SELECT
    trunc(r.approved_on, 'MM') AS month,
    coalesce(c.country, 'Unknown') AS country,
    count(*) AS refunds,
    sum(r.amount_eur) AS amount_eur
  FROM trellen_demo.ledger.refunds AS r
  LEFT JOIN trellen_demo.ledger.orders AS o ON o.order_id = r.order_id
  LEFT JOIN trellen_demo.ledger.customers AS c ON c.customer_id = o.customer_id
  WHERE r.approved_on >= DATE '2026-10-01'
  GROUP BY trunc(r.approved_on, 'MM'), coalesce(c.country, 'Unknown')
),
ordered AS (
  SELECT
    trunc(o.ordered_on, 'MM') AS month,
    coalesce(c.country, 'Unknown') AS country,
    sum(o.amount_eur) AS ordered_amount_eur
  FROM trellen_demo.ledger.orders AS o
  LEFT JOIN trellen_demo.ledger.customers AS c ON c.customer_id = o.customer_id
  WHERE o.ordered_on >= DATE '2026-10-01'
  GROUP BY trunc(o.ordered_on, 'MM'), coalesce(c.country, 'Unknown')
)
SELECT
  coalesce(r.month, o.month) AS month,
  coalesce(r.country, o.country) AS country,
  coalesce(r.refunds, 0) AS refunds,
  CAST(coalesce(r.amount_eur, 0) AS DECIMAL(20, 2)) AS amount_eur,
  CAST(coalesce(o.ordered_amount_eur, 0) AS DECIMAL(20, 2)) AS ordered_amount_eur,
  CAST(round(100 * coalesce(r.amount_eur, 0) / nullif(o.ordered_amount_eur, 0), 2) AS DECIMAL(20, 2)) AS refund_rate_pct,
  coalesce(r.month, o.month) < trunc(current_date(), 'MM') AS month_finished,
  current_date() AS built_on
FROM refunded AS r
FULL OUTER JOIN ordered AS o ON o.month = r.month AND o.country = r.country
ORDER BY month, country;

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN month COMMENT 'First day of the month in which finance approved the refunds and customers placed the orders';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN country COMMENT 'The country of the customer today, taken at the build. Unknown if there is none';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN refunds COMMENT 'Number of approved refunds. Waiting ones are left out';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN amount_eur COMMENT 'Sum of the approved refunds in euros';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN ordered_amount_eur COMMENT 'Sum of the orders placed in the month in euros, before any refund';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN refund_rate_pct COMMENT 'Percent. Refunds approved in the month divided by orders placed in the month, which is not the share of those orders that was refunded. Empty if nothing was ordered';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN month_finished COMMENT 'False for the month in which the table was built, true for earlier months';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN built_on COMMENT 'The day the table was built';
