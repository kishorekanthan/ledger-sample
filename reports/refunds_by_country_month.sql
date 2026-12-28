-- Approved refunds for each month and customer country, in euros, from October 2026.
-- A refund counts in the month of approved_on. Waiting refunds (empty approved_on) are left out.
-- A refund with no order, customer or country counts as 'Unknown'.
CREATE OR REPLACE TABLE trellen_demo.ledger.refunds_by_country_month
COMMENT 'One row for each month of approval and customer country that has approved refunds.'
AS
SELECT
  trunc(r.approved_on, 'MM') AS month,
  coalesce(c.country, 'Unknown') AS country,
  count(*) AS refunds,
  sum(r.amount_eur) AS amount_eur,
  trunc(r.approved_on, 'MM') < trunc(current_date(), 'MM') AS month_finished,
  current_date() AS built_on
FROM trellen_demo.ledger.refunds AS r
LEFT JOIN trellen_demo.ledger.orders AS o ON o.order_id = r.order_id
LEFT JOIN trellen_demo.ledger.customers AS c ON c.customer_id = o.customer_id
WHERE r.approved_on >= DATE '2026-10-01'
GROUP BY trunc(r.approved_on, 'MM'), coalesce(c.country, 'Unknown')
ORDER BY month, country;

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN month COMMENT 'First day of the month in which finance approved the refunds';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN country COMMENT 'The country of the customer today, taken at the build. Unknown if there is none';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN refunds COMMENT 'Number of approved refunds. Waiting ones are left out';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN amount_eur COMMENT 'Sum of the approved refunds in euros';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN month_finished COMMENT 'False for the month in which the table was built, true for earlier months';

ALTER TABLE trellen_demo.ledger.refunds_by_country_month ALTER COLUMN built_on COMMENT 'The day the table was built';
