# M.O.A.T. — next run (when the API credits refill)

State on 2026-10-17: 11 decision dates, 160 sealed + 60 draft batches, 723 narratives passed,
5 held in review, credits exhausted at $197.80. Everything below runs from the repo root with
`uv run`, reads `.env` (Supabase, FMP) and `backend/.env.anthropic` (API key + workspace id),
and is safe to re-run: every stage skips what is already done and caches every LLM result.

Expected total: about $70 for steps 1–6. Step 7 uses whatever is left.

---

## 0. Before you start

```bash
cd ~/Developer/kap
git checkout feat/real-cards
uv run pytest backend/tests -q --deselect backend/tests/test_universe_db.py::test_survivorship_checkpoint_against_real_data
uv run python -m backend.llm.run_llm --status          # shows narratives per status and ledger total
```

The ledger total is the sum of what *this repo* has spent; the real balance is in the Console
under Settings → Billing. Set the budget guard a little above the balance so the API, not the
guard, is what stops a run:

```bash
export KAP_LLM_BUDGET_USD=210        # the guard; API credits cannot be overdrawn anyway
```

If a run dies mid-batch (network, laptop sleep), just rerun the same command. Submitted batches
are recorded in `backend/.llm_cache/pending_batches.json` and recovered on the next run.

---

## 1. Unseal, so the originally drawn cards count as "drawn"

The reveal stage only writes text for cards that are in a batch. After the review round the
original cards are back in `curator_params` only once the batches are unsealed.

```bash
uv run python -m backend.curator.run_curator --unseal-all
# expect: unsealed: 160
```

## 2. Reveal text (Writer B) for the 285 approved narratives that lack it

```bash
uv run python -m backend.llm.run_llm --reveal
# one batch per date; ~$0.015 per card; expect totals in the hundreds across the 8 old dates
```

Check:

```bash
uv run python -m backend.llm.run_llm --status
# every "passed" row should now show reveal=<same number> for the 8 old dates
```

## 3. Re-seal the eight original dates

```bash
for d in 1999-04-01 2003-04-01 2007-04-02 2009-04-01 2012-04-02 2016-04-01 2020-04-01 2022-04-01; do
  uv run python -m backend.curator.run_curator --seal --date $d
done
# expect: {'sealed': 20, 'failed': 0} per date
```

Replacements should drop from 258 to roughly 100. To see them:

```sql
select decision_date, sum(jsonb_array_length(curator_params->'replacements'))
from game_batches where status='sealed' group by 1 order by 1;
```

## 4. Bear years 2008, 2000, 2001

2008 already has 69 passed narratives; 2000 and 2001 have none yet. The judges and three
attempts cost about $0.09 per card; each date has 70–90 drawn cards.

```bash
uv run python -m backend.llm.run_llm --reveal --date 2008-04-01
uv run python -m backend.curator.run_curator --seal --date 2008-04-01

for d in 2000-04-03 2001-04-02; do
  uv run python -m backend.llm.run_llm --aliases --narratives --date $d
  uv run python -m backend.llm.run_llm --reveal --date $d
  uv run python -m backend.curator.run_curator --seal --date $d
done
```

If a date ends with `failed > 0` at seal, the usual cause is a card whose narrative never
passed and no passed replacement exists in the same partition (2000 and 2001 have only 12
losers each). Run the review (step 5) and seal again.

## 5. Manual review of whatever the judges rejected

```bash
uv run python -m backend.llm.run_llm --export-review     # writes docs/reports/manual_review.md
uv run python -m backend.llm.reevaluate --approve-company-only kristofferswik   # dry run first with --dry-run
```

`--approve-company-only` approves everything whose only failure was the company judge
(the rule you set on 2026-10-16). Epoch-only cases are not auto-approved; approve them by
hand as before, or change the rule (see "Open decision" below).

## 6. Simulation over all 220 batches

