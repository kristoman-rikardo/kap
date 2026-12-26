-- The October tables (20261015*) were documented as service-role-only but never
-- got row level security, so the public API key could read and change them,
-- alpha_table (the answers) included. RLS on + no policy = backend only (02 §10).
do $$
declare t text;
begin
  foreach t in array array[
    'period_intro','kap_migrations','ingest_log','sector_coarse_map','period_benchmark',
    'alpha_table','company_aliases','leak_checks','sim_runs','sim_plays'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- Scores, streaks and (from the career mode) money are derived from these rows,
-- so a client may read its own but only the API may write them.
drop policy if exists own_sessions on game_sessions;
create policy own_sessions on game_sessions
  for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists own_decisions on decisions;
create policy own_decisions on decisions
  for select to authenticated using (
    (select auth.uid()) = (select user_id from game_sessions s where s.id = session_id)
  );
revoke insert, update, delete, truncate on game_sessions, decisions from anon, authenticated;
