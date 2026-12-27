"""Import short stories written from the approved long ones.

  uv run python -m backend.llm.short_stories FILE...            # check only
  uv run python -m backend.llm.short_stories FILE... --apply    # write

Files map "<company_id>_<decision_date>" to {"en", "nb"}. Every story goes through the same
name/year/amount filter as the long ones, plus length and word checks. A rejected story is
listed and skipped, and the card keeps its long text. Text only: cards, truth and seeds are
untouched, so live rounds may be updated too.
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re

from backend.llm.judge import regex_hits

WORDS = (18, 40)   # the brief asks for 22-36; a little slack for hyphens and particles
_BANNED = re.compile(
    r"\b(robust\w*|landscape|navigat\w+|headwinds?|tailwinds?|leverag\w+|notably|delve|pivotal|"
    r"net interest margin|free cash flow|rentemargin\w*|kontantstrøm\w*|avskrivning\w*)\b|—",
    re.I,
)


# Words for a whole trade. They are part of some company names, but the card already prints the
# sector, so "an energy business" gives nothing away.
_TRADE = {"bank", "brands", "energy", "financial", "health", "materials", "property", "properties",
          "services", "software", "stores", "power", "medical", "technology", "resources", "foods"}


def problems(text: str, name: str, ticker: str, aliases: list[str]) -> list[str]:
    out = [h for h in regex_hits(text, name, ticker, aliases) if h.removeprefix("navn:") not in _TRADE]
    n = len(text.split())
    if not WORDS[0] <= n <= WORDS[1]:
        out.append(f"words:{n}")
    out += [f"word:{m.group(0)}" for m in _BANNED.finditer(text)]
    if re.search(r"\d", text):
        out.append("digit")
    return out


def run(conn, stories: dict[str, dict], apply: bool) -> tuple[int, dict[str, list[str]]]:
    names = {r[0]: (r[1], r[2]) for r in conn.execute("select id, name, ticker from companies")}
    aliases: dict[int, list[str]] = {}
    for cid, a in conn.execute("select company_id, alias from company_aliases"):
        aliases.setdefault(cid, []).append(a)
    rejected: dict[str, list[str]] = {}
    rows = []
    for key, s in stories.items():
        cid, date = key.split("_")
        name, ticker = names[int(cid)]
        bad = [f"{lang} {p}" for lang in ("en", "nb")
               for p in problems(s.get(lang) or "", name, ticker, aliases.get(int(cid), []))]
        if bad:
            rejected[key] = bad
        else:
            rows.append((s["nb"], s["en"], int(cid), date))
    if apply:
        with conn.cursor() as cur:
            cur.executemany(
                "update narratives set short_nb=%s, short_en=%s where company_id=%s and decision_date=%s", rows
            )
            cur.execute(
                """update batch_cards bc
                   set public_payload = bc.public_payload || jsonb_build_object('short', n.short_nb, 'short_en', n.short_en)
                   from game_batches b, narratives n
                   where b.id = bc.batch_id and n.company_id = bc.company_id
                     and n.decision_date = b.decision_date and n.horizon_years = b.horizon_years
                     and n.short_nb is not null"""
            )
        conn.commit()
    return len(rows), rejected


def update_reveals(conn, stories: dict[str, dict]) -> int:
    """Replace the after-round story (names allowed there) on the narrative and on its cards."""
    rows = [(s["nb"], s["en"], *k.split("_")) for k, s in stories.items()]
    with conn.cursor() as cur:
        cur.executemany(
            """update narratives set result_explanation=%s, result_explanation_en=%s
               where company_id=%s::bigint and decision_date=%s::date""", rows)
        cur.execute(
            """update batch_cards bc set result_explanation=n.result_explanation,
                      result_explanation_en=n.result_explanation_en
               from game_batches b, narratives n
               where b.id=bc.batch_id and n.company_id=bc.company_id and n.decision_date=b.decision_date
                 and n.horizon_years=b.horizon_years and n.result_explanation_en is not null""")
    conn.commit()
    return len(rows)


def main() -> None:
    from backend.db import pool

    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+")
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--reveals", action="store_true", help="the files are after-round stories; write them")
    a = ap.parse_args()
    stories: dict[str, dict] = {}
    for f in a.files:
        stories |= json.loads(pathlib.Path(f).read_text())
    if a.reveals:
        with pool().connection() as conn:
            print("reveal stories written:", update_reveals(conn, stories))
        pool().close()
        return
    with pool().connection() as conn:
        ok, rejected = run(conn, stories, a.apply)
    for k, why in rejected.items():
        print("rejected", k, why)
    print("ok", ok, "rejected", len(rejected), "written" if a.apply else "(check only)")
    pool().close()


if __name__ == "__main__":
    main()
