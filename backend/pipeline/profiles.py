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


def ingest_profiles(client, conn, only: set[int] | None = None) -> dict:
    targets = union_universe(conn)
    skip = done(conn, "profile")
    counts = {"ok": 0, "error": 0, "skipped": len(skip), "empty": 0}
    for cid, ticker in sorted(targets.items()):
        if cid in skip or (only is not None and cid not in only):
            continue
        try:
            resp = client.get("profile", symbol=ticker)
            if not resp:
                counts["empty"] += 1
                log(conn, cid, "profile", "error", {"reason": "empty_profile"})
                conn.commit()
                continue
            row = apply_profile(ticker, profile_row(resp[0]))
            conn.execute(
                """update companies set sector=%s, industry=%s, country=%s,
                   currency=%s, sector_coarse=%s, iconic=%s where id=%s""",
                (
                    row["sector"], row["industry"], row["country"],
                    row["currency"], row["sector_coarse"], row["iconic"], cid,
                ),
            )
            log(conn, cid, "profile", "ok", {"is_active": row["is_active"]})
            counts["ok"] += 1
        except Exception as e:  # noqa: BLE001 — logged, never silent
            logger.warning("profile %s failed: %s", ticker, e)
            log(conn, cid, "profile", "error", {"reason": str(e)[:300]})
            counts["error"] += 1
        conn.commit()
    return counts
