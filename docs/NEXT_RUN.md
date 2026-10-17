# KAP — next run (when the API credits refill)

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
