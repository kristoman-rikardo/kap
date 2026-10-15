"""Does FMP's security under a ticker match the company the S&P log named?

A ticker can be reassigned after a delisting (BBBY: FMP's 'BBBY' series is
no longer Bed Bath & Beyond). Fetching by ticker would then silently return
another company's history — exactly the survivorship/identity corruption
03 S1.6 warns about. The profile's companyName is compared to our name.
"""

from __future__ import annotations

import re

_STOP = {
    "inc", "corp", "corporation", "co", "company", "the", "plc", "ltd", "limited",
    "holdings", "holding", "group", "class", "a", "b", "c", "of", "and", "&",
    "international", "incorporated", "trust", "llc", "lp", "sa", "nv", "ag",
    "new", "common", "stock", "shares",
}


def tokens(name: str | None) -> list[str]:
    low = re.sub(r"[^a-z0-9& ]+", " ", (name or "").lower())
    return [t for t in low.split() if t not in _STOP and len(t) > 1]


def names_match(ours: str | None, theirs: str | None) -> bool:
    """True when the first significant token agrees or the token sets overlap
    at least half (Jaccard). Empty names never match."""
    a, b = tokens(ours), tokens(theirs)
    if not a or not b:
        return False
    if a[0] == b[0]:
        return True
    inter = len(set(a) & set(b))
    union = len(set(a) | set(b))
    return inter / union >= 0.5
