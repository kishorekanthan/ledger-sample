# ledger-sample

A small refund report on made-up data. No real person, company or payment is in it.

| File | What it is |
| --- | --- |
| `reports/refunds_by_day.sql` | The report: refunds and their amount for each day |
| `reports/refunds_by_country_month.sql` | The report: approved refunds, ordered amount and refund rate for each month and customer country |
| `reports/refunds_by_product_month.sql` | The report: orders, approved refunds, share and reasons for each month and product |
| `jobs/build_reports.py` | Builds every report in the folder `reports` |
| `jobs/build_reports.json` | The Databricks job that runs it from the branch `main` |
| `setup/made-up-data.sql` | Makes the customers, products, orders and refunds that the reports read |
| `setup/workspace.py` | Notebook that sets all of it up in a Databricks workspace, once |

Everything lives in the schema `trellen_demo.ledger`:

- `customers`: one row for each customer. `email` is personal and belongs in no report.
- `products`: one row for each product.
- `orders`: one row for each order, with its customer and its product.
- `refunds`: one row for each refund. `requested_on` is the day the customer asked. `approved_on` is the day somebody said yes, and it is empty while the refund waits.
- `refunds_by_day`: a finished report. It counts each refund on the day the customer asked, waiting ones included.
- `refunds_by_country_month`: a finished report, one row for each month and customer country.
- `refunds_by_product_month`: a finished report, one row for each month and product.

To change a report, change its file and merge it. To add one, add a file to `reports` that makes one table with the same name. The next run of the job shows it.

## refunds_by_country_month

It shows finance which country the refunds come from, and which share of the ordered money they are, so that finance can decide which country's refunds to look into first. It starts in October 2026. A refund counts in the month of `approved_on`, an order in the month of `ordered_on`. Waiting refunds are in no month. So its month totals of refunds differ from those of `refunds_by_day`, on purpose.

| Column | What it is |
| --- | --- |
| `month` | First day of the month. Refunds count in the month finance approved them (`approved_on`), orders in the month they were placed (`ordered_on`) |
| `country` | The customer's country (for refunds: refunds, orders, customers. For orders: orders, customers), or `Unknown` if there is none |
| `refunds` | Number of approved refunds |
| `amount_eur` | Their sum, in euros |
| `ordered_amount_eur` | Sum of the orders placed in the month, in euros, before any refund |
| `refund_rate_pct` | `amount_eur` / `ordered_amount_eur`, in percent with 2 decimals. Empty if nothing was ordered |
| `month_finished` | `false` for the month in which the table was built, `true` for earlier months |
| `built_on` | The day of the build, as the data warehouse's current date |

- A country with orders and no approved refund in a month has a row with 0 refunds and a rate of 0.00. A country with refunds and no orders has 0.00 ordered and an empty rate. With neither, it has no row.
- The rate is not the share of one month's orders that was refunded: refunds approved in a month can belong to orders of an earlier month.
- October 2026 has no refunds from earlier orders, because the data starts on 2026-10-01. Its rates do not compare fairly with later months.
- The rate of a month that is not finished (`month_finished` = `false`) can still move.
- The job has no schedule, so `built_on` shows how old the numbers are.
- A past month changes if finance corrects a mistake, if an order is corrected, or if a customer's country is changed (also for the orders): `customers` holds one country for each customer, with no history.

## refunds_by_product_month

It shows buyers which products are refunded for the largest share of their orders, and for which reasons, so that they can decide which product to raise with its supplier. It starts in October 2026. "Sent back" means refunded: the data has no returns, so a refund counts even if the customer kept the product.

| Column | What it is |
| --- | --- |
| `month` | First day of the month. Refunds count in the month of `approved_on`, orders in the month of `ordered_on` |
| `product_id`, `product` | Number and name of the product. `Unknown`, with an empty number, if a refund has no order, or an order has no product |
| `orders` | Orders for the product placed in the month, refunded or not |
| `refunds` | Approved refunds in the month. Each counts as one, partial and small ones too |
| `share_pct` | 100 x `refunds` / `orders`, one decimal. Empty if there are no orders |
| `rank` | 1 is the highest unrounded share in the month. Equal shares get the same rank and the next one is skipped. Empty if the share is empty |
| `arrived_damaged`, `wrong_size`, `arrived_late`, `other_reason` | Approved refunds by reason. `other_reason` holds empty and unlisted reasons |
| `month_finished`, `built_on` | As in `refunds_by_country_month` |

- `share_pct` is not the share of one month's orders that was refunded: refunds approved in a month can belong to orders of an earlier month. It could exceed 100.
- October 2026 has no refunds from earlier orders, because the data starts on 2026-10-01. Its shares do not compare fairly with later months.
- It counts orders, so it is not the Refund rate, which divides euro amounts.
- There is no minimum number of orders. A product with few orders can rank first.
- A product with an order or an approved refund in a month has a row. A product with neither has none.
- Waiting refunds and orders with an empty `ordered_on` are left out.
- A past month changes if finance corrects a refund or an order is corrected. A renamed product shows its new name in all months at the next build.
- The job has no schedule, so run it before the monthly look. `built_on` shows how old the numbers are.
- The made-up data ends on 2026-12-24, so December is not a full month.
