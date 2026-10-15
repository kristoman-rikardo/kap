"""Simulation CLI.

  uv run python -m backend.sim.run_sim --run [--reps 3] [--date YYYY-MM-DD] [--dry-run]
  uv run python -m backend.sim.run_sim --report --run-id N
"""

from __future__ import annotations

import argparse
import datetime as dt
import logging

from dotenv import load_dotenv

from backend.db import pool
from backend.llm.client import LLMClient, estimate_usd
from backend.sim.personas import PERSONAS
from backend.sim.play import load_sealed, requests_for, run
from backend.sim.report import write_report


def main() -> None:
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    for noisy in ("httpx", "httpx2", "httpcore", "anthropic"):
        logging.getLogger(noisy).setLevel(logging.WARNING)
    ap = argparse.ArgumentParser()
    ap.add_argument("--run", action="store_true")
    ap.add_argument("--report", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--reps", type=int, default=3)
    ap.add_argument("--date", default=None)
    ap.add_argument("--run-id", type=int, default=None)
    args = ap.parse_args()
    dates = [dt.date.fromisoformat(args.date)] if args.date else None
    llm = LLMClient()
    with pool().connection() as conn:
        run_id = args.run_id
        if args.run:
            if args.dry_run:
                reqs = requests_for(load_sealed(conn, dates), list(PERSONAS), args.reps)
                print(f"{len(reqs)} requests, est. ${estimate_usd(reqs):.2f}")
            else:
                run_id = run(conn, llm, reps=args.reps, dates=dates)
                print("run_id", run_id)
        if args.report:
            if run_id is None:
                run_id = conn.execute("select max(id) from sim_runs").fetchone()[0]
            print("report:", write_report(conn, run_id, llm.ledger_total()))
    pool().close()


if __name__ == "__main__":
    main()
