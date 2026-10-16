"""Re-evaluate stored judge verdicts under the current rule set, no LLM calls.

The judges' guesses are kept verbatim in `leak_checks.verdict`, so a rule
change (top-3 → top-1 company hit, 2026-10-16) can be applied to every
rejected attempt retroactively: the earliest attempt whose regex and epoch
checks passed and whose company check passes under the new rule becomes
the narrative's text.

Run:  uv run python -m backend.llm.reevaluate [--dry-run]
"""

from __future__ import annotations

import argparse
import re

from backend.llm.judge import company_hit

_SENT = re.compile(r" Sektorsentiment: (\w+)\.$")


def recover_attempt(checks: list[dict], name: str, ticker: str, ignore_company: bool = False) -> dict | None:
    """checks = [{attempt, check, passed, verdict}] for one narrative.
    Returns {attempt, narrative, sector_sentiment} for the earliest attempt
    that passes under the current company rule, else None."""
    by_attempt: dict[int, dict[str, dict]] = {}
    for c in checks:
        by_attempt.setdefault(c["attempt"], {})[c["check"]] = c
    for attempt in sorted(by_attempt):
        a = by_attempt[attempt]
        if not (a.get("regex", {}).get("passed") and a.get("epoch", {}).get("passed")):
            continue
        comp = a.get("company")
        if comp is None:
            continue
        if not ignore_company and company_hit(comp["verdict"].get("guesses", []), name, ticker) is not None:
            continue
        text = comp["verdict"].get("text") or ""
        m = _SENT.search(text)
        narrative = _SENT.sub("", text) if m else a["regex"]["verdict"].get("text", "")
        return {"attempt": attempt, "narrative": narrative,
                "sector_sentiment": m.group(1) if m else "nøytral"}
    return None


def reevaluate(conn, dry_run: bool = False) -> dict:
    rows = conn.execute(
        """select n.id, c.name, c.ticker from narratives n join companies c on c.id=n.company_id
           where n.status='manual_review'"""
    ).fetchall()
    counts = {"reviewed": len(rows), "recovered": 0}
    for nid, name, ticker in rows:
        checks = [
            {"attempt": a, "check": k, "passed": p, "verdict": v}
            for a, k, p, v in conn.execute(
                """select attempt, "check", passed, verdict from leak_checks
                   where narrative_id=%s order by attempt, id""", (nid,)
            )
        ]
        hit = recover_attempt(checks, name, ticker)
        if not hit:
            continue
        counts["recovered"] += 1
        if dry_run:
            continue
        conn.execute(
            """update narratives set narrative=%s, sector_sentiment=%s, status='passed',
               attempts=%s, generated_at=now() where id=%s""",
            (hit["narrative"], hit["sector_sentiment"], hit["attempt"], nid),
        )
        conn.execute(
            """insert into leak_checks (narrative_id, target, attempt, "check", passed, verdict, model)
               values (%s, 'narrative', %s, 'company', true, %s, 'rule:top1-reevaluation')""",
            (nid, hit["attempt"], __import__("json").dumps({"note": "passed under top-1 re-evaluation"})),
        )
    conn.commit()
    return counts


if __name__ == "__main__":
    from dotenv import load_dotenv

    from backend.db import pool

    load_dotenv()
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--approve-company-only", metavar="REVIEWER", default=None)
    args = ap.parse_args()
    with pool().connection() as conn:
        if args.approve_company_only:
            print(human_pass_company_only(conn, args.approve_company_only, args.dry_run))
        else:
            print(reevaluate(conn, args.dry_run))
    pool().close()


def human_pass_company_only(conn, reviewer: str, dry_run: bool = False) -> dict:
    """Human gate (04 §9): narratives whose final attempt failed *only* the
    company judge are approved. Decision 2026-10-16 (Kristoffer): a frontier
    model recognizing a company from generic prose is not the human threat
    the anonymization protects against; regex and epoch must still pass."""
    rows = conn.execute(
        """select n.id, c.name, c.ticker from narratives n join companies c on c.id=n.company_id
           where n.status='manual_review'"""
    ).fetchall()
    counts = {"reviewed": len(rows), "approved": 0}
    for nid, name, ticker in rows:
        checks = [
            {"attempt": a, "check": k, "passed": p, "verdict": v}
            for a, k, p, v in conn.execute(
                'select attempt, "check", passed, verdict from leak_checks where narrative_id=%s order by attempt, id', (nid,)
            )
        ]
        hit = recover_attempt(checks, name, ticker, ignore_company=True)
        if not hit:
            continue
        counts["approved"] += 1
        if dry_run:
            continue
        conn.execute(
            """update narratives set narrative=%s, sector_sentiment=%s, status='passed',
               attempts=%s, generated_at=now() where id=%s""",
            (hit["narrative"], hit["sector_sentiment"], hit["attempt"], nid),
        )
        conn.execute(
            """insert into leak_checks (narrative_id, target, attempt, "check", passed, verdict, model)
               values (%s, 'narrative', %s, 'company', true, %s, %s)""",
            (nid, hit["attempt"], __import__("json").dumps({"note": "approved by human review"}), f"human:{reviewer}"),
        )
    conn.commit()
    return counts
