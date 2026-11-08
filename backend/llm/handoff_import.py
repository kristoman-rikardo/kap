"""Write the answers to a chat handoff back into the database — the
counterpart of backend/llm/handoff.py.

The LLM work in docs/handoff/api_handoff_<date>.md was done outside the API
(Claude in chat, Oct 2026). Its answers are collected in
docs/handoff/results/import_bundle.json, keyed the way the pipeline stores
them, and every write below mirrors what the pipeline itself does after an
LLM call:

  reveal      narratives.clue / result_explanation      (narratives.generate_reveal)
  intro       period_intro + leak_checks                (macro_text.generate_macro_text)
  macro       macro_context.ai_sentence + leak_checks   (macro_text.generate_macro_text)
  aliases     company_aliases                           (aliases.ingest_aliases)
  narratives  narratives + leak_checks                  (narratives.generate)
  sim         sim_runs + sim_plays, then the report     (sim.play.run + sim.report)
  translations_en  narratives/period_intro/macro_context `*_en` columns
                    (docs/i18n.md; translator_en — never leak-checked, 04 §5.7
                    doesn't apply to translations by product decision)
  clues       narratives.clue / clue_en + matching batch_cards rows
              (docs/reveal.md §1; the "It was {name}" / "Det var {name}"
              rewrite — the one part below that overwrites existing text)

Simulated plays are scored only against batches whose rendered text still
hashes to what the players saw; a batch re-sealed since the export is skipped.

Dry run by default: everything runs in one transaction that is rolled back.
Rows that are already done (a clue already set, an intro already passed, a
narrative already passed) are never overwritten, so a re-run is safe.
`translations_en` follows the same never-overwrite rule per `*_en` field,
except with `--force`. `clues` is the exception: it *is* a rewrite of text
already there, but it only overwrites a `clue`/`clue_en` value that still
equals the `source_clue`/`source_clue_en` the rewrite started from, so a
later manual edit is never clobbered.

The epoch judge's verdict is always recorded. Whether it also blocks is the
open decision in 04 §5.7 (NEXT_RUN.md): --epoch-rule log (default, as the
handoff specifies) or --epoch-rule reject (the code's current behaviour).

  uv run python -m backend.llm.handoff_import                          # dry run, every part
  uv run python -m backend.llm.handoff_import --only reveal,intro --apply
  uv run python -m backend.llm.handoff_import --only reveal --skip reveal:613,reveal:614

`translations_en` bundle (docs/i18n.md) is a separate file, shaped
differently from `import_bundle.json` (keyed by `narratives.id`/date, not by
the usual part structure):

  uv run python -m backend.llm.handoff_import \\
      --bundle docs/handoff/results/translations_en.json --only translations_en
  uv run python -m backend.llm.handoff_import \\
      --bundle docs/handoff/results/translations_en.json --only translations_en --apply

`clues` bundle (docs/handoff/results/clues_rewrite.json) is also a separate file, shaped
like the other parts (`bundle["clues"]`, keyed by `narratives.id`):

  uv run python -m backend.llm.handoff_import \\
      --bundle docs/handoff/results/clues_rewrite.json --only clues
  uv run python -m backend.llm.handoff_import \\
      --bundle docs/handoff/results/clues_rewrite.json --only clues --apply
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import pathlib
from collections import Counter

from dotenv import load_dotenv
from psycopg.types.json import Jsonb

from backend.config.targets import target_for
from backend.db import pool
from backend.llm.aliases import aliases_for, clean_aliases
from backend.llm.judge import regex_hits

BUNDLE = pathlib.Path(__file__).resolve().parent.parent.parent / "docs" / "handoff" / "results" / "import_bundle.json"
PARTS = ("reveal", "intro", "macro", "aliases", "narratives", "sim", "translations_en", "clues")
# Parts whose bundle *is* the whole file (not `bundle[part]`) — only
# `translations_en` so far (docs/i18n.md's dedicated bundle shape).
WHOLE_BUNDLE_PARTS = frozenset({"translations_en"})


# --- pure --------------------------------------------------------------------

def last_attempt(checks: list[dict]) -> list[dict]:
    if not checks:
        return []
    n = max(c["attempt"] for c in checks)
    return [c for c in checks if c["attempt"] == n]


def passes(checks: list[dict], epoch_rule: str) -> bool:
    """Final attempt clean on every gate; an epoch miss only counts under 'reject'."""
    last = last_attempt(checks)
    return bool(last) and all(
        c["passed"] or (c["check"] == "epoch" and epoch_rule == "log") for c in last
    )


# --- DB helpers ----------------------------------------------------------------

def _base_attempt(conn, *, narrative_id: int | None = None, target: str = "", key: str = "") -> int:
    """Attempts already logged, so new rows continue the numbering."""
    if narrative_id is not None:
        row = conn.execute("select coalesce(max(attempt), 0) from leak_checks where narrative_id=%s",
                           (narrative_id,)).fetchone()
    else:
        row = conn.execute(
            """select coalesce(max(attempt), 0) from leak_checks
               where narrative_id is null and target=%s and target_key=%s""", (target, key)).fetchone()
    return int(row[0])


def _record(conn, checks: list[dict], *, target: str, base: int,
            narrative_id: int | None = None, key: str | None = None) -> None:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into leak_checks (narrative_id, target, target_key, attempt, "check", passed, verdict, model)
               values (%s,%s,%s,%s,%s,%s,%s,%s)""",
            [(narrative_id, target, key, base + c["attempt"], c["check"], c["passed"],
              Jsonb(c["verdict"]), c.get("model")) for c in checks],
        )


