"""S7 — narratives with the three-gate leak check and regeneration
(design §4, 03 §7, 04 §5.5).

Per (company, decision_date, H): Writer A (card-facing, never sees returns)
→ regex gate → company judge + epoch judge (adversarial) → pass or
regenerate with the judges' cues as feedback, max 3 attempts, then
`manual_review`. Writer B (reveal: clue + result_explanation) runs once for
every passed narrative. Every verdict is a `leak_checks` row.
"""

from __future__ import annotations

import datetime as dt
import logging

from psycopg.types.json import Jsonb

from backend.config.targets import Target
from backend.curator.cards import macro_for_card
from backend.curator.universe import Candidate
from backend.llm.aliases import aliases_for
from backend.llm.client import MODEL, LLMClient
from backend.llm.judge import company_hit, epoch_hit, regex_hits
from backend.llm.prompts import combined_judge, writer_a, writer_b

logger = logging.getLogger("kap.narratives")
MAX_ATTEMPTS = 3


# --- pure --------------------------------------------------------------------

def indexed(values: list[float | None]) -> list[int]:
    base = next((v for v in values if v), None)
    if not base:
        return []
    return [round(v / base * 100) if v else 0 for v in values]


def card_inputs(cand: Candidate, target: Target, macro_row: dict, custom_id: str) -> dict:
    m = macro_for_card(macro_row, "")
    revs = [r.get("revenue") for r in reversed(cand.prior_fy[:3])] + [cand.fy.get("revenue")]
    return {
        "custom_id": custom_id,
        "name": cand.name, "ticker": cand.ticker, "sector_coarse": cand.sector_coarse,
        "decision_date": target.decision_date.isoformat(),
        "macro_bands": {"rate_level": m.rate_level, "rate_direction": m.rate_direction,
                        "inflation_band": m.inflation_band, "gdp_band": m.gdp_band},
        "fy": cand.fy,
        "indexed_revenue": indexed([float(v) if v is not None else None for v in revs]),
    }


class JudgeError(Exception):
    """A judge did not deliver a usable verdict; the attempt is neither
    passed nor failed and must be re-judged (writer text is cached)."""


def split_verdict(v: dict | None) -> tuple[dict | None, dict | None]:
    """Combined judge output -> (company_out, epoch_out) as evaluate expects."""
    if not v or "_error" in v:
        return (v, v) if v else (None, None)
    return {"guesses": v.get("guesses", [])}, {"year": v.get("year"), "cue": v.get("year_cue")}


def judge_ok(company_out: dict | None, epoch_out: dict | None) -> bool:
    if company_out is None or epoch_out is None:
        return False
    if "_error" in company_out or "_error" in epoch_out:
        return False
    if not company_out.get("guesses") or not isinstance(epoch_out.get("year"), int):
        return False
    return True


def evaluate(text: str, cand: Candidate, aliases: list[str], decision_year: int,
             company_out: dict | None, epoch_out: dict | None) -> tuple[bool, list[str], list[dict]]:
    """(passed, feedback cues, checks) for one attempt. `company_out` and
    `epoch_out` are None when the judges were not run (regex failed); a
    text can only pass when both judges delivered a verdict."""
    checks: list[dict] = []
    feedback: list[str] = []
    hits = regex_hits(text, cand.name, cand.ticker, aliases)
    checks.append({"check": "regex", "passed": not hits, "verdict": {"hits": hits, "text": text}})
    if hits:
        feedback.extend(f"ordet «{h.split(':', 1)[1]}»" for h in hits)
        return False, feedback, checks
    if not judge_ok(company_out, epoch_out):
        raise JudgeError("dommer uten gyldig dom")
    passed = True
    if company_out is not None:
        g = company_hit(company_out.get("guesses", []), cand.name, cand.ticker)
        checks.append({"check": "company", "passed": g is None,
                       "verdict": {"guesses": company_out.get("guesses", []), "hit": g, "text": text}})
        if g:
            passed = False
            feedback.append(f"selskapet ble gjenkjent på: {g.get('cue')}")
    if epoch_out is not None:
        y = epoch_out.get("year")
        hit = epoch_hit(y, decision_year)
        checks.append({"check": "epoch", "passed": not hit,
                       "verdict": {"year": y, "cue": epoch_out.get("cue"), "text": text}})
        if hit:
            passed = False
            feedback.append(f"teksten ble tidfestet til {y} på: {epoch_out.get('cue')}")
    return passed, feedback, checks


