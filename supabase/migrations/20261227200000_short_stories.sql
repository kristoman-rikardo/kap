-- Short stories for the file (22-36 words). The long originals stay in narrative/narrative_en.
alter table narratives add column if not exists short_nb text;
alter table narratives add column if not exists short_en text;
