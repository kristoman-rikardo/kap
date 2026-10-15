"""Alias lists per company for the regex gate (03 §7.2 trinn 1, open
decision 5 resolved: LLM-generated, source='llm')."""

from __future__ import annotations

from backend.llm.client import LLMClient
from backend.llm.prompts import alias_writer
from backend.pipeline.names import _STOP

MIN_ALIAS_LEN = 4


def clean_aliases(raw: list[str]) -> list[str]:
    out: list[str] = []
    for a in raw or []:
        a = (a or "").strip().strip(".,;:")
        if len(a) < MIN_ALIAS_LEN or a.lower() in _STOP:
            continue
        if a not in out:
            out.append(a)
    return out


def have_aliases(conn) -> set[int]:
    return {r[0] for r in conn.execute("select distinct company_id from company_aliases")}


def ingest_aliases(conn, llm: LLMClient, companies: dict[int, tuple[str, str, int]]) -> int:
    """companies: company_id -> (name, ticker, representative_year). Inserts
    aliases for companies that have none yet. Returns rows inserted."""
    todo = {cid: v for cid, v in companies.items() if cid not in have_aliases(conn)}
    if not todo:
        return 0
    reqs = [alias_writer(f"al:{cid}", name, ticker, year) for cid, (name, ticker, year) in todo.items()]
    results = llm.run(reqs, label="aliases")
    rows = []
    for cid in todo:
        res = results.get(f"al:{cid}") or {}
        for a in clean_aliases(res.get("aliases", [])):
            rows.append((cid, a))
    if rows:
        with conn.cursor() as cur:
            cur.executemany(
                "insert into company_aliases (company_id, alias, source) values (%s,%s,'llm') "
                "on conflict do nothing",
                rows,
            )
    conn.commit()
    return len(rows)


def aliases_for(conn, company_ids: list[int]) -> dict[int, list[str]]:
    out: dict[int, list[str]] = {}
    for cid, a in conn.execute(
        "select company_id, alias from company_aliases where company_id = any(%s)", (company_ids,)
    ):
        out.setdefault(cid, []).append(a)
    return out
