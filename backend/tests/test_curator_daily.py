"""CP 4.1: Dagens Runde – seed, rotasjon, publiserings-preconditions og
status-tabell. Kjører uten database: rene funksjoner + en FakeConn som
svarer på SQL etter nøkkelord."""

from __future__ import annotations

import datetime as dt

import pytest

from backend.config.targets import TARGETS, Target
from backend.curator import daily
from backend.curator.daily import (
    DailyCard,
    DailyStatusRow,
    PublishError,
    daily_seed,
    daily_status,
    format_status,
    plan_daily,
    plan_dates,
    publish_blockers,
    publish_daily,
    rotation_for,
)
from backend.curator.draw import batch_seed

D = dt.date(2026, 11, 8)


# --- seed & rotasjon ---------------------------------------------------------

def test_daily_seed_is_yyyymmdd_and_never_collides_with_practice_seeds():
    assert daily_seed(D) == 20261108
    practice = {batch_seed(t.decision_date, k) for t in TARGETS for k in range(100)}
    for i in range(0, 3650):
        assert daily_seed(D + dt.timedelta(days=i)) not in practice


def test_rotation_is_deterministic_and_covers_every_target_evenly():
    first = [rotation_for(D + dt.timedelta(days=i))[0].decision_date for i in range(len(TARGETS))]
    assert sorted(first) == sorted(t.decision_date for t in TARGETS)  # hver dato én gang per syklus
    assert rotation_for(D) == rotation_for(D)
    assert rotation_for(D)[0] == rotation_for(D + dt.timedelta(days=len(TARGETS)))[0]
    assert rotation_for(D)[0] != rotation_for(D + dt.timedelta(days=1))[0]


def test_rotation_fallback_order_is_a_full_cycle_without_repeats():
    order = rotation_for(D)
    assert len(order) == len(TARGETS) and len({t.decision_date for t in order}) == len(TARGETS)
    custom = [Target(dt.date(2001, 4, 2), 5), Target(dt.date(1999, 4, 1), 5)]
    assert {t.decision_date for t in rotation_for(D, custom)} == {t.decision_date for t in custom}
    with pytest.raises(ValueError):
        rotation_for(D, [])


def test_plan_dates():
    assert plan_dates(D, 3) == [D, D + dt.timedelta(1), D + dt.timedelta(2)]
    assert plan_dates(D, 0) == []


# --- publish-preconditions -----------------------------------------------------

def _card(no, status="passed", clue="c", expl="e"):
    return DailyCard(card_no=no, company_id=100 + no, narrative_status=status,
                     clue=clue, result_explanation=expl)


GOOD = [_card(i) for i in range(1, 6)]


def test_publish_blockers_clean_when_sealed_and_complete():
    assert publish_blockers("sealed", GOOD) == []


@pytest.mark.parametrize("status", ["draft", "live", "archived"])
def test_publish_refuses_when_not_sealed(status):
    assert any("ikke sealed" in b for b in publish_blockers(status, GOOD))


def test_publish_refuses_missing_batch_and_wrong_card_count():
    assert publish_blockers(None, []) == ["ingen daily-batch for datoen"]
    assert any("forventet 5" in b for b in publish_blockers("sealed", GOOD[:4]))


def test_publish_refuses_failed_or_missing_narrative_check():
    cards = GOOD[:4] + [_card(5, status="manual_review")]
    assert publish_blockers("sealed", cards) == ["kort 5 (company 105): narrativ manual_review"]
    cards = GOOD[:4] + [_card(5, status=None)]
    assert publish_blockers("sealed", cards) == ["kort 5 (company 105): narrativ mangler"]


@pytest.mark.parametrize("clue,expl", [(None, "e"), ("c", None), ("  ", "e"), ("", "")])
def test_publish_refuses_missing_reveal_text(clue, expl):
    cards = GOOD[:4] + [_card(5, clue=clue, expl=expl)]
    assert publish_blockers("sealed", cards) == ["kort 5 (company 105): reveal-tekst mangler"]


# --- FakeConn: publish_daily / daily_status / plan_daily-idempotens -------------

class _Cursor:
    def __init__(self, rows):
        self._rows = rows

    def fetchone(self):
        return self._rows[0] if self._rows else None

    def fetchall(self):
        return list(self._rows)

    def __iter__(self):
        return iter(self._rows)


class FakeConn:
    """Svarer på SQL etter nøkkelord; logger skriv."""

    def __init__(self, meta=None, cards=(), status_rows=(), existing=()):
        self.meta, self.cards, self.status_rows, self.existing = meta, list(cards), list(status_rows), list(existing)
        self.writes: list[tuple[str, tuple]] = []
        self.commits = 0
        self.rollbacks = 0

    def execute(self, sql, params=None):
        s = " ".join(sql.split())
        if s.startswith("update") or s.startswith("insert") or s.startswith("delete"):
            self.writes.append((s, params))
            return _Cursor([(99,)])
        if "select id, status from game_batches where is_daily" in s:
            return _Cursor([self.meta] if self.meta else [])
        if "from batch_cards bc" in s:
            return _Cursor(self.cards)
        if "select daily_date, id, decision_date, status" in s:
            return _Cursor(self.existing)
        if "count(bc.card_no)" in s:
            return _Cursor(self.status_rows)
        raise AssertionError(f"uventet SQL: {s}")

    def commit(self):
        self.commits += 1

    def rollback(self):
        self.rollbacks += 1


