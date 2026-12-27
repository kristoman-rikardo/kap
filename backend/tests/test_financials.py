"""Point-in-time financials merge tests (CP 3.3). Pure, no network."""

from __future__ import annotations

import datetime as dt

from backend.pipeline.financials import index_by_period, merge_period_row


def _inc(**kw):
    base = {
        "date": "2016-03-26",
        "period": "Q2",
        "fiscalYear": "2016",
        "filingDate": "2016-04-27",
        "revenue": 50557000000,
        "netIncome": 10516000000,
        "epsDiluted": 1.90,
        "weightedAverageShsOutDil": 5500000000,
    }
    base.update(kw)
    return base


def _rat(**kw):
    base = {
        "grossProfitMargin": 0.39,
        "operatingProfitMargin": 0.28,
        "netProfitMargin": 0.208,
        "debtToEquityRatio": 0.62,
    }
    base.update(kw)
    return base


def _km(**kw):
    base = {"returnOnInvestedCapital": 0.22, "marketCap": 580000000000}
    base.update(kw)
    return base


def test_merge_uses_income_filing_date_and_period():
    row = merge_period_row(_inc(), None, _km(), _rat())
    assert row["filing_date"] == dt.date(2016, 4, 27)
    assert row["period_date"] == dt.date(2016, 3, 26)
    assert row["period_type"] == "quarter"


def test_merge_pulls_ratios_and_metrics():
    row = merge_period_row(_inc(), None, _km(), _rat())
    assert row["revenue"] == 50557000000
    assert row["eps"] == 1.90
    assert row["net_margin"] == 0.208
    assert row["debt_to_equity"] == 0.62
    assert row["roic"] == 0.22


def test_merge_omits_price_dependent_fields():
    row = merge_period_row(_inc(), None, _km(), _rat())
    assert "pe" not in row and "ps" not in row and "cap_category" not in row
    assert row["extra"]["shares_out_dil"] == 5500000000


def test_merge_falls_back_to_balance_filing_date():
    inc = _inc()
    del inc["filingDate"]
    bal = {"filingDate": "2016-04-28"}
    row = merge_period_row(inc, bal, _km(), _rat())
    assert row["filing_date"] == dt.date(2016, 4, 28)


def test_merge_tolerates_missing_ratios_and_metrics():
    row = merge_period_row(_inc(), None, None, None)
    assert row["roic"] is None and row["net_margin"] is None
    assert row["revenue"] == 50557000000


def test_index_by_period_keys_on_fiscalyear_and_period():
    rows = [
        {"fiscalYear": "2016", "period": "Q2", "x": 1},
        {"fiscalYear": 2015, "period": "Q4", "x": 2},
    ]
    idx = index_by_period(rows)
    assert idx[("2016", "Q2")]["x"] == 1
    assert idx[("2015", "Q4")]["x"] == 2  # int fiscalYear coerced to str


# --- Plan 1 Task 5: annual rows + FY-anchored point-in-time pick -------------

from backend.pipeline.financials import pick_fy_asof  # noqa: E402


def test_merge_marks_fy_rows_annual():
    inc = _inc(date="2008-12-31", period="FY", filingDate="2009-02-20")
    assert merge_period_row(inc, None, None, None)["period_type"] == "annual"
    assert merge_period_row(_inc(period="Q3"), None, None, None)["period_type"] == "quarter"


def _row(ptype, pdate, fdate, eps=1.0, rev=100):
    return {
        "period_type": ptype,
        "period_date": dt.date.fromisoformat(pdate),
        "filing_date": dt.date.fromisoformat(fdate),
        "eps": eps,
        "revenue": rev,
        "extra": {"shares_out_dil": 1000},
    }


def test_pick_fy_asof_uses_only_filed_rows_and_flags_interims():
    rows = [
        _row("annual", "2008-12-31", "2009-02-20"),
        _row("annual", "2007-12-31", "2008-02-22"),
        _row("annual", "2006-12-31", "2007-02-23"),
        _row("annual", "2005-12-31", "2006-02-24"),
        _row("annual", "2004-12-31", "2005-02-24"),
        _row("quarter", "2009-03-31", "2009-04-28"),  # filed after D
    ]
    out = pick_fy_asof(rows, dt.date(2009, 4, 1))
    assert out["fy"]["period_date"] == dt.date(2008, 12, 31)
    assert [r["period_date"].year for r in out["prior_fy"]] == [2007, 2006, 2005, 2004]
    assert out["is_fy_latest"] is True
    # A Q1 filed before D makes the FY stale -> not eligible (04 §2.1)
    rows.append(_row("quarter", "2009-03-31", "2009-03-30"))
    assert pick_fy_asof(rows, dt.date(2009, 4, 1))["is_fy_latest"] is False


def test_pick_fy_asof_prefers_newest_restatement_and_dedupes_periods():
    rows = [
        _row("annual", "2008-12-31", "2009-02-20", eps=1.0),
        _row("annual", "2008-12-31", "2009-03-15", eps=0.9),  # restated
    ]
    out = pick_fy_asof(rows, dt.date(2009, 4, 1))
    assert out["fy"]["eps"] == 0.9 and out["prior_fy"] == []


def test_pick_fy_asof_none_without_fy():
    assert pick_fy_asof([_row("quarter", "2009-03-31", "2009-04-28")], dt.date(2009, 6, 1)) is None
