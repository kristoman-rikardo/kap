"""Offline tests for the `translations_en` part of backend/llm/handoff_import.py
(docs/i18n.md). A FakeConn answers SQL by keyword, like test_curator_daily's —
no database, no network."""

from __future__ import annotations

import datetime as dt

from backend.llm.handoff_import import WHOLE_BUNDLE_PARTS, import_clues, import_translations_en, run


class _Cursor:
    def __init__(self, rows):
        self._rows = rows

    def fetchone(self):
        return self._rows[0] if self._rows else None

    def fetchall(self):
        return list(self._rows)


class FakeConn:
    """narratives: {id: (narrative_en, clue_en, result_explanation_en)}
    period_intro: {date: (market_sentiment_en, rate_picture_en, note_en)}
    macro_context: {month_date: (ai_sentence_en,)}"""

    def __init__(self, narratives=None, period_intro=None, macro_context=None):
        self.narratives = dict(narratives or {})
        self.period_intro = dict(period_intro or {})
        self.macro_context = dict(macro_context or {})
        self.writes: list[tuple[str, tuple]] = []
        self.commits = 0
        self.rollbacks = 0

    def execute(self, sql, params=None):
        s = " ".join(sql.split())
        if s.startswith("select narrative_en, clue_en, result_explanation_en from narratives"):
            row = self.narratives.get(params[0])
            return _Cursor([row] if row is not None else [])
        if s.startswith("select market_sentiment_en, rate_picture_en, note_en from period_intro"):
            row = self.period_intro.get(params[0])
            return _Cursor([row] if row is not None else [])
        if s.startswith("select ai_sentence_en from macro_context"):
            row = self.macro_context.get(params[0])
            return _Cursor([row] if row is not None else [])
        if s.startswith("update narratives set"):
            self.writes.append(("narratives", params))
            return _Cursor([])
        if s.startswith("update period_intro set"):
            self.writes.append(("period_intro", params))
            return _Cursor([])
        if s.startswith("update macro_context set"):
            self.writes.append(("macro_context", params))
            return _Cursor([])
        raise AssertionError(f"unexpected SQL: {s}")

    def commit(self):
        self.commits += 1

    def rollback(self):
        self.rollbacks += 1


BUNDLE = {
    "meta": {"built": "2026-11-08", "translator_model": "test"},
    "narratives": {
        "613": {"narrative": "The company is growing fast.", "clue": "It was Acme.",
                "result_explanation": "Margins held up."},
        "614": {"narrative": "A mature player.", "clue": None, "result_explanation": None},
        "999": {"narrative": "Missing row.", "clue": None, "result_explanation": None},
    },
    "intro": {
        "2014-06-02": {"market_sentiment": "greedy", "rate_picture": "low, falling rates",
                        "note": "Enter a market marked by optimism."},
    },
    "macro": {"2014-06-02": "Rates are low and falling."},
}


def test_translations_en_is_a_whole_bundle_part():
    assert "translations_en" in WHOLE_BUNDLE_PARTS


def test_writes_every_field_when_nothing_set_yet():
    conn = FakeConn(
        narratives={613: (None, None, None), 614: (None, None, None)},
        period_intro={dt.date(2014, 6, 2): (None, None, None)},
        macro_context={dt.date(2014, 6, 1): (None,)},
    )
    counts = import_translations_en(conn, BUNDLE)
    # narratives 613 + 614 (999 missing) + the one intro row + the one macro row.
    assert counts["written"] == 4
    assert counts["skip_missing_narrative"] == 1
    kinds = [w[0] for w in conn.writes]
    assert kinds.count("narratives") == 2
    assert kinds.count("period_intro") == 1
    assert kinds.count("macro_context") == 1


def test_never_overwrites_non_null_en_without_force():
    conn = FakeConn(
        narratives={613: ("already here", "already here", "already here"), 614: (None, None, None)},
    )
    counts = import_translations_en(conn, {"narratives": BUNDLE["narratives"]})
    # 613 fully set already -> skipped; 614 has nothing set -> written.
    assert counts["skip_already_set"] == 1
    assert counts["written"] == 1
    (kind, params), = [w for w in conn.writes if w[0] == "narratives"]
    assert params[-1] == 614


def test_force_overwrites_existing_translation():
    conn = FakeConn(narratives={613: ("old narrative", "old clue", "old explanation")})
    counts = import_translations_en(conn, {"narratives": BUNDLE["narratives"]}, force=True)
    assert counts["written"] == 1
    (kind, params), = conn.writes
    assert params[1] == "The company is growing fast."  # new narrative_en value


