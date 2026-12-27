"""Build the career from sealed practice rounds.

  uv run python -m backend.curator.career_rounds --draw 16    # more rounds, free
  uv run python -m backend.curator.career_rounds --build      # levels + tool data (idempotent)
  uv run python -m backend.curator.career_rounds --publish    # sealed -> live, after your approval
  uv run python -m backend.curator.career_rounds --status

`--build` measures readability, leaves traps out, sorts the rest into five levels and writes
the tool data for every sealed or live card, dailies excluded (tools never work there).
"""

from __future__ import annotations

import argparse
import statistics
from concurrent.futures import ThreadPoolExecutor

from psycopg.rows import dict_row
from psycopg.types.json import Jsonb

from backend.career import LEVELS
from backend.config.targets import target_for
from backend.curator.draw import batch_seed
from backend.curator.readability import (
    MAX_MISLEADING, MISLEADING_PENALTY, TRAP, candidate_metrics, fair, metrics, misleading, readability,
)
from backend.scoring import annualize

MAX_PER_DATE = 6        # per level, so no level becomes "the one about the year 2000"
MIN_PEERS = 6           # fewer than this and the sector's typical number means nothing
MAX_MARKS = 3
HISTORY_YEARS = 5
# Taken out by hand after play tests: within the limits, but upbeat or level cards that lost badly.
RETIRED = {200, 446}


