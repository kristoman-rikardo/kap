"""Curator CLI.

  uv run python -m backend.curator.run_curator --stats
  uv run python -m backend.curator.run_curator --draft [--n 20] [--date 2009-04-01]
  uv run python -m backend.curator.run_curator --seal [--allow-missing-narratives] [--date ...]

Dagens Runde (CP 4.1, 04 §9) – rekkefølge: plan-daily -> se over -> publish:
  uv run python -m backend.curator.run_curator --plan-daily [--days 7] [--from YYYY-MM-DD]
  uv run python -m backend.curator.run_curator --daily-status
  uv run python -m backend.curator.run_curator --publish --date YYYY-MM-DD   # --date = daily_date
"""

from __future__ import annotations

import argparse
import datetime as dt
import logging

from dotenv import load_dotenv

from backend.config.targets import TARGETS, target_for
from backend.curator.daily import (
    DEFAULT_LEAD_DAYS,
    STATUS_DAYS,
    PublishError,
    daily_status,
    format_status,
    plan_daily,
    publish_daily,
    reseal_daily,
)
from backend.curator.seal import backfill_en, draft_batches, redraw_date, refresh_valuation, seal_all, unseal_all
from backend.curator.universe import qualified
from backend.db import pool


def main() -> None:
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    ap = argparse.ArgumentParser()
    ap.add_argument("--stats", action="store_true")
    ap.add_argument("--draft", action="store_true")
    ap.add_argument("--seal", action="store_true")
    ap.add_argument("--redraw", action="store_true", help="draw non-live batches again under the current rules and seal")
    ap.add_argument("--unseal-all", action="store_true", help="sealed (not live) -> draft with original cards")
    ap.add_argument("--backfill-en", action="store_true",
                     help="copy narrative_en/clue_en/result_explanation_en/intro_en into sealed+live batches (text only; idempotent)")
    ap.add_argument("--refresh-valuation", action="store_true", help="recompute P/E, P/S and size on sealed cards")
    ap.add_argument("--allow-missing-narratives", action="store_true")
    ap.add_argument("--n", type=int, default=20)
    ap.add_argument("--date", default=None, help="decision_date for --stats/--draft/--seal; daily_date for --publish")
    ap.add_argument("--plan-daily", action="store_true", help="seal én daily per dag for de neste --days dagene")
    ap.add_argument("--days", type=int, default=DEFAULT_LEAD_DAYS)
    ap.add_argument("--from", dest="from_date", default=None, help="første daily_date (default i dag)")
    ap.add_argument("--reseal-daily", action="store_true", help="sealed daily -> draft -> sealed på nytt (ny reveal-tekst) for daily_date=--date")
    ap.add_argument("--publish", action="store_true", help="sealed -> live for daily med daily_date=--date")
    ap.add_argument("--daily-status", action="store_true", help=f"de neste {STATUS_DAYS} dagene")
    args = ap.parse_args()
    per_target = args.stats or args.draft or args.seal or args.redraw
    targets = ([target_for(dt.date.fromisoformat(args.date))] if args.date else TARGETS) if per_target else []
    start = dt.date.fromisoformat(args.from_date) if args.from_date else dt.date.today()
    with pool().connection() as conn:
        if args.unseal_all:
            print("unsealed:", unseal_all(conn), flush=True)
        if args.backfill_en:
            print("backfill-en:", backfill_en(conn), flush=True)
            conn.commit()
        if args.refresh_valuation:
            print("refresh-valuation: updated %d, no longer in the universe %d" % refresh_valuation(conn), flush=True)
        if args.plan_daily:
            res = plan_daily(conn, start, args.days)
            for day, dd, bid in res["created"]:
                print(day, "daily sealed", f"decision_date={dd}", f"batch={bid}", flush=True)
            print("plan-daily:", {k: len(v) for k, v in res.items()}, flush=True)
        if args.reseal_daily:
            if not args.date:
                ap.error("--reseal-daily krever --date YYYY-MM-DD (daily_date)")
            bid = reseal_daily(conn, dt.date.fromisoformat(args.date))
            print(args.date, "resealed", f"batch={bid}", flush=True)
        if args.publish:
            if not args.date:
                ap.error("--publish krever --date YYYY-MM-DD (daily_date)")
            try:
                bid = publish_daily(conn, dt.date.fromisoformat(args.date))
                print(args.date, "live", f"batch={bid}", flush=True)
            except PublishError as e:
                print("NEKTET:", e, flush=True)
                raise SystemExit(2)
        if args.daily_status:
            print(format_status(daily_status(conn, start, STATUS_DAYS)), flush=True)
        for t in targets:
            if args.stats:
                cands, reasons = qualified(conn, t)
                from backend.curator.draw import partition
                W, L, R = partition(cands)
                print(t.decision_date, f"H={t.horizon_years}", "qualified", len(cands),
                      f"W={len(W)} L={len(L)} R={len(R)}", dict(sorted(reasons.items())), flush=True)
            if args.draft:
                ids = draft_batches(conn, t, n=args.n)
                print(t.decision_date, "drafted", len(ids), flush=True)
            if args.seal:
                print(t.decision_date, "seal", seal_all(conn, t, args.allow_missing_narratives), flush=True)
            if args.redraw:
                print(t.decision_date, "redraw", redraw_date(conn, t), flush=True)
    pool().close()


if __name__ == "__main__":
    main()