def test_partial_fields_already_set_still_fills_the_missing_ones():
    """clue_en already set, narrative_en/result_explanation_en missing ->
    narrative_en/result_explanation_en get written, clue_en is left alone."""
    conn = FakeConn(narratives={613: (None, "already set", None)})
    counts = import_translations_en(conn, {"narratives": BUNDLE["narratives"]})
    assert counts["written"] == 1
    (kind, params), = conn.writes
    set_narrative, narrative_en, set_clue, clue_en, set_result, result_en, nid = params
    assert set_narrative is True and narrative_en == "The company is growing fast."
    assert set_clue is False
    assert set_result is True and result_en == "Margins held up."


def test_skip_when_source_row_missing():
    conn = FakeConn()  # no narratives, no period_intro, no macro_context rows
    counts = import_translations_en(conn, BUNDLE)
    assert counts["skip_missing_narrative"] == 3
    assert counts["skip_no_intro_row"] == 1
    assert counts["skip_no_macro_row"] == 1
    assert conn.writes == []


def test_run_dispatches_the_whole_bundle_for_translations_en():
    conn = FakeConn(
        narratives={613: (None, None, None), 614: (None, None, None)},
        period_intro={dt.date(2014, 6, 2): (None, None, None)},
        macro_context={dt.date(2014, 6, 1): (None,)},
    )
    results = run(conn, BUNDLE, ["translations_en"], epoch_rule="log")
    assert results["translations_en"]["written"] == 4


def test_run_omits_empty_result_for_translations_en():
    conn = FakeConn()  # everything missing -> nothing written, but counters exist
    results = run(conn, BUNDLE, ["translations_en"], epoch_rule="log")
    # Counter() with only skip_* keys is still truthy-checked by `if counts`;
    # a Counter with entries is truthy, so it is still reported.
    assert "translations_en" in results


# --- import_clues (docs/reveal.md §1, docs/handoff/results/clues_rewrite.json) ----

class _CursorRC:
    """Like _Cursor, plus `.rowcount` for the batch_cards UPDATE ... FROM
    statements import_clues issues."""

    def __init__(self, rows=(), rowcount=0):
        self._rows = list(rows)
        self.rowcount = rowcount

    def fetchone(self):
        return self._rows[0] if self._rows else None

    def fetchall(self):
        return list(self._rows)


class FakeConnClues:
    """narratives: {id: (company_id, decision_date, horizon_years, clue, clue_en)}
    batch_cards: list of mutable dicts {"status", "company_id", "decision_date",
    "horizon_years", "clue", "clue_en"} — one per sealed/live card row."""

    def __init__(self, narratives=None, batch_cards=None):
        self.narratives = dict(narratives or {})
        self.batch_cards = [dict(r) for r in (batch_cards or [])]
        self.writes: list[tuple[str, tuple]] = []

    def execute(self, sql, params=None):
        s = " ".join(sql.split())
        if s.startswith("select company_id, decision_date, horizon_years, clue, clue_en from narratives"):
            row = self.narratives.get(params[0])
            return _CursorRC([row] if row is not None else [])
        if s.startswith("update narratives set clue=%s where id=%s and clue=%s"):
            new_clue, nid, old_clue = params
            self.writes.append(("narratives.clue", params))
            row = self.narratives.get(nid)
            if row is not None and row[3] == old_clue:
                self.narratives[nid] = (*row[:3], new_clue, row[4])
                return _CursorRC(rowcount=1)
            return _CursorRC(rowcount=0)
        if s.startswith("update narratives set clue_en=%s where id=%s and clue_en=%s"):
            new_clue_en, nid, old_clue_en = params
            self.writes.append(("narratives.clue_en", params))
            row = self.narratives.get(nid)
            if row is not None and row[4] == old_clue_en:
                self.narratives[nid] = (*row[:4], new_clue_en)
                return _CursorRC(rowcount=1)
            return _CursorRC(rowcount=0)
        if s.startswith("update batch_cards bc set clue=%s"):
            new_clue, cid, d, h, old_clue = params
            self.writes.append(("batch_cards.clue", params))
            n = 0
            for bc in self.batch_cards:
                if (bc["status"] in ("sealed", "live") and bc["company_id"] == cid
                        and bc["decision_date"] == d and bc["horizon_years"] == h
                        and bc["clue"] == old_clue):
                    bc["clue"] = new_clue
                    n += 1
            return _CursorRC(rowcount=n)
        if s.startswith("update batch_cards bc set clue_en=%s"):
            new_clue_en, cid, d, h, old_clue_en = params
            self.writes.append(("batch_cards.clue_en", params))
            n = 0
            for bc in self.batch_cards:
                if (bc["status"] in ("sealed", "live") and bc["company_id"] == cid
                        and bc["decision_date"] == d and bc["horizon_years"] == h
                        and bc["clue_en"] == old_clue_en):
                    bc["clue_en"] = new_clue_en
                    n += 1
            return _CursorRC(rowcount=n)
        raise AssertionError(f"unexpected SQL: {s}")


