"""Export every remaining LLM task as one self-contained markdown document:
the exact system prompt, the output schema, and one fully rendered user
message per item (all data inline), so the work can be done directly
against the API without this codebase.

Run:  uv run python -m backend.llm.handoff  -> docs/handoff/api_handoff_<date>.md
"""

from __future__ import annotations

import datetime as dt
import json
import pathlib

from backend.config.targets import TARGETS, target_for
from backend.curator.universe import Candidate
from backend.llm.aliases import have_aliases
from backend.llm.narratives import card_inputs
from backend.llm.prompts import (
    alias_writer, combined_judge, intro_writer, macro_writer, writer_a, writer_b,
)
from backend.pipeline.financials import fundamentals_asof
from backend.pipeline.macro import macro_for
from backend.sim.personas import PERSONAS, player_request, schema_for
from backend.sim.play import load_sealed, render_batch

OUT = pathlib.Path(__file__).resolve().parent.parent.parent / "docs" / "handoff"


def _cand(conn, cid: int, target) -> tuple[Candidate, dict] | None:
    row = conn.execute(
        """select c.name, c.ticker, c.sector, c.sector_coarse, a.alpha_ann, a.ret_cum, a.ret_ann,
                  a.event, a.price_t0, a.mktcap_t0
           from companies c left join alpha_table a on a.company_id=c.id
             and a.decision_date=%s and a.horizon_years=%s where c.id=%s""",
        (target.decision_date, target.horizon_years, cid),
    ).fetchone()
    f = fundamentals_asof(conn, cid, target.decision_date)
    if not row or not f or row[4] is None:
        return None
    name, ticker, sector, coarse, alpha, ret_cum, ret_ann, event, p0, mcap = row
    cand = Candidate(company_id=cid, ticker=ticker, name=name, sector=sector or "?",
                     sector_coarse=coarse or "?", alpha_ann=float(alpha), ret_cum=float(ret_cum),
                     ret_ann=float(ret_ann), event=event, price_t0=float(p0 or 0),
                     mktcap_t0=float(mcap or 0), cap_band="?", fy=f["fy"], prior_fy=f["prior_fy"])
    outcome = {"ret_cum": cand.ret_cum, "alpha_ann": cand.alpha_ann, "event": cand.event,
               "horizon_years": target.horizon_years}
    return cand, outcome


def _drawn(conn, target) -> list[int]:
    ids: list[int] = []
    for (p,) in conn.execute(
        "select curator_params from game_batches where decision_date=%s and curator_version is not null order by seed",
        (target.decision_date,),
    ):
        for c in p["cards"]:
            if int(c["company_id"]) not in ids:
                ids.append(int(c["company_id"]))
    return ids


def _section(title: str, system: str, schema: dict, items: list[tuple[str, str]], note: str = "") -> str:
    L = [f"## {title}", ""]
    if note:
        L += [note, ""]
    L += ["### System prompt", "", "```text", system, "```", "",
          "### Output JSON schema (one object per item)", "", "```json", json.dumps(schema, ensure_ascii=False, indent=1), "```", "",
          f"### Items ({len(items)})", ""]
    for item_id, user in items:
        L += [f"#### {item_id}", "", "```text", user, "```", ""]
    return "\n".join(L)