About $45 for 220 × 4 personas × 3 reps. The historian needs the larger output budget that is
already in the code; invalid answers are logged as `ugyldig svar` and simply skipped.

```bash
uv run python -m backend.sim.run_sim --run --dry-run    # cost estimate (upper bound)
uv run python -m backend.sim.run_sim --run --report
# writes docs/reports/<today>-simulering.md
```

## 7. With what is left: narratives for the rest of the qualified pool

Optional. Extends narratives from the 800 drawn cards to every qualified company at every
date (~1 500 more), so future draws have more variety. Runs until the credits stop.

```bash
uv run python -m backend.llm.run_llm --narratives --all-pool
```

## 8. Commit

```bash
git add -A docs TODO_pipeline.md && git commit -m "run: reveal, re-seal, bear years, sim"
```

---

## Open decision: the epoch judge

Blind test 2026-10-16: you dated 0 of 10 texts within ±2 years; the model dated 10 of 10.
Recommendation: keep logging the epoch verdict but stop failing cards on it. If you agree,
the change is one condition in `backend/llm/narratives.py`, function `evaluate`:

```python
        if hit:
            passed = False          # <- delete this line to make the epoch judge log-only
            feedback.append(f"teksten ble tidfestet til {y} på: {epoch_out.get('cue')}")
```

and the same `if hit:` block in `backend/llm/macro_text.py`, function `_gate`
(`return (not hit), ...` → `return True, ...`). Note it in `04_curator.md` §5.7.

---

## Where the LLM prompts live

All in `backend/llm/prompts.py`:

| Function | Used for | Notes |
|---|---|---|
| `writer_a` | card narrative + sector sentiment | never sees returns; includes the 2026-10-17 "describe an open situation" rule |
| `writer_b` | clue + result explanation (reveal) | sees the outcome |
| `combined_judge` | company guess (top-1) + year | adversarial by design |
| `alias_writer` | brand/product names for the word filter | one call per company |
| `macro_writer`, `intro_writer` | macro sentence and intro card | epoch-checked |
| `backend/sim/personas.py` | the four simulated players | historian also guesses company and year |

Word filter and judge rules: `backend/llm/judge.py`. Gate thresholds and attempt count:
`MAX_ATTEMPTS` in `backend/llm/narratives.py`.

---

## Things that bit us, so you recognise them

- `max_tokens` includes the model's thinking. Truncated JSON shows up as `bad_json` or
  `ugyldig svar`. Raise the per-prompt `max_tokens` rather than lowering effort.
- The Batch API rejects `:` in `custom_id` and `minItems > 1` in schemas (handled in code).
- Supabase's session pooler (5432) hangs from this machine; `.env` uses `KAP_DB_PORT=6543`.
  Long loops open one connection per phase; if you see "server closed the connection",
  rerun, nothing is lost.
- FMP caps range calls (~90 days for macro, 5 000 rows for prices); the chunking is in
  `backend/pipeline/ranges.py`. New decision dates need `run_ingest --stage prices` after
  deleting the `prices` rows from `ingest_log` for the affected companies, because a
  company's price window grows with its dates.
- The Console's "Usage" page lags about 30 minutes; the ledger in
  `backend/.llm_cache/spend_ledger.jsonl` is immediate but ~$1 high (one recovered batch
  was counted twice).

---

## 9. Dagens Runde (CP 4.1): plan-daily -> review -> publish

One global batch per calendar day, `seed = daily_date` as `YYYYMMDD`, decision date rotated
deterministically over the eleven dates in `backend/config/targets.py` (one full cycle every
eleven days; if a date cannot be drawn or sealed, the next one in the rotation is tried and the
failed attempt is rolled back). Planning stops at `sealed`; `live` is always your decision
(04 §9). Code: `backend/curator/daily.py`.