CLUES_BUNDLE = {
    "613": {"clue": "Legemiddelgiganten fra Indianapolis.", "clue_en": "The pharma giant from Indianapolis.",
            "source_clue": "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
            "source_clue_en": "It was Eli Lilly, the pharma giant from Indianapolis."},
}


def test_clues_writes_narrative_and_matching_batch_cards_when_text_unchanged():
    conn = FakeConnClues(
        narratives={613: (42, dt.date(2014, 6, 2), 5,
                           "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
                           "It was Eli Lilly, the pharma giant from Indianapolis.")},
        batch_cards=[
            {"status": "sealed", "company_id": 42, "decision_date": dt.date(2014, 6, 2), "horizon_years": 5,
             "clue": "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
             "clue_en": "It was Eli Lilly, the pharma giant from Indianapolis."},
            {"status": "live", "company_id": 42, "decision_date": dt.date(2014, 6, 2), "horizon_years": 5,
             "clue": "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
             "clue_en": "It was Eli Lilly, the pharma giant from Indianapolis."},
            {"status": "draft", "company_id": 42, "decision_date": dt.date(2014, 6, 2), "horizon_years": 5,
             "clue": "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
             "clue_en": "It was Eli Lilly, the pharma giant from Indianapolis."},
        ],
    )
    counts = import_clues(conn, CLUES_BUNDLE)
    assert counts["narrative_clue_written"] == 1
    assert counts["narrative_clue_en_written"] == 1
    assert conn.narratives[613][3] == "Legemiddelgiganten fra Indianapolis."
    assert conn.narratives[613][4] == "The pharma giant from Indianapolis."
    # Only the sealed + live cards are touched, not the draft one.
    assert counts["batch_cards_clue_written"] == 2
    assert counts["batch_cards_clue_en_written"] == 2
    assert conn.batch_cards[2]["clue"] == "Det var Eli Lilly, legemiddelgiganten fra Indianapolis."


def test_clues_never_clobbers_a_manually_edited_clue():
    """Current DB clue no longer equals the exported source_clue (someone
    hand-edited it since) -> narratives.clue is left alone, batch_cards too."""
    conn = FakeConnClues(
        narratives={613: (42, dt.date(2014, 6, 2), 5,
                           "A human already rewrote this one.",
                           "It was Eli Lilly, the pharma giant from Indianapolis.")},
        batch_cards=[
            {"status": "sealed", "company_id": 42, "decision_date": dt.date(2014, 6, 2), "horizon_years": 5,
             "clue": "A human already rewrote this one.",
             "clue_en": "It was Eli Lilly, the pharma giant from Indianapolis."},
        ],
    )
    counts = import_clues(conn, CLUES_BUNDLE)
    assert counts["narrative_clue_skip_changed"] == 1
    assert counts["narrative_clue_en_written"] == 1  # clue_en still matched source, written
    assert conn.narratives[613][3] == "A human already rewrote this one."
    assert conn.narratives[613][4] == "The pharma giant from Indianapolis."
    assert counts["batch_cards_clue_written"] == 0
    assert counts["batch_cards_clue_en_written"] == 1
    assert conn.batch_cards[0]["clue"] == "A human already rewrote this one."


def test_clues_skips_missing_narrative():
    conn = FakeConnClues()
    counts = import_clues(conn, CLUES_BUNDLE)
    assert counts["skip_missing_narrative"] == 1
    assert conn.writes == []


def test_clues_is_registered_as_a_normal_bundle_part():
    assert "clues" not in WHOLE_BUNDLE_PARTS


def test_run_dispatches_clues_part():
    conn = FakeConnClues(
        narratives={613: (42, dt.date(2014, 6, 2), 5,
                           "Det var Eli Lilly, legemiddelgiganten fra Indianapolis.",
                           "It was Eli Lilly, the pharma giant from Indianapolis.")},
        batch_cards=[],
    )
    results = run(conn, {"clues": CLUES_BUNDLE}, ["clues"], epoch_rule="log")
    assert results["clues"]["narrative_clue_written"] == 1
    assert results["clues"]["narrative_clue_en_written"] == 1