def assign_levels(rounds: list[dict]) -> dict[int, tuple[int, int]]:
    """{batch_id: (level, order)}. `rounds` have id, date, readability, misleading. Easiest
    first, split evenly, at most MAX_PER_DATE from one date on a level (the rest move on)."""
    left = sorted(
        (r for r in rounds if r["readability"] >= TRAP and r["misleading"] <= MAX_MISLEADING),
        key=lambda r: (MISLEADING_PENALTY * r["misleading"] - r["readability"], r["id"]),
    )
    size = -(-len(left) // len(LEVELS))
    out: dict[int, tuple[int, int]] = {}
    for level in LEVELS:
        per_date: dict = {}
        picked, rest = [], []
        for r in left:
            full = len(picked) >= size or per_date.get(r["date"], 0) >= MAX_PER_DATE
            if full:
                rest.append(r)
            else:
                picked.append(r)
                per_date[r["date"]] = per_date.get(r["date"], 0) + 1
        for order, r in enumerate(picked):
            out[r["id"]] = (level, order)
        left = rest
    return out


def sector_medians(peers: list[dict]) -> dict[str, float]:
    out = {}
    for k in ("pe", "ps", "debt", "gross", "operating", "net", "roic", "revenue", "eps"):
        v = [p[k] for p in peers if p[k] is not None]
        if len(v) >= MIN_PEERS:
            out[k] = round(statistics.median(v), 4)
    return out


# How far from the sector a number must be to earn a pencil mark: ratios by factor,
# percentages by points.
_FACTOR = {"pe": 1.6, "ps": 2.0, "debt": 2.0}
_POINTS = {"gross": 0.15, "operating": 0.08, "net": 0.06, "roic": 0.07, "revenue": 0.08, "eps": 0.15}


def marks(card: dict, sector: dict[str, float]) -> list[dict]:
    """The numbers that stand out most for the sector, at most MAX_MARKS."""
    found = []
    for k, m in sector.items():
        v = card[k]
        if k == "pe" and v is None:
            found.append((3.0, {"metric": k, "level": "loss"}))
            continue
        if v is None:
            continue
        if k in _FACTOR:
            if k == "pe" and v >= 40:  # dear whatever the sector thinks of itself
                found.append((max(2.5, v / m / _FACTOR[k]), {"metric": k, "level": "high"}))
            elif k == "debt" and v >= 0 and max(v, m) < 1:
                pass  # little debt either way tells nothing
            elif k == "debt" and v < 0:
                found.append((3.0, {"metric": k, "level": "high"}))
            elif m > 0 and v > 0:
                ratio = max(v / m, m / v)
                if ratio >= _FACTOR[k]:
                    found.append((ratio / _FACTOR[k], {"metric": k, "level": "high" if v > m else "low"}))
        elif abs(v - m) >= _POINTS[k]:
            found.append((abs(v - m) / _POINTS[k], {"metric": k, "level": "high" if v > m else "low"}))
    found.sort(key=lambda x: -x[0])
    return [f for _, f in found[:MAX_MARKS]]


def history(fy: dict, prior: list[dict]) -> list[dict]:
    """Oldest first. Sales in the first year are 100, and profits are on the same scale, so
    the shape shows and the size does not."""
    years = [y for y in [fy, *prior][:HISTORY_YEARS] if y.get("revenue")]
    years.reverse()
    if not years:
        return []
    base = float(years[0]["revenue"])
    n = len(years)
    out = []
    for i, y in enumerate(years):
        rev = float(y["revenue"]) / base * 100

        def share(key, rev=rev, y=y):
            v = y.get(key)
            return None if v is None else round(rev * float(v), 1)

        def raw(key, digits, y=y):
            v = y.get(key)
            return None if v is None else round(float(v), digits)

        out.append({
            "year": i - n + 1, "sales": round(rev, 1), "gross": share("gross_margin"),
            "operating": share("operating_margin"), "net": share("net_margin"),
            "debt": raw("debt_to_equity", 2), "roic": raw("roic", 3),
        })
    return out


def _load(conn) -> list[dict]:
    with conn.cursor(row_factory=dict_row) as cur:
        rows = cur.execute(
            """select b.id, b.decision_date as date, b.horizon_years as years, b.status,
                      b.r_m_cum::float as rm, b.r_f_cum::float as rf,
                      json_agg(json_build_object('no', bc.card_no, 'cid', bc.company_id,
                        'payload', bc.public_payload, 'ret', bc.ret_cum) order by bc.card_no) as cards
               from game_batches b join batch_cards bc on bc.batch_id = b.id
               where not b.is_daily and b.status in ('sealed','live') and b.curator_version is not null
               group by b.id"""
        ).fetchall()
    for r in rows:
        nums, rets = [metrics(c["payload"]) for c in r["cards"]], [float(c["ret"]) for c in r["cards"]]
        r["readability"] = readability(nums, rets, r["rm"], r["rf"], r["years"])
        r_m = annualize(r["rm"], r["years"])
        r["misleading"] = misleading(nums, [annualize(x, r["years"]) - r_m for x in rets])
    return rows


def build(conn) -> dict[int, int]:
    from backend.curator.universe import qualified
    from backend.db import pool

    rounds = _load(conn)
    dates = sorted({r["date"] for r in rounds})

    def load(date):  # one connection each; the pool allows four in all
        with pool().connection() as c:
            return qualified(c, target_for(date))[0]

    with ThreadPoolExecutor(3) as ex:
        universe = dict(zip(dates, ex.map(load, dates), strict=True))
    known = {d: {c.company_id for c in cs} for d, cs in universe.items()}
    # A round with a card that failed a later data check is not playable any more.
    sound = [r for r in rounds if r["id"] not in RETIRED and all(c["cid"] in known[r["date"]] for c in r["cards"])]
    levels = assign_levels(sound)
    with conn.cursor() as cur:
        cur.executemany(
            "update game_batches set readability=%s, level=%s, level_order=%s where id=%s",
            [(round(r["readability"], 1), *levels.get(r["id"], (None, None)), r["id"]) for r in rounds],
        )
    rows = []
    for date in dates:
        cands = universe[date]
        nums, by_id = {}, {}
        for c in cands:
            by_id[c.company_id] = c
            nums[c.company_id] = candidate_metrics(c)
        fine, coarse = {}, {}
        for c in cands:
            fine.setdefault(c.sector_coarse, []).append(nums[c.company_id])
            coarse.setdefault(c.sector, []).append(nums[c.company_id])
        for r in (x for x in rounds if x["date"] == date and x["id"] in levels):
            for card in r["cards"]:
                c = by_id[card["cid"]]
                peers = fine[c.sector_coarse]
                if len(peers) < MIN_PEERS:
                    peers = coarse[c.sector]
                med = sector_medians(peers)
                rows.append((r["id"], card["no"], Jsonb(med), Jsonb(marks(metrics(card["payload"]), med)),
                             Jsonb(history(c.fy, c.prior_fy))))
    with conn.cursor() as cur:
        cur.executemany(
            """insert into card_dossiers (batch_id, card_no, sector, marks, history)
               values (%s,%s,%s,%s,%s)
               on conflict (batch_id, card_no) do update
                 set sector=excluded.sector, marks=excluded.marks, history=excluded.history""",
            rows,
        )
    conn.commit()
    return {lv: sum(1 for x in levels.values() if x[0] == lv) for lv in LEVELS}


def draw(conn, per_date: int) -> int:
    """New rounds under the fairness limits, from approved cards only. Costs nothing: the texts
    exist. Seeds continue after the ones already used on each date."""
    from backend.config.targets import TARGETS
    from backend.curator.seal import draft_batches, playable, seal_batch
    from backend.curator.universe import qualified

    made = 0
    for t in TARGETS:
        cands = playable(conn, t, qualified(conn, t)[0])
        used, cash = conn.execute(
            """select coalesce(max(seed) - %s, -1),
                      (select alpha_cash::float from period_benchmark where decision_date=%s and horizon_years=%s)
               from game_batches where decision_date=%s and not is_daily and seed between %s and %s""",
            (batch_seed(t.decision_date, 0), t.decision_date, t.horizon_years, t.decision_date,
             batch_seed(t.decision_date, 0), batch_seed(t.decision_date, 99)),
        ).fetchone()
        ids = draft_batches(conn, t, per_date, cands, first=int(used) + 1, accept=fair(cash, TRAP, MAX_MISLEADING))
        by_id = {c.company_id: c for c in cands}
        for bid in ids:
            seal_batch(conn, bid, cands_by_id=by_id)
        conn.commit()
        made += len(ids)
    return made


def publish(conn) -> int:
    """sealed -> live for career rounds that are complete in both languages."""
    n = conn.execute(
        """update game_batches b set status='live'
           where level is not null and status='sealed' and not exists (
             select 1 from batch_cards bc
             left join card_dossiers d using (batch_id, card_no)
             where bc.batch_id = b.id and (coalesce(bc.clue,'')='' or coalesce(bc.clue_en,'')=''
               or coalesce(bc.result_explanation,'')='' or coalesce(bc.result_explanation_en,'')=''
               or d.batch_id is null))"""
    ).rowcount
    conn.commit()
    return n


def main() -> None:
    from backend.db import pool

    ap = argparse.ArgumentParser()
    ap.add_argument("--draw", type=int, metavar="N", help="N new rounds per date, sealed")
    ap.add_argument("--build", action="store_true")
    ap.add_argument("--publish", action="store_true")
    ap.add_argument("--status", action="store_true")
    a = ap.parse_args()
    with pool().connection() as conn:
        if a.draw:
            print("drawn:", draw(conn, a.draw))
        if a.build:
            print("rounds per level:", build(conn))
        if a.publish:
            print("published:", publish(conn))
        if a.status:
            for row in conn.execute(
                """select level, status, count(*), round(avg(readability)) from game_batches
                   where level is not null group by 1,2 order by 1,2"""
            ):
                print("level", row[0], row[1], row[2], "readability", row[3])
    pool().close()


if __name__ == "__main__":
    main()
