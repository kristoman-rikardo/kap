"""Qualitative macro bands (04 §5.7). Numbers are stored; only bands are shown.

Thresholds are in percent per year. A precise inflation figure (9.1 %) would
shout "2022"; the band "høy" says enough to read the regime (Instructions §3).
"""

from __future__ import annotations

UNKNOWN = "ukjent"

INFLATION = [(1.5, "lav"), (3.0, "moderat"), (5.0, "forhøyet")]
GDP = [(0.0, "kontraksjon"), (1.5, "svak"), (3.0, "sunn")]
RATE_LEVEL = [(1.5, "lav"), (4.0, "nøytral")]
RATE_FLAT_TOLERANCE = 0.5  # percentage points over 12 months


def _band(x, table, last):
    if x is None:
        return UNKNOWN
    for upper, label in table:
        if x < upper:
            return label
    return last


def inflation_band(x: float | None) -> str:
    return _band(x, INFLATION, "høy")


def gdp_band(x: float | None) -> str:
    return _band(x, GDP, "sterk")


def rate_level_band(x: float | None) -> str:
    return _band(x, RATE_LEVEL, "høy")


def rate_direction_band(now: float | None, year_ago: float | None) -> str:
    if now is None or year_ago is None:
        return UNKNOWN
    delta = now - year_ago
    if delta > RATE_FLAT_TOLERANCE:
        return "stigende"
    if delta < -RATE_FLAT_TOLERANCE:
        return "fallende"
    return "flat"
