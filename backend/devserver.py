"""Local play server: the real API on exported rounds, with no writes to the database.

  uv run python -m backend.devserver --export          # once; writes backend/.local/ (gitignored)
  uv run python -m backend.devserver [--port 8000]     # play against it

Sessions live in memory. Any bearer token is accepted and is the user id, so test players
are separate. This module is never imported by backend.main and must never be deployed.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import pathlib

from fastapi import Request

DATA = pathlib.Path(__file__).parent / ".local" / "rounds.json"


def export() -> None:
    from psycopg.rows import dict_row

    from backend.db import pool

    with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
        batches = cur.execute(
            """select id, mode, decision_date, horizon_years, is_daily, daily_date,
                      r_m_cum::float, r_f_cum::float, intro, intro_en
               from game_batches where status in ('sealed','live')
                 and curator_version is not null order by id"""
        ).fetchall()
        cards = cur.execute(
            """select bc.batch_id, bc.card_no, bc.company_id, c.ticker, bc.name,
                      bc.ret_cum::float, bc.clue, bc.clue_en, bc.result_explanation,
                      bc.result_explanation_en, bc.event, bc.public_payload
               from batch_cards bc join companies c on c.id = bc.company_id
               order by 1, 2"""
        ).fetchall()
    pool().close()
    by_batch: dict[int, list] = {}
    for c in cards:
        by_batch.setdefault(c["batch_id"], []).append(c)
    for b in batches:
        b["cards"] = by_batch.get(b["id"], [])
    DATA.parent.mkdir(exist_ok=True)
    DATA.write_text(json.dumps(batches, default=str, ensure_ascii=False))
    print("rounds:", len(batches), "->", DATA)


class LocalRepo:
    """Repo over the exported rounds. Dailies rotate by date; everything is live."""

    def __init__(self) -> None:
        self.batches = {b["id"]: b for b in json.loads(DATA.read_text())}
        self.dailies = [b for b in self.batches.values() if b["is_daily"]]
        self.sessions: list[dict] = []

    def _meta(self, b: dict, daily: bool | None = None):
        from backend.repo import BatchMeta

        is_daily = b["is_daily"] if daily is None else daily
        return BatchMeta(
            batch_id=b["id"], mode=b["mode"], status="live",
            decision_date=dt.date.fromisoformat(b["decision_date"]),
            horizon_years=b["horizon_years"],
            daily_date=dt.date.today() if is_daily else None,
            R_m_cum=b["r_m_cum"], R_f_cum=b["r_f_cum"],
            intro=b["intro"] or {}, intro_en=b["intro_en"], is_daily=is_daily,
        )

    @staticmethod
    def _cards(b: dict) -> list[dict]:
        return [{"card_no": c["card_no"], "payload": c["public_payload"]} for c in b["cards"]]

    def get_live_daily(self):
        today = dt.date.today().isoformat()
        b = next((x for x in self.dailies if x["daily_date"] == today), None)
        b = b or self.dailies[dt.date.today().toordinal() % len(self.dailies)]
        return self._meta(b), self._cards(b)

    def get_batch_meta(self, batch_id: int):
        b = self.batches.get(batch_id)
        return self._meta(b) if b else None

    def get_batch_truth(self, batch_id: int):
        from backend.repo import TruthRow

        return [
            TruthRow(
                card_no=c["card_no"], company_id=c["company_id"], ticker=c["ticker"],
                name=c["name"], ret_cum=c["ret_cum"], clue=c["clue"] or "",
                event=c["event"], clue_en=c["clue_en"],
                story=c["result_explanation"] or "", story_en=c["result_explanation_en"],
            )
            for c in self.batches[batch_id]["cards"]
        ]

    def record_session(self, user_id, batch_id, mode, score, bonus, hit_rate, choices,
                       is_daily=False) -> int:
        from backend.repo import AlreadyPlayed

        if self.get_user_session_for_batch(user_id, batch_id):
            raise AlreadyPlayed()
        self.sessions.append(dict(
            id=len(self.sessions) + 1, user_id=user_id, batch_id=batch_id, score=score,
            bonus=bonus, hit_rate=hit_rate, choices=choices, is_daily=is_daily,
            at=dt.datetime.now(dt.timezone.utc),
        ))
        return len(self.sessions)

    def get_user_session_for_batch(self, user_id, batch_id):
        from backend.repo import PlayedSession

        for s in self.sessions:
            if s["user_id"] == user_id and s["batch_id"] == batch_id:
                return PlayedSession(s["id"], s["score"], s["bonus"], s["hit_rate"], s["choices"])
        return None

    def get_user_sessions(self, user_id, limit=100):
        from backend.repo import SessionRow

        mine = [s for s in self.sessions if s["user_id"] == user_id]
        return [
            SessionRow(s["id"], s["batch_id"], s["at"].date() if s["is_daily"] else None,
                       s["at"], s["score"], s["bonus"], s["hit_rate"])
            for s in reversed(mine)
        ][:limit]


def build_app():
    from backend.auth import current_user
    from backend.main import app
    from backend.repo import get_repo

    repo = LocalRepo()

    def dev_user(request: Request) -> str:
        return request.headers.get("Authorization", "Bearer dev").removeprefix("Bearer ")

    app.dependency_overrides[get_repo] = lambda: repo
    app.dependency_overrides[current_user] = dev_user
    app.state.repo = repo
    return app


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--export", action="store_true")
    ap.add_argument("--port", type=int, default=8000)
    args = ap.parse_args()
    if args.export:
        export()
    else:
        import uvicorn

        uvicorn.run(build_app(), host="127.0.0.1", port=args.port, log_level="warning")
