# Plan 3 — Narratives + leak-check (S7) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Generate anonymized card narratives, reveal texts, macro sentences and intro cards with Fable 5.1 via the Batch API, gate every card-facing text through regex + adversarial company judge + adversarial epoch judge, and store every verdict.

**Architecture:** `backend/llm/client.py` wraps the Anthropic SDK (workspace header, structured JSON, batch submit/wait/collect, content-addressed JSONL cache, spend ledger with hard stop). `prompts.py` holds every prompt. `aliases.py`, `narratives.py`, `macro_text.py` are stage modules with pure parsers and a DB loop; `judge.py` holds the two judges and the regex gate. Spec: design §4, 03 §7, 04 §5.5/§5.7, Instructions §3.

**Tech Stack:** `anthropic` 1.14 (`client.messages.batches.*`, `output_config.format` json_schema, `output_config.effort`), psycopg 3, pytest.

## Global Constraints

- Model `claude-fable-5-1` everywhere; omit `thinking` (always on); `output_config.effort="medium"` for writers and judges (fast, cheap, good enough for 2-sentence outputs), `"high"` for regeneration attempts.
- Every request goes through `LLMClient.run(requests)`: cache hit → no API call; otherwise one Batch. `KAP_LLM_BUDGET_USD` (default 185) is a hard stop: estimated cost of a batch (input chars/4 × $5/MTok + max_tokens × $25/MTok, batch prices) plus ledger total must stay under it.
- Prices for the ledger: Fable 5.1 batch = $5 input, $25 output per MTok (half of $10/$50).
- Norwegian bokmål output. Card-facing text (narrative, sector_sentiment, macro sentence, intro) must never contain: company names, tickers, products/brands, currency amounts, years, or epoch-defining events (pandemi, finanskrise, dot-com, Lehman, 9/11, Covid, krig, subprime, kredittkrise, oljekrise, Enron...).
- Writer A never receives returns; Writer B does (hindsight guard is structural).
- Judges receive only the anonymized text + coarse sector; they are adversarial ("you are rewarded for a hit").
- Max 3 attempts per narrative; then `status='manual_review'`.

---

### Task 1: LLM client, cache and spend ledger

**Files:** `backend/llm/__init__.py`, `backend/llm/client.py`, tests `backend/tests/test_llm_client.py`.

**Interfaces:**
- `Request(custom_id: str, system: str, user: str, schema: dict, max_tokens: int = 800, effort: str = "medium")` dataclass; `.key()` = sha256 of (model, system, user, schema, max_tokens, effort).
- `LLMClient(cache_dir=backend/.llm_cache, budget_usd=env or 185, model="claude-fable-5-1", client=None)`; `run(requests: list[Request]) -> dict[str, dict]` mapping custom_id → parsed JSON (missing when the request errored; errors logged). Uses cache first, submits one batch for the rest, polls every 15 s, writes `cache/<key>.json` per result and appends `{ts, custom_id, input_tokens, output_tokens, usd}` to `spend_ledger.jsonl`.
- `estimate_usd(requests) -> float`; `ledger_total() -> float`; `BudgetExceeded` exception.
- Pure: `parse_json_text(message) -> dict` (first text block → `json.loads`), `batch_params(req, model) -> dict` (the exact shape probed 2026-10-15).

- [ ] Tests (fake Anthropic client object with `messages.batches.create/retrieve/results` stubs): cache hit skips API; ledger sums; budget stop raises before submit; parse handles `stop_reason='refusal'` by returning `{"_error": "refusal"}`.
- [ ] Commit: `feat: LLM batch client with cache and spend ledger`.

### Task 2: Prompts + regex gate + judges (pure parsers, DB-free)

**Files:** `backend/llm/prompts.py`, `backend/llm/judge.py`, tests `backend/tests/test_llm_judge.py`.

**Interfaces (prompts.py):**
- `FORBIDDEN_EPOCH_TERMS: list[str]` (Norwegian + English).
- `SENTIMENTS = ["pessimistisk", "avventende", "nøytral", "optimistisk", "euforisk"]`.
- `writer_a(card: dict, feedback: list[str] | None) -> Request`: `card` has `name, ticker, sector_coarse, decision_date, fy, prior_fy, macro_bands (dict), indexed_revenue (list[int])`. System prompt: analyst standing on the date; rules; output JSON `{narrative, sector_sentiment}`. With `feedback` (judge cues from previous attempt) → "abstraher bort disse sporene: ...", effort high.
- `writer_b(card: dict, outcome: dict) -> Request`: outcome has `ret_cum, alpha_ann, event, horizon_years`; JSON `{clue, result_explanation}`.
- `company_judge(text: str, sector_coarse: str) -> Request`: JSON `{guesses: [{company, ticker, cue}] (3)}`.
- `epoch_judge(text: str) -> Request`: JSON `{year: int, cue: str}`.
- `alias_writer(name, ticker, year) -> Request`: JSON `{aliases: [str]}` up to 15.
- `macro_writer(bands: dict) -> Request`: JSON `{sentence}`; `intro_writer(bands: dict) -> Request`: JSON `{market_sentiment, rate_picture, note}`.

