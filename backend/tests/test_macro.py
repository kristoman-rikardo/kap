"""S6 monthly macro regime rows are pure over the four input series."""

from __future__ import annotations

import datetime as dt

from backend.pipeline.macro import month_starts, monthly_macro


def test_monthly_macro_bands_and_direction():
    months = [dt.date(2009, 4, 1)]
    treasury = [(dt.date(2008, 3, 31), 1.3), (dt.date(2009, 3, 31), 0.2)]
    inflation = [(dt.date(2009, 3, 1), -0.4)]
    gdp = [(dt.date(2008, 1, 1), 15000.0), (dt.date(2009, 1, 1), 14505.0)]
    cpi = [(dt.date(2008, 3, 1), 213.5), (dt.date(2009, 3, 1), 212.7)]
    [row] = monthly_macro(treasury, inflation, gdp, cpi, months)
    assert row["date"] == dt.date(2009, 4, 1)
    assert row["rate_level"] == "low"
    assert row["rate_direction"] == "falling"
    assert abs(row["inflation"] - (212.7 / 213.5 - 1) * 100) < 1e-9  # CPI YoY beats inflationRate
    assert abs(row["gdp_growth"] - (-3.3)) < 1e-9
    assert row["cpi"] == 212.7


def test_monthly_macro_missing_series_gives_none_not_crash():
    [row] = monthly_macro([], [], [], [], [dt.date(1999, 4, 1)])
    assert row["rate_level"] is None and row["rate_direction"] is None
    assert row["inflation"] is None and row["gdp_growth"] is None


def test_inflation_falls_back_to_indicator_without_cpi_history():
    [row] = monthly_macro([], [(dt.date(2009, 3, 1), -0.4)], [], [(dt.date(2009, 3, 1), 212.7)], [dt.date(2009, 4, 1)])
    assert row["inflation"] == -0.4


def test_month_starts():
    out = month_starts(dt.date(2019, 11, 15), dt.date(2020, 2, 1))
    assert out == [dt.date(2019, 11, 1), dt.date(2019, 12, 1), dt.date(2020, 1, 1), dt.date(2020, 2, 1)]
