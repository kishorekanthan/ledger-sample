# ledger-sample

A small refund report on made-up data. No real person, company or payment is in it.

| File | What it is |
| --- | --- |
| `reports/refunds_by_day.sql` | The report: refunds and their amount for each day |
| `jobs/build_reports.py` | Builds every report in the folder `reports` |
| `jobs/build_reports.json` | The Databricks job that runs it from the branch `main` |
| `setup/made-up-data.sql` | Makes the customers, products, orders and refunds that the reports read |
| `setup/workspace.py` | Notebook that sets all of it up in a Databricks workspace, once |

Everything lives in the schema `trellen_demo.ledger`:

- `customers`: one row for each customer. `email` is personal and belongs in no report.
- `products`: one row for each product.
- `orders`: one row for each order, with its customer and its product.
- `refunds`: one row for each refund. `requested_on` is the day the customer asked. `approved_on` is the day somebody said yes, and it is empty while the refund waits.
- `refunds_by_day`: the finished report.

To change a report, change its file and merge it. To add one, add a file to `reports` that makes one table with the same name. The next run of the job shows it.
