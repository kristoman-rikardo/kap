-- Intro card text per decision date (Instructions §3 pkt 4), LLM-generated
-- and epoch-checked like the macro sentence (04 §5.7). Service-role only.
create table if not exists period_intro (
  decision_date    date primary key,
  market_sentiment text,
  rate_picture     text,
  note             text,
  status  text not null default 'pending'
          check (status in ('pending','passed','manual_review')),
  attempts int not null default 0,
  llm_model text,
  generated_at timestamptz default now()
);
