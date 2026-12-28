# ledger-sample

A small refund report on made-up data. No real person, company or payment is in it.

| File | What it is |
| --- | --- |
| `reports/refunds_by_day.sql` | The report: refunds and their amount for each day |
| `reports/refunds_by_country_month.sql` | The report: approved refunds and their amount for each month and customer country |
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

To change a report, change its file and merge it. To add one, add a file to `reports` that makes one table with the same name. The next run of the job shows it.

## refunds_by_country_month

It shows finance which country the refunds come from. It counts approved refunds only, in the month of `approved_on`, from October 2026. Waiting refunds are in no month. So its month totals differ from those of `refunds_by_day`, on purpose.

| Column | What it is |
| --- | --- |
| `month` | First day of the month of approval |
| `country` | The customer's country (refunds, orders, customers), or `Unknown` if there is none |
| `refunds` | Number of approved refunds |
| `amount_eur` | Their sum, in euros |
| `month_finished` | `false` for the month in which the table was built, `true` for earlier months |
| `built_on` | The day of the build, as the data warehouse's current date |

- A country with no approved refund in a month has no row.
- The job has no schedule, so `built_on` shows how old the numbers are.
- A past month changes if finance corrects a mistake, or if a customer's country is changed: `customers` holds one country for each customer, with no history.
