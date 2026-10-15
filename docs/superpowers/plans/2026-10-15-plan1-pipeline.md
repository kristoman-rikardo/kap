# Plan 1 — Pipeline-fullføring (Fase 3 i skala) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fill the KAP database with survivorship-correct, point-in-time data for eight decision dates (universe, profiles, annual+quarterly financials, monthly prices with in-memory horizon outcomes, SPY benchmark, treasury, macro) so the Curator (Plan 2) can draw and seal real batches.

**Architecture:** Each FMP stage is a module under `backend/pipeline/` with pure, unit-tested transformation functions and thin fetch/store wrappers (existing pattern from CP 3.1–3.3). A resumable orchestrator (`run_ingest.py`) runs stages in order and records per-company progress in `ingest_log`. Daily prices are fetched but only monthly rows are stored (Free-plan constraint); returns, coverage and delisting events are computed in memory and persisted in `alpha_table`.

**Tech Stack:** Python 3.13, psycopg 3 (pool), requests via existing `FMPClient`, pytest, uv. Spec: `docs/superpowers/specs/2026-10-15-cards-leakcheck-simulation-design.md` §1–§3, §6–§8.

## Global Constraints

- Run everything with `uv run ...` from `/Users/kristofferswik/Developer/kap`.
- DB: `SUPABASE_DB_URL` in `.env`. The session pooler (port 5432) times out from this machine; the transaction pooler (6543) works but needs `prepare_threshold=None` (PgBouncer transaction mode).
- Never silently skip a company (03 prinsipp 5): every failure is a row in `ingest_log` with `status='error'`.
- Decision dates and horizons come only from `backend/config/targets.py`.
- FMP: `calls_per_min=700` (existing client). Statements use `limit`, prices/treasury/economic-indicators require `from`/`to`.
- Tests that need FMP or DB are gated with `pytest.mark.skipif(not (os.environ.get("FMP_API_KEY") and os.environ.get("SUPABASE_DB_URL")))` like `test_cp33_checkpoint.py`.
- Commit after every task with a `feat:`/`test:`/`chore:` prefix and the Co-Authored-By trailer.

---

### Task 1: Config modules (targets, bands, sectors, iconic)

**Files:**
- Create: `backend/config/__init__.py` (empty)
- Create: `backend/config/targets.py`
- Create: `backend/config/bands.py`
- Create: `backend/config/sectors.py`
- Create: `backend/config/iconic.py`
- Test: `backend/tests/test_config.py`

**Interfaces:**
- Produces: `TARGETS: list[Target]` where `Target(decision_date: date, horizon_years: int)`; `Target.t1_nominal -> date` (decision_date + H years).
- Produces: `inflation_band(x: float|None) -> str`, `gdp_band(x) -> str`, `rate_level_band(x) -> str`, `rate_direction_band(now: float, year_ago: float) -> str` (all Norwegian labels, see spec §2).
- Produces: `coarse_sector(sector: str|None, industry: str|None) -> str|None` (Norwegian coarse label; `None` when unmapped).
- Produces: `ICONIC_TICKERS: frozenset[str]`.

- [ ] **Step 1: Write the failing tests**

```python
# backend/tests/test_config.py
"""Config tables are pure data + tiny pure functions (spec §1–§2)."""
import datetime as dt

from backend.config.bands import (
    gdp_band, inflation_band, rate_direction_band, rate_level_band,
)
from backend.config.iconic import ICONIC_TICKERS
from backend.config.sectors import coarse_sector
from backend.config.targets import TARGETS


def test_targets_are_eight_april_dates_with_finished_history():
    assert len(TARGETS) == 8
    for t in TARGETS:
        assert t.decision_date.month == 4
        assert t.horizon_years in (3, 5)
        assert t.t1_nominal <= dt.date(2025, 6, 1)


def test_bands_cover_the_spec_labels():
    assert inflation_band(1.0) == "lav"
    assert inflation_band(2.5) == "moderat"
    assert inflation_band(4.0) == "forhøyet"
    assert inflation_band(8.0) == "høy"
    assert gdp_band(-1.0) == "kontraksjon"
    assert gdp_band(1.0) == "svak"
    assert gdp_band(2.5) == "sunn"
    assert gdp_band(4.0) == "sterk"
    assert rate_level_band(0.5) == "lav"
    assert rate_level_band(3.0) == "nøytral"
    assert rate_level_band(5.5) == "høy"
    assert rate_direction_band(5.0, 3.0) == "stigende"
    assert rate_direction_band(3.0, 5.0) == "fallende"
    assert rate_direction_band(3.1, 3.0) == "flat"


def test_bands_tolerate_missing_values():
    assert inflation_band(None) == "ukjent"
    assert gdp_band(None) == "ukjent"


def test_coarse_sector_hides_revealing_industries():
    assert coarse_sector("Technology", "Consumer Electronics") == "Teknologi – hardware"
    assert coarse_sector("Technology", "Software - Application") == "Teknologi – programvare"
    assert coarse_sector("Financial Services", "Banks - Diversified") == "Finans"
    assert coarse_sector("Healthcare", "Drug Manufacturers - General") == "Helse"
    assert coarse_sector(None, None) is None


def test_iconic_list_contains_the_obvious_names():
    for t in ("AAPL", "MSFT", "AMZN", "TSLA", "KO", "NVDA"):
        assert t in ICONIC_TICKERS
    assert len(ICONIC_TICKERS) >= 40
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `uv run pytest backend/tests/test_config.py -q`
Expected: ImportError (no module `backend.config`).

- [ ] **Step 3: Implement the config modules**

```python
# backend/config/targets.py
"""The eight decision dates (spec §1). Only source of truth for dates/H."""
from __future__ import annotations

import datetime as dt
from dataclasses import dataclass


@dataclass(frozen=True)
class Target:
    decision_date: dt.date
    horizon_years: int

    @property
    def t1_nominal(self) -> dt.date:
        d = self.decision_date
        return d.replace(year=d.year + self.horizon_years)


TARGETS: list[Target] = [
    Target(dt.date(1999, 4, 1), 5),
    Target(dt.date(2003, 4, 1), 5),
    Target(dt.date(2007, 4, 2), 5),
    Target(dt.date(2009, 4, 1), 5),
    Target(dt.date(2012, 4, 2), 5),
    Target(dt.date(2016, 4, 1), 5),
    Target(dt.date(2020, 4, 1), 3),
    Target(dt.date(2022, 4, 1), 3),
]


def target_for(decision_date: dt.date) -> Target:
    for t in TARGETS:
        if t.decision_date == decision_date:
            return t
    raise KeyError(f"Ukjent beslutningsdato: {decision_date}")
```

```python
# backend/config/bands.py
"""Qualitative macro bands (04 §5.7). Numbers are stored; only bands are shown."""
from __future__ import annotations

UNKNOWN = "ukjent"

# Thresholds in percent/year.
INFLATION = [(1.5, "lav"), (3.0, "moderat"), (5.0, "forhøyet")]
GDP = [(0.0, "kontraksjon"), (1.5, "svak"), (3.0, "sunn")]
RATE_LEVEL = [(1.5, "lav"), (4.0, "nøytral")]
RATE_FLAT_TOLERANCE = 0.5  # percentage points


def _band(x, table, last):
    if x is None:
        return UNKNOWN
    for upper, label in table:
        if x < upper:
            return label
    return last


def inflation_band(x: float | None) -> str:
    return _band(x, INFLATION, "høy")


def gdp_band(x: float | None) -> str:
    return _band(x, GDP, "sterk")


def rate_level_band(x: float | None) -> str:
    return _band(x, RATE_LEVEL, "høy")


def rate_direction_band(now: float | None, year_ago: float | None) -> str:
    if now is None or year_ago is None:
        return UNKNOWN
    delta = now - year_ago
    if delta > RATE_FLAT_TOLERANCE:
        return "stigende"
    if delta < -RATE_FLAT_TOLERANCE:
        return "fallende"
    return "flat"
```

```python
# backend/config/sectors.py
"""FMP sector/industry -> anonymization-safe coarse sector (03 S2, Q36)."""
from __future__ import annotations

SECTOR_MAP: dict[str, str] = {
    "Basic Materials": "Materialer",
    "Communication Services": "Kommunikasjon",
    "Consumer Cyclical": "Forbruk – syklisk",
    "Consumer Defensive": "Forbruk – defensivt",
    "Energy": "Energi",
    "Financial Services": "Finans",
    "Healthcare": "Helse",
    "Industrials": "Industri",
    "Real Estate": "Eiendom",
    "Technology": "Teknologi",
    "Utilities": "Kraft og forsyning",
}

# Technology is split on hardware/software/semis only; everything finer
# (e.g. "Consumer Electronics") would fingerprint the company.
TECH_OVERRIDES: list[tuple[str, str]] = [
    ("semiconductor", "Teknologi – halvledere"),
    ("software", "Teknologi – programvare"),
    ("information technology services", "Teknologi – tjenester"),
    ("hardware", "Teknologi – hardware"),
    ("electronics", "Teknologi – hardware"),
    ("computer", "Teknologi – hardware"),
    ("communication equipment", "Teknologi – hardware"),
]


