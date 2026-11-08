"""Offline tests for the `translations_en` part of backend/llm/handoff_import.py
(docs/i18n.md). A FakeConn answers SQL by keyword, like test_curator_daily's —
no database, no network."""

from __future__ import annotations

import datetime as dt

from backend.llm.handoff_import import WHOLE_BUNDLE_PARTS, import_translations_en, run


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
