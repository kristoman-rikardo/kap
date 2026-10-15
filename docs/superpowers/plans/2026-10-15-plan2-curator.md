# Plan 2 — Curator (Fase 4, Junior) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the ingested data into 160 reproducible draft batches (20 per target date) and a `seal` step that freezes anonymized payloads plus truth once narratives exist.

**Architecture:** `backend/curator/` gets three pure modules (qualification rules, stratified draw, card arithmetic) and one DB module (`seal.py`) that reads `alpha_table`, `financials`, `macro_context`, `period_benchmark`, `narratives` and writes `game_batches`/`batch_cards`. Drafts carry the drawn company ids in `curator_params` and get `batch_cards` only at seal. Spec: design §3, 04 §3–§6, 01 §2/§6, 02 §8.

**Tech Stack:** Python 3.13, psycopg 3, pytest. Reuses `backend.scoring.annualize`, `backend.config.*`, `backend.pipeline.financials.fundamentals_asof`, `backend.pipeline.macro.macro_for`, `backend.schemas`.

## Global Constraints

- θ = 0.10 annualised alpha for the winner/loser partition (04 §3.2); max 2 cards per FMP sector; aim for ≥ 2 cap bands; no iconic.
- Seed per batch: `int(decision_date.strftime("%Y%m%d")) * 100 + k`, k = 0..19.
- Cap bands: Large ≥ $10 bn, Mid $2–10 bn in 2026 dollars, deflated by `cpi(t0) / cpi_anchor` where `cpi_anchor` = latest `macro_context.cpi`.
- Data-quality gate (TODO_pipeline 2026-10-15): `mktcap_t0 ≥ $1 bn` (2026 dollars, deflated) and `price_t0·shares / key-metrics marketCap ∈ [0.33, 3]` when that marketCap exists.
- `batch_cards.event` keeps the API contract `'none'|'delisted'|'acquired'` (05 reveal, Flutter model): seal maps `alpha_table.event='bankruptcy'` → `'delisted'`. No migration.
- Nothing is set `live`.

---

### Task 1: Qualification rules (pure) + DB candidate loader

**Files:**
- Create: `backend/curator/universe.py`
- Test: `backend/tests/test_curator_universe.py`

**Interfaces:**
- `Candidate` dataclass: `company_id, ticker, name, sector, sector_coarse, alpha_ann, ret_cum, ret_ann, event, price_t0, mktcap_t0, cap_band, fy: dict, prior_fy: list[dict], km_mcap: float|None`.
- `cap_band(mktcap_t0: float, cpi_t0: float|None, cpi_anchor: float) -> str` (`'small'|'mid'|'large'`).
- `disqualify(c: dict) -> str | None`: returns a reason string or `None`; input keys `iconic, country, currency, sector_coarse, coverage_ok, alpha_ann, is_fy_latest, n_prior_fy, shares_out, mktcap_real_bn, km_ratio`.
- `qualified(conn, target) -> tuple[list[Candidate], dict[str,int]]` (candidates + reason counts).

- [ ] Tests: `cap_band` is real-terms (same real cap in 1999 and 2022 gives same band; a nominal $3 bn in 1999 is `large` when 1999 CPI is 1/2 of anchor... use anchor 320, cpi 165 → threshold large = 10·165/320 = 5.16 bn, so 3 bn → mid; same 3 bn nominal in 2022 (cpi 288) → threshold 9 bn → mid; 6 bn in 1999 → large, 6 bn in 2022 → mid). `disqualify` returns `'iconic'`, `'not_us'`, `'no_sector'`, `'no_coverage'`, `'no_alpha'`, `'interim_filed'`, `'short_history'` (n_prior_fy < 3), `'no_shares'`, `'cap_too_small'`, `'cap_ratio'`, else `None`, in that order.
- [ ] Implementation: `qualified` joins `index_constituents @> date`, `companies`, `alpha_table` for `(date, H)`, then `fundamentals_asof` per company (one query each; ~500 per date is fine), computes `mktcap_real_bn = mktcap_t0 / 1e9 * cpi_anchor / cpi_t0`, `km_ratio = mktcap_t0 / fy.extra.market_cap_km` when present, applies `disqualify`, builds `Candidate`.
- [ ] Commit: `feat: curator qualification rules and candidate loader`.

### Task 2: Stratified draw (pure)

**Files:** `backend/curator/draw.py`, test `backend/tests/test_curator_draw.py`.

**Interfaces:**
- `partition(cands: list[Candidate], theta=0.10) -> tuple[list, list, list]` (W, L, R).
- `draw_batch(cands, seed: int, theta=0.10, max_tries=50) -> list[Candidate]` (5 cards; raises `DrawError`).
- `batch_seed(decision_date, k) -> int`.