def coarse_sector(sector: str | None, industry: str | None) -> str | None:
    if not sector:
        return None
    base = SECTOR_MAP.get(sector)
    if base is None:
        return None
    if sector == "Technology" and industry:
        low = industry.lower()
        for needle, label in TECH_OVERRIDES:
            if needle in low:
                return label
        return "Teknologi – annet"
    return base
```

```python
# backend/config/iconic.py
"""~50 most recognizable S&P 500 names (03 S2.3) — excluded from blind decks."""
ICONIC_TICKERS = frozenset({
    "AAPL", "MSFT", "AMZN", "GOOGL", "GOOG", "META", "TSLA", "NVDA", "NFLX",
    "KO", "PEP", "MCD", "SBUX", "NKE", "DIS", "WMT", "COST", "HD", "TGT",
    "JPM", "BAC", "GS", "V", "MA", "AXP", "BRK.B", "BRK.A",
    "XOM", "CVX", "BA", "GE", "F", "GM", "CAT", "MMM", "IBM", "INTC", "CSCO",
    "ORCL", "AMD", "QCOM", "ADBE", "CRM", "PYPL", "UBER", "ABNB",
    "JNJ", "PFE", "MRK", "UNH", "PG", "CL", "MO", "PM", "T", "VZ", "CMCSA",
    "FB", "YHOO", "EBAY", "AOL", "ENRN", "LEH", "BSC", "GME",
})
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `uv run pytest backend/tests/test_config.py -q`
Expected: 5 passed.

- [ ] **Step 5: Commit**

```bash
git add backend/config backend/tests/test_config.py
git commit -m "feat: config for targets, macro bands, coarse sectors, iconic list"
```

---

### Task 2: Migration for new tables + DB pool fix

**Files:**
- Create: `supabase/migrations/20261015120000_curator_llm_sim.sql`
- Modify: `backend/db.py` (pool kwargs for transaction pooler)
- Create: `backend/migrate.py` (apply migration files idempotently)
- Test: manual checkpoint (DB) — see Step 4.

**Interfaces:**
- Produces tables: `ingest_log`, `sector_coarse_map`, `alpha_table`, `period_benchmark`, `company_aliases`, `leak_checks`, `sim_runs`, `sim_plays`; columns `narratives.status/attempts`, `macro_context.cpi`; unique index `uq_batches_date_seed`.
- Produces: `backend.db.pool()` works against `SUPABASE_DB_URL` on port 6543 when `KAP_DB_PORT=6543` is set.

- [ ] **Step 1: Write the migration**

```sql
-- supabase/migrations/20261015120000_curator_llm_sim.sql
-- Spec: docs/superpowers/specs/2026-10-15-cards-leakcheck-simulation-design.md §6
-- All new tables are service-role-only (no anon/authenticated policies), 02 §10.

create table if not exists ingest_log (
  company_id bigint not null references companies(id),
  stage      text   not null,            -- profile|financials|prices
  status     text   not null check (status in ('ok','error','skipped')),
  detail     jsonb  default '{}'::jsonb,
  updated_at timestamptz default now(),
  primary key (company_id, stage)
);

create table if not exists sector_coarse_map (
  sector   text not null,
  industry text not null default '',
  coarse   text not null,
  primary key (sector, industry)
);

create table if not exists period_benchmark (
  decision_date date not null,
  horizon_years int  not null,
  t0 date not null, t1 date not null,
  r_m_cum numeric not null, r_m numeric not null,
  r_f_cum numeric not null, r_f numeric not null,
  alpha_cash numeric not null,
  created_at timestamptz default now(),
  primary key (decision_date, horizon_years)
);

create table if not exists alpha_table (
  company_id    bigint not null references companies(id),
  decision_date date   not null,
  horizon_years int    not null,
  t0 date, t1 date,
  price_t0 numeric, price_t1 numeric,
  ret_cum numeric, ret_ann numeric, alpha_ann numeric,
  mktcap_t0 numeric,
  event text not null default 'none' check (event in ('none','acquired','bankruptcy')),
  coverage_ok boolean not null default false,
  coverage jsonb default '{}'::jsonb,
  updated_at timestamptz default now(),
  primary key (company_id, decision_date, horizon_years)
);
create index if not exists ix_alpha_date on alpha_table (decision_date, horizon_years);

alter table macro_context add column if not exists cpi numeric;

alter table narratives add column if not exists status text not null default 'pending'
  check (status in ('pending','passed','manual_review'));
alter table narratives add column if not exists attempts int not null default 0;

create table if not exists company_aliases (
  company_id bigint not null references companies(id),
  alias      text   not null,
  source     text   not null default 'llm',
  primary key (company_id, alias)
);

create table if not exists leak_checks (
  id           bigint generated always as identity primary key,
  narrative_id bigint references narratives(id) on delete cascade,
  target       text not null,              -- 'narrative'|'macro'|'intro'
  target_key   text,                       -- e.g. macro date or decision_date
  attempt      int  not null,
  "check"      text not null check ("check" in ('regex','company','epoch')),
  passed       boolean not null,
  verdict      jsonb default '{}'::jsonb,
  model        text,
  created_at   timestamptz default now()
);

create unique index if not exists uq_batches_date_seed
  on game_batches (decision_date, seed);

create table if not exists sim_runs (
  id         bigint generated always as identity primary key,
  model      text not null,
  params     jsonb default '{}'::jsonb,
  created_at timestamptz default now()
);

create table if not exists sim_plays (
  run_id   bigint not null references sim_runs(id) on delete cascade,
  batch_id bigint not null references game_batches(id) on delete cascade,
  persona  text   not null,
  rep      int    not null,
  choices  jsonb  not null,
  guesses  jsonb,
  score    numeric,
  hits     jsonb,
  primary key (run_id, batch_id, persona, rep)
);
```

- [ ] **Step 2: Add the migration runner and pool fix**

```python
# backend/migrate.py
"""Apply supabase/migrations/*.sql in order, idempotently.

Tracks applied versions in `kap_migrations` (own table; we don't assume the
Supabase CLI's schema_migrations is present on the hosted DB).

Run:  uv run python -m backend.migrate
"""
from __future__ import annotations

import pathlib

from backend.db import pool

MIGRATIONS = pathlib.Path(__file__).resolve().parent.parent / "supabase" / "migrations"


def apply_all(conn) -> list[str]:
    conn.execute(
        "create table if not exists kap_migrations (version text primary key, "
        "applied_at timestamptz default now())"
    )
    done = {r[0] for r in conn.execute("select version from kap_migrations")}
    applied = []
    for path in sorted(MIGRATIONS.glob("*.sql")):
        version = path.name.split("_", 1)[0]
        if version in done:
            continue
        # The three July migrations are already live; mark them without re-running.
        if version < "20261015":
            conn.execute("insert into kap_migrations (version) values (%s)", (version,))
            continue
        conn.execute(path.read_text())
        conn.execute("insert into kap_migrations (version) values (%s)", (version,))
        applied.append(path.name)
    conn.commit()
    return applied


if __name__ == "__main__":
    with pool().connection() as conn:
        print("applied:", apply_all(conn))
    pool().close()
```

Modify `backend/db.py` `pool()`:

```python
@lru_cache
def pool() -> ConnectionPool:
    url = os.environ.get("SUPABASE_DB_URL")
    if not url:
        raise RuntimeError("SUPABASE_DB_URL mangler (sett den i .env)")
    kwargs: dict = {}
    port = os.environ.get("KAP_DB_PORT")
    if port:
        # Transaction pooler (6543) = PgBouncer transaction mode: no
        # server-side prepared statements.
        url = url.replace(":5432/", f":{port}/")
        if port == "6543":
            kwargs["prepare_threshold"] = None
    return ConnectionPool(url, min_size=0, max_size=4, open=True, kwargs=kwargs)
```

Add `KAP_DB_PORT=6543` to `.env` (not committed) and document it in `backend/db.py`'s docstring.

- [ ] **Step 3: Apply the migration**

Run: `uv run python -m backend.migrate`
Expected: `applied: ['20261015120000_curator_llm_sim.sql']`. Re-run → `applied: []`.

- [ ] **Step 4: Verify the checkpoint**

Run:
```bash
uv run python -c "
from backend.db import pool
with pool().connection() as c:
    print(c.execute(\"select count(*) from information_schema.tables where table_schema='public' and table_name in ('ingest_log','alpha_table','period_benchmark','company_aliases','leak_checks','sim_runs','sim_plays','sector_coarse_map')\").fetchone())
    print(c.execute(\"select column_name from information_schema.columns where table_name='narratives' and column_name in ('status','attempts')\").fetchall())
"
```
Expected: `(8,)` and both columns listed.

- [ ] **Step 5: Commit**

```bash
git add supabase/migrations/20261015120000_curator_llm_sim.sql backend/migrate.py backend/db.py
git commit -m "feat: migration for alpha/benchmark/aliases/leak/sim tables + pooler port"
```

---

### Task 3: Rebuild the universe and verify membership

**Files:**
- Modify: none (uses `backend/pipeline/build_universe.py`)
- Test: `backend/tests/test_universe_checkpoint.py` (env-gated)

