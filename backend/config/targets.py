"""The eight decision dates (spec §1). Only source of truth for dates and H.

All dates are April 1 (just after December fiscal-year 10-K filings, so the
FY-eligibility rule in 04 §2.1 passes for most of the index), horizons chosen
so every t1 is finished history (01 §6.7), regimes spanning bull, bear and
flat (04 §4).
"""

from __future__ import annotations

import datetime as dt
from dataclasses import dataclass


@dataclass(frozen=True)
class Target:
    decision_date: dt.date
    horizon_years: int

    @property
    def t1_nominal(self) -> dt.date:
        d = self.decision_date
        return d.replace(year=d.year + self.horizon_years)


TARGETS: list[Target] = [
    Target(dt.date(1999, 4, 1), 5),  # dotcom top -> bear
    Target(dt.date(2000, 4, 3), 5),  # bear years added 2026-10-16: the lesson
    Target(dt.date(2001, 4, 2), 5),  #   "flat or green again in four years" is
    Target(dt.date(2003, 4, 1), 5),  #   easiest to forget inside a bear market
    Target(dt.date(2007, 4, 2), 5),  # top -> financial crisis
    Target(dt.date(2008, 4, 1), 5),  # inside the crisis
    Target(dt.date(2009, 4, 1), 5),  # trough -> strong bull
    Target(dt.date(2012, 4, 2), 5),  # steady bull
    Target(dt.date(2016, 4, 1), 5),  # late bull
    Target(dt.date(2020, 4, 1), 3),  # covid trough
    Target(dt.date(2022, 4, 1), 3),  # rate shock, flat/down
]


def target_for(decision_date: dt.date) -> Target:
    for t in TARGETS:
        if t.decision_date == decision_date:
            return t
    raise KeyError(f"Ukjent beslutningsdato: {decision_date}")