# --- parts -------------------------------------------------------------------

def import_reveal(conn, reveal: dict, **_) -> Counter:
    c = Counter()
    for nid, o in reveal.items():
        row = conn.execute("select status, clue from narratives where id=%s", (int(nid),)).fetchone()
        if row is None:
            c["skip_missing_narrative"] += 1
        elif row[0] != "passed":
            c["skip_not_passed"] += 1
        elif row[1]:
            c["skip_has_clue"] += 1
        else:
            conn.execute("update narratives set clue=%s, result_explanation=%s where id=%s and clue is null",
                         (o["clue"], o["result_explanation"], int(nid)))
            c["written"] += 1
    return c


def import_intro(conn, intro: dict, *, epoch_rule: str, model: str, **_) -> Counter:
    c = Counter()
    for key, o in intro.items():
        d = dt.date.fromisoformat(key)
        st = conn.execute("select status from period_intro where decision_date=%s", (d,)).fetchone()
        if st and st[0] == "passed":
            c["skip_already_passed"] += 1
            continue
        base = _base_attempt(conn, target="intro", key=key)
        _record(conn, o["checks"], target="intro", key=key, base=base)
        ok = passes(o["checks"], epoch_rule)
        conn.execute(
            """insert into period_intro (decision_date, market_sentiment, rate_picture, note, status, attempts, llm_model)
               values (%s,%s,%s,%s,%s,%s,%s)
               on conflict (decision_date) do update set market_sentiment=excluded.market_sentiment,
                 rate_picture=excluded.rate_picture, note=excluded.note, status=excluded.status,
                 attempts=excluded.attempts, llm_model=excluded.llm_model, generated_at=now()""",
            (d, o["market_sentiment"], o["rate_picture"], o["note"], "passed" if ok else "manual_review",
             base + max(x["attempt"] for x in o["checks"]), model),
        )
        c["passed" if ok else "manual_review"] += 1
    return c


def import_macro(conn, macro: dict, *, epoch_rule: str, **_) -> Counter:
    c = Counter()
    for key, o in macro.items():
        month = dt.date.fromisoformat(key).replace(day=1)
        row = conn.execute("select ai_sentence from macro_context where region='US' and date=%s",
                           (month,)).fetchone()
        if row is None:
            c["skip_no_macro_row"] += 1
            continue
        if row[0]:
            c["skip_already_set"] += 1
            continue
        _record(conn, o["checks"], target="macro", key=key, base=_base_attempt(conn, target="macro", key=key))
        if passes(o["checks"], epoch_rule):
            conn.execute("update macro_context set ai_sentence=%s where region='US' and date=%s",
                         (o["sentence"], month))
            c["written"] += 1
        else:
            c["blocked_by_gate"] += 1
    return c


def import_aliases(conn, aliases: dict, **_) -> Counter:
    rows = [(int(cid), a) for cid, lst in aliases.items() for a in clean_aliases(lst)]
    with conn.cursor() as cur:
        cur.executemany(
            "insert into company_aliases (company_id, alias, source) values (%s,%s,'llm') on conflict do nothing",
            rows,
        )
    return Counter(companies=len(aliases), alias_rows_offered=len(rows))