- [ ] Tests: determinism (same seed → same ids, different seed → usually different); floor (≥1 with alpha ≥ θ and ≥1 ≤ −θ); max 2 per `sector`; ≥ 2 cap bands when possible; `DrawError` when W or L empty; cap target relaxed before sector constraint (04 §11-6).
- [ ] Implementation: `random.Random(seed)`; pick 1 from W, 1 from L, then 3 from the rest without replacement; validate; on violation re-draw with the same `Random` instance (deterministic sequence); after `max_tries` with cap constraint, retry `max_tries` with cap relaxed; then `DrawError`.
- [ ] Commit: `feat: deterministic stratified draw with floor and constraints`.

### Task 3: Card arithmetic (pure)

**Files:** `backend/curator/cards.py`, test `backend/tests/test_curator_cards.py`.

**Interfaces:**
- `fundamentals_for(fy: dict, price_t0: float) -> Fundamentals` (schemas): `pe = price/eps` if eps > 0 else None; `ps = price / (revenue/shares)`; margins, `debt_to_equity`, `roic` from fy (None-safe → 0.0 is *not* substituted; a missing margin stays None → candidate should have been filtered; raise `ValueError` if revenue/shares missing).
- `growth_for(fy, prior_fy) -> Growth`: `rev_cagr_3y = (fy.revenue / prior_fy[2].revenue) ** (1/3) - 1`; `eps_cagr_3y` same when both eps > 0, else None (schema `Growth.eps_cagr_3y: float | None` — widen the type).
- `macro_for_card(macro_row: dict, sector_sentiment: str) -> Macro` using `config.bands` (Norwegian labels: rate_level `low→lav`, `neutral→nøytral`, `high→høy`; direction `rising→stigende`, `flat→flat`, `falling→fallende`).
- `difficulty(alphas: list[float]) -> float` = max − min.

- [ ] Tests with the 01 §3.3-style numbers; negative EPS → `pe None`; CAGR 3 years uses the third prior FY; Norwegian band labels.
- [ ] Commit: `feat: card arithmetic (multiples, CAGR, macro bands)`.

### Task 4: Drafts and seal (DB)

**Files:** `backend/curator/seal.py`, `backend/curator/run_curator.py`, test `backend/tests/test_curator_seal_checkpoint.py` (env-gated).

**Interfaces:**
- `draft_batches(conn, target, n=20) -> list[int]`: for k in range(n): `seed = batch_seed(...)`; skip if `(decision_date, seed)` exists; `draw_batch`; insert `game_batches(mode='junior', decision_date, horizon_years, seed, status='draft', curator_version='v1', curator_params={seed, theta, cards:[{company_id, ticker, alpha_ann, cap_band, sector}], replacements:[]})`. Returns ids.
- `seal_batch(conn, batch_id, allow_missing_narratives=False) -> None`: loads the draft, candidates by id (re-running `qualified` for that date and indexing), `period_benchmark`, `macro_for`, narratives (`status='passed'` for `(company_id, decision_date, horizon_years)`); if a narrative is missing and not allowed → `SealError`; builds `CardPayload` (narrative text or `""` placeholder when allowed), `intro` via `build_intro(macro_row, intro_row)`, writes `batch_cards` (payload, `f_*`, truth: `name, alpha=alpha_ann, ret_cum, ret_ann, event, clue, result_explanation`), updates `game_batches` with frozen `r_m_cum, r_m, r_f_cum, r_f, alpha_cash, difficulty, intro, status='sealed', sealed_at=now()`; single transaction.
- `build_intro(macro_row, intro_row: dict|None) -> Intro`: uses `intro_row` (Plan 3) when given, else band text: `market_sentiment` from `gdp_band`+`inflation_band`, `rate_picture` = `"{rate_level}, {direction}"`, `note` = `"Periodekontekst genereres"`.
- CLI: `uv run python -m backend.curator.run_curator --draft [--n 20] [--date YYYY-MM-DD]`, `--seal [--allow-missing-narratives]`, `--stats` (qualified counts and reasons per date).

- [ ] Env-gated checkpoint test: for one date with data (`2016-04-01`): `qualified` ≥ 50 (while ingest is partial) and a draft batch satisfies floor + sector cap; `seal_batch(..., allow_missing_narratives=True)` on a temp batch writes 5 cards whose payload validates as `CardPayload` and contains no ticker/name strings; then deletes the temp batch.
- [ ] Commit: `feat: curator drafts and seal`.

### Task 5: Checkpoint (c) — 160 drafts

- [ ] After Plan 1's ingest finishes: `--stats` must show ≥ 300 qualified per date (record counts + reason histogram in `TODO_pipeline.md`); `--draft` creates 160 drafts; re-running creates none. Commit the note.
