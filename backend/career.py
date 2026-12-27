"""Levels, money and the office shop. Pure rules; no I/O.

Money and level are always derived from logged sessions, so there is no balance a client
could change and nothing that can drift.
"""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass

LEVELS = (1, 2, 3, 4, 5)
# Stars earned on a level before the next one opens. A sensible player averages 1.8 stars
# on level 1 and 0.7 on level 4, so each level takes three to eight rounds.
STARS_TO_NEXT = {1: 4, 2: 5, 3: 5, 4: 5}

BASE_PAY = 50      # a finished round always pays something
STAR_PAY = 75


@dataclass(frozen=True)
class Item:
    key: str
    price: int
    min_level: int = 1
    tool: bool = False


SHOP: tuple[Item, ...] = (
    Item("lamp", 150),
    Item("plant", 250),
    Item("textbook", 250, tool=True),
    Item("rug", 450),
    Item("clock", 500, 2),
    Item("fax", 800, 2, tool=True),
    Item("bookshelf", 900, 2),
    Item("armchair", 1200, 3),
    Item("terminal", 1500, 3, tool=True),
    Item("painting", 1800, 4),
    Item("globe", 2200, 4),
    Item("train", 3500, 5),
)
ITEMS = {i.key: i for i in SHOP}


def round_money(score: float, stars: int) -> int:
    """What a finished round pays: showing up, points above the index, and stars."""
    return BASE_PAY + max(0, round(score)) + STAR_PAY * stars


@dataclass(frozen=True)
class Progress:
    level: int                    # highest open level
    stars: dict[int, int]         # earned per level
    earned: int
    spent: int

    @property
    def money(self) -> int:
        return self.earned - self.spent


def progress(sessions: Iterable[tuple[int | None, int, int]], prices: Iterable[int]) -> Progress:
    """`sessions` is (level, stars, money) per finished round, daily cases with level None."""
    stars = dict.fromkeys(LEVELS, 0)
    earned = 0
    for level, s, money in sessions:
        earned += money
        if level is not None:
            stars[level] += s
    top = 1
    while top in STARS_TO_NEXT and stars[top] >= STARS_TO_NEXT[top]:
        top += 1
    return Progress(level=top, stars=stars, earned=earned, spent=sum(prices))


def why_not_buy(item: Item | None, p: Progress, owned: Iterable[str]) -> str | None:
    """Error code when the item cannot be bought, else None."""
    if item is None:
        return "UNKNOWN_ITEM"
    if item.key in owned:
        return "ALREADY_OWNED"
    if item.min_level > p.level:
        return "LEVEL_TOO_LOW"
    if item.price > p.money:
        return "NOT_ENOUGH_MONEY"
    return None


def pick_round(candidates: list[dict], seen: set[tuple[str, int]], dates: dict[str, int]) -> dict | None:
    """The next round on a level. `candidates` are unplayed rounds with `order`, `date` and
    `companies`. Fewest companies met at the same date comes first (the answer is known),
    then the least worn period (players recognise the market they just played) and fewest
    companies met at any date, then the easier round. `dates` is how often each period has
    been played."""
    if not candidates:
        return None
    met = {cid for _, cid in seen}
    return min(
        candidates,
        key=lambda c: (
            sum((c["date"], cid) in seen for cid in c["companies"]),
            2 * dates.get(c["date"], 0) + sum(cid in met for cid in c["companies"]),
            c["order"],
        ),
    )
