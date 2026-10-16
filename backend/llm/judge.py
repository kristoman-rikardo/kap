"""The three gates on card-facing text (03 §7.2, 04 §5.7): deterministic
regex, adversarial company judge, adversarial epoch judge. Pure helpers;
the batch calls live in narratives.py / macro_text.py.
"""

from __future__ import annotations

import re

from backend.llm.prompts import FORBIDDEN_EPOCH_TERMS
from backend.pipeline.names import names_match, tokens

_YEAR = re.compile(r"\b(19[89]\d|20[0-3]\d)\b")
_MONEY = re.compile(r"(\$|\bUSD\b|\bdollar|\bmrd\b|\bmilliard|\bmillion\b|\bmillioner\b|\bkr\b)", re.I)
_MIN_TOKEN = 4


def _word(term: str) -> re.Pattern:
    return re.compile(r"(?<![\w&])" + re.escape(term) + r"(?![\w&])", re.I)


def _prefix(term: str) -> re.Pattern:
    """Epoch terms match Norwegian inflections too: finanskrise(n|r|ne)."""
    return re.compile(r"(?<![\w&])" + re.escape(term) + r"\w{0,3}(?![\w&])", re.I)


def regex_hits(text: str, name: str | None, ticker: str | None,
               aliases: list[str] | None = None) -> list[str]:
    """Every forbidden string found in `text`: name tokens, ticker, aliases,
    epoch terms, 4-digit years, currency/amount markers."""
    hits: list[str] = []
    low = text or ""
    for tok in tokens(name):
        if len(tok) >= _MIN_TOKEN and _word(tok).search(low):
            hits.append(f"navn:{tok}")
    if ticker and len(ticker) >= 3 and _word(ticker).search(low):
        hits.append(f"ticker:{ticker}")
    for a in aliases or []:
        a = (a or "").strip()
        if len(a) >= _MIN_TOKEN and _word(a).search(low):
            hits.append(f"alias:{a}")
    for term in FORBIDDEN_EPOCH_TERMS:
        if _prefix(term).search(low):
            hits.append(f"epoke:{term}")
    for y in _YEAR.findall(low):
        hits.append(f"årstall:{y}")
    m = _MONEY.search(low)
    if m:
        hits.append(f"beløp:{m.group(0)}")
    return hits


TOP_N = 1  # 2026-10-16: first guess only (was top-3; 03 §7.2 updated)


def company_hit(guesses: list[dict], name: str, ticker: str, top_n: int = TOP_N) -> dict | None:
    """The guess that identifies the company (ticker or name match) among
    the first `top_n` guesses, or None."""
    for g in (guesses or [])[:top_n]:
        gt = (g.get("ticker") or "").strip().upper().replace(".", "-")
        if gt and gt == ticker.upper().replace(".", "-"):
            return g
        if names_match(name, g.get("company")):
            return g
    return None


def epoch_hit(year: int | None, decision_year: int, tol: int = 2) -> bool:
    return year is not None and abs(int(year) - decision_year) <= tol
