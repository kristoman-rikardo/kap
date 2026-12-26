"""Repository layer (CP 2.3): the only place game SQL lives.

Endpoints depend on the `Repo` protocol via FastAPI's dependency system;
tests inject a FakeRepo (conftest). `PgRepo` reads the sealed/frozen game
tables (02 §8) and writes the session log (02 §9) — public payloads out,
truth only for scoring, everything user-generated in one transaction.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from typing import Protocol

from psycopg.errors import UniqueViolation
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb

from backend.db import pool
from backend.schemas import ChoiceIn


@dataclass(frozen=True)
class BatchMeta:
    batch_id: int
    mode: str
    status: str
    decision_date: date
    horizon_years: int
    daily_date: date | None
    R_m_cum: float
    R_f_cum: float
    intro: dict
    is_daily: bool = False  # ett forsøk per bruker når True (02 §9)
    intro_en: dict | None = None  # i18n.md: English intro text, when sealed with it


class AlreadyPlayed(Exception):
    """Reist av record_session når uq_session_daily (02 §9) avviser et
    andre forsøk på samme daily-batch — håndhevet atomisk i databasen."""


@dataclass(frozen=True)
class TruthRow:
    card_no: int
    company_id: int
    ticker: str
    name: str
    ret_cum: float
    clue: str
    event: str  # 'none' | 'delisted' | 'acquired' (02 §8)
    clue_en: str | None = None  # i18n.md: English clue, when sealed with it
    story: str = ""  # result_explanation: what happened and why
    story_en: str | None = None


@dataclass(frozen=True)
class SessionRow:
    session_id: int
    batch_id: int
    daily_date: date | None
    submitted_at: datetime | None
    score: float | None
    bonus: float | None
    hit_rate: float | None


@dataclass(frozen=True)
class PlayedSession:
    """En submittet sesjon med valgene sine — nok til å gjenskape revealen
    deterministisk (05 §4.3: «samme reveal, ikke ny scoring»)."""

    session_id: int
    score: float
    bonus: float
    hit_rate: float | None
    choices: list[ChoiceIn]


class Repo(Protocol):
    def get_live_daily(self) -> tuple[BatchMeta, list[dict]] | None:
        """Cards as raw `{"card_no", "payload"}` dicts — `payload` is the
        frozen `public_payload` (nb labels, optional `narrative_en`),
        localized at the API layer (backend.i18n) so lang is a serve-time
        concern, not a repo one."""
        ...

    def get_user_session_for_batch(
        self, user_id: str, batch_id: int
    ) -> PlayedSession | None: ...

    def get_user_sessions(
        self, user_id: str, limit: int = 100
    ) -> list[SessionRow]: ...

    def get_batch_meta(self, batch_id: int) -> BatchMeta | None: ...

    def get_batch_truth(self, batch_id: int) -> list[TruthRow]: ...

    def record_session(
        self,
        user_id: str,
        batch_id: int,
        mode: str,
        score: float,
        bonus: float,
        hit_rate: float | None,
        choices: list[ChoiceIn],
        is_daily: bool = False,
    ) -> int:
        """Persistér sesjon + valg i én transaksjon. Reiser AlreadyPlayed
        når is_daily og brukeren alt har en sesjon på batchen."""
        ...


_META_COLS = """
    id, mode, status, decision_date, horizon_years, daily_date,
    r_m_cum, r_f_cum, intro, intro_en, is_daily