**Interfaces:**
- Consumes: `backend.pipeline.persist_universe.universe(conn, on) -> set[int]`.

- [ ] **Step 1: Write the env-gated checkpoint test**

```python
# backend/tests/test_universe_checkpoint.py
"""Checkpoint (a): index_constituents is populated for every target date."""
import os

import pytest
from dotenv import load_dotenv

load_dotenv()
pytestmark = pytest.mark.skipif(
    not os.environ.get("SUPABASE_DB_URL"), reason="DB not configured"
)

from backend.config.targets import TARGETS
from backend.db import pool
from backend.pipeline.persist_universe import universe


def test_every_target_date_has_a_full_index():
    with pool().connection() as conn:
        for t in TARGETS:
            n = len(universe(conn, t.decision_date))
            assert 440 <= n <= 520, (t.decision_date, n)
```

- [ ] **Step 2: Run it to see it fail (table empty)**

Run: `uv run pytest backend/tests/test_universe_checkpoint.py -q`
Expected: FAIL with `(datetime.date(1999, 4, 1), 0)`.

- [ ] **Step 3: Rebuild the universe**

Run: `uv run python -m backend.pipeline.build_universe`
Expected: `OK: {'companies': ~1700, 'constituents': ~2000+, 'anomalies': N}`.

- [ ] **Step 4: Run the checkpoint again**

Run: `uv run pytest backend/tests/test_universe_checkpoint.py -q`
Expected: PASS. If a date is below 440, print `universe` sizes for the eight dates and investigate the change-log before continuing (do not loosen the bounds).

- [ ] **Step 5: Commit**

```bash
git add backend/tests/test_universe_checkpoint.py
git commit -m "test: universe checkpoint for the eight target dates"
```

---

### Task 4: Profiles stage (S2)

**Files:**
- Create: `backend/pipeline/profiles.py`
- Test: `backend/tests/test_profiles.py`

**Interfaces:**
- Produces: `profile_row(p: dict) -> dict` with keys `sector, industry, country, currency, is_active`.
- Produces: `union_universe(conn) -> dict[int, str]` (company_id → ticker for all companies that are members on at least one target date).
- Produces: `ingest_profiles(client, conn, only: set[int]|None=None) -> dict` counts; writes `companies.sector/industry/country/currency/sector_coarse/iconic` and `ingest_log(stage='profile')`.

- [ ] **Step 1: Write the failing tests**

```python
# backend/tests/test_profiles.py
from backend.pipeline.profiles import profile_row, apply_profile


def test_profile_row_extracts_the_four_fields():
    p = {"sector": "Industrials", "industry": "Conglomerates", "country": "US",
         "currency": "USD", "isActivelyTrading": True}
    assert profile_row(p) == {
        "sector": "Industrials", "industry": "Conglomerates",
        "country": "US", "currency": "USD", "is_active": True,
    }


def test_apply_profile_derives_coarse_sector_and_iconic():
    row = profile_row({"sector": "Technology", "industry": "Consumer Electronics",
                       "country": "US", "currency": "USD"})
    out = apply_profile("AAPL", row)
    assert out["sector_coarse"] == "Teknologi – hardware"
    assert out["iconic"] is True
    out2 = apply_profile("HON", profile_row({"sector": "Industrials", "industry": "x",
                                             "country": "US", "currency": "USD"}))
    assert out2["iconic"] is False and out2["sector_coarse"] == "Industri"
```

- [ ] **Step 2: Run to verify failure**

Run: `uv run pytest backend/tests/test_profiles.py -q` → ImportError.

- [ ] **Step 3: Implement**

```python
# backend/pipeline/profiles.py
"""S2 — entities: FMP profile -> companies.sector/industry/country/currency,
plus derived sector_coarse (config/sectors) and iconic (config/iconic)."""
from __future__ import annotations

import logging

from psycopg.types.json import Jsonb

from backend.config.iconic import ICONIC_TICKERS
from backend.config.sectors import coarse_sector
from backend.config.targets import TARGETS
from backend.pipeline.persist_universe import universe

logger = logging.getLogger("kap.profiles")


def profile_row(p: dict) -> dict:
    return {
        "sector": p.get("sector"),
        "industry": p.get("industry"),
        "country": p.get("country"),
        "currency": p.get("currency"),
        "is_active": bool(p.get("isActivelyTrading", True)),
    }


def apply_profile(ticker: str, row: dict) -> dict:
    return {
        **row,
        "sector_coarse": coarse_sector(row["sector"], row["industry"]),
        "iconic": ticker.upper() in ICONIC_TICKERS,
    }


def union_universe(conn) -> dict[int, str]:
    ids: set[int] = set()
    for t in TARGETS:
        ids |= universe(conn, t.decision_date)
    if not ids:
        return {}
    rows = conn.execute(
        "select id, ticker from companies where id = any(%s)", (list(ids),)
    ).fetchall()
    return {i: t for i, t in rows}


def log(conn, company_id: int, stage: str, status: str, detail: dict) -> None:
    conn.execute(
        """insert into ingest_log (company_id, stage, status, detail, updated_at)
           values (%s,%s,%s,%s,now())
           on conflict (company_id, stage) do update
             set status=excluded.status, detail=excluded.detail, updated_at=now()""",
        (company_id, stage, status, Jsonb(detail)),
    )


def done(conn, stage: str) -> set[int]:
    return {
        r[0] for r in conn.execute(
            "select company_id from ingest_log where stage=%s and status='ok'", (stage,)
        )
    }


def ingest_profiles(client, conn, only: set[int] | None = None) -> dict:
    targets = union_universe(conn)
    skip = done(conn, "profile")
    counts = {"ok": 0, "error": 0, "skipped": len(skip), "empty": 0}
    for cid, ticker in sorted(targets.items()):
        if cid in skip or (only is not None and cid not in only):
            continue
        try:
            resp = client.get("profile", symbol=ticker)
            if not resp:
                counts["empty"] += 1
                log(conn, cid, "profile", "error", {"reason": "empty_profile"})
                conn.commit()
                continue
            row = apply_profile(ticker, profile_row(resp[0]))
            conn.execute(
                """update companies set sector=%s, industry=%s, country=%s,
                   currency=%s, sector_coarse=%s, iconic=%s where id=%s""",
                (row["sector"], row["industry"], row["country"], row["currency"],
                 row["sector_coarse"], row["iconic"], cid),
            )
            log(conn, cid, "profile", "ok", {"is_active": row["is_active"]})
            counts["ok"] += 1
        except Exception as e:  # noqa: BLE001 — logged, never silent
            logger.warning("profile %s failed: %s", ticker, e)
            log(conn, cid, "profile", "error", {"reason": str(e)[:300]})
            counts["error"] += 1
        conn.commit()
    return counts
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest backend/tests/test_profiles.py -q` → 2 passed.

- [ ] **Step 5: Commit**

```bash
git add backend/pipeline/profiles.py backend/tests/test_profiles.py
git commit -m "feat: S2 profiles stage with coarse sector and iconic flags"
```

---

### Task 5: Financials — annual + quarterly, FY-anchored point-in-time query

**Files:**
- Modify: `backend/pipeline/financials.py`
- Test: `backend/tests/test_financials.py` (append tests)

**Interfaces:**
- Changes: `merge_period_row(inc, bal, km, rat)` sets `period_type` from `inc["period"]` (`FY`→`annual`, else `quarter`).
- Changes: `fetch_financials(client, symbol, limit=40)` fetches both periods and returns merged rows for both.
- Produces: `fundamentals_asof(conn, company_id, D) -> dict | None` with keys `fy` (latest FY row dict incl. `shares_out_dil`), `prior_fy` (list of up to 3 older FY rows, newest first), `is_fy_latest: bool`.
- Produces (pure): `pick_fy_asof(rows: list[dict], D) -> dict | None` used by the DB function; `rows` are dicts with `period_type, period_date, filing_date, ...`.

- [ ] **Step 1: Write the failing tests**

```python
# append to backend/tests/test_financials.py
import datetime as dt

from backend.pipeline.financials import merge_period_row, pick_fy_asof


def test_merge_marks_fy_rows_annual():
    inc = {"date": "2008-12-31", "period": "FY", "filingDate": "2009-02-20",
           "revenue": 10, "netIncome": 1, "epsDiluted": 1.0,
           "weightedAverageShsOutDil": 100}
    assert merge_period_row(inc, None, None, None)["period_type"] == "annual"
    inc["period"] = "Q3"
    assert merge_period_row(inc, None, None, None)["period_type"] == "quarter"


def _row(ptype, pdate, fdate, eps=1.0, rev=100):
    return {"period_type": ptype, "period_date": dt.date.fromisoformat(pdate),
            "filing_date": dt.date.fromisoformat(fdate), "eps": eps,
            "revenue": rev, "extra": {"shares_out_dil": 1000}}


def test_pick_fy_asof_uses_only_filed_rows_and_flags_interims():
    rows = [
        _row("annual", "2008-12-31", "2009-02-20"),
        _row("annual", "2007-12-31", "2008-02-22"),
        _row("annual", "2006-12-31", "2007-02-23"),
        _row("annual", "2005-12-31", "2006-02-24"),
        _row("quarter", "2009-03-31", "2009-04-28"),  # filed after D
    ]
    out = pick_fy_asof(rows, dt.date(2009, 4, 1))
    assert out["fy"]["period_date"] == dt.date(2008, 12, 31)
    assert [r["period_date"].year for r in out["prior_fy"]] == [2007, 2006, 2005]
    assert out["is_fy_latest"] is True
    # A Q1 filed before D makes the FY stale -> not eligible (04 §2.1)
    rows.append(_row("quarter", "2009-03-31", "2009-03-30"))
    assert pick_fy_asof(rows, dt.date(2009, 4, 1))["is_fy_latest"] is False


def test_pick_fy_asof_none_without_fy():
    assert pick_fy_asof([_row("quarter", "2009-03-31", "2009-04-28")],
                        dt.date(2009, 6, 1)) is None
```