**Interfaces (judge.py):**
- `regex_hits(text, name, ticker, aliases) -> list[str]`: word-boundary, case-insensitive; name tokens via `pipeline.names.tokens` (len > 3), ticker (len ≥ 3), aliases (len > 3), plus `FORBIDDEN_EPOCH_TERMS` and any 4-digit year 19xx/20xx and currency patterns (`\$`, `USD`, `dollar`, `mrd`, `milliard`).
- `company_hit(guesses, name, ticker) -> bool`: any guess ticker equals ticker (case-insensitive) or `names_match(name, guess.company)`.
- `epoch_hit(year, decision_year, tol=2) -> bool`.

- [ ] Tests: regex catches "Honeywell", "HON", alias "Garrett", "finanskrisen", "2009", "$"; ignores short tokens; company_hit via ticker and via name; epoch tolerance boundaries.
- [ ] Commit: `feat: prompts, regex gate, judge parsers`.

### Task 3: Aliases stage

**Files:** `backend/llm/aliases.py`.

- `ingest_aliases(conn, llm, company_ids: list[int], year_hint: dict[int,int]) -> int`: for companies without rows in `company_aliases`, one request each (name, ticker, representative year = earliest target it is qualified for); store `company_aliases(company_id, alias, source='llm')`; skip aliases that are stop-words or shorter than 4 chars.
- CLI in Task 6.
- [ ] Commit: `feat: alias generation for the regex gate`.

### Task 4: Narrative loop

**Files:** `backend/llm/narratives.py`, tests `backend/tests/test_llm_narratives.py` (pure parts).

**Interfaces:**
- `card_inputs(cand: Candidate, target, macro_row) -> dict` (pure): builds the writer input incl. `indexed_revenue` = revenues of prior_fy[2..0] + fy scaled to 100.
- `plan_round(rows: list[NarrativeRow], attempt) -> list[Request]` (pure).
- `apply_verdicts(...)` (pure): given writer output, regex hits, judge outputs → `(passed: bool, feedback: list[str], checks: list[dict])`.
- `generate(conn, llm, target, cands: list[Candidate]) -> dict`: ensures a `narratives` row per candidate (`status='pending'`, `attempts=0`); loop attempts 1..3 over pending rows: Writer A batch → regex → judges batch (company + epoch, only for regex-clean texts) → write `leak_checks` rows (one per check) → passed rows get `status='passed'`, text columns, `llm_model`, `attempts`; failed rows keep the new text in a `last_text` memory for feedback. After 3: `manual_review`. Then Writer B for all rows that have status passed and no clue yet (needs `alpha_table` outcome). Returns counts.
- [ ] Tests: `card_inputs` indexes revenue to 100; `apply_verdicts` fails on any hit and collects cues; passes when all clean.
- [ ] Commit: `feat: narrative generation with three-gate leak check and regeneration`.

### Task 5: Macro sentence + intro

**Files:** `backend/llm/macro_text.py`, migration `supabase/migrations/20261015140000_period_intro.sql`:
```sql
create table if not exists period_intro (
  decision_date date primary key,
  market_sentiment text, rate_picture text, note text,
  status text not null default 'pending' check (status in ('pending','passed','manual_review')),
  attempts int not null default 0, llm_model text, generated_at timestamptz default now()
);
```
- `generate_macro_text(conn, llm, targets) -> dict`: for each target's month: macro sentence (epoch judge + regex only; no company judge) into `macro_context.ai_sentence`; intro into `period_intro`. Same 3-attempt loop; `leak_checks.target='macro'|'intro'`, `target_key=date`.
- [ ] Commit: `feat: macro sentence and intro card generation with epoch gate`.

### Task 6: CLI + checkpoint (d)

**Files:** `backend/llm/run_llm.py`.
- `--aliases`, `--narratives [--date]`, `--macro`, `--status` (counts per status/date + ledger total), `--dry-run` (prints estimate, submits nothing).
- Order for budget safety: aliases → narratives (Writer A + judges, all dates) → macro/intro → Writer B.
- [ ] Checkpoint (d): ≥ 90 % of narratives `passed` within 3 attempts per date; ledger total printed; manual-review list exported to `docs/reports/manual_review.md`.
- [ ] Commit: `feat: LLM CLI; narratives generated for all dates`.
