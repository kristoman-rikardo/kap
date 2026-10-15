"""S5 — SPY total return as benchmark, 3M T-bill as risk-free (CP 3.4 design,
03 S5, 01 §2/§6.6).

`^SP500TR` is not available from FMP; SPY `adjClose` is the only true total
return series, same instrument and adjustment method as the stock series
(maximal consistency). Treasury `month3` is percent/year (verified Q30), so
the daily factor is (1 + r/100)^(1/252) - 1.
"""

from __future__ import annotations

import bisect
import datetime as dt

from backend.curator.alpha import Series, first_on_or_after, last_on_or_before
from backend.pipeline.ranges import MACRO_CHUNK_DAYS, PRICE_CHUNK_DAYS, fetch_chunked
from backend.scoring import annualize

INDEX_CODE = "SP500TR_SPY"


def _d(v: str) -> dt.date:
    return dt.date.fromisoformat(v)


def _fetch_spy_chunk(client, start: dt.date, end: dt.date) -> Series:
    rows = client.get(
        "historical-price-eod/dividend-adjusted",
        symbol="SPY",
        **{"from": start.isoformat(), "to": end.isoformat()},
    )
    out = [
        (_d(r["date"]), float(r["adjClose"]))
        for r in (rows if isinstance(rows, list) else [])
        if r.get("adjClose") is not None
    ]
    out.sort()
    return out


def fetch_spy(client, start: dt.date, end: dt.date) -> Series:
    """Chunked: the EOD endpoint caps a call at 5 000 rows."""
    return fetch_chunked(lambda a, b: _fetch_spy_chunk(client, a, b), start, end, PRICE_CHUNK_DAYS)


def store_index_prices(conn, series: Series, index_code: str = INDEX_CODE) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into index_prices (index_code, date, tr_close) values (%s,%s,%s)
               on conflict (index_code, date) do update set tr_close=excluded.tr_close""",
            [(index_code, d, p) for d, p in series],
        )
    conn.commit()
    return len(series)


def load_spy(conn, index_code: str = INDEX_CODE) -> Series:
    rows = conn.execute(
        "select date, tr_close from index_prices where index_code=%s order by date",
        (index_code,),
    ).fetchall()
    return [(d, float(p)) for d, p in rows]


def _fetch_rf_chunk(client, start: dt.date, end: dt.date) -> list[tuple[dt.date, float]]:
    rows = client.get(
        "treasury-rates", **{"from": start.isoformat(), "to": end.isoformat()}
    )
    out = [
        (_d(r["date"]), float(r["month3"]))
        for r in (rows if isinstance(rows, list) else [])
        if r.get("month3") is not None
    ]
    out.sort()
    return out


def fetch_risk_free(client, start: dt.date, end: dt.date) -> list[tuple[dt.date, float]]:
    """Chunked: treasury-rates returns only the last ~90 days of a range."""
    return fetch_chunked(lambda a, b: _fetch_rf_chunk(client, a, b), start, end, MACRO_CHUNK_DAYS)


def store_risk_free(conn, rows: list[tuple[dt.date, float]]) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into risk_free (date, tenor, annual_rate) values (%s,'3M',%s)
               on conflict (date, tenor) do update set annual_rate=excluded.annual_rate""",
            rows,
        )
    conn.commit()
    return len(rows)


def load_risk_free(conn) -> list[tuple[dt.date, float]]:
    rows = conn.execute(
        "select date, annual_rate from risk_free where tenor='3M' order by date"
    ).fetchall()
    return [(d, float(r)) for d, r in rows]


def cumulative_return(tr_start: float, tr_end: float) -> float:
    return tr_end / tr_start - 1.0


def daily_rf_factor(annual_rate_pct: float) -> float:
    return (1.0 + annual_rate_pct / 100.0) ** (1.0 / 252.0) - 1.0


def compound_risk_free(
    rates: list[tuple[dt.date, float]], t0: dt.date, t1: dt.date
) -> float:
    """Geometric compounding over weekdays in (t0, t1], forward-filling the
    last known rate (the first observation before the series starts)."""
    if not rates:
        raise ValueError("Ingen rente-observasjoner")
    dates = [d for d, _ in rates]
    total, d = 1.0, t0 + dt.timedelta(days=1)
    while d <= t1:
        if d.weekday() < 5:
            i = bisect.bisect_right(dates, d) - 1
            total *= 1.0 + daily_rf_factor(rates[max(i, 0)][1])
        d += dt.timedelta(days=1)
    return total - 1.0


def freeze_period(conn, target) -> dict:
    """Freeze R_m/r_m/R_f/r_f/alpha_cash for one (decision_date, H) into
    period_benchmark (01 §6.6 determinism). Raises if SPY lacks coverage."""
    spy = load_spy(conn)
    rf = load_risk_free(conn)
    start = first_on_or_after(spy, target.decision_date + dt.timedelta(days=1))
    end = last_on_or_before(spy, target.t1_nominal)
    if start is None or end is None:
        raise ValueError(f"SPY dekker ikke {target}")
    (t0, p0), (t1, p1) = start, end
    H = target.horizon_years
    r_m_cum = cumulative_return(p0, p1)
    r_f_cum = compound_risk_free(rf, t0, t1)
    r_m, r_f = annualize(r_m_cum, H), annualize(r_f_cum, H)
    row = {
        "t0": t0, "t1": t1, "r_m_cum": r_m_cum, "r_m": r_m,
        "r_f_cum": r_f_cum, "r_f": r_f, "alpha_cash": r_f - r_m,
    }
    conn.execute(
        """insert into period_benchmark (decision_date, horizon_years, t0, t1,
             r_m_cum, r_m, r_f_cum, r_f, alpha_cash)
           values (%s,%s,%s,%s,%s,%s,%s,%s,%s)
           on conflict (decision_date, horizon_years) do update set
             t0=excluded.t0, t1=excluded.t1, r_m_cum=excluded.r_m_cum,
             r_m=excluded.r_m, r_f_cum=excluded.r_f_cum, r_f=excluded.r_f,
             alpha_cash=excluded.alpha_cash""",
        (target.decision_date, H, t0, t1, r_m_cum, r_m, r_f_cum, r_f, row["alpha_cash"]),
    )
    conn.commit()
    return row


def ingest_benchmark(
    client, conn, start=dt.date(1993, 1, 1), end=dt.date(2025, 12, 31)
) -> dict:
    n_spy = store_index_prices(conn, fetch_spy(client, start, end))
    n_rf = store_risk_free(conn, fetch_risk_free(client, start, end))
    return {"spy_rows": n_spy, "rf_rows": n_rf}
