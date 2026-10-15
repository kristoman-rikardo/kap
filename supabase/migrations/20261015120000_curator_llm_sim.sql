-- Real cards, leak-check and simulated players (design 2026-10-15, §6).
-- All new tables are service-role-only: no anon/authenticated policies (02 §10).

create table if not exists ingest_log (
  company_id bigint not null references companies(id),
  stage      text   not null,            -- profile | financials | prices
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

-- Frozen benchmark/risk-free per (decision_date, H); seal copies into game_batches.
create table if not exists period_benchmark (
  decision_date date not null,
  horizon_years int  not null,
  t0 date not null,
  t1 date not null,
  r_m_cum numeric not null,
  r_m     numeric not null,
  r_f_cum numeric not null,
  r_f     numeric not null,
  alpha_cash numeric not null,
  created_at timestamptz default now(),
  primary key (decision_date, horizon_years)
);

-- Horizon outcome per (company, decision_date, H), computed in memory from
-- daily prices at ingest (prices themselves are stored monthly; spec §2/§7).
create table if not exists alpha_table (
  company_id    bigint not null references companies(id),
  decision_date date   not null,
  horizon_years int    not null,
  t0 date,
  t1 date,
  price_t0 numeric,
  price_t1 numeric,
  ret_cum   numeric,
  ret_ann   numeric,
  alpha_ann numeric,
  mktcap_t0 numeric,
  event text not null default 'none'
        check (event in ('none','acquired','bankruptcy')),
  coverage_ok boolean not null default false,
  coverage jsonb default '{}'::jsonb,
  updated_at timestamptz default now(),
  primary key (company_id, decision_date, horizon_years)
);
create index if not exists ix_alpha_date on alpha_table (decision_date, horizon_years);

alter table macro_context add column if not exists cpi numeric;

alter table narratives add column if not exists status text not null default 'pending';
alter table narratives drop constraint if exists narratives_status_check;
alter table narratives add constraint narratives_status_check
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
  target       text not null,              -- narrative | macro | intro
  target_key   text,                       -- macro month / decision_date when no narrative
  attempt      int  not null,
  "check"      text not null check ("check" in ('regex','company','epoch')),
  passed       boolean not null,
  verdict      jsonb default '{}'::jsonb,
  model        text,
  created_at   timestamptz default now()
);

-- Idempotent Curator runs: one batch per (date, seed). Partial so the
-- hand-seeded fixture batches (curator_version null, shared seed) are exempt.
create unique index if not exists uq_batches_date_seed
  on game_batches (decision_date, seed) where curator_version is not null;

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
