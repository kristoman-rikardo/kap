"""Card arithmetic at seal (04 §5.2): price-dependent multiples, 3-year
CAGR, banded macro. Pure; raises on inputs the qualification gate should
have removed, never guesses.
"""

from __future__ import annotations

from backend.config.bands import gdp_band, inflation_band
from backend.schemas import Fundamentals, Growth, Macro

_LEVEL = {"low": "lav", "neutral": "nøytral", "high": "høy"}
_DIR = {"rising": "stigende", "flat": "flat", "falling": "fallende"}


def _f(v) -> float | None:
    return float(v) if v is not None else None


def fundamentals_for(fy: dict, price_t0: float) -> Fundamentals:
    eps = _f(fy.get("eps"))
    revenue = _f(fy.get("revenue"))
    shares = _f(fy.get("shares_out_dil"))
    if not revenue or not shares:
        raise ValueError("revenue/shares mangler — kortet skulle vært filtrert")
    pe = price_t0 / eps if (eps is not None and eps > 0) else None
    ps = price_t0 / (revenue / shares)
    return Fundamentals(
        pe=round(pe, 2) if pe is not None else None,
        ps=round(ps, 2),
        debt_to_equity=round(_f(fy.get("debt_to_equity")) or 0.0, 2),
        gross_margin=round(_f(fy.get("gross_margin")) or 0.0, 3),
        operating_margin=round(_f(fy.get("operating_margin")) or 0.0, 3),
        net_margin=round(_f(fy.get("net_margin")) or 0.0, 3),
        roic=round(_f(fy.get("roic")) or 0.0, 3),
    )


def _cagr(now: float | None, then: float | None, years: int = 3) -> float | None:
    if now is None or then is None or now <= 0 or then <= 0:
        return None
    return (now / then) ** (1.0 / years) - 1.0


def growth_for(fy: dict, prior_fy: list[dict]) -> Growth:
    """3-year CAGR uses the FY three years back (prior_fy[2], newest first)."""
    if len(prior_fy) < 3:
        raise ValueError("trenger tre tidligere FY for 3-års CAGR")
    base = prior_fy[2]
    rev = _cagr(_f(fy.get("revenue")), _f(base.get("revenue")))
    if rev is None:
        raise ValueError("omsetning mangler for CAGR")
    eps = _cagr(_f(fy.get("eps")), _f(base.get("eps")))
    return Growth(rev_cagr_3y=round(rev, 4), eps_cagr_3y=round(eps, 4) if eps is not None else None)


def macro_for_card(macro_row: dict, sector_sentiment: str) -> Macro:
    return Macro(
        rate_level=_LEVEL.get(macro_row.get("rate_level"), "ukjent"),
        rate_direction=_DIR.get(macro_row.get("rate_direction"), "ukjent"),
        inflation_band=inflation_band(macro_row.get("inflation")),
        gdp_band=gdp_band(macro_row.get("gdp_growth")),
        sector_sentiment=sector_sentiment,
    )


def difficulty(alphas: list[float]) -> float:
    """Alpha spread in the deck; low spread = hard (04 §5.6)."""
    return round(max(alphas) - min(alphas), 4)