- [ ] **Step 2: Run to verify failure**

Run: `uv run pytest backend/tests/test_financials.py -q` → ImportError on `pick_fy_asof` / assertion on `period_type`.

- [ ] **Step 3: Implement**

In `merge_period_row` replace `"period_type": "quarter"` with:
```python
        "period_type": "annual" if (inc.get("period") == "FY") else "quarter",
```

Replace `fetch_financials`:
```python
def _fetch_period(client, symbol: str, period: str, limit: int) -> list[dict]:
    inc = client.get("income-statement", symbol=symbol, period=period, limit=limit)
    bal = client.get("balance-sheet-statement", symbol=symbol, period=period, limit=limit)
    km = client.get("key-metrics", symbol=symbol, period=period, limit=limit)
    rat = client.get("ratios", symbol=symbol, period=period, limit=limit)
    bal_i, km_i, rat_i = index_by_period(bal), index_by_period(km), index_by_period(rat)
    out: list[dict] = []
    for r in inc if isinstance(inc, list) else []:
        key = (str(r.get("fiscalYear")), r.get("period"))
        merged = merge_period_row(r, bal_i.get(key), km_i.get(key), rat_i.get(key))
        if merged["filing_date"] is None or merged["period_date"] is None:
            continue
        out.append(merged)
    return out


def fetch_financials(client, symbol: str, limit: int = 40) -> list[dict]:
    """Annual + quarterly statements merged across the four endpoints.
    8 FMP calls per symbol."""
    return _fetch_period(client, symbol, "annual", limit) + _fetch_period(
        client, symbol, "quarter", limit
    )
```

Add after `financials_asof`:
```python
def pick_fy_asof(rows: list[dict], decision_date) -> dict | None:
    """FY-anchored point-in-time pick (04 §2.1 / 02 §6.2).

    Among rows with filing_date <= D: the newest annual row is `fy`, the next
    three older annual rows are `prior_fy`, and `is_fy_latest` is False when
    a quarterly row with period_date > fy.period_date was already filed by D
    (an interim exists -> FY numbers are stale -> not eligible in MVP)."""
    visible = [r for r in rows if r["filing_date"] <= decision_date]
    annual = sorted(
        (r for r in visible if r["period_type"] == "annual"),
        key=lambda r: (r["period_date"], r["filing_date"]),
        reverse=True,
    )
    if not annual:
        return None
    # Dedupe restatements: newest filing per period_date wins (already sorted).
    seen: set = set()
    uniq: list[dict] = []
    for r in annual:
        if r["period_date"] in seen:
            continue
        seen.add(r["period_date"])
        uniq.append(r)
    fy, prior = uniq[0], uniq[1:4]
    interim = any(
        r["period_type"] == "quarter" and r["period_date"] > fy["period_date"]
        for r in visible
    )
    return {"fy": fy, "prior_fy": prior, "is_fy_latest": not interim}


_COLS = [
    "period_type", "period_date", "filing_date", "revenue", "net_income", "eps",
    "debt_to_equity", "gross_margin", "operating_margin", "net_margin", "roic",
    "extra",
]


def fundamentals_asof(conn, company_id: int, decision_date) -> dict | None:
    rows = conn.execute(
        f"select {', '.join(_COLS)} from financials where company_id=%s "
        "and filing_date <= %s",
        (company_id, decision_date),
    ).fetchall()
    dicts = [dict(zip(_COLS, r)) for r in rows]
    for d in dicts:
        d["shares_out_dil"] = (d.get("extra") or {}).get("shares_out_dil")
    return pick_fy_asof(dicts, decision_date)
```

- [ ] **Step 4: Run all tests**

Run: `uv run pytest backend/tests -q -k "financials or config or profiles"` → all pass (existing merge tests still pass; the quarterly default is unchanged for `period="Q1"`).

- [ ] **Step 5: Commit**

```bash
git add backend/pipeline/financials.py backend/tests/test_financials.py
git commit -m "feat: annual+quarterly financials and FY-anchored point-in-time pick"
```

---

### Task 6: Prices — windows, monthly storage, horizon outcome in memory

**Files:**
- Create: `backend/curator/__init__.py` (empty)
- Create: `backend/curator/alpha.py`
- Modify: `backend/pipeline/prices.py`
- Test: `backend/tests/test_alpha.py`, `backend/tests/test_prices.py` (append)

**Interfaces:**
- Produces (pure, `alpha.py`): `Series = list[tuple[date, float]]` sorted ascending.
  - `first_on_or_after(series, d) -> tuple[date, float] | None`
  - `last_on_or_before(series, d) -> tuple[date, float] | None`
  - `horizon_outcome(series, spy: Series, decision_date, t1_nominal, delisted_date=None) -> dict` with keys `t0, t1, price_t0, price_t1, ret_cum, event, coverage_ok, coverage` (`coverage` dict from the gap check). Rules (spec §3): series ends ≥ 10 trading days before `t1_nominal` → event; last price < 5 % of price_t0 → `bankruptcy` (`ret_cum=-1`), else `acquired` and proceeds reinvested in SPY from the last date to `t1`.
- Produces (pure, `prices.py`): `windows_for(member_dates: list[Target], delisted_date) -> tuple[date, date] | None` (union [t0, t1_nominal] over targets, capped at delisted_date); `monthly(rows: Series, keep: set[date]) -> Series` (last trading day per month + kept dates).
- Changes: `store_prices(conn, company_id, series: Series) -> int` takes `(date, float)` tuples (no `delisted_date` truncation inside; callers truncate).
- Removes: DB-backed `coverage_ok(conn, ...)`; replaced by `coverage(dates: list[date], start, end, max_gap_days=10) -> tuple[bool, dict]` (pure, same return shape as before).

- [ ] **Step 1: Write the failing tests**

```python
# backend/tests/test_alpha.py
import datetime as dt

from backend.curator.alpha import horizon_outcome


def _series(start: str, days: int, step: float = 0.0, start_px: float = 100.0):
    d = dt.date.fromisoformat(start)
    out, px = [], start_px
    while len(out) < days:
        if d.weekday() < 5:
            out.append((d, px))
            px += step
        d += dt.timedelta(days=1)
    return out


SPY = _series("2008-12-01", 1400, step=0.05)


def test_outcome_plain_return():
    s = _series("2008-12-01", 1400, step=0.1)  # rises 0.1/day
    out = horizon_outcome(s, SPY, dt.date(2009, 4, 1), dt.date(2014, 4, 1))
    assert out["t0"] == dt.date(2009, 4, 2)  # first trading day AFTER D
    assert out["t1"] <= dt.date(2014, 4, 1)
    assert out["event"] == "none"
    assert out["coverage_ok"] is True
    assert abs(out["ret_cum"] - (out["price_t1"] / out["price_t0"] - 1)) < 1e-12


def test_outcome_bankruptcy_when_series_dies_near_zero():
    s = _series("2008-12-01", 300, step=-0.3)  # 100 -> ~10
    s = s + [(s[-1][0] + dt.timedelta(days=1), 0.5)]
    out = horizon_outcome(s, SPY, dt.date(2009, 4, 1), dt.date(2014, 4, 1),
                          delisted_date=s[-1][0])
    assert out["event"] == "bankruptcy"
    assert out["ret_cum"] == -1.0
    assert out["coverage_ok"] is True  # a finished story is full coverage


def test_outcome_acquired_reinvests_in_spy():
    s = _series("2008-12-01", 300, step=0.2)  # ends ~2010-01 at ~160
    out = horizon_outcome(s, SPY, dt.date(2009, 4, 1), dt.date(2014, 4, 1),
                          delisted_date=s[-1][0])
    assert out["event"] == "acquired"
    last_date, last_px = s[-1]
    spy_then = next(p for d, p in SPY if d >= last_date)
    spy_t1 = [p for d, p in SPY if d <= out["t1"]][-1]
    expected = (last_px / out["price_t0"]) * (spy_t1 / spy_then) - 1
    assert abs(out["ret_cum"] - expected) < 1e-9


def test_outcome_gap_fails_coverage():
    s = _series("2008-12-01", 1400, step=0.1)
    s = [r for r in s if not (dt.date(2011, 1, 1) <= r[0] <= dt.date(2011, 2, 15))]
    out = horizon_outcome(s, SPY, dt.date(2009, 4, 1), dt.date(2014, 4, 1))
    assert out["coverage_ok"] is False
    assert out["event"] == "none"
```

