"""Qualified universe at a decision date (04 §3.1) + the data-quality gate.

Pure rules live in `cap_band` / `disqualify`; `qualified` is the DB loader
that feeds them. Everything a card needs (point-in-time FY numbers, prior
FYs, alpha, cap band) is carried on the Candidate so draw and seal never
re-query.
"""

from __future__ import annotations

import datetime as dt
from dataclasses import dataclass, field

from backend.config.targets import Target
from backend.pipeline.financials import fundamentals_asof_many

THETA = 0.10                       # winner/loser partition (04 §3.2)
CAP_LARGE_BN = 10.0                # 2026 USD (04 §5.2)
CAP_MID_BN = 2.0
CAP_FLOOR_BN = 1.0                 # data-quality gate (TODO_pipeline 2026-10-15)
KM_RATIO_RANGE = (0.33, 3.0)       # price_t0·shares vs key-metrics marketCap
MIN_PRIOR_FY = 3                   # 3-year CAGR needs the FY three years back


@dataclass
class Candidate:
    company_id: int
    ticker: str
    name: str
    sector: str              # FMP 11-sector (for the max-2-per-sector rule)
    sector_coarse: str       # shown on the card
    alpha_ann: float
    ret_cum: float
    ret_ann: float
    event: str               # none | acquired | bankruptcy
    price_t0: float
    mktcap_t0: float
    cap_band: str            # small | mid | large
    fy: dict
    prior_fy: list[dict] = field(default_factory=list)
    km_mcap: float | None = None


def cap_band(mktcap_t0: float, cpi_t0: float | None, cpi_anchor: float) -> str:
    """Inflation-adjusted absolute thresholds: same *real* size → same band
    in 1999 and 2022. Without a CPI for t0 the nominal thresholds apply."""
    scale = (cpi_t0 / cpi_anchor) if (cpi_t0 and cpi_anchor) else 1.0
    bn = mktcap_t0 / 1e9
    if bn >= CAP_LARGE_BN * scale:
        return "large"
    if bn >= CAP_MID_BN * scale:
        return "mid"
    return "small"


def disqualify(c: dict) -> str | None:
    """First failing rule, or None when the company is playable."""
    if c.get("iconic"):
        return "iconic"
    if c.get("country") not in (None, "US") or c.get("currency") not in (None, "USD"):
        return "not_us"
    if not c.get("sector_coarse"):
        return "no_sector"
    if not c.get("coverage_ok"):
        return "no_coverage"
    if c.get("alpha_ann") is None:
        return "no_alpha"
    if c.get("is_fy_latest") is False or c.get("is_fy_latest") is None:
        return "interim_filed" if c.get("is_fy_latest") is False else "no_fy"
    if (c.get("n_prior_fy") or 0) < MIN_PRIOR_FY:
        return "short_history"
    if not c.get("cagr_base_ok", True):
        return "no_cagr_base"
    if not c.get("shares_out"):
        return "no_shares"
    if c.get("mktcap_real_bn") is None or c["mktcap_real_bn"] < CAP_FLOOR_BN:
        return "cap_too_small"
    r = c.get("km_ratio")
    if r is not None and not (KM_RATIO_RANGE[0] <= r <= KM_RATIO_RANGE[1]):
        return "cap_ratio"
    if not ratios_plausible(c.get("fy") or {}):
        return "ratio_sanity"
    return None


def ratios_plausible(fy: dict) -> bool:
    """FMP's margin fields do not apply to insurers, agencies and some
    utilities (gross margin 100 %, 0 % or above operating margin; ROIC in
    the thousands). A card with such numbers teaches nothing, so the
    company is left out for that date (found in review 2026-10-18)."""
    def f(k):
        v = fy.get(k)
        return float(v) if v is not None else None
    gm, om, nm, roic, de = (f(k) for k in ("gross_margin", "operating_margin", "net_margin", "roic", "debt_to_equity"))
    if gm is None or om is None or nm is None or roic is None:
        return False
    if not (0.0 < gm < 0.99):
        return False
    if om > gm + 1e-9 or nm > om + 0.25:
        return False
    if abs(roic) > 1.5:
        return False
    if de is not None and abs(de) > 50:
        return False
    return True


