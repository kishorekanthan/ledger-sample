import datetime as dt

from pyspark.sql import functions as F

from pipelines.segment.transforms import (
    customers_clean,
    segment_weekly,
    segment_weekly_change,
)

CUSTOMER_COLS = ["customer_id", "name", "email", "source_system", "country", "customer_since"]


def _customers(spark):
    rows = [
        ("c1", "Ann", "ann@shop.com", " web ", " us", dt.date(2026, 1, 5)),   # Mon wk 01-05
        ("c1", "Ann", "ann@shop.com", "web", "us", dt.date(2026, 1, 20)),     # duplicate id
        ("c2", "Bob", "bob@shop.com", "Web", "gb ", dt.date(2026, 1, 11)),    # Sun wk 01-05
        ("c3", "Cy", "cy@shop.com", "store", "de", dt.date(2026, 1, 7)),
        ("c4", "Di", "di@shop.com", "web", "fr", dt.date(2026, 1, 19)),       # skips wk 01-12
        ("c5", "Ed", "ed@shop.com", "web", "us", dt.date(2026, 1, 21)),
        (None, "Nul", "nul@shop.com", "web", "us", dt.date(2026, 1, 5)),
        ("t1", "QA TEST user", "qa@shop.com", "web", "us", dt.date(2026, 1, 5)),
        ("t2", "Fay", "fay@Example.COM", "web", "us", dt.date(2026, 1, 5)),
        ("t3", "Gus", "gus@test.com ", "store", "us", dt.date(2026, 1, 5)),
    ]
    return spark.createDataFrame(rows, CUSTOMER_COLS)


def test_customers_clean(spark):
    clean = customers_clean(_customers(spark))
    ids = [r.customer_id for r in clean.collect()]

    assert None not in ids
    assert len(ids) == len(set(ids))
    assert sorted(ids) == ["c1", "c2", "c3", "c4", "c5"]

    test_rows = clean.where(
        F.lower("name").contains("test")
        | F.lower(F.trim("email")).endswith("@example.com")
        | F.lower(F.trim("email")).endswith("@test.com")
    )
    assert test_rows.count() == 0

    assert clean.where(
        (F.col("segment") != F.upper(F.trim("segment")))
        | (F.col("country") != F.upper(F.trim("country")))
    ).count() == 0
    c1 = clean.where(F.col("customer_id") == "c1").first()
    assert (c1.segment, c1.country, c1.customer_since) == ("WEB", "US", dt.date(2026, 1, 5))


def test_segment_weekly(spark):
    weekly = segment_weekly(customers_clean(_customers(spark)))
    rows = {(r.week_start, r.segment): r for r in weekly.collect()}

    assert weekly.count() == weekly.select("week_start", "segment").distinct().count()
    assert all(ws.weekday() == 0 for ws, _ in rows)

    assert set(rows) == {
        (dt.date(2026, 1, 5), "WEB"),
        (dt.date(2026, 1, 12), "WEB"),  # gap week filled with zeros
        (dt.date(2026, 1, 19), "WEB"),
        (dt.date(2026, 1, 5), "STORE"),
    }
    assert rows[(dt.date(2026, 1, 5), "WEB")].distinct_customers == 2
    assert rows[(dt.date(2026, 1, 5), "WEB")].new_customers == 2
    assert rows[(dt.date(2026, 1, 12), "WEB")].distinct_customers == 0
    assert rows[(dt.date(2026, 1, 19), "WEB")].new_customers == 2
    assert rows[(dt.date(2026, 1, 5), "STORE")].distinct_customers == 1

    for col in ("distinct_customers", "new_customers"):
        assert weekly.where(F.col(col) < 0).count() == 0


def test_segment_weekly_change(spark):
    weekly = segment_weekly(customers_clean(_customers(spark)))
    change = segment_weekly_change(weekly)
    rows = {(r.week_start, r.segment): r for r in change.collect()}

    assert change.count() == weekly.count()

    first = rows[(dt.date(2026, 1, 5), "WEB")]
    assert first.prior_distinct_customers is None
    assert first.distinct_customers_change is None
    assert first.distinct_customers_change_pct is None

    gap = rows[(dt.date(2026, 1, 12), "WEB")]
    assert gap.prior_distinct_customers == 2
    assert gap.distinct_customers_change == -2
    assert gap.distinct_customers_change_pct == -100.0

    after_gap = rows[(dt.date(2026, 1, 19), "WEB")]
    assert after_gap.prior_new_customers == 0
    assert after_gap.new_customers_change == 2
    assert after_gap.new_customers_change_pct is None  # prior week was zero

    count_cols = [
        "distinct_customers",
        "new_customers",
        "prior_distinct_customers",
        "prior_new_customers",
    ]
    for col in count_cols:
        assert change.where(F.col(col) < 0).count() == 0
