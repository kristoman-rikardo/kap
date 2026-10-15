"""Chunked date ranges for FMP endpoints that silently cap a from/to call.

Measured 2026-10-15: treasury-rates and economic-indicators return only the
last ~90 days of any range; historical-price-eod returns at most 5 000 rows
(~19.8 years). Fetch in chunks and concatenate — a wide range would
otherwise look like a short series and corrupt everything downstream.
"""

from __future__ import annotations

import datetime as dt
from typing import Callable

MACRO_CHUNK_DAYS = 60       # < 90-day cap, always contains a quarter-start date
PRICE_CHUNK_DAYS = 365 * 10  # ~2 520 rows, well under 5 000


def chunked_ranges(start: dt.date, end: dt.date, days: int) -> list[tuple[dt.date, dt.date]]:
    """Consecutive [a, b] windows covering [start, end], each at most `days` long."""
    out, a = [], start
    while a <= end:
        b = min(a + dt.timedelta(days=days - 1), end)
        out.append((a, b))
        a = b + dt.timedelta(days=1)
    return out


def fetch_chunked(fetch: Callable[[dt.date, dt.date], list], start: dt.date,
                  end: dt.date, days: int) -> list:
    """Call `fetch(a, b)` per chunk and merge, de-duplicating on the first
    tuple element (the date) so overlapping edges never double-count."""
    seen: dict = {}
    for a, b in chunked_ranges(start, end, days):
        for row in fetch(a, b):
            seen[row[0]] = row
    return [seen[k] for k in sorted(seen)]
