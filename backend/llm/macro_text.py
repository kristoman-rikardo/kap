"""Macro sentence (`macro_context.ai_sentence`) and intro card
(`period_intro`) per target date, epoch-checked (04 §5.7)."""

from __future__ import annotations

import logging

from psycopg.types.json import Jsonb

from backend.config.targets import Target
from backend.curator.cards import macro_for_card
from backend.llm.client import MODEL, LLMClient
from backend.llm.judge import epoch_hit, regex_hits
from backend.llm.prompts import epoch_judge, intro_writer, macro_writer
from backend.pipeline.macro import macro_for

logger = logging.getLogger("kap.macro_text")
MAX_ATTEMPTS = 3


def _bands(macro_row: dict) -> dict:
    m = macro_for_card(macro_row, "")
    return {"rate_level": m.rate_level, "rate_direction": m.rate_direction,
            "inflation_band": m.inflation_band, "gdp_band": m.gdp_band}


def _record(conn, target_kind: str, key: str, attempt: int, checks: list[dict]) -> None:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into leak_checks (narrative_id, target, target_key, attempt, "check", passed, verdict, model)
               values (null, %s, %s, %s, %s, %s, %s, %s)""",
            [(target_kind, key, attempt, c["check"], c["passed"], Jsonb(c["verdict"]), MODEL) for c in checks],
        )


def _gate(conn, llm: LLMClient, kind: str, key: str, attempt: int, text: str, year: int) -> tuple[bool, list[str]]:
    hits = regex_hits(text, None, None, [])
    checks = [{"check": "regex", "passed": not hits, "verdict": {"hits": hits, "text": text}}]
    if hits:
        _record(conn, kind, key, attempt, checks)
        return False, [f"ordet «{h.split(':', 1)[1]}»" for h in hits]
    ej = llm.run([epoch_judge(f"ej:{kind}:{key}:{attempt}", text)], label=f"epoch {kind} {key}")
    out = ej.get(f"ej:{kind}:{key}:{attempt}") or {}
    if "_error" in out or not isinstance(out.get("year"), int):
        logger.warning("epoch judge error for %s %s: %s", kind, key, out)
        return False, ["dommeren ga ingen dom (prøv igjen)"]
    hit = epoch_hit(out.get("year"), year)
    checks.append({"check": "epoch", "passed": not hit, "verdict": {**out, "text": text}})
    _record(conn, kind, key, attempt, checks)
    return (not hit), ([f"teksten ble tidfestet til {out.get('year')} på: {out.get('cue')}"] if hit else [])


def generate_macro_text(conn, llm: LLMClient, targets: list[Target]) -> dict:
    counts = {"macro_passed": 0, "intro_passed": 0, "manual_review": 0}
    for t in targets:
        row = macro_for(conn, t.decision_date)
        if not row:
            logger.warning("ingen macro_context for %s", t.decision_date)
            continue
        key = t.decision_date.isoformat()
        bands = _bands(row)
        # --- macro sentence ---
        if not row.get("ai_sentence"):
            fb: list[str] = []
            for attempt in range(1, MAX_ATTEMPTS + 1):
                out = llm.run([macro_writer(f"mw:{key}:{attempt}", bands, fb or None)], label=f"macro {key}")
                s = (out.get(f"mw:{key}:{attempt}") or {}).get("sentence")
                if not s:
                    continue
                ok, fb = _gate(conn, llm, "macro", key, attempt, s, t.decision_date.year)
                if ok:
                    conn.execute("update macro_context set ai_sentence=%s where region='US' and date=%s",
                                 (s, t.decision_date.replace(day=1)))
                    counts["macro_passed"] += 1
                    break
            else:
                counts["manual_review"] += 1
            conn.commit()
        # --- intro ---
        st = conn.execute("select status from period_intro where decision_date=%s", (t.decision_date,)).fetchone()
        if st and st[0] == "passed":
            continue
        fb = []
        for attempt in range(1, MAX_ATTEMPTS + 1):
            out = llm.run([intro_writer(f"iw:{key}:{attempt}", bands, fb or None)], label=f"intro {key}")
            o = out.get(f"iw:{key}:{attempt}") or {}
            if "_error" in o or not o.get("note"):
                continue
            text = " ".join([o["market_sentiment"], o["rate_picture"], o["note"]])
            ok, fb = _gate(conn, llm, "intro", key, attempt, text, t.decision_date.year)
            conn.execute(
                """insert into period_intro (decision_date, market_sentiment, rate_picture, note, status, attempts, llm_model)
                   values (%s,%s,%s,%s,%s,%s,%s)
                   on conflict (decision_date) do update set market_sentiment=excluded.market_sentiment,
                     rate_picture=excluded.rate_picture, note=excluded.note, status=excluded.status,
                     attempts=excluded.attempts, llm_model=excluded.llm_model, generated_at=now()""",
                (t.decision_date, o["market_sentiment"], o["rate_picture"], o["note"],
                 "passed" if ok else ("manual_review" if attempt == MAX_ATTEMPTS else "pending"), attempt, MODEL),
            )
            if ok:
                counts["intro_passed"] += 1
                break
        else:
            counts["manual_review"] += 1
        conn.commit()
    return counts