```python
# append to backend/tests/test_prices.py
from backend.config.targets import Target
from backend.pipeline.prices import coverage, monthly, windows_for


def test_windows_union_and_delisting_cap():
    ts = [Target(dt.date(2007, 4, 2), 5), Target(dt.date(2012, 4, 2), 5)]
    assert windows_for(ts, None) == (dt.date(2007, 4, 2), dt.date(2017, 4, 2))
    assert windows_for(ts, dt.date(2010, 6, 1)) == (dt.date(2007, 4, 2), dt.date(2010, 6, 1))
    assert windows_for(ts, dt.date(2007, 1, 1)) is None


def test_monthly_keeps_last_trading_day_and_pinned_dates():
    rows = [(dt.date(2016, 5, d), float(d)) for d in (2, 3, 31)] + [
        (dt.date(2016, 6, 1), 1.0), (dt.date(2016, 6, 30), 30.0)]
    out = monthly(rows, keep={dt.date(2016, 5, 3)})
    assert out == [(dt.date(2016, 5, 3), 3.0), (dt.date(2016, 5, 31), 31.0),
                   (dt.date(2016, 6, 30), 30.0)]


def test_coverage_is_pure():
    ok, info = coverage([dt.date(2016, 5, 2), dt.date(2016, 5, 3)],
                        dt.date(2016, 5, 2), dt.date(2016, 5, 3))
    assert ok and info["rows"] == 2
    ok, info = coverage([], dt.date(2016, 5, 2), dt.date(2016, 5, 3))
    assert not ok and info["reason"] == "no_series"
```

- [ ] **Step 2: Run to verify failure**

Run: `uv run pytest backend/tests/test_alpha.py backend/tests/test_prices.py -q` → ImportErrors.

- [ ] **Step 3: Implement `alpha.py`**

```python
# backend/curator/alpha.py
"""Pure horizon math over in-memory daily series (spec §3, 01 §2/§6, 04 §5.3)."""
from __future__ import annotations

import bisect
import datetime as dt

Series = list[tuple[dt.date, float]]

BANKRUPTCY_FRACTION = 0.05   # last price < 5 % of price_t0 -> wiped out
EVENT_GAP_TRADING_DAYS = 10  # series ending this early before t1 = an event


def first_on_or_after(series: Series, d: dt.date):
    dates = [x[0] for x in series]
    i = bisect.bisect_left(dates, d)
    return series[i] if i < len(series) else None


def last_on_or_before(series: Series, d: dt.date):
    dates = [x[0] for x in series]
    i = bisect.bisect_right(dates, d) - 1
    return series[i] if i >= 0 else None


def _weekdays_between(a: dt.date, b: dt.date) -> int:
    n, d = 0, a + dt.timedelta(days=1)
    while d < b:
        if d.weekday() < 5:
            n += 1
        d += dt.timedelta(days=1)
    return n


def _max_gap(dates: list[dt.date]) -> int:
    return max((_weekdays_between(a, b) for a, b in zip(dates, dates[1:])), default=0)


def horizon_outcome(
    series: Series,
    spy: Series,
    decision_date: dt.date,
    t1_nominal: dt.date,
    delisted_date: dt.date | None = None,
) -> dict:
    """Total return over the horizon with event handling.

    t0 = first trading day strictly after decision_date (01 §2).
    t1 = last trading day <= t1_nominal in the *benchmark* calendar.
    If the stock's series ends >= 10 trading days before t1: bankruptcy when
    the last price is < 5 % of price_t0 (ret = -100 %), else acquisition
    with proceeds reinvested in SPY from the last stock date to t1 (01 §6-2).
    """
    start = first_on_or_after(series, decision_date + dt.timedelta(days=1))
    spy_t1 = last_on_or_before(spy, t1_nominal)
    if start is None or spy_t1 is None:
        return {"t0": None, "t1": None, "price_t0": None, "price_t1": None,
                "ret_cum": None, "event": "none", "coverage_ok": False,
                "coverage": {"reason": "no_series", "rows": 0}}
    t0, p0 = start
    t1 = spy_t1[0]
    window = [x for x in series if t0 <= x[0] <= t1]
    dates = [x[0] for x in window]
    last_date, last_px = window[-1]
    tail_gap = _weekdays_between(last_date, t1)
    gap = _max_gap(dates)
    lead_gap = 0  # t0 is by construction the first row

    event = "none"
    ret_cum: float
    price_t1: float
    if tail_gap >= EVENT_GAP_TRADING_DAYS and (
        delisted_date is not None or tail_gap >= EVENT_GAP_TRADING_DAYS
    ):
        if last_px < BANKRUPTCY_FRACTION * p0:
            event, ret_cum, price_t1 = "bankruptcy", -1.0, 0.0
        else:
            spy_then = first_on_or_after(spy, last_date)
            event = "acquired"
            price_t1 = last_px
            ret_cum = (last_px / p0) * (spy_t1[1] / spy_then[1]) - 1.0
        coverage_ok = gap <= EVENT_GAP_TRADING_DAYS
    else:
        price_t1 = last_px
        ret_cum = last_px / p0 - 1.0
        coverage_ok = gap <= EVENT_GAP_TRADING_DAYS and tail_gap < EVENT_GAP_TRADING_DAYS

    return {
        "t0": t0, "t1": t1, "price_t0": p0, "price_t1": price_t1,
        "ret_cum": ret_cum, "event": event, "coverage_ok": coverage_ok,
        "coverage": {"rows": len(window), "max_gap": gap, "lead_gap": lead_gap,
                     "tail_gap": tail_gap, "first": t0.isoformat(),
                     "last": last_date.isoformat()},
    }
```

Note the bankruptcy/acquired branch triggers on a long tail gap regardless of `delisted_date`; the parameter is kept for logging symmetry with callers and for the obvious future refinement.

- [ ] **Step 4: Implement the `prices.py` changes**

Replace `store_prices` and `coverage_ok` with:

```python
def windows_for(targets, delisted_date: dt.date | None) -> tuple[dt.date, dt.date] | None:
    """Union [decision_date, t1_nominal] over the targets a company is a
    member on, capped at delisting. None when nothing to fetch."""
    if not targets:
        return None
    start = min(t.decision_date for t in targets)
    end = max(t.t1_nominal for t in targets)
    if delisted_date is not None:
        end = min(end, delisted_date)
    return (start, end) if end > start else None


def to_series(rows: list[dict]) -> list[tuple[dt.date, float]]:
    out = [(_date(r["date"]), float(r["adjClose"])) for r in rows if r.get("adjClose") is not None]
    out.sort()
    return out


def monthly(series, keep: set[dt.date] | None = None):
    """Last trading day per calendar month, plus any pinned dates (t0/t1)."""
    keep = keep or set()
    out, by_month = [], {}
    for d, p in series:
        by_month[(d.year, d.month)] = (d, p)
    pinned = {d: p for d, p in series if d in keep}
    merged = {**pinned, **{d: p for d, p in by_month.values()}}
    return sorted(merged.items())


def coverage(dates: list[dt.date], start: dt.date, end: dt.date,
             max_gap_days: int = 10) -> tuple[bool, dict]:
    if not dates:
        return False, {"reason": "no_series", "rows": 0}
    gap = max_gap_trading_days(dates)
    first, last = dates[0], dates[-1]
    lead = max_gap_trading_days([start, first]) if first > start else 0
    tail = max_gap_trading_days([last, end]) if last < end else 0
    ok = gap <= max_gap_days and lead <= max_gap_days and tail <= max_gap_days
    return ok, {"rows": len(dates), "max_gap": gap, "lead_gap": lead,
                "tail_gap": tail, "first": first.isoformat(), "last": last.isoformat()}


def store_prices(conn, company_id: int, series) -> int:
    """Upsert (date, adj_close) tuples. Callers pass the monthly series."""
    with conn.cursor() as cur:
        cur.executemany(
            """insert into prices (company_id, date, adj_close) values (%s,%s,%s)
               on conflict (company_id, date) do update set adj_close=excluded.adj_close""",
            [(company_id, d, p) for d, p in series],
        )
    conn.commit()
    return len(series)
```

Delete the old `coverage_ok` and update `test_cp33_checkpoint.py` to import `coverage` and call `store_prices(conn, cid, monthly(to_series(rows)))` (the checkpoint keeps its meaning: coverage for a covered name passes, delisted-with-no-series fails, now via the pure function on the fetched series).

- [ ] **Step 5: Run tests**

Run: `uv run pytest backend/tests -q` → all non-gated tests pass.

- [ ] **Step 6: Commit**

```bash
git add backend/curator backend/pipeline/prices.py backend/tests/test_alpha.py backend/tests/test_prices.py backend/tests/test_cp33_checkpoint.py
git commit -m "feat: horizon outcome math, price windows and monthly storage"
```

---

### Task 7: Benchmark + risk-free (S5) and macro (S6)

**Files:**
- Create: `backend/pipeline/benchmark.py`
- Create: `backend/pipeline/macro.py`
- Test: `backend/tests/test_benchmark.py`, `backend/tests/test_macro.py`

