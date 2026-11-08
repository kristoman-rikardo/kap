"""Translator stage (docs/i18n.md, decided 2026-11-08): fills the `*_en`
columns for narratives (narrative/clue/result_explanation), period_intro and
macro_context, using the existing batch client/machinery (backend.llm.client)
and the `translator_en` prompt (backend.llm.prompts).

Deliberately calls no judge — translations are not leak-checked (product
decision, docs/i18n.md): the translator prompt forbids adding information,
and a manual read showed the cards stay hard to identify.

Not run from this task (no API credits) — import- and prompt-tested only
(backend/tests/test_translate.py).
"""

from __future__ import annotations

import datetime as dt
import logging

from backend.config.targets import Target
from backend.llm.client import LLMClient
from backend.llm.prompts import translator_en

logger = logging.getLogger("kap.translate")


def nonempty_fields(mapping: dict[str, str | None]) -> dict[str, str]:
    """Pure: drop keys whose source text is missing (None/empty) — never
    ask the translator to translate nothing, and never overwrite an `*_en`
    column from an empty translation."""
    return {k: v for k, v in mapping.items() if v}


# --- narratives (narrative / clue / result_explanation) ----------------------

def pending_narratives(conn, target: Target | None) -> list[tuple]:
    """Passed narratives missing at least one `*_en` field they have nb text
    for. clue/result_explanation only exist once Writer B (reveal) has run,
    so they are only requested when the nb text is already there."""
    where = (
        "status='passed' and ("
        "narrative_en is null "
        "or (clue is not null and clue_en is null) "
        "or (result_explanation is not null and result_explanation_en is null))"
    )
    params: tuple = ()
    if target is not None:
        where += " and decision_date=%s and horizon_years=%s"
        params = (target.decision_date, target.horizon_years)
    return conn.execute(
        f"select id, narrative, clue, result_explanation from narratives where {where}", params
    ).fetchall()


def translate_narratives(connect, llm: LLMClient, target: Target | None = None) -> int:
    with connect() as conn:
        rows = pending_narratives(conn, target)
    jobs = {
        nid: nonempty_fields({"narrative": narrative, "clue": clue, "result_explanation": result})
        for nid, narrative, clue, result in rows
    }
    jobs = {nid: f for nid, f in jobs.items() if f}
    if not jobs:
        return 0
    reqs = [translator_en(f"tr:narrative:{nid}", fields) for nid, fields in jobs.items()]
    res = llm.run(reqs, label="translate narratives")
    n = 0
    with connect() as conn:
        for nid, fields in jobs.items():
            out = res.get(f"tr:narrative:{nid}") or {}
            if "_error" in out:
                continue
            sets, params = [], []
            for f in ("narrative", "clue", "result_explanation"):
                if f in fields and out.get(f):
                    sets.append(f"{f}_en=%s")
                    params.append(out[f])
            if not sets:
                continue
            conn.execute(f"update narratives set {', '.join(sets)} where id=%s", (*params, nid))
            n += 1
        conn.commit()
    return n


# --- period_intro -------------------------------------------------------------

def pending_intro(conn, target: Target | None) -> list[tuple]:
    where = "status='passed' and (market_sentiment_en is null or rate_picture_en is null or note_en is null)"
    params: tuple = ()
    if target is not None:
        where += " and decision_date=%s"
        params = (target.decision_date,)
    return conn.execute(
        f"select decision_date, market_sentiment, rate_picture, note from period_intro where {where}",
        params,
    ).fetchall()


def translate_intro(connect, llm: LLMClient, target: Target | None = None) -> int:
    with connect() as conn:
        rows = pending_intro(conn, target)
    jobs = {
        d: nonempty_fields({"market_sentiment": ms, "rate_picture": rp, "note": note})
        for d, ms, rp, note in rows
    }
    jobs = {d: f for d, f in jobs.items() if f}
    if not jobs:
        return 0
    reqs = [translator_en(f"tr:intro:{d.isoformat()}", fields) for d, fields in jobs.items()]
    res = llm.run(reqs, label="translate intro")
    n = 0
    with connect() as conn:
        for d, fields in jobs.items():
            out = res.get(f"tr:intro:{d.isoformat()}") or {}
            if "_error" in out:
                continue
            sets, params = [], []
            for f in ("market_sentiment", "rate_picture", "note"):
                if f in fields and out.get(f):
                    sets.append(f"{f}_en=%s")
                    params.append(out[f])
            if not sets:
                continue
            conn.execute(f"update period_intro set {', '.join(sets)} where decision_date=%s", (*params, d))
            n += 1
        conn.commit()
    return n


# --- macro_context --------------------------------------------------------------

def pending_macro(conn, target: Target | None) -> list[tuple]:
    where = "ai_sentence is not null and ai_sentence_en is null"
    params: tuple = ()
    if target is not None:
        where += " and region='US' and date=%s"
        params = (target.decision_date.replace(day=1),)
    return conn.execute(f"select date, ai_sentence from macro_context where {where}", params).fetchall()


def translate_macro(connect, llm: LLMClient, target: Target | None = None) -> int:
    with connect() as conn:
        rows = pending_macro(conn, target)
    if not rows:
        return 0
    reqs = [translator_en(f"tr:macro:{d.isoformat()}", {"sentence": s}) for d, s in rows]
    res = llm.run(reqs, label="translate macro")
    n = 0
    with connect() as conn:
        for d, _s in rows:
            out = res.get(f"tr:macro:{d.isoformat()}") or {}
            if "_error" in out or not out.get("sentence"):
                continue
            conn.execute("update macro_context set ai_sentence_en=%s where date=%s", (out["sentence"], d))
            n += 1
        conn.commit()
    return n


def translate_all(connect, llm: LLMClient, target: Target | None = None) -> dict:
    """`run_llm --translate [--date]`: narratives -> intro -> macro, in that
    order (cheapest/most numerous first is irrelevant here; order just
    keeps the printed counts predictable)."""
    return {
        "narratives": translate_narratives(connect, llm, target),
        "intro": translate_intro(connect, llm, target),
        "macro": translate_macro(connect, llm, target),
    }