def test_publish_daily_sets_live_when_preconditions_hold():
    conn = FakeConn(meta=(7, "sealed"), cards=[(i, 100 + i, "passed", "c", "e") for i in range(1, 6)])
    assert publish_daily(conn, D) == 7
    assert len(conn.writes) == 1 and "set status='live'" in conn.writes[0][0]
    assert conn.writes[0][1] == (7,) and conn.commits == 1


def test_publish_daily_refuses_and_writes_nothing():
    conn = FakeConn(meta=(7, "sealed"), cards=[(i, 100 + i, "passed", "c", None if i == 3 else "e")
                                               for i in range(1, 6)])
    with pytest.raises(PublishError, match="kort 3 .* reveal-tekst mangler"):
        publish_daily(conn, D)
    assert conn.writes == [] and conn.commits == 0

    conn = FakeConn(meta=None)
    with pytest.raises(PublishError, match="ingen daily-batch"):
        publish_daily(conn, D)
    assert conn.writes == []

    conn = FakeConn(meta=(7, "live"), cards=[(i, 100 + i, "passed", "c", "e") for i in range(1, 6)])
    with pytest.raises(PublishError, match="status er live"):
        publish_daily(conn, D)
    assert conn.writes == []


def test_daily_status_fills_missing_days_and_formats_table():
    d1 = D + dt.timedelta(days=1)
    conn = FakeConn(status_rows=[(D, dt.date(2009, 4, 1), "sealed", 5, 0),
                                 (d1, dt.date(2016, 4, 1), "sealed", 5, 2)])
    rows = daily_status(conn, D, 3)
    assert rows == [
        DailyStatusRow(D, dt.date(2009, 4, 1), "sealed", 5, 0),
        DailyStatusRow(d1, dt.date(2016, 4, 1), "sealed", 5, 2),
        DailyStatusRow(D + dt.timedelta(days=2), None, None, 0, 0),
    ]
    table = format_status(rows)
    lines = table.splitlines()
    assert lines[0].split() == ["daily_date", "decision_date", "status", "cards", "missing_reveal"]
    assert lines[2].split() == ["2026-11-08", "2009-04-01", "sealed", "5", "0"]
    assert lines[4].split() == ["2026-11-10", "-", "missing", "0", "0"]


def test_plan_daily_is_idempotent_when_every_day_exists(monkeypatch):
    days = plan_dates(D, 7)
    conn = FakeConn(existing=[(d, 10 + i, dt.date(2009, 4, 1), "sealed") for i, d in enumerate(days)])
    monkeypatch.setattr(daily, "qualified", lambda *a, **k: pytest.fail("skal ikke trekke"))
    res = plan_daily(conn, D, 7)
    assert res == {"created": [], "skipped": days, "failed": []}
    assert conn.writes == [] and conn.commits == 0


def test_plan_daily_repicks_decision_date_when_first_fails_and_never_leaves_half_batch(monkeypatch):
    """04 §11-1: feiler trekning/seal for primærdatoen, prøves neste i
    rotasjonen; mislykkede forsøk rulles tilbake."""
    conn = FakeConn(existing=[])
    primary = rotation_for(D)[0].decision_date
    tried: list[dt.date] = []

    monkeypatch.setattr(daily, "qualified", lambda conn, t: ([], {}))
    monkeypatch.setattr(daily, "playable", lambda conn, t, cands: cands)
    monkeypatch.setattr(daily, "draft_daily", lambda conn, t, day, cands, attempt: tried.append(t.decision_date) or 42)

    def fake_seal(conn, bid, allow_missing_narratives, cands_by_id):
        if tried[-1] == primary:
            raise daily.SealError("narrativ mangler")

    monkeypatch.setattr(daily, "seal_batch", fake_seal)
    res = plan_daily(conn, D, 1)
    assert tried == [primary, rotation_for(D)[1].decision_date]
    assert res["created"] == [(D, rotation_for(D)[1].decision_date, 42)]
    assert conn.rollbacks == 1 and conn.commits == 1


def test_plan_daily_reports_failure_when_no_decision_date_works(monkeypatch):
    conn = FakeConn(existing=[])
    monkeypatch.setattr(daily, "qualified", lambda conn, t: ([], {}))
    monkeypatch.setattr(daily, "playable", lambda conn, t, cands: cands)

    def no_draw(*a, **k):
        raise daily.DrawError("for lite univers")

    monkeypatch.setattr(daily, "draft_daily", no_draw)
    res = plan_daily(conn, D, 1)
    assert res == {"created": [], "skipped": [], "failed": [D]}
    assert conn.rollbacks == len(TARGETS) and conn.commits == 0