**Interfaces:**
- `benchmark.py`: `fetch_spy(client, start, end) -> Series`; `store_index_prices(conn, series, index_code="SP500TR_SPY") -> int` (stores **daily**, SPY only ≈ 8k rows); `load_spy(conn) -> Series`; `fetch_risk_free(client, start, end) -> list[tuple[date, float]]` (`month3`, percent/yr); `store_risk_free(conn, rows) -> int`; pure `compound_risk_free(rates, t0, t1) -> float` (forward-fill, factor `(1+r/100)**(1/252)-1` per weekday in `(t0, t1]`); `freeze_period(conn, target) -> dict` writes `period_benchmark` and returns `{t0, t1, r_m_cum, r_m, r_f_cum, r_f, alpha_cash}` using `scoring.annualize`.
- `macro.py`: pure `monthly_macro(treasury: list[(date, float)], inflation: list[(date, float)], gdp: list[(date, float)], cpi: list[(date, float)], months: list[date]) -> list[dict]` with keys `date, rate_level, rate_direction, inflation, gdp_growth, cpi` where `rate_level/direction` are the **English** DB enum values (`low/neutral/high`, `rising/flat/falling`) mapped from the Norwegian band functions; `store_macro(conn, rows) -> int`; `ingest_macro(client, conn) -> int` for every month from 1998-01 to 2025-06; `macro_for(conn, decision_date) -> dict | None` (row for the month of D).

- [ ] **Step 1: Write the failing tests**

```python
# backend/tests/test_benchmark.py
import datetime as dt

from backend.pipeline.benchmark import compound_risk_free, cumulative_return


def test_cumulative_return():
    assert abs(cumulative_return(100.0, 160.0) - 0.6) < 1e-12


def test_constant_rate_compounds_to_about_rate():
    t0, t1 = dt.date(2014, 6, 2), dt.date(2015, 6, 2)
    rates = [(dt.date(2014, 1, 2), 2.0)]  # 2 %/yr, forward-filled
    R = compound_risk_free(rates, t0, t1)
    assert abs(R - 0.02) < 0.0015  # ~261 weekdays vs 252 -> small drift


def test_rate_change_is_forward_filled():
    t0, t1 = dt.date(2014, 1, 1), dt.date(2014, 12, 31)
    flat = compound_risk_free([(dt.date(2013, 1, 1), 4.0)], t0, t1)
    stepped = compound_risk_free([(dt.date(2013, 1, 1), 4.0), (dt.date(2014, 7, 1), 0.0)], t0, t1)
    assert 0.0 < stepped < flat
```

```python
# backend/tests/test_macro.py
import datetime as dt

from backend.pipeline.macro import monthly_macro


def test_monthly_macro_bands_and_direction():
    months = [dt.date(2009, 4, 1)]
    treasury = [(dt.date(2008, 4, 1), 1.3), (dt.date(2009, 3, 31), 0.2)]
    inflation = [(dt.date(2009, 3, 1), -0.4)]
    gdp = [(dt.date(2009, 1, 1), -3.3)]
    cpi = [(dt.date(2009, 3, 1), 212.7)]
    [row] = monthly_macro(treasury, inflation, gdp, cpi, months)
    assert row["date"] == dt.date(2009, 4, 1)
    assert row["rate_level"] == "low"
    assert row["rate_direction"] == "falling"
    assert row["inflation"] == -0.4 and row["gdp_growth"] == -3.3
    assert row["cpi"] == 212.7


def test_monthly_macro_missing_series_gives_none_not_crash():
    [row] = monthly_macro([], [], [], [], [dt.date(1999, 4, 1)])
    assert row["rate_level"] is None and row["inflation"] is None
```

- [ ] **Step 2: Run to verify failure** → ImportErrors.

- [ ] **Step 3: Implement `benchmark.py`**

```python
# backend/pipeline/benchmark.py
"""S5 — SPY total return as benchmark, 3M T-bill as risk-free (CP 3.4 design)."""
from __future__ import annotations

import bisect
import datetime as dt

from backend.curator.alpha import Series, first_on_or_after, last_on_or_before
from backend.scoring import annualize

INDEX_CODE = "SP500TR_SPY"


def _d(v: str) -> dt.date:
    return dt.date.fromisoformat(v)


def fetch_spy(client, start: dt.date, end: dt.date) -> Series:
    rows = client.get("historical-price-eod/dividend-adjusted", symbol="SPY",
                      **{"from": start.isoformat(), "to": end.isoformat()})
    out = [(_d(r["date"]), float(r["adjClose"])) for r in rows if r.get("adjClose") is not None]
    out.sort()
    return out


def store_index_prices(conn, series: Series, index_code: str = INDEX_CODE) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into index_prices (index_code, date, tr_close) values (%s,%s,%s)
               on conflict (index_code, date) do update set tr_close=excluded.tr_close""",
            [(index_code, d, p) for d, p in series],
        )
    conn.commit()
    return len(series)


def load_spy(conn, index_code: str = INDEX_CODE) -> Series:
    rows = conn.execute(
        "select date, tr_close from index_prices where index_code=%s order by date",
        (index_code,),
    ).fetchall()
    return [(d, float(p)) for d, p in rows]


def fetch_risk_free(client, start: dt.date, end: dt.date) -> list[tuple[dt.date, float]]:
    rows = client.get("treasury-rates", **{"from": start.isoformat(), "to": end.isoformat()})
    out = [(_d(r["date"]), float(r["month3"])) for r in rows if r.get("month3") is not None]
    out.sort()
    return out


def store_risk_free(conn, rows: list[tuple[dt.date, float]]) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into risk_free (date, tenor, annual_rate) values (%s,'3M',%s)
               on conflict (date, tenor) do update set annual_rate=excluded.annual_rate""",
            rows,
        )
    conn.commit()
    return len(rows)


def load_risk_free(conn) -> list[tuple[dt.date, float]]:
    rows = conn.execute(
        "select date, annual_rate from risk_free where tenor='3M' order by date"
    ).fetchall()
    return [(d, float(r)) for d, r in rows]


def cumulative_return(tr_start: float, tr_end: float) -> float:
    return tr_end / tr_start - 1.0


def daily_rf_factor(annual_rate_pct: float) -> float:
    return (1.0 + annual_rate_pct / 100.0) ** (1.0 / 252.0) - 1.0


def compound_risk_free(rates: list[tuple[dt.date, float]], t0: dt.date, t1: dt.date) -> float:
    """Geometric compounding over weekdays in (t0, t1], forward-filling the
    last known rate (first available rate before the first observation)."""
    if not rates:
        raise ValueError("Ingen rente-observasjoner")
    dates = [d for d, _ in rates]
    total, d = 1.0, t0 + dt.timedelta(days=1)
    while d <= t1:
        if d.weekday() < 5:
            i = bisect.bisect_right(dates, d) - 1
            rate = rates[max(i, 0)][1]
            total *= 1.0 + daily_rf_factor(rate)
        d += dt.timedelta(days=1)
    return total - 1.0


def freeze_period(conn, target) -> dict:
    spy = load_spy(conn)
    rf = load_risk_free(conn)
    start = first_on_or_after(spy, target.decision_date + dt.timedelta(days=1))
    end = last_on_or_before(spy, target.t1_nominal)
    if start is None or end is None:
        raise ValueError(f"SPY dekker ikke {target}")
    t0, p0 = start
    t1, p1 = end
    H = target.horizon_years
    r_m_cum = cumulative_return(p0, p1)
    r_f_cum = compound_risk_free(rf, t0, t1)
    r_m, r_f = annualize(r_m_cum, H), annualize(r_f_cum, H)
    row = {"t0": t0, "t1": t1, "r_m_cum": r_m_cum, "r_m": r_m,
           "r_f_cum": r_f_cum, "r_f": r_f, "alpha_cash": r_f - r_m}
    conn.execute(
        """insert into period_benchmark (decision_date, horizon_years, t0, t1,
             r_m_cum, r_m, r_f_cum, r_f, alpha_cash)
           values (%s,%s,%s,%s,%s,%s,%s,%s,%s)
           on conflict (decision_date, horizon_years) do update set
             t0=excluded.t0, t1=excluded.t1, r_m_cum=excluded.r_m_cum, r_m=excluded.r_m,
             r_f_cum=excluded.r_f_cum, r_f=excluded.r_f, alpha_cash=excluded.alpha_cash""",
        (target.decision_date, H, t0, t1, r_m_cum, r_m, r_f_cum, r_f, row["alpha_cash"]),
    )
    conn.commit()
    return row


def ingest_benchmark(client, conn, start=dt.date(1993, 1, 1), end=dt.date(2025, 12, 31)) -> dict:
    n_spy = store_index_prices(conn, fetch_spy(client, start, end))
    n_rf = store_risk_free(conn, fetch_risk_free(client, start, end))
    return {"spy_rows": n_spy, "rf_rows": n_rf}
```

- [ ] **Step 4: Implement `macro.py`**

