"""Universe persistence + query against the hosted DB (CP 3.2). Env-gated."""

from __future__ import annotations

import datetime as dt
import os

import pytest
from dotenv import load_dotenv

load_dotenv()

pytestmark = pytest.mark.skipif(
    not os.environ.get("SUPABASE_DB_URL"), reason="hosted DB not configured"
)

from backend.pipeline.persist_universe import persist_universe, universe
from backend.pipeline.sp500 import build_intervals


def _chg(date, added="", removed=""):
    return {
        "date": date,
        "symbol": added,
        "addedSecurity": f"{added} Inc" if added else "",
        "removedTicker": removed,
        "removedSecurity": f"{removed} Inc" if removed else "",
        "reason": "",
    }


def test_persist_and_query_roundtrip():
    from backend.db import pool

    today = [{"symbol": "AAA", "name": "AAA Inc"}]
    log = [
        _chg("2010-01-01", added="BBB"),
        _chg("2015-06-01", added="AAA", removed="BBB"),
    ]
    build = build_intervals(today, log)
    with pool().connection() as conn:
        try:
            # Own index code: never touch the live SP500 membership.
            counts = persist_universe(conn, build, index_code="SP500_TEST")
            assert counts["constituents"] == 2
            u2012 = universe(conn, dt.date(2012, 1, 1), index_code="SP500_TEST")
            u2016 = universe(conn, dt.date(2016, 1, 1), index_code="SP500_TEST")
            ids = dict(
                conn.execute(
                    "select ticker, id from companies where ticker in ('AAA','BBB')"
                ).fetchall()
            )
            assert ids["BBB"] in u2012 and ids["AAA"] not in u2012
            assert ids["AAA"] in u2016 and ids["BBB"] not in u2016
        finally:
            conn.execute(
                "delete from index_constituents where index_code='SP500_TEST'"
            )
            conn.execute("delete from companies where ticker in ('AAA','BBB')")
            conn.commit()


@pytest.mark.skipif(
    not os.environ.get("FMP_API_KEY"), reason="no FMP key"
)
def test_survivorship_checkpoint_against_real_data():
    """CP 3.2 checkpoint: universe(2016-01-04) contains a later-delisted
    company, proven via both the oracle and the persisted DB, and the two
    agree on the sampled historical date (no survivorship bias)."""
    from backend.db import pool
    from backend.fmp import FMPClient
    from backend.pipeline.persist_universe import persist_universe, universe
    from backend.pipeline.sp500 import (
        build_intervals,
        fetch_sp500,
        membership_on,
    )

    client = FMPClient(key=os.environ["FMP_API_KEY"])
    today, log = fetch_sp500(client)
    build = build_intervals(today, log)
    today_syms = {r["symbol"] for r in today}
    D = dt.date(2016, 1, 4)

    # Oracle: known later-delisted names present; universe is ~full size.
    oracle = membership_on(today_syms, log, D)
    assert {"SNDK", "YHOO", "MON"} <= oracle
    assert len(oracle) > 490

    with pool().connection() as conn:
        try:
            persist_universe(conn, build)
            db_ids = universe(conn, D)
            rows = conn.execute(
                "select ticker, is_delisted from companies where id = any(%s)",
                (list(db_ids),),
            ).fetchall()
            db_tickers = {t for t, _ in rows}
            assert any(is_del for _, is_del in rows), (
                "no delisted company in the 2016 universe — survivorship leak"
            )
            # Two independent computations must agree at this historical date
            # (the 21 known anomalies are all 2022+, so none affect 2016).
            assert db_tickers == oracle
        finally:
            # The persisted data IS the live universe (same build the
            # pipeline uses) — never delete it here.
            conn.commit()
