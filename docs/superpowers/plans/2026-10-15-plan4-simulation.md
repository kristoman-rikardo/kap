# Plan 4 — Simulated players Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Four LLM personas play every sealed batch three times from the public payload only; a report answers whether decks are solvable without being guessable (04 §1.4) and how often the full card reveals company or year.

**Architecture:** `backend/sim/personas.py` (prompts + output schemas), `play.py` (load sealed batches, render the card text a player sees, run the batch, score with `scoring.score_junior`, store `sim_runs`/`sim_plays`), `report.py` (aggregations → `docs/reports/<date>-simulering.md`). Spec: design §5.

**Tech Stack:** `backend.llm.client.LLMClient`, `backend.scoring`, psycopg 3, pytest.

## Global Constraints

- Input to a player is exactly `game_batches.intro` + `batch_cards.public_payload` (what the client sees); never truth, never `decision_date`.
- Personas: `nybegynner`, `verdiinvestor`, `kvant`, `historiker`. Only the historian guesses company/year per card.
- Reps are distinct requests (a rep nonce in the user text) so the cache does not collapse them.
- Scoring: `score_junior(cards=[CardTruth(card_no, R=ret_cum)], choices, BenchmarkTruth(R_m=r_m_cum, R_f=r_f_cum, horizon_years))`.
- Identification hit: ticker equal or `names_match`; year hit: |year − decision year| ≤ 2.

---

### Task 1: Personas and rendering (pure)
**Files:** `backend/sim/__init__.py`, `backend/sim/personas.py`, `backend/sim/play.py` (pure part), test `backend/tests/test_sim_pure.py`.
- `PERSONAS: dict[str, str]` system prompts; `player_request(persona, batch_text, custom_id, rep) -> Request` (schema with `choices` array of 5 `{card_no, choice, reasoning}`; historian adds `guesses` array of 5 `{card_no, company, ticker, year, confidence, decisive_cue}` with `decisive_cue ∈ {narrativ, makro, tall, sektor, intro}`).
- `render_batch(intro: dict, cards: list[dict]) -> str`: Norwegian card text (macro bands, fundamentals with 'neg.' for null P/E, growth, cap, sector, narrative).
- `score_play(cards_truth, choices, r_m_cum, r_f_cum, H) -> tuple[float, float|None]` (score, hit_rate).
- `guess_hits(guesses, truth) -> list[dict]` per card `{card_no, company_hit, year_hit, cue, confidence}`.
- Tests: render contains no name/ticker; schema requires 5 choices; score matches `score_junior`; hits computed.
- Commit: `feat: simulation personas, rendering and scoring`.

### Task 2: Runner
**Files:** `backend/sim/play.py` (DB part), `backend/sim/run_sim.py`.
- `load_sealed(conn, dates=None) -> list[dict]` with `id, decision_date, horizon_years, intro, r_m_cum, r_f_cum, cards[{card_no, payload, name, ticker, ret_cum, alpha}]`.
- `run(conn, llm, personas, reps=3, dates=None) -> int` run_id: one batch of requests for all (batch × persona × rep); each result → `sim_plays(run_id, batch_id, persona, rep, choices, guesses, score, hits)`.
- CLI: `uv run python -m backend.sim.run_sim --run [--reps 3] [--date ...]`, `--report [--run-id N]`, `--dry-run` (estimate).
- Commit: `feat: simulation runner`.

### Task 3: Report
**Files:** `backend/sim/report.py`, test `backend/tests/test_sim_report.py` (aggregation on fixture rows).
- Sections: per date × persona mean score, mean alpha contribution, hit rate; "long alt" baseline score per date vs persona means and % of batches where long-all beats the best persona; cash-optimal share of cards per date (`alpha_cash ≥ |alpha|`); historian identification rate per date (company, year) and cue distribution among hits; top 10 most revealing cards (batch, card_no, name, cue); manual-review queue sizes from `narratives`.
- Writes `docs/reports/YYYY-MM-DD-simulering.md`.
- Commit: `feat: simulation report`.

### Task 4: Checkpoint (f)
- Run on all sealed batches, write the report, commit it.