```python
# backend/pipeline/macro.py
"""S6 — monthly macro regime: treasury (rate), inflation YoY, real GDP YoY, CPI."""
from __future__ import annotations

import bisect
import datetime as dt

from backend.config.bands import rate_direction_band, rate_level_band

_LEVEL = {"lav": "low", "nøytral": "neutral", "høy": "high"}
_DIR = {"stigende": "rising", "flat": "flat", "fallende": "falling"}


def _latest(series: list[tuple[dt.date, float]], on: dt.date) -> float | None:
    if not series:
        return None
    dates = [d for d, _ in series]
    i = bisect.bisect_right(dates, on) - 1
    return series[i][1] if i >= 0 else None


def _yoy(series: list[tuple[dt.date, float]], on: dt.date) -> float | None:
    now = _latest(series, on)
    then = _latest(series, on.replace(year=on.year - 1))
    if now is None or then is None or then == 0:
        return None
    return (now / then - 1.0) * 100.0


def monthly_macro(treasury, inflation, gdp, cpi, months: list[dt.date]) -> list[dict]:
    out = []
    for m in months:
        probe = m - dt.timedelta(days=1)  # everything known before the month starts
        rate_now = _latest(treasury, probe)
        rate_ago = _latest(treasury, probe.replace(year=probe.year - 1))
        level = rate_level_band(rate_now) if rate_now is not None else None
        direction = rate_direction_band(rate_now, rate_ago) if rate_now is not None and rate_ago is not None else None
        out.append({
            "date": m,
            "rate_level": _LEVEL.get(level) if level else None,
            "rate_direction": _DIR.get(direction) if direction else None,
            "inflation": _latest(inflation, probe),
            "gdp_growth": _yoy(gdp, probe),
            "cpi": _latest(cpi, probe),
        })
    return out


def store_macro(conn, rows: list[dict]) -> int:
    with conn.cursor() as cur:
        cur.executemany(
            """insert into macro_context (date, region, rate_level, rate_direction,
                 inflation, gdp_growth, cpi)
               values (%s,'US',%s,%s,%s,%s,%s)
               on conflict (date, region) do update set
                 rate_level=excluded.rate_level, rate_direction=excluded.rate_direction,
                 inflation=excluded.inflation, gdp_growth=excluded.gdp_growth, cpi=excluded.cpi""",
            [(r["date"], r["rate_level"], r["rate_direction"], r["inflation"],
              r["gdp_growth"], r["cpi"]) for r in rows],
        )
    conn.commit()
    return len(rows)


def _indicator(client, name: str, start: dt.date, end: dt.date):
    rows = client.get("economic-indicators", name=name,
                      **{"from": start.isoformat(), "to": end.isoformat()})
    out = [(dt.date.fromisoformat(r["date"]), float(r["value"])) for r in rows if r.get("value") is not None]
    out.sort()
    return out


def month_starts(start: dt.date, end: dt.date) -> list[dt.date]:
    out, y, m = [], start.year, start.month
    while (y, m) <= (end.year, end.month):
        out.append(dt.date(y, m, 1))
        m += 1
        if m == 13:
            y, m = y + 1, 1
    return out


def ingest_macro(client, conn, start=dt.date(1997, 1, 1), end=dt.date(2025, 6, 1)) -> int:
    from backend.pipeline.benchmark import fetch_risk_free
    treasury = fetch_risk_free(client, start, end)
    inflation = _indicator(client, "inflationRate", start, end)
    gdp = _indicator(client, "realGDP", start, end)
    cpi = _indicator(client, "CPI", start, end)
    rows = monthly_macro(treasury, inflation, gdp, cpi, month_starts(start.replace(year=start.year + 1), end))
    return store_macro(conn, rows)


def macro_for(conn, decision_date: dt.date) -> dict | None:
    row = conn.execute(
        """select date, rate_level, rate_direction, inflation, gdp_growth, cpi, ai_sentence
           from macro_context where region='US' and date=%s""",
        (decision_date.replace(day=1),),
    ).fetchone()
    if not row:
        return None
    keys = ["date", "rate_level", "rate_direction", "inflation", "gdp_growth", "cpi", "ai_sentence"]
    d = dict(zip(keys, row))
    for k in ("inflation", "gdp_growth", "cpi"):
        d[k] = float(d[k]) if d[k] is not None else None
    return d
```

- [ ] **Step 5: Run tests** → `uv run pytest backend/tests -q` all pass.

- [ ] **Step 6: Commit**

```bash
git add backend/pipeline/benchmark.py backend/pipeline/macro.py backend/tests/test_benchmark.py backend/tests/test_macro.py
git commit -m "feat: SPY benchmark, risk-free compounding, monthly macro regime"
```

---

### Task 8: Orchestrator `run_ingest.py` and the full run

**Files:**
- Create: `backend/pipeline/run_ingest.py`
- Test: `backend/tests/test_run_ingest.py` (pure helper tests) + checkpoint run.

**Interfaces:**
- Produces: `member_targets(conn) -> dict[int, list[Target]]` (company → targets where it is a member).
- Produces: `ingest_financials(client, conn, only=None) -> dict` (8 calls/company, `ingest_log stage='financials'`).
- Produces: `ingest_prices_and_alpha(client, conn, spy, only=None) -> dict`: per company fetch daily window, compute `horizon_outcome` per member target, upsert `alpha_table` (ret_cum, ret_ann via `annualize`, `alpha_ann = ret_ann − r_m` from `period_benchmark`, `mktcap_t0 = price_t0 × shares_out_dil` from `fundamentals_asof`), store monthly prices with t0/t1 pinned, `ingest_log stage='prices'`.
- CLI: `uv run python -m backend.pipeline.run_ingest --stage {universe,profiles,benchmark,macro,financials,prices,all} [--only AAPL,MSFT]`.

- [ ] **Step 1: Write the pure-helper test**

```python
# backend/tests/test_run_ingest.py
import datetime as dt

from backend.config.targets import Target
from backend.pipeline.run_ingest import alpha_row


def test_alpha_row_fills_annualised_and_market_cap():
    outcome = {"t0": dt.date(2009, 4, 2), "t1": dt.date(2014, 4, 1), "price_t0": 10.0,
               "price_t1": 20.0, "ret_cum": 1.0, "event": "none", "coverage_ok": True,
               "coverage": {}}
    row = alpha_row(7, Target(dt.date(2009, 4, 1), 5), outcome, r_m=0.10, shares_out=1_000)
    assert row["ret_ann"] > 0.148 and row["ret_ann"] < 0.149   # (2)^(1/5)-1
    assert abs(row["alpha_ann"] - (row["ret_ann"] - 0.10)) < 1e-12
    assert row["mktcap_t0"] == 10_000.0


def test_alpha_row_handles_missing_outcome():
    outcome = {"t0": None, "t1": None, "price_t0": None, "price_t1": None,
               "ret_cum": None, "event": "none", "coverage_ok": False, "coverage": {"reason": "no_series"}}
    row = alpha_row(7, Target(dt.date(2009, 4, 1), 5), outcome, r_m=0.1, shares_out=None)
    assert row["ret_ann"] is None and row["alpha_ann"] is None and row["mktcap_t0"] is None
```

- [ ] **Step 2: Implement**

