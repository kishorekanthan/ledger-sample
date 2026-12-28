# Databricks notebook source
# Builds every report in the folder reports. The job runs it from the branch main, so a merged change shows after the next run.
from pathlib import Path

for file in sorted(Path("../reports").glob("*.sql")):
    print("Building", file.stem)
    spark.sql(file.read_text().strip().rstrip(";"))
