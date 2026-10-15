"""Persist reconstructed S&P 500 membership (CP 3.2, 03 S1 / 02 §4).

FastAPI/pipeline runs as the service role (bypasses RLS). Idempotent: every
run recomputes the whole membership, so index_constituents is rebuilt
(delete-all-SP500 + insert) inside the caller's transaction; companies are
matched to existing rows by `resolve` (ticker+name, with rename tolerance)
and upserted.
"""

from __future__ import annotations

import datetime as dt
from dataclasses import dataclass

from psycopg.types.range import Range

from backend.pipeline.sp500 import Company, UniverseBuild

INDEX = "SP500"


@dataclass(frozen=True)
class ExistingRow:
    id: int
    ticker: str
    name: str
    is_delisted: bool
    delisted_date: dt.date | None


def resolve(existing: list[ExistingRow], companies: list[Company]) -> tuple[dict[tuple[str, str], int], list[Company]]:
    """Map each built company to an existing row id, or mark it for insert.

    Order of preference: exact (ticker, name); for an *active* company the
    single active row with the same ticker (FMP renamed the security, e.g.
    'Kraft Heinz' -> 'The Kraft Heinz Company' — inserting would violate the
    unique active-ticker index); for a delisted company the delisted row with
    the same ticker and delisted_date (ticker reuse has different dates, 02 §5).
    Returns ({(ticker, name): id}, [companies to insert]).
    """
    by_key = {(r.ticker, r.name): r for r in existing}
    active_by_ticker: dict[str, list[ExistingRow]] = {}
    delisted_by_ticker: dict[str, list[ExistingRow]] = {}
    for r in existing:
        (delisted_by_ticker if r.is_delisted else active_by_ticker).setdefault(r.ticker, []).append(r)
    matched: dict[tuple[str, str], int] = {}
    to_insert: list[Company] = []
    taken: set[int] = set()
    for c in companies:
        key = (c.ticker, c.name)
        hit = by_key.get(key)
        if hit is None and not c.is_delisted:
            cands = [r for r in active_by_ticker.get(c.ticker, []) if r.id not in taken]
            hit = cands[0] if len(cands) == 1 else None
        if hit is None and c.is_delisted:
            cands = [
                r for r in delisted_by_ticker.get(c.ticker, [])
                if r.id not in taken and r.delisted_date == c.delisted_date
            ]
            hit = cands[0] if len(cands) == 1 else None
        if hit is None:
            to_insert.append(c)
        else:
            matched[key] = hit.id
            taken.add(hit.id)
    return matched, to_insert


def persist_universe(conn, build: UniverseBuild, index_code: str = INDEX) -> dict:
    with conn.cursor() as cur:
        existing = [
            ExistingRow(i, t, n, d, dd)
            for t, n, i, d, dd in cur.execute(
                "select ticker, name, id, is_delisted, delisted_date from companies"
            ).fetchall()
        ]
        matched, to_insert = resolve(existing, build.companies)
        cur.executemany(
            """update companies set name=%s, is_delisted=%s, delisted_date=%s,
               delisting_reason=%s where id=%s""",
            [
                (c.name, c.is_delisted, c.delisted_date, c.delisting_reason,
                 matched[(c.ticker, c.name)])
                for c in build.companies
                if (c.ticker, c.name) in matched
            ],
        )
        if to_insert:
            cur.executemany(
                """insert into companies (ticker, name, is_delisted, delisted_date,
                   delisting_reason) values (%s, %s, %s, %s, %s)""",
                [(c.ticker, c.name, c.is_delisted, c.delisted_date, c.delisting_reason)
                 for c in to_insert],
            )
        # Reload ids (covers freshly inserted + renamed rows) and rebuild constituents.
        ids = {
            (t, n): i
            for t, n, i in cur.execute(
                "select ticker, name, id from companies"
            ).fetchall()
        }
        cur.execute("delete from index_constituents where index_code=%s", (index_code,))
        cur.executemany(
            """insert into index_constituents (index_code, company_id, membership)
               values (%s, %s, %s)""",
            [
                (index_code, ids[(c.ticker, c.name)], Range(c.start, c.end, bounds="[)"))
                for c in build.constituents
            ],
        )
    conn.commit()
    return {
        "companies": len(build.companies),
        "inserted": len(to_insert),
        "constituents": len(build.constituents),
        "anomalies": len(build.anomalies),
    }


def universe(conn, on: dt.date, index_code: str = INDEX) -> set[int]:
    """company_ids in the index on `on` — the survivorship-correct universe."""
    rows = conn.execute(
        """select company_id from index_constituents
           where index_code=%s and membership @> %s""",
        (index_code, on),
    ).fetchall()
    return {r[0] for r in rows}
