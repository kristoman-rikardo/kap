-- English (default) + Norwegian (nb, source) i18n (docs/i18n.md, decided
-- 2026-11-08). Additive only: nullable `*_en` columns next to the existing
-- Norwegian text, nothing dropped or rewritten. English is filled in later
-- by the translator pipeline (backend/llm/prompts.py translator_en) and the
-- translations_en import (backend/llm/handoff_import.py); until then every
-- `*_en` column is null and the API falls back to the Norwegian text.

alter table narratives add column if not exists narrative_en text;
alter table narratives add column if not exists clue_en text;
alter table narratives add column if not exists result_explanation_en text;

alter table batch_cards add column if not exists clue_en text;
alter table batch_cards add column if not exists result_explanation_en text;

alter table game_batches add column if not exists intro_en jsonb;

alter table period_intro add column if not exists market_sentiment_en text;
alter table period_intro add column if not exists rate_picture_en text;
alter table period_intro add column if not exists note_en text;

alter table macro_context add column if not exists ai_sentence_en text;
