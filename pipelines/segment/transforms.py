"""Weekly customer segment pipeline.

customers_clean -> segment_weekly -> segment_weekly_change

Source: workspace.default.customers, assumed columns:
customer_id, name, email, source_system, country, customer_since.
"""
from pyspark.sql import DataFrame, Window
from pyspark.sql import functions as F

SOURCE_TABLE = "workspace.default.customers"
TEST_EMAIL_DOMAINS = ("@example.com", "@test.com")


def _norm(col):
    return F.upper(F.trim(col))


def _is_test_customer():
    name = F.lower(F.coalesce(F.col("name"), F.lit("")))
    email = F.lower(F.trim(F.coalesce(F.col("email"), F.lit(""))))
    cond = name.contains("test")
    for domain in TEST_EMAIL_DOMAINS:
        cond = cond | email.endswith(domain)
    return cond


def customers_clean(customers: DataFrame) -> DataFrame:
    """One row per customer_id, test customers removed, segment and country normalised."""
    first_row = Window.partitionBy("customer_id").orderBy(
        F.col("customer_since").asc_nulls_last(), F.col("email").asc_nulls_last()
    )
    return (
        customers.where(F.col("customer_id").isNotNull())
        .where(~_is_test_customer())
        .withColumn("_rn", F.row_number().over(first_row))
        .where(F.col("_rn") == 1)
        .select(
            "customer_id",
            "name",
            "email",
            _norm(F.col("source_system")).alias("segment"),
            _norm(F.col("country")).alias("country"),
            F.to_date("customer_since").alias("customer_since"),
        )
    )


def _week_start(col):
    # date_trunc('week') truncates to the Monday of the ISO week.
    return F.to_date(F.date_trunc("week", col))


def segment_weekly(clean: DataFrame) -> DataFrame:
    """One row per week_start (Monday) and segment, with no gaps between a segment's first and last week."""
    dated = clean.where(F.col("customer_since").isNotNull()).withColumn(
        "week_start", _week_start(F.col("customer_since"))
    )
    counts = dated.groupBy("week_start", "segment").agg(
        F.countDistinct("customer_id").alias("distinct_customers"),
        F.countDistinct(
            F.when(_week_start(F.col("customer_since")) == F.col("week_start"), F.col("customer_id"))
        ).alias("new_customers"),
    )
    # Week spine per segment so the prior-week comparison is always the calendar prior week.
    spine = (
        counts.groupBy("segment")
        .agg(F.min("week_start").alias("first_week"), F.max("week_start").alias("last_week"))
        .select(
            "segment",
            F.explode(
                F.sequence("first_week", "last_week", F.expr("INTERVAL 7 DAYS"))
            ).alias("week_start"),
        )
    )
    return (
        spine.join(counts, ["week_start", "segment"], "left")
        .select(
            "week_start",
            "segment",
            F.coalesce("distinct_customers", F.lit(0)).cast("long").alias("distinct_customers"),
            F.coalesce("new_customers", F.lit(0)).cast("long").alias("new_customers"),
        )
    )


def _pct(current, prior):
    return F.when(prior.isNull() | (prior == 0), F.lit(None).cast("double")).otherwise(
        F.round((current - prior) * 100.0 / prior, 2)
    )


def segment_weekly_change(weekly: DataFrame) -> DataFrame:
    """Each segment_weekly row with the change against the segment's prior week, in count and percent."""
    w = Window.partitionBy("segment").orderBy("week_start")
    out = weekly
    for metric in ("distinct_customers", "new_customers"):
        prior = F.lag(metric).over(w)
        out = out.withColumn(f"prior_{metric}", prior)
        out = out.withColumn(
            f"{metric}_change", F.col(metric) - F.col(f"prior_{metric}")
        ).withColumn(
            f"{metric}_change_pct", _pct(F.col(metric), F.col(f"prior_{metric}"))
        )
    return out


def run(spark, target_schema: str = "workspace.default") -> None:
    clean = customers_clean(spark.table(SOURCE_TABLE))
    clean.write.mode("overwrite").saveAsTable(f"{target_schema}.customers_clean")
    weekly = segment_weekly(spark.table(f"{target_schema}.customers_clean"))
    weekly.write.mode("overwrite").saveAsTable(f"{target_schema}.segment_weekly")
    change = segment_weekly_change(spark.table(f"{target_schema}.segment_weekly"))
    change.write.mode("overwrite").saveAsTable(f"{target_schema}.segment_weekly_change")
