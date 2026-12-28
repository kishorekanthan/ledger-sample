-- Refunds for each day, in euros.
CREATE OR REPLACE TABLE trellen_demo.ledger.refunds_by_day AS
SELECT
  requested_on AS day,
  count(*) AS refunds,
  sum(amount_eur) AS amount_eur
FROM trellen_demo.ledger.refunds
GROUP BY requested_on
ORDER BY day;
