"""Orchestrator helpers are pure; the stages themselves are checkpointed
against FMP + DB (plan 1, task 8)."""

from __future__ import annotations

import datetime as dt

from backend.config.targets import Target
from backend.pipeline.run_ingest import alpha_row


def test_alpha_row_fills_annualised_and_market_cap():
    outcome = {
        "t0": dt.date(2009, 4, 2), "t1": dt.date(2014, 4, 1), "price_t0": 10.0,
        "price_t1": 20.0, "ret_cum": 1.0, "event": "none", "coverage_ok": True,
        "coverage": {},
    }
    row = alpha_row(7, Target(dt.date(2009, 4, 1), 5), outcome, r_m=0.10, shares_out=1_000)
    assert 0.148 < row["ret_ann"] < 0.149  # 2^(1/5) - 1
    assert abs(row["alpha_ann"] - (row["ret_ann"] - 0.10)) < 1e-12
    assert row["mktcap_t0"] == 10_000.0
    assert row["decision_date"] == dt.date(2009, 4, 1) and row["horizon_years"] == 5


def test_alpha_row_handles_missing_outcome():
    outcome = {
        "t0": None, "t1": None, "price_t0": None, "price_t1": None,
        "ret_cum": None, "event": "none", "coverage_ok": False,
        "coverage": {"reason": "no_series"},
    }
    row = alpha_row(7, Target(dt.date(2009, 4, 1), 5), outcome, r_m=0.1, shares_out=None)
    assert row["ret_ann"] is None and row["alpha_ann"] is None and row["mktcap_t0"] is None
