"""Horizon outcome math on in-memory series (spec §3, 01 §2/§6, 04 §5.3)."""

from __future__ import annotations

import datetime as dt

from backend.curator.alpha import horizon_outcome


def _series(start: str, days: int, step: float = 0.0, start_px: float = 100.0):
    d = dt.date.fromisoformat(start)
    out, px = [], start_px
    while len(out) < days:
        if d.weekday() < 5:
            out.append((d, px))
            px += step
        d += dt.timedelta(days=1)
    return out


SPY = _series("2008-12-01", 1400, step=0.05)
D, T1 = dt.date(2009, 4, 1), dt.date(2014, 4, 1)


def test_outcome_plain_return():
    s = _series("2008-12-01", 1400, step=0.1)
    out = horizon_outcome(s, SPY, D, T1)
    assert out["t0"] == dt.date(2009, 4, 2)  # first trading day AFTER D
    assert out["t1"] <= T1
    assert out["event"] == "none"
    assert out["coverage_ok"] is True
    assert abs(out["ret_cum"] - (out["price_t1"] / out["price_t0"] - 1)) < 1e-12


def test_outcome_bankruptcy_when_series_dies_near_zero():
    s = _series("2008-12-01", 300, step=-0.3)  # 100 -> ~10
    s = s + [(s[-1][0] + dt.timedelta(days=1), 0.5)]
    out = horizon_outcome(s, SPY, D, T1, delisted_date=s[-1][0])
    assert out["event"] == "bankruptcy"
    assert out["ret_cum"] == -1.0
    assert out["coverage_ok"] is True  # a finished story is full coverage


def test_outcome_acquired_reinvests_in_spy():
    s = _series("2008-12-01", 300, step=0.2)  # ends early 2010 at ~160
    out = horizon_outcome(s, SPY, D, T1, delisted_date=s[-1][0])
    assert out["event"] == "acquired"
    last_date, last_px = s[-1]
    spy_then = next(p for d, p in SPY if d >= last_date)
    spy_t1 = [p for d, p in SPY if d <= out["t1"]][-1]
    expected = (last_px / out["price_t0"]) * (spy_t1 / spy_then) - 1
    assert abs(out["ret_cum"] - expected) < 1e-9


def test_outcome_gap_fails_coverage():
    s = _series("2008-12-01", 1400, step=0.1)
    s = [r for r in s if not (dt.date(2011, 1, 1) <= r[0] <= dt.date(2011, 2, 15))]
    out = horizon_outcome(s, SPY, D, T1)
    assert out["coverage_ok"] is False
    assert out["event"] == "none"


def test_outcome_no_series():
    out = horizon_outcome([], SPY, D, T1)
    assert out["coverage_ok"] is False and out["ret_cum"] is None
    assert out["coverage"]["reason"] == "no_series"


def test_outcome_series_starting_after_decision_date_is_not_covered():
    s = _series("2010-01-04", 1200, step=0.1)
    out = horizon_outcome(s, SPY, D, T1)
    assert out["coverage_ok"] is False
    assert out["coverage"]["reason"] == "starts_late"


def test_bankruptcy_hint_overrides_last_print():
    s = _series("2008-12-01", 300, step=0.2)  # ends early 2010 at ~160, not near zero
    out = horizon_outcome(s, SPY, D, T1, delisted_date=s[-1][0], hint="bankruptcy")
    assert out["event"] == "bankruptcy" and out["ret_cum"] == -1.0
    out2 = horizon_outcome(s, SPY, D, T1, delisted_date=s[-1][0], hint="other")
    assert out2["event"] == "acquired"


def test_zero_price_at_t0_is_not_covered():
    s = _series("2008-12-01", 1400, step=0.0, start_px=0.0)  # a bad series: zeros
    out = horizon_outcome(s, SPY, D, T1)
    assert out["coverage_ok"] is False and out["coverage"]["reason"] == "zero_price"
