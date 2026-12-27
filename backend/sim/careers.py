"""Simulated careers: does the pace feel right for a person?

  uv run python -m backend.sim.careers        # needs backend/.local (devserver --export)

Players use the rules of thumb from `readability` with a share of coin flips mixed in, so a
"careful" player follows the mixed rule on most cards and a "guesser" flips every time.
Prints rounds per level, money, and when the first tools are affordable.
"""

from __future__ import annotations

import random
import statistics as st

from backend.career import ITEMS, STARS_TO_NEXT, progress, round_money
from backend.curator.readability import RULES, choose, metrics
from backend.devserver import LocalRepo
from backend.schemas import ChoiceIn
from backend.scoring import (
    BenchmarkTruth, CardTruth, blind_best_score, ideal_junior_choices, round_targets, score_junior, stars_earned,
)

PLAYERS = {"careful": 0.15, "casual": 0.45, "guesser": 1.0}   # share of cards decided by a coin
MAX_ROUNDS = 80


def play(repo: LocalRepo, user: str, noise: float, rng: random.Random) -> dict:
    out = {"to_level": {}, "stars": {k: [] for k in range(1, 6)}, "afford": {}, "money": []}
    for n in range(1, MAX_ROUNDS + 1):
        p = progress([(s.level, s.stars, s.money) for s in repo.get_user_sessions(user, 10_000)], [])
        out["to_level"].setdefault(p.level, n - 1)
        for k in ("textbook", "fax", "terminal"):
            if p.level >= ITEMS[k].min_level and p.money >= ITEMS[k].price:
                out["afford"].setdefault(k, n - 1)
        found = repo.next_level_round(user, p.level)
        if found is None:
            break
        meta, cards = found
        bm = BenchmarkTruth(meta.R_m_cum, meta.R_f_cum, meta.horizon_years)
        truth = [CardTruth(t.card_no, t.ret_cum) for t in repo.get_batch_truth(meta.batch_id)]
        calls = {
            c["card_no"]: rng.choice(("long", "short", "cash")) if rng.random() < noise
            else choose(RULES[3], metrics(c["payload"]))
            for c in cards
        }
        res = score_junior(truth, calls, bm)
        ideal = score_junior(truth, ideal_junior_choices(truth, bm), bm).score
        stars = stars_earned(res.score, round_targets(ideal, meta.batch_id, blind_best=blind_best_score(truth, bm)))
        money = round_money(res.score, stars)
        out["stars"][p.level].append(stars)
        out["money"].append(money)
        repo.record_session(user, meta.batch_id, "junior", res.score, 0, None,
                            [ChoiceIn(card_no=k, choice=v) for k, v in calls.items()],
                            level=p.level, stars=stars, money=money)
    return out


def main(n: int = 60) -> None:
    repo = LocalRepo()
    for name, noise in PLAYERS.items():
        repo.sessions.clear()
        runs = [play(repo, f"{name}{i}", noise, random.Random(i)) for i in range(n)]
        print(f"\n{name}: pay per round {st.mean(m for r in runs for m in r['money']):.0f}")
        for lv in range(1, 6):
            s = [x for r in runs for x in r["stars"][lv]]
            at = sorted(r["to_level"].get(lv, MAX_ROUNDS + 1) for r in runs)
            if s:
                print(f"  level {lv}: opens after {at[n // 2]} rounds (slow player {at[int(n * .9)]}),"
                      f" stars {st.mean(s):.2f}, no star {sum(x == 0 for x in s) / len(s):.0%}")
        print("  affordable after:", {k: sorted(r["afford"].get(k, 99) for r in runs)[n // 2] for k in ("textbook", "fax", "terminal")})
    print("\nstars to next level:", STARS_TO_NEXT)


if __name__ == "__main__":
    main()
