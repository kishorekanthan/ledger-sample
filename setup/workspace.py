# Databricks notebook source
# Sets up the made-up shop and its refund reports in this workspace. Running it again makes nothing twice.
import json

from databricks.sdk import WorkspaceClient

w = WorkspaceClient()


def read(path):
    with open(path) as file:
        return file.read()


# COMMAND ----------
# 1. The made-up customers, products, orders and refunds
for statement in read("made-up-data.sql").split(";"):
    if statement.strip():
        spark.sql(statement)
print("The data is there:", spark.table("trellen_demo.ledger.refunds").count(), "refunds")

# COMMAND ----------
# 2. The job, and its first run. Trellen asks its questions on the warehouse
warehouse = next(iter(w.warehouses.list()), None)
if warehouse is None:
    raise SystemExit("Make a SQL warehouse first: SQL Warehouses, Create, size 2X-Small. Then run this again.")

job = json.loads(read("../jobs/build_reports.json"))
job_id = next((one.job_id for one in w.jobs.list(name=job["name"])), None)
if job_id is None:
    job_id = w.api_client.do("POST", "/api/2.2/jobs/create", body=job)["job_id"]
else:
    w.api_client.do("POST", "/api/2.2/jobs/reset", body={"job_id": job_id, "new_settings": job})
w.jobs.run_now(job_id=job_id).result()
print("The report is there:", spark.table("trellen_demo.ledger.refunds_by_day").count(), "days")

# COMMAND ----------
# 3. A service principal called Trellen, that may only read these tables, use this warehouse and see this job
trellen = next(iter(w.service_principals.list(filter='displayName eq "Trellen"')), None)
if trellen is None:
    trellen = w.service_principals.create(display_name="Trellen", active=True)
who = trellen.application_id

spark.sql(f"GRANT USE CATALOG ON CATALOG trellen_demo TO `{who}`")
spark.sql(f"GRANT USE SCHEMA, SELECT ON SCHEMA trellen_demo.ledger TO `{who}`")
for kind, one, level in [("warehouses", warehouse.id, "CAN_USE"), ("jobs", job_id, "CAN_VIEW")]:
    w.api_client.do(
        "PATCH",
        f"/api/2.0/permissions/{kind}/{one}",
        body={"access_control_list": [{"service_principal_name": who, "permission_level": level}]},
    )

# COMMAND ----------
# 4. What to copy into Trellen. The secret is made by hand, so that it never stands in a notebook.
print("Address of the workspace: the start of this page's address, up to .com")
print("SQL warehouse:           ", warehouse.id)
print("Client ID:               ", who)
print("Secret:                   Settings, Identity and access, Service principals, Trellen, Secrets, Generate secret")
