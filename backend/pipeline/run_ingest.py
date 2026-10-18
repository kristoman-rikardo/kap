"""S9 — resumable orchestrator for the eight target dates (spec §2).

Run:  uv run python -m backend.pipeline.run_ingest --stage all
      uv run python -m backend.pipeline.run_ingest --stage prices --only AAPL,MSFT

Each per-company stage writes an ingest_log row; re-running a stage only
processes companies without an 'ok' row, so a crash halfway never repeats
the FMP calls already spent.
"""

from __future__ import annotations

import argparse
import datetime as dt
import logging
import os

from psycopg.types.json import Jsonb

from backend.config.targets import TARGETS, Target
from backend.curator.alpha import horizon_outcome
from backend.pipeline.benchmark import freeze_period, ingest_benchmark, load_spy
from backend.pipeline.build_universe import build_and_persist
from backend.pipeline.financials import (
    fetch_financials,
    fundamentals_asof,
    store_financials,
)
from backend.pipeline.macro import ingest_macro
from backend.pipeline.persist_universe import universe
from backend.pipeline.prices import (
    fetch_prices,
    monthly,
    store_prices,
    to_series,
    windows_for,
)
from backend.pipeline.profiles import done, ingest_profiles, log, mismatched
from backend.scoring import annualize

logger = logging.getLogger("kap.ingest")


def member_targets(conn) -> dict[int, list[Target]]:
    """company_id -> targets on which it is an index member."""
    out: dict[int, list[Target]] = {}
    for t in TARGETS:
        for cid in universe(conn, t.decision_date):
            out.setdefault(cid, []).append(t)
    return out


def company_meta(conn, ids: list[int]) -> dict[int, dict]:
    rows = conn.execute(
        """select id, ticker, delisted_date, iconic, delisting_reason, name,
                  (select array_agg(c2.name) from companies c2 where c2.ticker = c.ticker and c2.id <> c.id)
           from companies c where id = any(%s)""",
        (ids,),
    ).fetchall()
    from backend.pipeline.names import names_match
    # A ticker is "reused" only when another row with the same ticker is a
    # different company. Duplicate rows for the same company (spelling
    # variants from the change log) must not cap the price window at index
    # exit — that booked index removals as acquisitions (found 2026-10-18).
    return {
        i: {"ticker": t, "delisted_date": d, "iconic": ic, "reason": r,
            "reused": any(not names_match(n, o) for o in (others or []))}
        for i, t, d, ic, r, n, others in rows
    }


def ingest_financials(client, connect, only: set[int] | None = None) -> dict:
    """One fresh pooled connection per company (see profiles.ingest_profiles)."""
    with connect() as conn:
        members = member_targets(conn)
        meta = company_meta(conn, list(members))
        skip = done(conn, "financials") | mismatched(conn)
    counts = {"ok": 0, "error": 0, "skipped": len(skip)}
    for cid in sorted(members):
        if cid in skip or (only is not None and cid not in only):
            continue
        ticker = meta[cid]["ticker"]
        rows, err = None, None
        try:
            rows = fetch_financials(client, ticker, limit=40)
        except Exception as e:  # noqa: BLE001 — logged, never silent
            err = e
        with connect() as conn:
            if err is None:
                n = store_financials(conn, cid, rows)
                log(conn, cid, "financials", "ok", {"rows": len(rows), "inserted": n})
                counts["ok"] += 1
            else:
                logger.warning("financials %s failed: %s", ticker, err)
                log(conn, cid, "financials", "error", {"reason": str(err)[:300]})
                counts["error"] += 1
            conn.commit()
        if (counts["ok"] + counts["error"]) % 50 == 0:
            logger.info("financials progress: %s", counts)
    return counts


def alpha_row(cid: int, target: Target, outcome: dict, r_m: float | None, shares_out) -> dict:
    ret_cum = outcome["ret_cum"]
    ret_ann = annualize(ret_cum, target.horizon_years) if ret_cum is not None else None
    alpha_ann = (ret_ann - r_m) if (ret_ann is not None and r_m is not None) else None
    p0 = outcome["price_t0"]
    mktcap = float(p0) * float(shares_out) if (p0 is not None and shares_out) else None
    return {
        "company_id": cid,
        "decision_date": target.decision_date,
        "horizon_years": target.horizon_years,
        "t0": outcome["t0"], "t1": outcome["t1"],
        "price_t0": p0, "price_t1": outcome["price_t1"],
        "ret_cum": ret_cum, "ret_ann": ret_ann, "alpha_ann": alpha_ann,
        "mktcap_t0": mktcap, "event": outcome["event"],
        "coverage_ok": outcome["coverage_ok"], "coverage": outcome["coverage"],
    }


def upsert_alpha(conn, row: dict) -> None:
    conn.execute(
        """insert into alpha_table (company_id, decision_date, horizon_years, t0, t1,
             price_t0, price_t1, ret_cum, ret_ann, alpha_ann, mktcap_t0, event,
             coverage_ok, coverage, updated_at)
           values (%(company_id)s,%(decision_date)s,%(horizon_years)s,%(t0)s,%(t1)s,
             %(price_t0)s,%(price_t1)s,%(ret_cum)s,%(ret_ann)s,%(alpha_ann)s,
             %(mktcap_t0)s,%(event)s,%(coverage_ok)s,%(coverage)s,now())
           on conflict (company_id, decision_date, horizon_years) do update set
             t0=excluded.t0, t1=excluded.t1, price_t0=excluded.price_t0,
             price_t1=excluded.price_t1, ret_cum=excluded.ret_cum,
             ret_ann=excluded.ret_ann, alpha_ann=excluded.alpha_ann,
             mktcap_t0=excluded.mktcap_t0, event=excluded.event,
             coverage_ok=excluded.coverage_ok, coverage=excluded.coverage,
             updated_at=now()""",
        {**row, "coverage": Jsonb(row["coverage"])},
    )


