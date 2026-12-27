-- Career, office and tools (docs/superpowers/specs/2026-12-27-moat-desk-office-terminal-design.md).

-- A round that belongs to a career level. Easier rounds have a lower level_order.
alter table game_batches add column if not exists level int check (level between 1 and 5);
alter table game_batches add column if not exists level_order int;
alter table game_batches add column if not exists readability numeric;
create index if not exists ix_batches_level on game_batches (level, level_order) where level is not null;

-- What the round gave, written by the API at submit. Money is the sum of these rows.
alter table game_sessions add column if not exists level int;
alter table game_sessions add column if not exists stars int not null default 0;
alter table game_sessions add column if not exists money int not null default 0;
-- A career round is played once: the reveal gives the answer.
create unique index if not exists uq_session_level
  on game_sessions (user_id, batch_id) where level is not null;

create table if not exists office_items (
  user_id   uuid not null references profiles(id) on delete cascade,
  item      text not null,
  price     int  not null check (price >= 0),
  bought_at timestamptz not null default now(),
  primary key (user_id, item)
);

-- What the tools show for a card. Only numbers public at the decision date; no amounts.
create table if not exists card_dossiers (
  batch_id bigint not null,
  card_no  int    not null,
  sector   jsonb  not null,   -- typical numbers for the sector {metric: median}
  marks    jsonb  not null,   -- numbers that stand out [{metric, level}]
  history  jsonb  not null,   -- up to five years, first year's sales = 100
  primary key (batch_id, card_no),
  foreign key (batch_id, card_no) references batch_cards(batch_id, card_no) on delete cascade
);

alter table office_items  enable row level security;
alter table card_dossiers enable row level security;
revoke all on office_items, card_dossiers from anon, authenticated;