```bash
# 1. Seal the next 7 days (today included). Idempotent: days that already have a daily are skipped.
uv run python -m backend.curator.run_curator --plan-daily                  # [--days 7] [--from YYYY-MM-DD]

# 2. Review: one row per day for the next 14 days (decision_date, status, cards, missing reveal texts).
uv run python -m backend.curator.run_curator --daily-status

# 3. Approve one day: sealed -> live.
uv run python -m backend.curator.run_curator --publish --date 2026-11-09   # --date is the daily_date
```

`--publish` refuses (exit code 2, prints every reason) when the batch is not `sealed`, has
fewer than 5 cards, a card's narrative has not passed the leak check, or a card lacks clue /
result explanation. Fix by running `run_llm --reveal` for the decision date and re-sealing, or
delete the daily row and run `--plan-daily` again (a daily that is not live may be regenerated
freely). `--unseal-all` leaves daily batches alone. Checkpoint: tomorrow's daily is `sealed`,
you publish it, `GET /v1/daily` serves it from that date on.

### Reveal-tekst som kommer etter forsegling

En sealed (ikke live) daily har kortsnapshot uten `clue` hvis reveal-teksten ble importert
etterpå. `--daily-status` viser det som `missing_reveal > 0`. Regenerer den:

```bash
uv run python -m backend.curator.run_curator --reseal-daily --date 2026-11-08   # daily_date
```

Kjørt 2026-11-08: r3 (139 narrativer 2000/2001) og r4 (139 reveal) importert, 2000/2001
forseglet, dailies planlagt 2026-11-08 til 2026-11-14, 08. og 09. november publisert, og
CP 4.2 bekreftet mot lokal API med anonym bruker (daily -> submit 200 -> submit 409 -> daily
already_played=true).

## 10. i18n: English (default) + Norwegian (docs/i18n.md)

Contract decided 2026-11-08 — binding, read `docs/i18n.md` first. Migration
`20261108120000_i18n_en.sql` is applied to the hosted DB (additive `*_en` columns on
`narratives`, `batch_cards`, `game_batches.intro_en`, `period_intro`, `macro_context`).
`GET /v1/daily` and `POST /v1/batches/{id}/submit` take `?lang=en|nb` (default `en`); label
fields (macro bands, `sector_coarse`) are always codes (`backend/i18n.py`), text fields fall
back to the Norwegian text when English is missing.

For the next run, in order:

```bash
# 1. Translate narratives/clue/result_explanation/intro/macro that are missing English.
#    No judge call (translations are not leak-checked, docs/i18n.md) — needs API credits.
uv run python -m backend.llm.run_llm --translate [--date YYYY-MM-DD]

# 2. Import a translations_en bundle built elsewhere (chat handoff), if that's the source
#    instead of step 1. Dry run by default; never overwrites a non-null *_en unless --force.
uv run python -m backend.llm.handoff_import \
    --bundle docs/handoff/results/translations_en.json --only translations_en --apply

# 3. Backfill already-sealed/live batches whose text predates the translation
#    (seal.py writes *_en at seal time for new ones; this catches older ones). Idempotent.
uv run python -m backend.curator.run_curator --backfill-en
```

Contract points interpreted (not spelled out in docs/i18n.md's table):
- `sector_coarse` values seen in live data but not in the product owner's table
  (`Forbruksvarer` — a pre-split legacy label; `Teknologi – annet`) map to a `other` fallback
  code rather than raising (`backend/i18n.py: SECTOR_COARSE_FALLBACK`).
- `result_explanation` is translated/stored (`*_en` columns, importer, backfill) per the DB
  section of docs/i18n.md, but is not localized in the API response because `RevealCard` does
  not currently send it at all ("if it is ever sent" in the contract) — add it to
  `localize_text` at the call site in `backend/main.py` if/when it's added to the schema.
- `backend/tests/test_db_integration.py::test_full_api_against_hosted_db` also hardcoded the
  CP 2.3 seed fixture's golden score (same root cause as the `test_pg_repo_serves_seeded_batch`
  fix); loosened to a shape check since a real daily is live now.