def period_r_m(conn) -> dict[tuple[dt.date, int], float]:
    rows = conn.execute(
        "select decision_date, horizon_years, r_m from period_benchmark"
    ).fetchall()
    return {(d, h): float(r) for d, h, r in rows}


def ingest_prices_and_alpha(client, connect, only: set[int] | None = None) -> dict:
    """One fresh pooled connection per company (see profiles.ingest_profiles)."""
    with connect() as conn:
        spy = load_spy(conn)
        if not spy:
            raise RuntimeError("index_prices er tom — kjør --stage benchmark først")
        r_m = period_r_m(conn)
        members = member_targets(conn)
        meta = company_meta(conn, list(members))
        skip = done(conn, "prices") | mismatched(conn)
    counts = {"ok": 0, "error": 0, "skipped": len(skip), "no_series": 0,
              "outcomes": 0, "covered": 0}
    for cid in sorted(members):
        if cid in skip or (only is not None and cid not in only):
            continue
        with connect() as conn:
            _prices_one(client, conn, cid, meta[cid], members[cid], spy, r_m, counts)
        if (counts["ok"] + counts["error"]) % 50 == 0:
            logger.info("prices progress: %s", counts)
    return counts


def _prices_one(client, conn, cid, m, targets, spy, r_m, counts) -> None:
    # Index exit is not delisting: a company dropped for market-cap
    # reasons keeps trading, and its real return is the truth. Only a
    # reused ticker is capped at exit so another security's prints never
    # leak into this company's series (03 S1.6).
    cap = m["delisted_date"] if m["reused"] else None
    win = windows_for(targets, cap)
    if win is None:
        log(conn, cid, "prices", "skipped", {"reason": "window_before_delisting"})
        conn.commit()
        return
    try:
        series = to_series(fetch_prices(client, m["ticker"], win[0], win[1]))
        if cap:
            series = [x for x in series if x[0] <= cap]
        if not series:
            counts["no_series"] += 1
        pinned: set[dt.date] = set()
        for t in targets:
            out = horizon_outcome(
                series, spy, t.decision_date, t.t1_nominal, m["delisted_date"],
                hint=m["reason"],
            )
            f = fundamentals_asof(conn, cid, t.decision_date)
            shares = f["fy"].get("shares_out_dil") if f else None
            upsert_alpha(
                conn,
                alpha_row(cid, t, out, r_m.get((t.decision_date, t.horizon_years)), shares),
            )
            counts["outcomes"] += 1
            counts["covered"] += int(out["coverage_ok"])
            for k in ("t0", "t1"):
                if out[k]:
                    pinned.add(out[k])
        store_prices(conn, cid, monthly(series, keep=pinned))
        log(conn, cid, "prices", "ok", {
            "rows": len(series),
            "window": [win[0].isoformat(), win[1].isoformat()],
        })
        counts["ok"] += 1
    except Exception as e:  # noqa: BLE001
        conn.rollback()  # a failed SQL statement would otherwise poison the log write
        logger.warning("prices %s failed: %s", m["ticker"], e)
        log(conn, cid, "prices", "error", {"reason": str(e)[:300]})
        counts["error"] += 1
    conn.commit()


def _only_ids(conn, tickers: str | None) -> set[int] | None:
    if not tickers:
        return None
    rows = conn.execute(
        "select id from companies where ticker = any(%s)", (tickers.split(","),)
    ).fetchall()
    return {r[0] for r in rows}


STAGES = ["universe", "profiles", "benchmark", "macro", "financials", "prices"]


def main() -> None:
    from dotenv import load_dotenv

    from backend.db import pool
    from backend.fmp import FMPClient

    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", required=True, choices=STAGES + ["all"])
    ap.add_argument("--only", default=None, help="comma-separated tickers")
    args = ap.parse_args()
    client = FMPClient(key=os.environ["FMP_API_KEY"])
    stages = STAGES if args.stage == "all" else [args.stage]
    connect = pool().connection
    with connect() as conn:
        only = _only_ids(conn, args.only)
    for stage in stages:
        if stage == "universe":
            with connect() as conn:
                print("universe:", build_and_persist(client, conn), flush=True)
        elif stage == "profiles":
            print("profiles:", ingest_profiles(client, connect, only), flush=True)
        elif stage == "benchmark":
            with connect() as conn:
                print("benchmark:", ingest_benchmark(client, conn), flush=True)
                for t in TARGETS:
                    print("  frozen", t.decision_date, t.horizon_years,
                          {k: (round(v, 4) if isinstance(v, float) else v)
                           for k, v in freeze_period(conn, t).items()}, flush=True)
        elif stage == "macro":
            with connect() as conn:
                print("macro rows:", ingest_macro(client, conn), flush=True)
        elif stage == "financials":
            print("financials:", ingest_financials(client, connect, only), flush=True)
        elif stage == "prices":
            print("prices:", ingest_prices_and_alpha(client, connect, only), flush=True)
    pool().close()


if __name__ == "__main__":
    main()
