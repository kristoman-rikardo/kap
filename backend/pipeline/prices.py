"""Total-return price ingest + coverage gate (CP 3.3, 03 S4).

adjClose is the dividend-adjusted total-return series (never use .../full,
which lacks it). Series are truncated at delisted_date per company_id so a
reused ticker (BBBY) never bleeds the next company's prices into the old one.
coverage_ok is the quality gate: a company whose series has a gap longer than
the threshold (or no series at all) is excluded loudly, never silently
(03 principle 5).
"""

from __future__ import annotations

import datetime as dt

from backend.curator.alpha import max_gap as _max_gap
from backend.pipeline.ranges import PRICE_CHUNK_DAYS, fetch_chunked


def _date(v) -> dt.date:
    return dt.date.fromisoformat(v)


def _fetch_prices_chunk(client, symbol: str, start: dt.date, end: dt.date) -> list[dict]:
    rows = client.get(
        "historical-price-eod/dividend-adjusted",
        symbol=symbol,
        **{"from": start.isoformat(), "to": end.isoformat()},
    )
    return rows if isinstance(rows, list) else []


def fetch_prices(client, symbol: str, start: dt.date, end: dt.date) -> list[dict]:
    """dividend-adjusted EOD (requires from/to), chunked because a call caps
    at 5 000 rows. Empty list if no coverage."""
    merged = fetch_chunked(
        lambda a, b: [(r["date"], r) for r in _fetch_prices_chunk(client, symbol, a, b)],
        start, end, PRICE_CHUNK_DAYS,
    )
    return [r for _, r in merged]


def truncate_at(rows: list[dict], delisted_date: dt.date | None) -> list[dict]:
    """Drop rows dated after delisting (per company_id, ticker-reuse safety)."""
    if delisted_date is None:
        return rows
    return [r for r in rows if _date(r["date"]) <= delisted_date]


def max_gap_trading_days(dates: list[dt.date]) -> int:
    """Largest run of consecutive weekdays (Mon-Fri) with no price row."""
    return _max_gap(sorted(dates))


def windows_for(targets, delisted_date: dt.date | None) -> tuple[dt.date, dt.date] | None:
    """Union [decision_date, t1_nominal] over the targets a company is a
    member on, capped at delisting. None when there is nothing to fetch."""
    if not targets:
        return None
    start = min(t.decision_date for t in targets)
    end = max(t.t1_nominal for t in targets)
    if delisted_date is not None:
        end = min(end, delisted_date)
    return (start, end) if end > start else None


def to_series(rows: list[dict]) -> list[tuple[dt.date, float]]:
    """FMP rows -> sorted (date, adjClose) tuples; rows without a price dropped."""
    out = [
        (_date(r["date"]), float(r["adjClose"]))
        for r in rows
        if r.get("adjClose") is not None
    ]
    out.sort()
    return out


def monthly(series, keep: set[dt.date] | None = None):
    """Last trading day per calendar month, plus any pinned dates (t0/t1)."""
    keep = keep or set()
    by_month: dict[tuple[int, int], tuple[dt.date, float]] = {}
    for d, p in series:
        by_month[(d.year, d.month)] = (d, p)
    merged = {d: p for d, p in series if d in keep}
    merged.update(dict(by_month.values()))
    return sorted(merged.items())


def coverage(
    dates: list[dt.date], start: dt.date, end: dt.date, max_gap_days: int = 10
) -> tuple[bool, dict]:
    """Does a date list cover [start, end] without an internal, leading, or
    trailing weekday-gap longer than the threshold? Pure; no DB."""
    if not dates:
        return False, {"reason": "no_series", "rows": 0}
    gap = max_gap_trading_days(dates)
    first, last = dates[0], dates[-1]
    lead = max_gap_trading_days([start, first]) if first > start else 0
    tail = max_gap_trading_days([last, end]) if last < end else 0
    ok = gap <= max_gap_days and lead <= max_gap_days and tail <= max_gap_days
    return ok, {
        "rows": len(dates), "max_gap": gap, "lead_gap": lead, "tail_gap": tail,
        "first": first.isoformat(), "last": last.isoformat(),
    }


def store_prices(conn, company_id: int, series) -> int:
    """Upsert (date, adj_close) tuples. Callers pass the monthly series
    (spec §2: daily is fetched, monthly is stored)."""
    rows = [(company_id, d, p) for d, p in series]
    if rows:
        with conn.cursor() as cur:
            cur.executemany(
                """insert into prices (company_id, date, adj_close) values (%s,%s,%s)
                   on conflict (company_id, date) do update
                     set adj_close = excluded.adj_close""",
                rows,
            )
    conn.commit()
    return len(rows)
