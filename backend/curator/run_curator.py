"""Curator CLI.

  uv run python -m backend.curator.run_curator --stats
  uv run python -m backend.curator.run_curator --draft [--n 20] [--date 2009-04-01]
  uv run python -m backend.curator.run_curator --seal [--allow-missing-narratives] [--date ...]
"""

from __future__ import annotations

import argparse
import datetime as dt
import logging

from dotenv import load_dotenv

from backend.config.targets import TARGETS, target_for
from backend.curator.seal import draft_batches, seal_all, unseal_all
from backend.curator.universe import qualified
from backend.db import pool


def main() -> None:
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    ap = argparse.ArgumentParser()
    ap.add_argument("--stats", action="store_true")
    ap.add_argument("--draft", action="store_true")
    ap.add_argument("--seal", action="store_true")
    ap.add_argument("--unseal-all", action="store_true", help="sealed (not live) -> draft with original cards")
    ap.add_argument("--allow-missing-narratives", action="store_true")
    ap.add_argument("--n", type=int, default=20)
    ap.add_argument("--date", default=None)
    args = ap.parse_args()
    targets = [target_for(dt.date.fromisoformat(args.date))] if args.date else TARGETS
    with pool().connection() as conn:
        if args.unseal_all:
            print("unsealed:", unseal_all(conn), flush=True)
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
    pool().close()


if __name__ == "__main__":
    main()
