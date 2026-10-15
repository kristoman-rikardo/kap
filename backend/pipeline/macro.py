"""S6 — monthly macro regime (03 S6, 04 §5.7).

One row per month: rate level/direction from the 3M treasury (level now vs
12 months earlier), inflation YoY, real GDP YoY, CPI level. Numbers are
stored; the card shows bands (config/bands). `ai_sentence` is filled by the
LLM stage (Plan 3). Everything for month M uses only data known before M
starts (point-in-time, 02 §3).
"""

from __future__ import annotations

import bisect
import datetime as dt

from backend.config.bands import UNKNOWN, rate_direction_band, rate_level_band
from backend.pipeline.ranges import MACRO_CHUNK_DAYS, fetch_chunked

_LEVEL = {"lav": "low", "nøytral": "neutral", "høy": "high"}
_DIR = {"stigende": "rising", "flat": "flat", "fallende": "falling"}


def _latest(series: list[tuple[dt.date, float]], on: dt.date) -> float | None:
    if not series:
        return None
    dates = [d for d, _ in series]
    i = bisect.bisect_right(dates, on) - 1
    return series[i][1] if i >= 0 else None


def _year_ago(d: dt.date) -> dt.date:
    try:
        return d.replace(year=d.year - 1)
    except ValueError:  # Feb 29
        return d.replace(year=d.year - 1, day=28)


def _yoy(series: list[tuple[dt.date, float]], on: dt.date) -> float | None:
    now, then = _latest(series, on), _latest(series, _year_ago(on))
    if now is None or then is None or then == 0:
        return None
    return (now / then - 1.0) * 100.0


def monthly_macro(treasury, inflation, gdp, cpi, months: list[dt.date]) -> list[dict]:
    out = []
    for m in months:
        probe = m - dt.timedelta(days=1)  # known before the month starts
        rate_now = _latest(treasury, probe)
        rate_ago = _latest(treasury, _year_ago(probe))
        level = rate_level_band(rate_now)
        direction = rate_direction_band(rate_now, rate_ago)
        out.append(
            {
                "date": m,
                "rate_level": _LEVEL.get(level) if level != UNKNOWN else None,
                "rate_direction": _DIR.get(direction) if direction != UNKNOWN else None,
                # CPI YoY is point-in-time and consistent back to 1997; FMP's
            # inflationRate series starts ~2002 and disagreed with CPI
            # (2.8 % for March 2022 vs 8.5 % actual), so CPI is primary.
            "inflation": _yoy(cpi, probe) if _yoy(cpi, probe) is not None else _latest(inflation, probe),
                "gdp_growth": _yoy(gdp, probe),
                "cpi": _latest(cpi, probe),
            }
        )
    return out


def store_macro(conn, rows: list[dict]) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into macro_context (date, region, rate_level, rate_direction,
                 inflation, gdp_growth, cpi)
               values (%s,'US',%s,%s,%s,%s,%s)
               on conflict (date, region) do update set
                 rate_level=excluded.rate_level, rate_direction=excluded.rate_direction,
                 inflation=excluded.inflation, gdp_growth=excluded.gdp_growth,
                 cpi=excluded.cpi""",
            [
                (r["date"], r["rate_level"], r["rate_direction"], r["inflation"],
                 r["gdp_growth"], r["cpi"])
                for r in rows
            ],
        )
    conn.commit()
    return len(rows)


def _indicator_chunk(client, name: str, start: dt.date, end: dt.date):
    rows = client.get(
        "economic-indicators", name=name,
        **{"from": start.isoformat(), "to": end.isoformat()},
    )
    out = [
        (dt.date.fromisoformat(r["date"]), float(r["value"]))
        for r in (rows if isinstance(rows, list) else [])
        if r.get("value") is not None
    ]
    out.sort()
    return out


def _indicator(client, name: str, start: dt.date, end: dt.date):
    """Chunked: economic-indicators returns only the last ~90 days of a range."""
    return fetch_chunked(lambda a, b: _indicator_chunk(client, name, a, b), start, end, MACRO_CHUNK_DAYS)


def month_starts(start: dt.date, end: dt.date) -> list[dt.date]:
    out, y, m = [], start.year, start.month
    while (y, m) <= (end.year, end.month):
        out.append(dt.date(y, m, 1))
        m += 1
        if m == 13:
            y, m = y + 1, 1
    return out


def ingest_macro(
    client, conn, start=dt.date(1997, 1, 1), end=dt.date(2025, 6, 1)
) -> int:
    from backend.pipeline.benchmark import fetch_risk_free

    treasury = fetch_risk_free(client, start, end)
    inflation: list = []  # derived from CPI; see monthly_macro
    gdp = _indicator(client, "realGDP", start, end)
    cpi = _indicator(client, "CPI", start, end)
    months = month_starts(start.replace(year=start.year + 1), end)
    return store_macro(conn, monthly_macro(treasury, inflation, gdp, cpi, months))


def macro_for(conn, decision_date: dt.date) -> dict | None:
    """The macro row for the month of the decision date, numerics as float."""
    row = conn.execute(
        """select date, rate_level, rate_direction, inflation, gdp_growth, cpi,
                  ai_sentence
           from macro_context where region='US' and date=%s""",
        (decision_date.replace(day=1),),
    ).fetchone()
    if not row:
        return None
    keys = ["date", "rate_level", "rate_direction", "inflation", "gdp_growth",
            "cpi", "ai_sentence"]
    d = dict(zip(keys, row))
    for k in ("inflation", "gdp_growth", "cpi"):
        d[k] = float(d[k]) if d[k] is not None else None
    return d
