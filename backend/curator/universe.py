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
    price_t0: float          # what a share really cost, for P/E and P/S (see market_value_at)
    mktcap_t0: float         # the market value behind it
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


def market_value_at(km_mcap: float, move: float) -> float:
    """Market value at the decision date: the reported value at the fiscal year end times how
    far the share moved since. The stored prices are adjusted for every dividend paid up to
    today, so in 1999 they show about half of what a share cost. They are right for returns
    and for the move over a few months, and wrong for any ratio with a price in it."""
    return km_mcap * move


def accounts_broken(fy: dict, prior: list[dict]) -> str | None:
    """Reported years that do not belong together (found by a play tester 2026-12-27):
    a missing year, two companies joined under one ticker, or per-share numbers on another
    basis than the totals."""
    years = [fy, *prior][:4]
    ends = [y["period_date"] for y in years]
    if any(not 330 < (a - b).days < 400 for a, b in zip(ends, ends[1:])):
        return "year_missing"
    sales = [y["revenue"] for y in [fy, *prior] if y.get("revenue")]
    if any(not 1 / 3 < a / b < 3 for a, b in zip(sales, sales[1:])):
        return "sales_jump"
    eps, shares, net = fy.get("eps"), fy.get("shares_out_dil"), fy.get("net_income")
    if eps and shares and net and abs(eps * shares / net - 1) > 0.35:
        return "per_share_mismatch"
    return None


STALE_MONTHS = 4


def frozen_prices(conn, company_ids: list[int], start: dt.date, end: dt.date) -> set[int]:
    """Companies whose stored price stands exactly still for STALE_MONTHS month-ends inside the
    horizon. The series ended and was padded, so the return on the card would be made up.
    A company that was bought is held at the offer price on purpose and is not counted."""
    rows = conn.execute(
        """select company_id from (
             select company_id, adj_close,
                    count(*) over (partition by company_id, grp) as same
             from (select company_id, date, adj_close,
                          row_number() over (partition by company_id order by date)
                          - row_number() over (partition by company_id, adj_close order by date) as grp0,
                          adj_close || '/' || (row_number() over (partition by company_id order by date)
                          - row_number() over (partition by company_id, adj_close order by date)) as grp
                   from prices where company_id = any(%s) and date between %s and %s) x) y
           where same >= %s group by company_id""",
        (company_ids, start, end, STALE_MONTHS),
    ).fetchall()
    return {r[0] for r in rows}


MAX_INDEX_DAYS = 120   # the index may stand in for the share over a quarter, not over a year


def moves_since_year_end(conn, year_ends: dict[int, dt.date], t0: dt.date) -> dict[int, float]:
    """Share price at t0 over the price at each company's fiscal year end. Its own series where
    it reaches back that far, else the index if the year ended recently. Companies with neither
    are left out: their price at t0 is not known."""
    ids = list(year_ends)
    series: dict[int, list] = {}
    for cid, d, p in conn.execute(
        """select company_id, date, adj_close::float from prices
           where company_id = any(%s) and date between %s::date - 500 and %s::date + 7 order by date""",
        (ids, t0, t0),
    ):
        series.setdefault(cid, []).append((d, p))
    index = conn.execute(
        "select date, tr_close::float from index_prices where date between %s::date - 500 and %s order by date",
        (t0, t0),
    ).fetchall()

    def near(points, day, limit):
        hit = min(points, key=lambda x: abs((x[0] - day).days), default=None)
        return hit[1] if hit and abs((hit[0] - day).days) <= limit else None

    out = {}
    for cid, end in year_ends.items():
        own = series.get(cid, [])
        a, b = near(own, end, 8), near(own, t0, 8)
        if not (a and b) and (t0 - end).days <= MAX_INDEX_DAYS:
            a, b = near(index, end, 8), near(index, t0, 8)
        if a and b:
            out[cid] = b / a
    return out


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
    if c.get("accounts"):
        return c["accounts"]
    if c.get("frozen"):
        return "frozen_prices"
    if not c.get("price_known", True):
        return "price_unknown"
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
    moves = moves_since_year_end(conn, {i: f["fy"]["period_date"] for i, f in accounts.items()}, target.decision_date)
    frozen = frozen_prices(conn, [r[0] for r in rows if r[13] != "acquired"], target.decision_date, target.t1_nominal)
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
            "accounts": accounts_broken(fy, f["prior_fy"]) if fy else None,
            "frozen": cid in frozen,
            "price_known": not (km and fy) or cid in moves,
        }
        why = disqualify(probe)
        if why:
            reasons[why] = reasons.get(why, 0) + 1
            continue
        value = market_value_at(float(km), moves[cid]) if km else mktcap_f
        out.append(Candidate(
            company_id=cid, ticker=ticker, name=name, sector=sector or "Ukjent",
            sector_coarse=coarse, alpha_ann=float(alpha), ret_cum=float(ret_cum),
            ret_ann=float(ret_ann), event=event, price_t0=value / float(shares),
            mktcap_t0=value, cap_band=cap_band(value, cpi_t0, anchor),
            fy=fy, prior_fy=f["prior_fy"], km_mcap=float(km) if km else None,
        ))
    reasons["qualified"] = len(out)
    return out, reasons
