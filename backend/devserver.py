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
from collections import Counter

from fastapi import Request

DATA = pathlib.Path(__file__).parent / ".local" / "rounds.json"


def export() -> None:
    from psycopg.rows import dict_row

    from backend.db import pool

    with pool().connection() as conn, conn.cursor(row_factory=dict_row) as cur:
        batches = cur.execute(
            """select id, mode, decision_date, horizon_years, is_daily, daily_date,
                      r_m_cum::float, r_f_cum::float, intro, intro_en, level, level_order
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
        dossiers = {
            (d["batch_id"], d["card_no"]): {k: d[k] for k in ("sector", "marks", "history")}
            for d in cur.execute("select * from card_dossiers").fetchall()
        }
    pool().close()
    for c in cards:
        c["dossier"] = dossiers.get((c["batch_id"], c["card_no"]))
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

    def __init__(self, batches: list[dict] | None = None) -> None:
        batches = json.loads(DATA.read_text()) if batches is None else batches
        self.batches = {b["id"]: b for b in batches}
        self.dailies = [b for b in self.batches.values() if b["is_daily"]]
        self.sessions: list[dict] = []
        self.items: dict[str, dict[str, int]] = {}
        self.gifts: dict[str, int] = {}

    def _meta(self, b: dict, daily: bool | None = None):
        from backend.repo import BatchMeta

        is_daily = b["is_daily"] if daily is None else daily
        return BatchMeta(
            batch_id=b["id"], mode=b["mode"], status="live",
            decision_date=dt.date.fromisoformat(b["decision_date"]),
            horizon_years=b["horizon_years"],
            daily_date=dt.date.today() if is_daily else None,
            R_m_cum=b["r_m_cum"], R_f_cum=b["r_f_cum"],
            intro=b["intro"] or {}, intro_en=b["intro_en"], is_daily=is_daily, level=b["level"],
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

    def get_cards(self, batch_id):
        return self._cards(self.batches[batch_id])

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
                       is_daily=False, level=None, stars=0, money=0) -> int:
        from backend.repo import AlreadyPlayed

        if self.get_user_session_for_batch(user_id, batch_id):
            raise AlreadyPlayed()
        self.sessions.append(dict(
            id=len(self.sessions) + 1, user_id=user_id, batch_id=batch_id, score=score,
            bonus=bonus, hit_rate=hit_rate, choices=choices, is_daily=is_daily,
            level=level, stars=stars, money=money,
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

        mine = self._mine(user_id)
        rows = [
            SessionRow(s["id"], s["batch_id"], s["at"].date() if s["is_daily"] else None,
                       s["at"], s["score"], s["bonus"], s["hit_rate"], s["level"], s["stars"], s["money"])
            for s in reversed(mine)
        ][:limit]
        if limit > 100 and user_id in self.gifts:  # only the money sum asks for everything
            rows.append(SessionRow(0, 0, None, None, 0, 0, None, None, 0, self.gifts[user_id]))
        return rows

    def _mine(self, user_id):
        return [s for s in self.sessions if s["user_id"] == user_id]

    def next_level_round(self, user_id, level):
        from backend.career import pick_round

        mine = self._mine(user_id)
        done = {s["batch_id"] for s in mine}
        played = [self.batches[s["batch_id"]] for s in mine]
        pick = pick_round(
            [{"id": b["id"], "order": b["level_order"], "date": b["decision_date"],
              "companies": [c["company_id"] for c in b["cards"]]}
             for b in self.batches.values() if b["level"] == level and b["id"] not in done],
            {(b["decision_date"], c["company_id"]) for b in played for c in b["cards"]},
            Counter(b["decision_date"] for b in played),
        )
        if pick is None:
            return None
        b = self.batches[pick["id"]]
        return self._meta(b), self._cards(b)

    def level_counts(self, user_id):
        done = {s["batch_id"] for s in self._mine(user_id)}
        out = {}
        for b in self.batches.values():
            if b["level"]:
                played, total = out.get(b["level"], (0, 0))
                out[b["level"]] = (played + (b["id"] in done), total + 1)
        return out

    def get_dossiers(self, batch_id):
        return {c["card_no"]: c["dossier"] for c in self.batches[batch_id]["cards"] if c["dossier"]}

    def get_items(self, user_id):
        return dict(self.items.get(user_id, {}))

    def buy_item(self, user_id, item):
        from backend.career import progress, why_not_buy

        owned = self.items.setdefault(user_id, {})
        rows = self.get_user_sessions(user_id, 100_000)
        p = progress([(s.level, s.stars, s.money) for s in rows], owned.values())
        why = why_not_buy(item, p, owned)
        if why is None:
            owned[item.key] = item.price
        return why

    def others(self, user_id, batch_id, score):
        rest = [s["score"] for s in self.sessions if s["batch_id"] == batch_id and s["user_id"] != user_id]
        return len(rest), sum(x < score for x in rest)

    def call_record(self, user_id):
        out = {}
        for s in self._mine(user_id):
            b = self.batches[s["batch_id"]]
            ret = {c["card_no"]: c["ret_cum"] for c in b["cards"]}
            for c in s["choices"]:
                if c.choice != "cash":
                    right, total = out.get(c.choice, (0, 0))
                    hit = (c.choice == "long") == (ret[c.card_no] > b["r_m_cum"])
                    out[c.choice] = (right + hit, total + 1)
        return out

    def best_buys(self, user_id, limit=3):
        best = {}
        for s in self._mine(user_id):
            b = self.batches[s["batch_id"]]
            calls = {c.card_no: c.choice for c in s["choices"]}
            for c in b["cards"]:
                if calls[c["card_no"]] == "long" and c["ret_cum"] >= 1 and c["ret_cum"] > b["r_m_cum"]:
                    best[c["name"]] = max(best.get(c["name"], 0), c["ret_cum"])
        return sorted(best.items(), key=lambda x: -x[1])[:limit]

    def advance(self, user_id, level, money):
        """Put a test player on a level with money, as if earlier rounds were played."""
        from backend.career import STARS_TO_NEXT

        for lv in range(1, level):
            for _ in range(-(-STARS_TO_NEXT[lv] // 3)):
                b = next(x for x in self.batches.values() if x["level"] == lv
                         and x["id"] not in {s["batch_id"] for s in self._mine(user_id)})
                from backend.schemas import ChoiceIn

                self.record_session(user_id, b["id"], "junior", 0, 0, None,
                                    [ChoiceIn(card_no=c["card_no"], choice="cash") for c in b["cards"]],
                                    level=lv, stars=3, money=0)
        self.gifts[user_id] = self.gifts.get(user_id, 0) + money


def build_app():
    from backend.auth import current_user
    from backend.main import app
    from backend.repo import get_repo

    repo = LocalRepo()

    def dev_user(request: Request) -> str:
        return request.headers.get("Authorization", "Bearer dev").removeprefix("Bearer ")

    app.dependency_overrides[get_repo] = lambda: repo
    app.dependency_overrides[current_user] = dev_user

    @app.post("/dev/advance")
    def advance(user: str, level: int = 1, money: int = 0) -> dict:
        repo.advance(user, level, money)
        return {"ok": True}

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