# --- DB loop -----------------------------------------------------------------

def _ensure_rows(conn, cands: list[Candidate], target: Target) -> None:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into narratives (company_id, decision_date, horizon_years, narrative, status, attempts)
               values (%s,%s,%s,'', 'pending', 0)
               on conflict (company_id, decision_date, horizon_years) do nothing""",
            [(c.company_id, target.decision_date, target.horizon_years) for c in cands],
        )
    conn.commit()


def _pending(conn, target: Target) -> dict[int, tuple[int, int]]:
    """company_id -> (narrative_id, attempts) for rows still pending."""
    rows = conn.execute(
        """select company_id, id, attempts from narratives
           where decision_date=%s and horizon_years=%s and status='pending'""",
        (target.decision_date, target.horizon_years),
    ).fetchall()
    return {cid: (nid, att) for cid, nid, att in rows}


def _last_feedback(conn, narrative_id: int) -> list[str]:
    rows = conn.execute(
        """select "check", verdict from leak_checks where narrative_id=%s and not passed
           and attempt = (select max(attempt) from leak_checks where narrative_id=%s)""",
        (narrative_id, narrative_id),
    ).fetchall()
    fb: list[str] = []
    for check, v in rows:
        if check == "regex":
            fb.extend(f"ordet «{h.split(':', 1)[1]}»" for h in v.get("hits", []))
        elif check == "company" and v.get("hit"):
            fb.append(f"selskapet ble gjenkjent på: {v['hit'].get('cue')}")
        elif check == "epoch":
            fb.append(f"teksten ble tidfestet til {v.get('year')} på: {v.get('cue')}")
    return fb


def _record(conn, narrative_id: int, attempt: int, checks: list[dict]) -> None:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into leak_checks (narrative_id, target, attempt, "check", passed, verdict, model)
               values (%s, 'narrative', %s, %s, %s, %s, %s)""",
            [(narrative_id, attempt, c["check"], c["passed"], Jsonb(c["verdict"]), MODEL) for c in checks],
        )


def drawn_ids(conn, target: Target) -> set[int]:
    """Companies drawn into any draft/sealed batch for the date."""
    return {
        int(c["company_id"])
        for (params,) in conn.execute(
            "select curator_params from game_batches where decision_date=%s and curator_version is not null",
            (target.decision_date,),
        )
        for c in (params or {}).get("cards", [])
    }