def import_narratives(conn, narratives: dict, *, epoch_rule: str, model: str, **_) -> Counter:
    """Final Writer A text per card plus every attempt's gate verdicts. The
    bundle's word filter ran without the DB alias lists, so the final text is
    filtered again here with them."""
    c = Counter()
    ids = sorted({int(o["company_id"]) for o in narratives.values()})
    alias_map = aliases_for(conn, ids)
    for o in narratives.values():
        cid, d = int(o["company_id"]), dt.date.fromisoformat(o["decision_date"])
        H = target_for(d).horizon_years
        row = conn.execute(
            "select id, status from narratives where company_id=%s and decision_date=%s and horizon_years=%s",
            (cid, d, H)).fetchone()
        if row and row[1] == "passed":
            c["skip_already_passed"] += 1
            continue
        nid = row[0] if row else conn.execute(
            """insert into narratives (company_id, decision_date, horizon_years, narrative, status, attempts)
               values (%s,%s,%s,'','pending',0) returning id""", (cid, d, H)).fetchone()[0]
        base = _base_attempt(conn, narrative_id=nid)
        checks = list(o["checks"])
        n = max(x["attempt"] for x in checks)
        ok = passes(checks, epoch_rule)
        if ok:
            name, ticker = conn.execute("select name, ticker from companies where id=%s", (cid,)).fetchone()
            hits = regex_hits(o["narrative"], name, ticker, alias_map.get(cid, []))
            if hits:
                checks.append({"attempt": n, "check": "regex", "passed": False, "model": "regex@import",
                               "verdict": {"hits": hits, "text": o["narrative"]}})
                ok = False
                c["alias_hit_at_import"] += 1
        _record(conn, checks, target="narrative", base=base, narrative_id=nid)
        if ok:
            conn.execute(
                """update narratives set narrative=%s, sector_sentiment=%s, status='passed',
                   attempts=%s, llm_model=%s, generated_at=now() where id=%s""",
                (o["narrative"], o["sector_sentiment"], base + n, model, nid))
            c["passed"] += 1
        else:
            conn.execute("update narratives set status='manual_review', attempts=%s where id=%s", (base + n, nid))
            c["manual_review"] += 1
    return c