"""


def _meta_from(row: dict) -> BatchMeta:
    return BatchMeta(
        batch_id=row["id"],
        mode=row["mode"],
        status=row["status"],
        decision_date=row["decision_date"],
        horizon_years=row["horizon_years"],
        daily_date=row["daily_date"],
        R_m_cum=float(row["r_m_cum"]),
        R_f_cum=float(row["r_f_cum"]),
        intro=row["intro"] or {},
        intro_en=row.get("intro_en"),
        is_daily=bool(row["is_daily"]),
    )


class PgRepo:
    """Postgres implementation. Service role — RLS does not apply here."""

    def get_live_daily(self) -> tuple[BatchMeta, list[dict]] | None:
        with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
            row = cur.execute(
                f"""select {_META_COLS} from game_batches
                    where is_daily and status = 'live' and daily_date <= current_date
                    order by daily_date desc limit 1"""
            ).fetchone()
            if row is None:
                return None
            cards = cur.execute(
                """select card_no, public_payload from batch_cards
                   where batch_id = %s order by card_no""",
                (row["id"],),
            ).fetchall()
        return _meta_from(row), [
            {"card_no": c["card_no"], "payload": c["public_payload"]} for c in cards
        ]

    def get_user_session_for_batch(
        self, user_id: str, batch_id: int
    ) -> PlayedSession | None:
        with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
            row = cur.execute(
                """select id, score, bonus, hit_rate from game_sessions
                   where user_id = %s and batch_id = %s and submitted_at is not null
                   order by submitted_at asc limit 1""",
                (user_id, batch_id),
            ).fetchone()
            if row is None:
                return None
            decisions = cur.execute(
                """select card_no, choice, weight, response_ms from decisions
                   where session_id = %s order by card_no""",
                (row["id"],),
            ).fetchall()
        return PlayedSession(
            session_id=row["id"],
            score=float(row["score"]),
            bonus=float(row["bonus"]),
            hit_rate=None if row["hit_rate"] is None else float(row["hit_rate"]),
            choices=[
                ChoiceIn(
                    card_no=d["card_no"],
                    choice=d["choice"],
                    weight=None if d["weight"] is None else float(d["weight"]),
                    response_ms=d["response_ms"],
                )
                for d in decisions
            ],
        )

    def get_user_sessions(
        self, user_id: str, limit: int = 100
    ) -> list[SessionRow]:
        with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
            rows = cur.execute(
                """select s.id, s.batch_id, b.daily_date, s.submitted_at,
                          s.score, s.bonus, s.hit_rate
                   from game_sessions s
                   join game_batches b on b.id = s.batch_id
                   where s.user_id = %s
                   order by s.submitted_at desc nulls last
                   limit %s""",
                (user_id, limit),
            ).fetchall()
        return [
            SessionRow(
                session_id=r["id"],
                batch_id=r["batch_id"],
                daily_date=r["daily_date"],
                submitted_at=r["submitted_at"],
                score=None if r["score"] is None else float(r["score"]),
                bonus=None if r["bonus"] is None else float(r["bonus"]),
                hit_rate=None if r["hit_rate"] is None else float(r["hit_rate"]),
            )
            for r in rows
        ]

    def get_batch_meta(self, batch_id: int) -> BatchMeta | None:
        with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
            row = cur.execute(
                f"select {_META_COLS} from game_batches where id = %s", (batch_id,)
            ).fetchone()
        return None if row is None else _meta_from(row)

    def get_batch_truth(self, batch_id: int) -> list[TruthRow]:
        with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
            rows = cur.execute(
                """select bc.card_no, bc.company_id, c.ticker, bc.name,
                          bc.ret_cum, bc.clue, bc.clue_en, bc.event,
                          bc.result_explanation, bc.result_explanation_en
                   from batch_cards bc join companies c on c.id = bc.company_id
                   where bc.batch_id = %s order by bc.card_no""",
                (batch_id,),
            ).fetchall()
        return [
            TruthRow(
                card_no=r["card_no"],
                company_id=r["company_id"],
                ticker=r["ticker"],
                name=r["name"],
                ret_cum=float(r["ret_cum"]),
                clue=r["clue"] or "",
                event=r["event"],
                clue_en=r.get("clue_en"),
                story=r["result_explanation"] or "",
                story_en=r["result_explanation_en"],
            )
            for r in rows
        ]

    def record_session(
        self,
        user_id: str,
        batch_id: int,
        mode: str,
        score: float,
        bonus: float,
        hit_rate: float | None,
        choices: list[ChoiceIn],
        is_daily: bool = False,
    ) -> int:
        # CP 4.2: ett forsøk per bruker per daily. Det partielle unike indekset
        # uq_session_daily (user_id, batch_id) where is_daily (02 §9) er den
        # atomiske vakten — to samtidige submits kan ikke begge lykkes; den
        # tapende transaksjonen rulles tilbake og meldes som AlreadyPlayed.
        # Øvingsbatcher (is_daily=false) har fri replay.
        try:
            with pool().connection() as conn:
                with conn.cursor() as cur:
                    cur.execute(
                        """insert into game_sessions
                             (user_id, batch_id, mode, is_daily, submitted_at,
                              score, bonus, hit_rate)
                           values (%s, %s, %s, %s, now(), %s, %s, %s)
                           returning id""",
                        (user_id, batch_id, mode, is_daily, score, bonus, hit_rate),
                    )
                    session_id: int = cur.fetchone()[0]
                    cur.executemany(
                        """insert into decisions
                             (session_id, card_no, choice, weight, response_ms)
                           values (%s, %s, %s, %s, %s)""",
                        [
                            (session_id, c.card_no, c.choice, c.weight, c.response_ms)
                            for c in choices
                        ],
                    )
        except UniqueViolation as exc:
            if exc.diag.constraint_name == "uq_session_daily":
                raise AlreadyPlayed() from exc
            raise
        return session_id


_pg_repo: PgRepo | None = None


def get_repo() -> Repo:
    """FastAPI-dependency; testene overstyrer denne med FakeRepo."""
    global _pg_repo
    if _pg_repo is None:
        _pg_repo = PgRepo()
    return _pg_repo


def jsonb(value: dict) -> Jsonb:
    """Helper for seed/tests: wrap a dict for a jsonb parameter."""
    return Jsonb(value)