def generate(connect, llm: LLMClient, target: Target, cands: list[Candidate], macro_row: dict) -> dict:
    """`connect` is a context-manager factory (pool().connection). Batch
    polling takes minutes to hours, so a connection is opened per DB phase
    and never held across an LLM call (the pooler drops idle sockets)."""
    by_id = {c.company_id: c for c in cands}
    with connect() as conn:
        _ensure_rows(conn, cands, target)
        aliases = aliases_for(conn, list(by_id))
    counts = {"passed": 0, "failed_attempts": 0, "manual_review": 0}
    year = target.decision_date.year
    for attempt in range(1, MAX_ATTEMPTS + 1):
        tag = f"{target.decision_date}:{target.horizon_years}"
        reqs = []
        with connect() as conn:
            pending = {cid: v for cid, v in _pending(conn, target).items() if cid in by_id and v[1] == attempt - 1}
            if not pending:
                continue
            for cid, (nid, _) in pending.items():
                fb = _last_feedback(conn, nid) if attempt > 1 else None
                reqs.append(writer_a(card_inputs(by_id[cid], target, macro_row, f"na:{cid}:{tag}:{attempt}"), fb))
        texts = llm.run(reqs, label=f"writer_a {tag} attempt {attempt}")
        # Regex first; judges only on regex-clean texts.
        clean: dict[int, dict] = {}
        conn_ctx = connect()
        conn = conn_ctx.__enter__()
        for cid, (nid, _) in pending.items():
            out = texts.get(f"na:{cid}:{tag}:{attempt}") or {}
            if "_error" in out or not out.get("narrative"):
                # Not an attempt: the writer failed (truncation/refusal). Left
                # pending at the same attempt count; a re-run retries it.
                logger.warning("writer error for %s (%s) attempt %s: %s", by_id[cid].ticker, tag, attempt, out.get("_error"))
                counts["writer_errors"] = counts.get("writer_errors", 0) + 1
                continue
            hits = regex_hits(out["narrative"], by_id[cid].name, by_id[cid].ticker, aliases.get(cid, []))
            if hits:
                _, _, checks = evaluate(out["narrative"], by_id[cid], aliases.get(cid, []), year, None, None)
                _record(conn, nid, attempt, checks)
                conn.execute("update narratives set attempts=%s where id=%s", (attempt, nid))
                counts["failed_attempts"] += 1
            else:
                clean[cid] = out
        conn.commit()
        conn_ctx.__exit__(None, None, None)
        if clean:
            jreqs = []
            for cid, out in clean.items():
                text = f"{out['narrative']} Sektorsentiment: {out['sector_sentiment']}."
                jreqs.append(combined_judge(f"jd:{cid}:{tag}:{attempt}", text, by_id[cid].sector_coarse))
            verdicts = llm.run(jreqs, label=f"judges {tag} attempt {attempt}")
            conn_ctx = connect()
            conn = conn_ctx.__enter__()
            for cid, out in clean.items():
                nid = pending[cid][0]
                cj, ej = split_verdict(verdicts.get(f"jd:{cid}:{tag}:{attempt}"))
                try:
                    passed, _, checks = evaluate(out["narrative"], by_id[cid], aliases.get(cid, []), year, cj, ej)
                except JudgeError:
                    # Not a verdict: leave attempts unchanged so a re-run re-judges
                    # the cached text instead of regenerating it.
                    logger.warning("judge error for %s (%s): cj=%s ej=%s", by_id[cid].ticker, tag, cj, ej)
                    counts["judge_errors"] = counts.get("judge_errors", 0) + 1
                    continue
                _record(conn, nid, attempt, checks)
                if passed:
                    conn.execute(
                        """update narratives set narrative=%s, sector_sentiment=%s, status='passed',
                           attempts=%s, llm_model=%s, generated_at=now() where id=%s""",
                        (out["narrative"], out["sector_sentiment"], attempt, MODEL, nid),
                    )
                    counts["passed"] += 1
                else:
                    conn.execute("update narratives set attempts=%s where id=%s", (attempt, nid))
                    counts["failed_attempts"] += 1
            conn.commit()
            conn_ctx.__exit__(None, None, None)
    # Exhausted attempts -> manual review.
    conn_ctx = connect()
    conn = conn_ctx.__enter__()
    cur = conn.execute(
        """update narratives set status='manual_review' where decision_date=%s and horizon_years=%s
           and status='pending' and attempts >= %s and company_id = any(%s)""",
        (target.decision_date, target.horizon_years, MAX_ATTEMPTS, list(by_id)),
    )
    counts["manual_review"] = cur.rowcount
    conn.commit()
    conn_ctx.__exit__(None, None, None)
    return counts


def generate_reveal(connect, llm: LLMClient, target: Target, cands: list[Candidate], macro_row: dict,
                    only_ids: set[int] | None = None) -> int:
    """Writer B for passed narratives without a clue yet; `only_ids` limits
    it to cards actually drawn into batches (reveal text is only ever shown
    for sealed cards, 04 §5.5)."""
    by_id = {c.company_id: c for c in cands if only_ids is None or c.company_id in only_ids}
    if not by_id:
        return 0
    with connect() as conn:
        rows = conn.execute(
            """select id, company_id from narratives where decision_date=%s and horizon_years=%s
               and status='passed' and clue is null and company_id = any(%s)""",
            (target.decision_date, target.horizon_years, list(by_id)),
        ).fetchall()
    if not rows:
        return 0
    tag = f"{target.decision_date}:{target.horizon_years}"
    reqs = []
    for nid, cid in rows:
        c = by_id[cid]
        outcome = {"ret_cum": c.ret_cum, "alpha_ann": c.alpha_ann, "event": c.event,
                   "horizon_years": target.horizon_years}
        reqs.append(writer_b(card_inputs(c, target, macro_row, f"nb:{cid}:{tag}"), outcome))
    res = llm.run(reqs, label=f"writer_b {tag}")
    n = 0
    with connect() as conn:
        for nid, cid in rows:
            out = res.get(f"nb:{cid}:{tag}") or {}
            if "_error" in out or not out.get("clue"):
                continue
            conn.execute("update narratives set clue=%s, result_explanation=%s where id=%s",
                         (out["clue"], out["result_explanation"], nid))
            n += 1
        conn.commit()
    return n
