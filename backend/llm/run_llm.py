"""LLM stages CLI (design §4). Budget-safe order: aliases → narratives
(Writer A + judges) → macro/intro → reveal (Writer B).

  uv run python -m backend.llm.run_llm --status
  uv run python -m backend.llm.run_llm --aliases [--date YYYY-MM-DD]
  uv run python -m backend.llm.run_llm --narratives [--date ...] [--dry-run]
  uv run python -m backend.llm.run_llm --macro
  uv run python -m backend.llm.run_llm --reveal [--date ...]
"""

from __future__ import annotations

import argparse
import datetime as dt
import logging

from dotenv import load_dotenv

from backend.config.targets import TARGETS, target_for
from backend.curator.universe import qualified
from backend.db import pool
from backend.llm.aliases import ingest_aliases
from backend.llm.client import LLMClient, estimate_usd
from backend.llm.macro_text import generate_macro_text
from backend.llm.narratives import card_inputs, generate, generate_reveal
from backend.llm.prompts import writer_a
from backend.llm.sector_fill import fill_sectors
from backend.pipeline.macro import macro_for


def status(conn, llm: LLMClient) -> None:
    rows = conn.execute(
        """select decision_date, status, count(*), count(clue) from narratives
           group by 1,2 order by 1,2"""
    ).fetchall()
    for d, s, n, c in rows:
        print(d, s, n, f"reveal={c}")
    lc = conn.execute(
        """select "check", passed, count(*) from leak_checks group by 1,2 order by 1,2"""
    ).fetchall()
    print("leak_checks:", lc)
    print("intro:", conn.execute("select decision_date, status from period_intro order by 1").fetchall())
    print("macro sentences:", conn.execute("select count(ai_sentence) from macro_context").fetchone()[0])
    print(f"ledger total: ${llm.ledger_total():.2f} (budget ${llm.budget_usd:.0f})")


def main() -> None:
    load_dotenv()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(name)s %(message)s")
    for noisy in ("httpx", "httpx2", "httpcore", "anthropic"):
        logging.getLogger(noisy).setLevel(logging.WARNING)
    ap = argparse.ArgumentParser()
    for flag in ("status", "aliases", "narratives", "macro", "reveal", "dry-run", "sectors"):
        ap.add_argument(f"--{flag}", action="store_true")
    ap.add_argument("--date", default=None)
    args = ap.parse_args()
    targets = [target_for(dt.date.fromisoformat(args.date))] if args.date else TARGETS
    llm = LLMClient()
    with pool().connection() as conn:
        if args.status:
            status(conn, llm)
        if args.sectors and not args.dry_run:
            print("sectors filled:", fill_sectors(conn, llm), flush=True)
        if args.aliases or args.narratives or args.reveal:
            per_date = {t: qualified(conn, t)[0] for t in targets}
        if args.aliases:
            companies: dict[int, tuple[str, str, int]] = {}
            for t, cands in per_date.items():
                for c in cands:
                    companies.setdefault(c.company_id, (c.name, c.ticker, t.decision_date.year))
            print("aliases inserted:", ingest_aliases(conn, llm, companies) if not args.dry_run else f"(dry) {len(companies)} companies")
        if args.narratives:
            for t, cands in per_date.items():
                macro = macro_for(conn, t.decision_date)
                if args.dry_run:
                    reqs = [writer_a(card_inputs(c, t, macro, f"na:{c.company_id}:x")) for c in cands]
                    print(t.decision_date, len(cands), "narratives, writer A est. $%.2f (judges ~2x)" % estimate_usd(reqs))
                    continue
                print(t.decision_date, "narratives:", generate(conn, llm, t, cands, macro), flush=True)
        if args.macro and not args.dry_run:
            print("macro/intro:", generate_macro_text(conn, llm, targets))
        if args.reveal and not args.dry_run:
            for t, cands in per_date.items():
                drawn = {
                    int(c["company_id"])
                    for (params,) in conn.execute(
                        "select curator_params from game_batches where decision_date=%s and curator_version is not null",
                        (t.decision_date,),
                    )
                    for c in (params or {}).get("cards", [])
                }
                print(t.decision_date, "reveal:", generate_reveal(conn, llm, t, cands, macro_for(conn, t.decision_date), drawn), flush=True)
    pool().close()


if __name__ == "__main__":
    main()