```python
# backend/pipeline/run_ingest.py
"""S9 — resumable orchestrator for the eight target dates (spec §2).

Run:  uv run python -m backend.pipeline.run_ingest --stage all
      uv run python -m backend.pipeline.run_ingest --stage prices --only AAPL,MSFT
"""
from __future__ import annotations

import argparse
import datetime as dt
import logging
import os

from psycopg.types.json import Jsonb

from backend.config.targets import TARGETS, Target
from backend.curator.alpha import horizon_outcome
from backend.pipeline.benchmark import freeze_period, ingest_benchmark, load_spy
from backend.pipeline.build_universe import build_and_persist
from backend.pipeline.financials import fetch_financials, fundamentals_asof, store_financials
from backend.pipeline.macro import ingest_macro
from backend.pipeline.persist_universe import universe
from backend.pipeline.prices import fetch_prices, monthly, store_prices, to_series, windows_for
from backend.pipeline.profiles import done, ingest_profiles, log, union_universe
from backend.scoring import annualize

logger = logging.getLogger("kap.ingest")


def member_targets(conn) -> dict[int, list[Target]]:
    out: dict[int, list[Target]] = {}
    for t in TARGETS:
        for cid in universe(conn, t.decision_date):
            out.setdefault(cid, []).append(t)
    return out


def company_meta(conn, ids: list[int]) -> dict[int, dict]:
    rows = conn.execute(
        "select id, ticker, delisted_date, iconic from companies where id = any(%s)", (ids,)
    ).fetchall()
    return {i: {"ticker": t, "delisted_date": d, "iconic": ic} for i, t, d, ic in rows}


def ingest_financials(client, conn, only: set[int] | None = None) -> dict:
    members = member_targets(conn)
    meta = company_meta(conn, list(members))
    skip = done(conn, "financials")
    counts = {"ok": 0, "error": 0, "skipped": len(skip)}
    for cid in sorted(members):
        if cid in skip or (only is not None and cid not in only):
            continue
        ticker = meta[cid]["ticker"]
        try:
            rows = fetch_financials(client, ticker, limit=40)
            n = store_financials(conn, cid, rows)
            log(conn, cid, "financials", "ok", {"rows": len(rows), "inserted": n})
            counts["ok"] += 1
        except Exception as e:  # noqa: BLE001
            logger.warning("financials %s failed: %s", ticker, e)
            log(conn, cid, "financials", "error", {"reason": str(e)[:300]})
            counts["error"] += 1
        conn.commit()
    return counts


def alpha_row(cid: int, target: Target, outcome: dict, r_m: float | None, shares_out) -> dict:
    ret_cum = outcome["ret_cum"]
    ret_ann = annualize(ret_cum, target.horizon_years) if ret_cum is not None else None
    alpha_ann = (ret_ann - r_m) if (ret_ann is not None and r_m is not None) else None
    p0 = outcome["price_t0"]
    mktcap = float(p0) * float(shares_out) if (p0 is not None and shares_out) else None
    return {
        "company_id": cid, "decision_date": target.decision_date,
        "horizon_years": target.horizon_years, "t0": outcome["t0"], "t1": outcome["t1"],
        "price_t0": p0, "price_t1": outcome["price_t1"], "ret_cum": ret_cum,
        "ret_ann": ret_ann, "alpha_ann": alpha_ann, "mktcap_t0": mktcap,
        "event": outcome["event"], "coverage_ok": outcome["coverage_ok"],
        "coverage": outcome["coverage"],
    }


def upsert_alpha(conn, row: dict) -> None:
    conn.execute(
        """insert into alpha_table (company_id, decision_date, horizon_years, t0, t1,
             price_t0, price_t1, ret_cum, ret_ann, alpha_ann, mktcap_t0, event,
             coverage_ok, coverage, updated_at)
           values (%(company_id)s,%(decision_date)s,%(horizon_years)s,%(t0)s,%(t1)s,
             %(price_t0)s,%(price_t1)s,%(ret_cum)s,%(ret_ann)s,%(alpha_ann)s,%(mktcap_t0)s,
             %(event)s,%(coverage_ok)s,%(coverage)s,now())
           on conflict (company_id, decision_date, horizon_years) do update set
             t0=excluded.t0, t1=excluded.t1, price_t0=excluded.price_t0,
             price_t1=excluded.price_t1, ret_cum=excluded.ret_cum, ret_ann=excluded.ret_ann,
             alpha_ann=excluded.alpha_ann, mktcap_t0=excluded.mktcap_t0, event=excluded.event,
             coverage_ok=excluded.coverage_ok, coverage=excluded.coverage, updated_at=now()""",
        {**row, "coverage": Jsonb(row["coverage"])},
    )


def period_r_m(conn) -> dict[tuple[dt.date, int], float]:
    rows = conn.execute("select decision_date, horizon_years, r_m from period_benchmark").fetchall()
    return {(d, h): float(r) for d, h, r in rows}


def ingest_prices_and_alpha(client, conn, only: set[int] | None = None) -> dict:
    spy = load_spy(conn)
    r_m = period_r_m(conn)
    members = member_targets(conn)
    meta = company_meta(conn, list(members))
    skip = done(conn, "prices")
    counts = {"ok": 0, "error": 0, "skipped": len(skip), "no_series": 0, "covered": 0, "outcomes": 0}
    for cid in sorted(members):
        if cid in skip or (only is not None and cid not in only):
            continue
        m, targets = meta[cid], members[cid]
        win = windows_for(targets, m["delisted_date"])
        if win is None:
            log(conn, cid, "prices", "skipped", {"reason": "window_before_delisting"})
            conn.commit()
            continue
        try:
            series = to_series(fetch_prices(client, m["ticker"], win[0], win[1]))
            if m["delisted_date"]:
                series = [x for x in series if x[0] <= m["delisted_date"]]
            pinned: set[dt.date] = set()
            if not series:
                counts["no_series"] += 1
            for t in targets:
                out = horizon_outcome(series, spy, t.decision_date, t.t1_nominal, m["delisted_date"])
                f = fundamentals_asof(conn, cid, t.decision_date)
                shares = f["fy"].get("shares_out_dil") if f else None
                upsert_alpha(conn, alpha_row(cid, t, out, r_m.get((t.decision_date, t.horizon_years)), shares))
                counts["outcomes"] += 1
                counts["covered"] += int(out["coverage_ok"])
                for k in ("t0", "t1"):
                    if out[k]:
                        pinned.add(out[k])
            store_prices(conn, cid, monthly(series, keep=pinned))
            log(conn, cid, "prices", "ok", {"rows": len(series), "window": [win[0].isoformat(), win[1].isoformat()]})
            counts["ok"] += 1
        except Exception as e:  # noqa: BLE001
            logger.warning("prices %s failed: %s", m["ticker"], e)
            log(conn, cid, "prices", "error", {"reason": str(e)[:300]})
            counts["error"] += 1
        conn.commit()
    return counts


def _only_ids(conn, tickers: str | None) -> set[int] | None:
    if not tickers:
        return None
    rows = conn.execute(
        "select id from companies where ticker = any(%s)", (tickers.split(","),)
    ).fetchall()
    return {r[0] for r in rows}


def main() -> None:
    from dotenv import load_dotenv
    from backend.db import pool
    from backend.fmp import FMPClient

    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", required=True,
                    choices=["universe", "profiles", "benchmark", "macro", "financials", "prices", "all"])
    ap.add_argument("--only", default=None, help="comma-separated tickers")
    args = ap.parse_args()
    client = FMPClient(key=os.environ["FMP_API_KEY"])
    stages = ["universe", "profiles", "benchmark", "macro", "financials", "prices"] if args.stage == "all" else [args.stage]
    with pool().connection() as conn:
        only = _only_ids(conn, args.only)
        for stage in stages:
            if stage == "universe":
                print("universe:", build_and_persist(client, conn))
            elif stage == "profiles":
                print("profiles:", ingest_profiles(client, conn, only))
            elif stage == "benchmark":
                print("benchmark:", ingest_benchmark(client, conn))
                for t in TARGETS:
                    print("  frozen", t.decision_date, freeze_period(conn, t))
            elif stage == "macro":
                print("macro rows:", ingest_macro(client, conn))
            elif stage == "financials":
                print("financials:", ingest_financials(client, conn, only))
            elif stage == "prices":
                print("prices:", ingest_prices_and_alpha(client, conn, only))
    pool().close()


if __name__ == "__main__":
    main()
```

- [ ] **Step 3: Run the helper tests** → `uv run pytest backend/tests/test_run_ingest.py -q` passes.

- [ ] **Step 4: Smoke-run on three tickers, then the full run**

```bash
uv run python -m backend.pipeline.run_ingest --stage benchmark
uv run python -m backend.pipeline.run_ingest --stage macro
uv run python -m backend.pipeline.run_ingest --stage profiles --only HON,SIVB,AAPL
uv run python -m backend.pipeline.run_ingest --stage financials --only HON,SIVB,AAPL
uv run python -m backend.pipeline.run_ingest --stage prices --only HON,SIVB,AAPL
```
Expected: 8 frozen periods printed (bull periods show `alpha_cash < 0`), ~340 macro rows, and for SIVB an `alpha_table` row for 2020-04-01 with `event='bankruptcy'` and `ret_cum=-1`. Then:

```bash
nohup uv run python -m backend.pipeline.run_ingest --stage profiles > logs/profiles.log 2>&1
nohup uv run python -m backend.pipeline.run_ingest --stage financials > logs/financials.log 2>&1
nohup uv run python -m backend.pipeline.run_ingest --stage prices > logs/prices.log 2>&1
```
(`logs/` is gitignored.) Re-running any stage only processes companies without an `ok` row.

- [ ] **Step 5: Checkpoint (b) query**

```sql
select a.decision_date, count(*) filter (where a.coverage_ok and not c.iconic and c.country='US') as qualified_proxy,
       count(*) filter (where a.event='bankruptcy') as bankrupt, count(*) filter (where a.event='acquired') as acquired
from alpha_table a join companies c on c.id=a.company_id group by 1 order by 1;
```
Expected: every date ≥ 300 in `qualified_proxy`. Record the numbers in `TODO_pipeline.md` under a new "Ingest 2026-10" heading together with the per-stage error counts from `ingest_log`.

- [ ] **Step 6: Commit**

```bash
git add backend/pipeline/run_ingest.py backend/tests/test_run_ingest.py TODO_pipeline.md .gitignore
git commit -m "feat: resumable ingest orchestrator; eight-date universe ingested"
```

---

## Self-review

- **Spec coverage:** §1 (Task 1), §2 universe/profiles/financials/prices/benchmark/macro/orchestrator (Tasks 3–8), §3 alpha math + period_benchmark (Tasks 6–8), §6 migration (Task 2), §7 storage (Task 6 monthly), §8 unit tests per task + checkpoints (a) Task 3, (b) Task 8. `qualified()` draw/seal are Plan 2. `ai_sentence`, aliases, leak checks are Plan 3. Simulation is Plan 4.
- **Types:** `Series = list[tuple[date, float]]` everywhere; `Target` from `backend.config.targets`; `log/done` from `profiles.py` reused in `run_ingest.py`; `fundamentals_asof` returns `{"fy", "prior_fy", "is_fy_latest"}` with `shares_out_dil` lifted onto each row.
