"""Price ingest + coverage-gate tests (CP 3.3). Pure functions, no network."""

from __future__ import annotations

import datetime as dt

from backend.pipeline.prices import max_gap_trading_days, truncate_at


def test_truncate_drops_rows_after_delisting():
    rows = [
        {"date": "2016-05-10", "adjClose": 1},
        {"date": "2016-05-11", "adjClose": 2},
        {"date": "2016-05-12", "adjClose": 3},
    ]
    kept = truncate_at(rows, dt.date(2016, 5, 11))
    assert [r["date"] for r in kept] == ["2016-05-10", "2016-05-11"]


def test_truncate_none_keeps_all():
    rows = [{"date": "2016-05-10", "adjClose": 1}]
    assert truncate_at(rows, None) == rows


def test_max_gap_counts_consecutive_missing_weekdays():
    # Mon 2016-05-02 then nothing until Mon 2016-05-09: the weekdays in
    # between (Tue-Fri = 4) are the gap.
    dates = [dt.date(2016, 5, 2), dt.date(2016, 5, 9)]
    assert max_gap_trading_days(dates) == 4


def test_max_gap_zero_for_consecutive_weekdays():
    dates = [dt.date(2016, 5, 2), dt.date(2016, 5, 3), dt.date(2016, 5, 4)]
    assert max_gap_trading_days(dates) == 0


# --- Plan 1 Task 6: windows, monthly storage, pure coverage -------------------

from backend.config.targets import Target  # noqa: E402
from backend.pipeline.prices import coverage, monthly, to_series, windows_for  # noqa: E402


def test_windows_union_and_delisting_cap():
    ts = [Target(dt.date(2007, 4, 2), 5), Target(dt.date(2012, 4, 2), 5)]
    assert windows_for(ts, None) == (dt.date(2007, 4, 2), dt.date(2017, 4, 2))
    assert windows_for(ts, dt.date(2010, 6, 1)) == (dt.date(2007, 4, 2), dt.date(2010, 6, 1))
    assert windows_for(ts, dt.date(2007, 1, 1)) is None
    assert windows_for([], None) is None


def test_monthly_keeps_last_trading_day_and_pinned_dates():
    rows = [(dt.date(2016, 5, d), float(d)) for d in (2, 3, 31)] + [
        (dt.date(2016, 6, 1), 1.0),
        (dt.date(2016, 6, 30), 30.0),
    ]
    out = monthly(rows, keep={dt.date(2016, 5, 3)})
    assert out == [
        (dt.date(2016, 5, 3), 3.0),
        (dt.date(2016, 5, 31), 31.0),
        (dt.date(2016, 6, 30), 30.0),
    ]


def test_to_series_sorts_and_drops_missing():
    rows = [{"date": "2016-05-03", "adjClose": 2}, {"date": "2016-05-02", "adjClose": 1},
            {"date": "2016-05-04", "adjClose": None}]
    assert to_series(rows) == [(dt.date(2016, 5, 2), 1.0), (dt.date(2016, 5, 3), 2.0)]


def test_coverage_is_pure():
    ok, info = coverage([dt.date(2016, 5, 2), dt.date(2016, 5, 3)], dt.date(2016, 5, 2), dt.date(2016, 5, 3))
    assert ok and info["rows"] == 2
    ok, info = coverage([], dt.date(2016, 5, 2), dt.date(2016, 5, 3))
    assert not ok and info["reason"] == "no_series"
