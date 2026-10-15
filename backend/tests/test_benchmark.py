"""S5 pure functions (CP 3.4 design): cumulative return and risk-free
compounding with forward-fill."""

from __future__ import annotations

import datetime as dt

from backend.pipeline.benchmark import compound_risk_free, cumulative_return, daily_rf_factor


def test_cumulative_return():
    assert abs(cumulative_return(100.0, 160.0) - 0.6) < 1e-12


def test_daily_factor_uses_percent_per_year():
    assert abs(daily_rf_factor(0.0)) < 1e-15
    assert abs((1 + daily_rf_factor(2.0)) ** 252 - 1.02) < 1e-9


def test_constant_rate_compounds_to_about_rate():
    t0, t1 = dt.date(2014, 6, 2), dt.date(2015, 6, 2)
    R = compound_risk_free([(dt.date(2014, 1, 2), 2.0)], t0, t1)
    assert abs(R - 0.02) < 0.0015  # ~261 weekdays vs 252 -> small drift


def test_rate_change_is_forward_filled():
    t0, t1 = dt.date(2014, 1, 1), dt.date(2014, 12, 31)
    flat = compound_risk_free([(dt.date(2013, 1, 1), 4.0)], t0, t1)
    stepped = compound_risk_free(
        [(dt.date(2013, 1, 1), 4.0), (dt.date(2014, 7, 1), 0.0)], t0, t1
    )
    assert 0.0 < stepped < flat
