"""S2 — entities: FMP profile -> companies.sector/industry/country/currency,
plus derived sector_coarse (config/sectors) and iconic (config/iconic).

Also hosts the tiny ingest_log helpers (`log`, `done`) shared by every
resumable stage (spec §2, 03 prinsipp 5: a failure is a logged row, never a
silent skip).
"""

from __future__ import annotations

import logging

from psycopg.types.json import Jsonb

from backend.config.iconic import ICONIC_TICKERS
from backend.config.sectors import coarse_sector
from backend.config.targets import TARGETS
from backend.pipeline.names import names_match
from backend.pipeline.persist_universe import universe

logger = logging.getLogger("kap.profiles")


def profile_row(p: dict) -> dict:
    return {
        "sector": p.get("sector"),
        "industry": p.get("industry"),
        "country": p.get("country"),
        "currency": p.get("currency"),
        "is_active": bool(p.get("isActivelyTrading", True)),
    }


def apply_profile(ticker: str, row: dict) -> dict:
    return {
        **row,
        "sector_coarse": coarse_sector(row["sector"], row["industry"]),
        "iconic": ticker.upper() in ICONIC_TICKERS,
    }


def union_universe(conn) -> dict[int, str]:
    """company_id -> ticker for every company that is a member on at least
    one target date."""
    ids: set[int] = set()
    for t in TARGETS:
        ids |= universe(conn, t.decision_date)
    if not ids:
        return {}
    rows = conn.execute(
        "select id, ticker from companies where id = any(%s)", (list(ids),)
    ).fetchall()
    return {i: t for i, t in rows}


def log(conn, company_id: int, stage: str, status: str, detail: dict) -> None:
    conn.execute(
        """insert into ingest_log (company_id, stage, status, detail, updated_at)
           values (%s,%s,%s,%s,now())
           on conflict (company_id, stage) do update
             set status=excluded.status, detail=excluded.detail, updated_at=now()""",
        (company_id, stage, status, Jsonb(detail)),
    )


def done(conn, stage: str) -> set[int]:
    return {
        r[0]
        for r in conn.execute(
            "select company_id from ingest_log where stage=%s and status='ok'",
            (stage,),
        )
    }


def mismatched(conn) -> set[int]:
    """Companies whose FMP ticker now points at a different security
    (profile companyName does not match ours). Skipped by later stages."""
    return {
        r[0]
        for r in conn.execute(
            "select company_id from ingest_log where stage='profile' "
            "and status='error' and detail->>'reason'='name_mismatch'"
        )
    }


def ingest_profiles(client, connect, only: set[int] | None = None) -> dict:
    """`connect` is a context-manager factory (pool().connection): one fresh
    pooled connection per company so a dropped socket costs one company,
    not the whole run."""
    with connect() as conn:
        targets = union_universe(conn)
        names = dict(
            conn.execute("select id, name from companies where id = any(%s)", (list(targets),)).fetchall()
        ) if targets else {}
        skip = done(conn, "profile")
    counts = {"ok": 0, "error": 0, "skipped": len(skip), "empty": 0, "name_mismatch": 0}
    for cid, ticker in sorted(targets.items()):
        if cid in skip or (only is not None and cid not in only):
            continue
        with connect() as conn:
            _profile_one(client, conn, cid, ticker, names.get(cid), counts)
        if (counts["ok"] + counts["error"]) % 50 == 0:
            logger.info("profiles progress: %s", counts)
    return counts


def _profile_one(client, conn, cid: int, ticker: str, our_name: str | None, counts: dict) -> None:
        try:
            resp = client.get("profile", symbol=ticker)
            if not resp:
                counts["empty"] += 1
                log(conn, cid, "profile", "error", {"reason": "empty_profile"})
                conn.commit()
                return
            fmp_name = resp[0].get("companyName")
            if not names_match(our_name, fmp_name):
                counts["name_mismatch"] += 1
                log(conn, cid, "profile", "error",
                    {"reason": "name_mismatch", "fmp_name": fmp_name, "our_name": our_name})
                conn.commit()
                return
            row = apply_profile(ticker, profile_row(resp[0]))
            conn.execute(
                """update companies set sector=%s, industry=%s, country=%s,
                   currency=%s, sector_coarse=%s, iconic=%s where id=%s""",
                (
                    row["sector"], row["industry"], row["country"],
                    row["currency"], row["sector_coarse"], row["iconic"], cid,
                ),
            )
            log(conn, cid, "profile", "ok", {"is_active": row["is_active"], "fmp_name": fmp_name})
            counts["ok"] += 1
        except Exception as e:  # noqa: BLE001 — logged, never silent
            conn.rollback()  # a failed SQL statement would otherwise poison the log write
            logger.warning("profile %s failed: %s", ticker, e)
            log(conn, cid, "profile", "error", {"reason": str(e)[:300]})
            counts["error"] += 1
        conn.commit()
