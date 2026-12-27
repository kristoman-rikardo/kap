"""How well a round rewards ordinary human reasoning (design 2026-12-27).

Language models recognise companies, so their scores say little about people. Four rules of
thumb a person could use on the same card are scored instead. Their mean is the round's
readability: high means thinking pays, near zero means a close call, strongly negative means
a trap where every sensible rule loses.
"""

from __future__ import annotations

from backend.scoring import DEFAULT_CONFIG, annualize, squash

# Below this a round teaches that thinking does not pay. About a third of the rounds.
TRAP = -60.0


def _value(c: dict) -> float:
    pe, ps = c["pe"], c["ps"]
    s = 1.0 if pe and pe < 15 else (-1.0 if not pe or pe > 28 else 0.0)
    return s + (0.5 if ps < 1 else -0.5 if ps > 4 else 0.0)


def _quality(c: dict) -> float:
    s = 1.0 if c["roic"] > 0.13 else (-1.0 if c["roic"] < 0.05 else 0.0)
    s += 1.0 if c["operating"] > 0.15 else (-1.0 if c["operating"] < 0.05 else 0.0)
    return s - (1.0 if c["debt"] > 2 or c["debt"] < 0 else 0.0)


def _growth(c: dict) -> float:
    eps = c["eps"] if c["eps"] is not None else -1.0
    s = 1.0 if c["revenue"] > 0.10 else (-1.0 if c["revenue"] < 0.02 else 0.0)
    return s + (1.0 if eps > 0.12 else -1.0 if eps < 0 else 0.0)


def _mix(c: dict) -> float:
    return _value(c) + _quality(c) + 0.5 * _growth(c)


RULES = (_value, _quality, _growth, _mix)


def metrics(payload: dict) -> dict:
    """The nine numbers on a card under the names the app uses."""
    f, g = payload["fundamentals"], payload["growth"]
    return {
        "pe": f["pe"], "ps": f["ps"], "debt": f["debt_to_equity"], "gross": f["gross_margin"],
        "operating": f["operating_margin"], "net": f["net_margin"], "roic": f["roic"],
        "revenue": g["rev_cagr_3y"], "eps": g["eps_cagr_3y"],
    }


def choose(rule, card: dict) -> str:
    s = rule(card)
    return "long" if s >= 0.5 else "short" if s <= -0.5 else "cash"


def rule_scores(cards: list[dict], alphas: list[float], alpha_cash: float) -> list[float]:
    """Points per rule for one round, scored like a player (01 §3), bonus included."""
    out = []
    for rule in RULES:
        a = []
        for card, alpha in zip(cards, alphas, strict=True):
            c = choose(rule, card)
            a.append(alpha if c == "long" else -alpha if c == "short" else alpha_cash)
        bonus = DEFAULT_CONFIG.perfect_bonus if all(x > 0 for x in a) else 0.0
        out.append(sum(squash(x) for x in a) + bonus)
    return out


def readability(cards: list[dict], returns: list[float], R_m: float, R_f: float, years: float) -> float:
    r_m, r_f = annualize(R_m, years), annualize(R_f, years)
    s = rule_scores(cards, [annualize(R, years) - r_m for R in returns], r_f - r_m)
    return sum(s) / len(s)
