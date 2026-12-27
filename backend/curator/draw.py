"""Stratified-with-floor draw (04 §3.2), deterministic via seed.

1 card from the winners (alpha ≥ +θ), 1 from the losers (alpha ≤ −θ), 3
from the rest of the universe. Constraints during the draw: max 2 per
sector, aim for ≥ 2 cap bands, no iconic (already removed by `qualified`).
Cap is a target (relaxed first), sector is hard (04 §11-6).

Balance (docs/reveal.md §4, decided 2026-11-08): "long on everything" is an
equal-weight index and should not beat the index in expectation. Every batch
keeps long-all and short-all below the Oracle level (no two stars for a blind
strategy), and a seeded coin decides whether long-all ends above or below the
index, so it beats the index in about half the rounds.
"""

from __future__ import annotations

import datetime as dt
import random
from collections.abc import Callable

from backend.curator.universe import THETA, Candidate
from backend.scoring import DEFAULT_CONFIG, ScoringConfig, squash

MAX_PER_SECTOR = 2
BATCH_SIZE = 5


class DrawError(Exception):
    pass


def batch_seed(decision_date: dt.date, k: int) -> int:
    return int(decision_date.strftime("%Y%m%d")) * 100 + k


def partition(cands: list[Candidate], theta: float = THETA):
    W = [c for c in cands if c.alpha_ann >= theta]
    L = [c for c in cands if c.alpha_ann <= -theta]
    R = [c for c in cands if -theta < c.alpha_ann < theta]
    return W, L, R


def long_all_up(seed: int) -> bool:
    """Seeded coin: should long-all end above the index in this batch?"""
    return random.Random(seed ^ 0x5EED).random() < 0.5


def blind_scores(alphas: list[float], config: ScoringConfig = DEFAULT_CONFIG
                 ) -> tuple[float, float, float]:
    """(long-all, short-all, hindsight) scores in points (01 §3), from the
    cards' annualized alpha."""
    pts = [squash(a, config.tau) for a in alphas]
    bonus = config.perfect_bonus
    long_all = sum(pts) + (bonus if all(a > 0 for a in alphas) else 0.0)
    short_all = -sum(pts) + (bonus if all(a < 0 for a in alphas) else 0.0)
    ideal = sum(abs(p) for p in pts) + (bonus if all(a != 0 for a in alphas) else 0.0)
    return long_all, short_all, ideal


def balanced(cards: list[Candidate], up: bool, config: ScoringConfig = DEFAULT_CONFIG) -> bool:
    long_all, short_all, ideal = blind_scores([c.alpha_ann for c in cards], config)
    oracle = config.oracle_share * ideal
    if long_all >= oracle or short_all >= oracle:
        return False
    return long_all > 0 if up else long_all <= 0


def _violations(cards: list[Candidate], require_caps: bool) -> bool:
    sectors: dict[str, int] = {}
    for c in cards:
        sectors[c.sector] = sectors.get(c.sector, 0) + 1
    if max(sectors.values()) > MAX_PER_SECTOR:
        return True
    if require_caps and len({c.cap_band for c in cards}) < 2:
        return True
    return False


def draw_batch(
    cands: list[Candidate], seed: int, theta: float = THETA, max_tries: int = 400,
    accept: Callable[[list[Candidate]], bool] | None = None,
) -> list[Candidate]:
    """`accept` is an extra demand on the five cards, e.g. that the round is fair to a
    thinking human (backend.curator.readability). Same seed, same demand, same draw."""
    W, L, _ = partition(cands, theta)
    if not W or not L:
        raise DrawError(f"ingen vinner/taper: |W|={len(W)}, |L|={len(L)}")
    if len(cands) < BATCH_SIZE:
        raise DrawError(f"for lite univers: {len(cands)}")
    rng = random.Random(seed)
    by_id = sorted(cands, key=lambda c: c.company_id)  # stable order for the PRNG
    W_sorted = sorted(W, key=lambda c: c.company_id)
    L_sorted = sorted(L, key=lambda c: c.company_id)
    up = long_all_up(seed)
    # The coin side first; the other side only if this universe cannot make it.
    for side in (up, not up):
        for require_caps in (True, False):
            for _ in range(max_tries):
                w = rng.choice(W_sorted)
                l = rng.choice(L_sorted)
                pool = [c for c in by_id if c.company_id not in (w.company_id, l.company_id)]
                rest = rng.sample(pool, BATCH_SIZE - 2)
                cards = [w, l, *rest]
                if (not _violations(cards, require_caps) and balanced(cards, side)
                            and (accept is None or accept(cards))):
                    rng.shuffle(cards)  # card order carries no information
                    return cards
    raise DrawError("constraints uoppnåelige etter re-trekk")


def replacement_for(card: Candidate, cards: list[Candidate], pool: list[Candidate],
                    seed: int, theta: float = THETA) -> Candidate | None:
    """Seeded replacement for one card that cannot be sealed (04 §11-7): same
    partition (winner / loser / rest) from `pool` (candidates that *can* be
    sealed), not already in the batch, keeping the sector cap. None when the
    partition has nothing left."""
    def part(c: Candidate) -> str:
        return "W" if c.alpha_ann >= theta else ("L" if c.alpha_ann <= -theta else "R")
    others = [c for c in cards if c.company_id != card.company_id]
    used = {c.company_id for c in others}
    sectors = {}
    for c in others:
        sectors[c.sector] = sectors.get(c.sector, 0) + 1
    options = sorted(
        (c for c in pool if part(c) == part(card) and c.company_id not in used
         and sectors.get(c.sector, 0) < MAX_PER_SECTOR),
        key=lambda c: c.company_id,
    )
    if not options:
        return None
    return random.Random(seed ^ card.company_id).choice(options)