def cpi_anchor(conn) -> float:
    row = conn.execute(
        "select cpi from macro_context where cpi is not null order by date desc limit 1"
    ).fetchone()
    return float(row[0]) if row else 0.0


def cpi_at(conn, decision_date: dt.date) -> float | None:
    row = conn.execute(
        "select cpi from macro_context where region='US' and date=%s",
        (decision_date.replace(day=1),),
    ).fetchone()
    return float(row[0]) if row and row[0] is not None else None


_SQL = """
select c.id, c.ticker, c.name, c.sector, c.sector_coarse, c.iconic, c.country, c.currency,
       a.alpha_ann, a.ret_cum, a.ret_ann, a.event, a.price_t0, a.mktcap_t0, a.coverage_ok
from index_constituents ic
join companies c on c.id = ic.company_id
left join alpha_table a on a.company_id = c.id
     and a.decision_date = %s and a.horizon_years = %s
where ic.index_code = 'SP500' and ic.membership @> %s::date
order by c.id
"""


def qualified(conn, target: Target) -> tuple[list[Candidate], dict[str, int]]:
    anchor = cpi_anchor(conn)
    cpi_t0 = cpi_at(conn, target.decision_date)
    rows = conn.execute(
        _SQL, (target.decision_date, target.horizon_years, target.decision_date)
    ).fetchall()
    accounts = fundamentals_asof_many(conn, [r[0] for r in rows if r[14]], target.decision_date)
    out: list[Candidate] = []
    reasons: dict[str, int] = {}
    for (cid, ticker, name, sector, coarse, iconic, country, currency,
         alpha, ret_cum, ret_ann, event, price_t0, mktcap, cov) in rows:
        f = accounts.get(cid)
        fy = f["fy"] if f else None
        shares = fy.get("shares_out_dil") if fy else None
        km = (fy.get("extra") or {}).get("market_cap_km") if fy else None
        mktcap_f = float(mktcap) if mktcap is not None else None
        probe = {
            "iconic": iconic, "country": country, "currency": currency,
            "sector_coarse": coarse, "coverage_ok": cov,
            "alpha_ann": float(alpha) if alpha is not None else None,
            "is_fy_latest": f["is_fy_latest"] if f else None,
            "n_prior_fy": len(f["prior_fy"]) if f else 0,
            "cagr_base_ok": bool(f and len(f["prior_fy"]) >= 3 and (f["prior_fy"][2].get("revenue") or 0) > 0
                                 and (fy.get("revenue") or 0) > 0),
            "shares_out": shares,
            "mktcap_real_bn": (mktcap_f / 1e9 * anchor / cpi_t0)
            if (mktcap_f and cpi_t0 and anchor) else (mktcap_f / 1e9 if mktcap_f else None),
            "km_ratio": (mktcap_f / float(km)) if (mktcap_f and km) else None,
            "fy": fy,
        }
        why = disqualify(probe)
        if why:
            reasons[why] = reasons.get(why, 0) + 1
            continue
        out.append(Candidate(
            company_id=cid, ticker=ticker, name=name, sector=sector or "Ukjent",
            sector_coarse=coarse, alpha_ann=float(alpha), ret_cum=float(ret_cum),
            ret_ann=float(ret_ann), event=event, price_t0=float(price_t0),
            mktcap_t0=mktcap_f, cap_band=cap_band(mktcap_f, cpi_t0, anchor),
            fy=fy, prior_fy=f["prior_fy"], km_mcap=float(km) if km else None,
        ))
    reasons["qualified"] = len(out)
    return out, reasons