def build(conn) -> str:
    today = dt.date.today().isoformat()
    doc = [f"# M.O.A.T. — API handoff ({today})", "",
           "Each section is one task: the system prompt, the JSON schema the answer must follow, "
           "and one user message per item with every number already filled in. Item ids are the keys "
           "to write results back under.", ""]

    # 1. Writer B for approved narratives without reveal text
    items = []
    sys_b = schema_b = None
    rows = conn.execute(
        """select n.id, n.company_id, n.decision_date, n.horizon_years, n.narrative from narratives n
           where n.status='passed' and n.clue is null order by n.decision_date, n.company_id"""
    ).fetchall()
    for nid, cid, d, H, narrative in rows:
        t = target_for(d)
        got = _cand(conn, cid, t)
        if not got:
            continue
        cand, outcome = got
        card = card_inputs(cand, t, macro_for(conn, d), f"reveal:{nid}")
        r = writer_b(card, outcome)
        sys_b, schema_b = r.system, r.schema
        items.append((f"reveal:{nid}  ({cand.name}, {d})", r.user + f"\n\nKortteksten spilleren så: {narrative}"))
    if items:
        doc.append(_section("1. Reveal text (Writer B) for approved narratives", sys_b, schema_b, items,
                            "Write back to narratives.clue and narratives.result_explanation by id."))

    # 2. Writer A for drawn cards on dates without narratives
    items, sys_a, schema_a = [], None, None
    for t in TARGETS:
        for cid in _drawn(conn, t):
            st = conn.execute(
                "select status from narratives where company_id=%s and decision_date=%s and horizon_years=%s",
                (cid, t.decision_date, t.horizon_years),
            ).fetchone()
            if st and st[0] == "passed":
                continue
            got = _cand(conn, cid, t)
            if not got:
                continue
            cand, _ = got
            r = writer_a(card_inputs(cand, t, macro_for(conn, t.decision_date), f"narrative:{cid}:{t.decision_date}"))
            sys_a, schema_a = r.system, r.schema
            items.append((f"narrative:{cid}:{t.decision_date}  ({cand.name})", r.user))
    if items:
        doc.append(_section("2. Card narratives (Writer A) for drawn cards without a passed narrative", sys_a, schema_a, items,
                            "Run each answer through section 3 before accepting it. Write back to narratives "
                            "(narrative, sector_sentiment, status='passed')."))

    # 3. Judge template
    r = combined_judge("judge", "{{NARRATIVE}} Sektorsentiment: {{SENTIMENT}}.", "{{GROV_SEKTOR}}")
    doc.append(_section("3. Adversarial judge (company + year) — apply to every Writer A answer", r.system, r.schema,
                        [("judge-template", r.user)],
                        "Reject when the FIRST guess is the right company (ticker or name). The year is logged; "
                        "whether a ±2-year hit also rejects is the open decision in 04 §5.7. Rejected texts go back "
                        "to Writer A with the judge's cue appended: «FORRIGE FORSØK BLE UNDERKJENT … Abstraher bort "
                        "nøyaktig disse sporene» (see writer_a in backend/llm/prompts.py). Max three attempts."))

    # 4. Aliases for drawn companies without any
    have = have_aliases(conn)
    items, sys_al, schema_al = [], None, None
    for t in TARGETS:
        for cid in _drawn(conn, t):
            if cid in have:
                continue
            have.add(cid)
            name, ticker = conn.execute("select name, ticker from companies where id=%s", (cid,)).fetchone()
            r = alias_writer(f"alias:{cid}", name, ticker, t.decision_date.year)
            sys_al, schema_al = r.system, r.schema
            items.append((f"alias:{cid}  ({name})", r.user))
    if items:
        doc.append(_section("4. Alias lists for the word filter", sys_al, schema_al, items,
                            "Write back to company_aliases. The word filter rejects a narrative containing any alias "
                            "(≥4 chars), name token, ticker, a 4-digit year, a currency marker or an epoch term."))

    # 5. Macro sentence + intro per date
    items_m, items_i, sys_m, schema_m, sys_i, schema_i = [], [], None, None, None, None
    for t in TARGETS:
        row = macro_for(conn, t.decision_date)
        if not row:
            continue
        from backend.llm.macro_text import _bands
        bands = _bands(row)
        if not row.get("ai_sentence"):
            r = macro_writer(f"macro:{t.decision_date}", bands)
            sys_m, schema_m = r.system, r.schema
            items_m.append((f"macro:{t.decision_date}", r.user))
        st = conn.execute("select status from period_intro where decision_date=%s", (t.decision_date,)).fetchone()
        if not st or st[0] != "passed":
            r = intro_writer(f"intro:{t.decision_date}", bands)
            sys_i, schema_i = r.system, r.schema
            items_i.append((f"intro:{t.decision_date}", r.user))
    if items_m:
        doc.append(_section("5a. Macro sentence per decision date", sys_m, schema_m, items_m,
                            "Write back to macro_context.ai_sentence for the month of the date. Check with the "
                            "epoch judge (section 3, year only) and the word filter."))
    if items_i:
        doc.append(_section("5b. Intro card per decision date", sys_i, schema_i, items_i,
                            "Write back to period_intro (market_sentiment, rate_picture, note, status='passed')."))

    # 6. Simulation
    batches = load_sealed(conn)
    L = ["## 6. Simulated players over the sealed batches", "",
         f"{len(batches)} sealed batches. For each batch, send the batch text below to each of the four personas "
         "three times (vary only the «Spilløkt n» line). Score with 01 §3: long = +alpha, short = −alpha, "
         "cash = r_f − r_m, points = 100·tanh(a/0.15). Truth per batch is in batch_cards (name, alpha, ret_cum) "
         "and game_batches (r_m_cum, r_f_cum).", ""]
    for name, system in PERSONAS.items():
        L += [f"### Persona: {name}", "", "```text", system, "```", "",
              "Output schema:", "", "```json", json.dumps(schema_for(name), ensure_ascii=False), "```", ""]
    L += ["### User message template", "", "```text",
          player_request("kvant", "{{BATCH_TEXT}}", "x", 1).user.replace("Spilløkt 1", "Spilløkt {{n}}"),
          "```", "", "For the historian append: « Gi også `guesses` for alle fem kortene.»", "",
          f"### Batches ({len(batches)})", ""]
    for b in batches:
        L += [f"#### batch:{b['id']}  ({b['decision_date']}, H={b['horizon_years']})", "", "```text",
              render_batch(b["intro"], b["cards"]), "```", ""]
    doc.append("\n".join(L))

    return "\n\n".join(doc)


if __name__ == "__main__":
    from dotenv import load_dotenv

    from backend.db import pool

    load_dotenv()
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"api_handoff_{dt.date.today().isoformat()}.md"
    with pool().connection() as conn:
        path.write_text(build(conn))
    pool().close()
    print(path, f"{path.stat().st_size / 1024:.0f} KB")
