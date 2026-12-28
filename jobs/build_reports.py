# Databricks notebook source
# Builds every report in the folder reports, one statement after the other. Statements end at ";", so no comment or text may hold one. The job runs it from the branch main, so a merged change shows after the next run.
from pathlib import Path

for file in sorted(Path("../reports").glob("*.sql")):
    print("Building", file.stem)
    for statement in file.read_text().split(";"):
        if statement.strip():
            spark.sql(statement)