def batch_sha(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def import_sim(conn, sim: dict, **_) -> Counter:
    """sim = {"model", "reps", "handoff", "plays": [{"batch_id", "persona", "rep",
    "text_sha256", "out"}]}; scored exactly like sim.play.run."""
    from backend.sim.play import guess_hits, load_sealed, parse_choices, render_batch, score_play

    c = Counter()
    batches = {b["id"]: b for b in load_sealed(conn)}
    sha = {bid: batch_sha(render_batch(b["intro"], b["cards"])) for bid, b in batches.items()}
    plays = sim.get("plays", [])
    run_id = conn.execute(
        "insert into sim_runs (model, params) values (%s, %s) returning id",
        (sim.get("model", "chat-handoff"),
         Jsonb({"personas": sorted({p["persona"] for p in plays}), "reps": sim.get("reps", 1),
                "n_batches": len({p["batch_id"] for p in plays}), "source": "chat handoff",
                "handoff": sim.get("handoff")})),
    ).fetchone()[0]
    rows = []
    for p in plays:
        b = batches.get(int(p["batch_id"]))
        if b is None:
            c["skip_batch_not_sealed"] += 1
            continue
        if sha[b["id"]] != p["text_sha256"]:
            c["skip_batch_text_changed"] += 1
            continue
        out = p["out"]
        choices = parse_choices(out)
        if choices is None:
            c["invalid_answer"] += 1
            continue
        score, hit_rate = score_play(b["cards"], choices, b["r_m_cum"], b["r_f_cum"], b["horizon_years"])
        hist = p["persona"] == "historiker"
        hits = guess_hits(out.get("guesses", []), b["cards"], b["decision_date"].year) if hist else None
        rows.append((run_id, b["id"], p["persona"], int(p["rep"]), Jsonb(out["choices"]),
                     Jsonb(out.get("guesses")) if hist else None, score,
                     Jsonb({"hit_rate": hit_rate, "guesses": hits})))
    with conn.cursor() as cur:
        cur.executemany(
            """insert into sim_plays (run_id, batch_id, persona, rep, choices, guesses, score, hits)
               values (%s,%s,%s,%s,%s,%s,%s,%s)""", rows)
    c["plays_stored"] = len(rows)
    c["run_id"] = run_id
    return c


def import_translations_en(conn, bundle: dict, *, force: bool = False, **_) -> Counter:
    """`translations_en` (docs/i18n.md): English text keyed by
    `narratives.id`, by intro decision_date, and by macro month. Never
    overwrites a non-null `*_en` value unless `force` — checked per field,
    so e.g. a narrative with `clue_en` already set but no `narrative_en` yet
    still gets `narrative_en` written. Not leak-checked (product decision,
    docs/i18n.md): the translator prompt forbids adding information."""
    c = Counter()
    for nid, o in (bundle.get("narratives") or {}).items():
        row = conn.execute(
            "select narrative_en, clue_en, result_explanation_en from narratives where id=%s",
            (int(nid),),
        ).fetchone()
        if row is None:
            c["skip_missing_narrative"] += 1
            continue
        cur_narrative_en, cur_clue_en, cur_result_en = row
        narrative_en, clue_en, result_en = o.get("narrative"), o.get("clue"), o.get("result_explanation")
        set_narrative = narrative_en is not None and (force or not cur_narrative_en)
        set_clue = clue_en is not None and (force or not cur_clue_en)
        set_result = result_en is not None and (force or not cur_result_en)
        if not (set_narrative or set_clue or set_result):
            c["skip_already_set"] += 1
            continue
        conn.execute(
            """update narratives set
                 narrative_en = case when %s then %s else narrative_en end,
                 clue_en = case when %s then %s else clue_en end,
                 result_explanation_en = case when %s then %s else result_explanation_en end
               where id=%s""",
            (set_narrative, narrative_en, set_clue, clue_en, set_result, result_en, int(nid)),
        )
        c["written"] += 1
    for key, o in (bundle.get("intro") or {}).items():
        d = dt.date.fromisoformat(key)
        row = conn.execute(
            "select market_sentiment_en, rate_picture_en, note_en from period_intro where decision_date=%s",
            (d,),
        ).fetchone()
        if row is None:
            c["skip_no_intro_row"] += 1
            continue
        cur = dict(zip(("market_sentiment", "rate_picture", "note"), row))
        updates = {f: o[f] for f in ("market_sentiment", "rate_picture", "note")
                   if o.get(f) is not None and (force or not cur[f])}
        if not updates:
            c["skip_already_set"] += 1
            continue
        conn.execute(
            f"update period_intro set {', '.join(f'{f}_en=%s' for f in updates)} where decision_date=%s",
            (*updates.values(), d),
        )
        c["written"] += 1
    for key, sentence in (bundle.get("macro") or {}).items():
        month = dt.date.fromisoformat(key).replace(day=1)
        row = conn.execute(
            "select ai_sentence_en from macro_context where region='US' and date=%s", (month,),
        ).fetchone()
        if row is None:
            c["skip_no_macro_row"] += 1
            continue
        if row[0] and not force:
            c["skip_already_set"] += 1
            continue
        conn.execute(
            "update macro_context set ai_sentence_en=%s where region='US' and date=%s",
            (sentence, month),
        )
        c["written"] += 1
    return c


def import_clues(conn, clues: dict, **_) -> Counter:
    """`clues` (docs/handoff/results/clues_rewrite.json, docs/reveal.md §1): the
    one-off rewrite that drops the "It was {name}" / "Det var {name}" opening
    from every existing `clue`/`clue_en`. Unlike the other parts this one
    *does* overwrite already-passed text — it is a rewrite, not a first
    write — but a field is only overwritten while its current DB value still
    equals the `source_clue`/`source_clue_en` text the rewrite started from,
    so a later manual edit is never clobbered. Writes `narratives.clue` and
    `narratives.clue_en` by id, then the matching `batch_cards` rows (same
    `company_id`, joined via `game_batches` on `decision_date`/`horizon_years`)
    in `sealed` and `live` batches too — text only, nothing else touched."""
    c = Counter()
    for nid, o in clues.items():
        row = conn.execute(
            "select company_id, decision_date, horizon_years, clue, clue_en from narratives where id=%s",
            (int(nid),),
        ).fetchone()
        if row is None:
            c["skip_missing_narrative"] += 1
            continue
        cid, d, h, cur_clue, cur_clue_en = row

        if cur_clue == o["source_clue"]:
            conn.execute(
                "update narratives set clue=%s where id=%s and clue=%s",
                (o["clue"], int(nid), o["source_clue"]),
            )
            c["narrative_clue_written"] += 1
        else:
            c["narrative_clue_skip_changed"] += 1

        if cur_clue_en == o["source_clue_en"]:
            conn.execute(
                "update narratives set clue_en=%s where id=%s and clue_en=%s",
                (o["clue_en"], int(nid), o["source_clue_en"]),
            )
            c["narrative_clue_en_written"] += 1
        else:
            c["narrative_clue_en_skip_changed"] += 1

        n = conn.execute(
            """update batch_cards bc set clue=%s
               from game_batches gb
               where bc.batch_id = gb.id and gb.status in ('sealed', 'live')
                 and bc.company_id = %s and gb.decision_date = %s and gb.horizon_years = %s
                 and bc.clue = %s""",
            (o["clue"], cid, d, h, o["source_clue"]),
        ).rowcount
        c["batch_cards_clue_written"] += n

        n = conn.execute(
            """update batch_cards bc set clue_en=%s
               from game_batches gb
               where bc.batch_id = gb.id and gb.status in ('sealed', 'live')
                 and bc.company_id = %s and gb.decision_date = %s and gb.horizon_years = %s
                 and bc.clue_en = %s""",
            (o["clue_en"], cid, d, h, o["source_clue_en"]),
        ).rowcount
        c["batch_cards_clue_en_written"] += n
    return c


IMPORTERS = {"reveal": import_reveal, "intro": import_intro, "macro": import_macro,
             "aliases": import_aliases, "narratives": import_narratives, "sim": import_sim,
             "translations_en": import_translations_en, "clues": import_clues}


def run(conn, bundle: dict, parts: list[str], epoch_rule: str, skip: set[str] = frozenset(),
        force: bool = False) -> dict[str, Counter]:
    """`skip` holds "<part>:<key>" entries (e.g. reveal:613) left out of the import."""
    model = bundle.get("meta", {}).get("writer_model", "chat-handoff")
    out = {}
    for p in parts:
        if p in WHOLE_BUNDLE_PARTS:
            counts = IMPORTERS[p](conn, bundle, force=force)
            if counts:
                out[p] = counts
            continue
        data = bundle.get(p)
        if isinstance(data, dict):
            data = {k: v for k, v in data.items() if f"{p}:{k}" not in skip}
        if data:
            out[p] = IMPORTERS[p](conn, data, epoch_rule=epoch_rule, model=model)
    return out


def main() -> None:
    load_dotenv()
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bundle", default=str(BUNDLE))
    ap.add_argument("--only", default=",".join(PARTS), help=f"comma list from {','.join(PARTS)}")
    ap.add_argument("--epoch-rule", choices=["log", "reject"], default="log")
    ap.add_argument("--skip", default="", help="comma list of <part>:<key> to leave out, e.g. reveal:613,reveal:614")
    ap.add_argument("--force", action="store_true",
                     help="translations_en only: overwrite a non-null *_en value")
    ap.add_argument("--apply", action="store_true", help="commit (default: dry run, rolled back)")
    args = ap.parse_args()
    parts = [p.strip() for p in args.only.split(",") if p.strip()]
    unknown = sorted(set(parts) - set(PARTS))
    if unknown:
        ap.error(f"unknown part(s): {unknown}")
    bundle = json.loads(pathlib.Path(args.bundle).read_text())
    print("bundle:", bundle.get("meta", {}))
    with pool().connection() as conn:
        try:
            skip = {x.strip() for x in args.skip.split(",") if x.strip()}
            results = run(conn, bundle, parts, args.epoch_rule, skip, force=args.force)
            for p, counts in results.items():
                print(f"{p}: {dict(counts)}")
            missing = [p for p in parts if p not in WHOLE_BUNDLE_PARTS and not bundle.get(p)]
            if missing:
                print("not in bundle:", missing)
            if args.apply:
                conn.commit()
                print("committed")
                if "sim" in results:
                    from backend.llm.client import LLMClient
                    from backend.sim.report import write_report
                    print("report:", write_report(conn, results["sim"]["run_id"], LLMClient().ledger_total()))
            else:
                conn.rollback()
                print("dry run: rolled back (add --apply to write)")
        except Exception:
            conn.rollback()
            raise
    pool().close()


if __name__ == "__main__":
    main()
