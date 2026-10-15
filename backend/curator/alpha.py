"""Pure horizon math over in-memory daily series (spec §3, 01 §2/§6, 04 §5.3).

Prices are stored monthly (Free-plan constraint), so everything that needs
daily resolution — t0/t1 prices, coverage gaps, delisting events — is
computed here at ingest time from the freshly fetched daily series and
persisted in `alpha_table`.
"""

from __future__ import annotations

import bisect
import datetime as dt

Series = list[tuple[dt.date, float]]

BANKRUPTCY_FRACTION = 0.05  # last price < 5 % of price_t0 -> wiped out (01 §6-1)
GAP_TRADING_DAYS = 10  # max tolerated weekday gap (01 §6-3); longer tail = event


def first_on_or_after(series: Series, d: dt.date):
    dates = [x[0] for x in series]
    i = bisect.bisect_left(dates, d)
    return series[i] if i < len(series) else None


def last_on_or_before(series: Series, d: dt.date):
    dates = [x[0] for x in series]
    i = bisect.bisect_right(dates, d) - 1
    return series[i] if i >= 0 else None


def weekdays_between(a: dt.date, b: dt.date) -> int:
    """Weekdays strictly between a and b (approximates trading days)."""
    if b <= a:
        return 0
    full_weeks, rem = divmod((b - a).days - 1, 7)
    n = full_weeks * 5
    d = a + dt.timedelta(days=1)
    for _ in range(rem):
        if d.weekday() < 5:
            n += 1
        d += dt.timedelta(days=1)
    return n


def max_gap(dates: list[dt.date]) -> int:
    return max((weekdays_between(a, b) for a, b in zip(dates, dates[1:])), default=0)


def _empty(reason: str) -> dict:
    return {
        "t0": None, "t1": None, "price_t0": None, "price_t1": None,
        "ret_cum": None, "event": "none", "coverage_ok": False,
        "coverage": {"reason": reason, "rows": 0},
    }


def horizon_outcome(
    series: Series,
    spy: Series,
    decision_date: dt.date,
    t1_nominal: dt.date,
    delisted_date: dt.date | None = None,
    hint: str | None = None,
) -> dict:
    """Total return over the horizon with event handling.

    t0 = first trading day strictly after decision_date (01 §2).
    t1 = last trading day <= t1_nominal in the benchmark calendar.
    If the stock's series ends >= GAP_TRADING_DAYS before t1 it is an event:
    bankruptcy when the last price is < 5 % of price_t0 (ret = -100 %),
    otherwise acquisition with proceeds reinvested in SPY from the last
    stock date to t1 (01 §6-2). `hint` is the change-log classification
    ('bankruptcy' | 'acquired' | 'other' | None): a 'bankruptcy' hint makes
    an early-ending series a wipe-out even when the last print was not near
    zero. `delisted_date` is informational and recorded in `coverage`.
    """
    if not series:
        return _empty("no_series")
    spy_t1 = last_on_or_before(spy, t1_nominal)
    if spy_t1 is None:
        return _empty("no_benchmark")
    start = first_on_or_after(series, decision_date + dt.timedelta(days=1))
    if start is None:
        return _empty("ends_before_decision")
    if weekdays_between(decision_date, start[0]) > GAP_TRADING_DAYS:
        out = _empty("starts_late")
        out["coverage"]["first"] = start[0].isoformat()
        return out

    t0, p0 = start
    if p0 <= 0:
        return _empty("zero_price")
    t1 = spy_t1[0]
    window = [x for x in series if t0 <= x[0] <= t1]
    dates = [x[0] for x in window]
    last_date, last_px = window[-1]
    tail_gap = weekdays_between(last_date, t1)
    gap = max_gap(dates)
    coverage = {
        "rows": len(window), "max_gap": gap, "tail_gap": tail_gap,
        "first": t0.isoformat(), "last": last_date.isoformat(),
        "delisted_date": delisted_date.isoformat() if delisted_date else None,
        "hint": hint,
    }

    if tail_gap >= GAP_TRADING_DAYS:
        if hint == "bankruptcy" or last_px < BANKRUPTCY_FRACTION * p0:
            event, ret_cum, price_t1 = "bankruptcy", -1.0, 0.0
        else:
            spy_then = first_on_or_after(spy, last_date) or last_on_or_before(spy, last_date)
            event = "acquired"
            price_t1 = last_px
            ret_cum = (last_px / p0) * (spy_t1[1] / spy_then[1]) - 1.0
        coverage_ok = gap <= GAP_TRADING_DAYS
    else:
        event, price_t1 = "none", last_px
        ret_cum = last_px / p0 - 1.0
        coverage_ok = gap <= GAP_TRADING_DAYS

    return {
        "t0": t0, "t1": t1, "price_t0": p0, "price_t1": price_t1,
        "ret_cum": ret_cum, "event": event, "coverage_ok": coverage_ok,
        "coverage": coverage,
    }
