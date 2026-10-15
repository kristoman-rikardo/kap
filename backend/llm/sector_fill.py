"""Fill sector/industry for companies FMP has no profile for (delisted long
ago) but that have full financials and prices. One cheap LLM call per
company asking for the FMP sector label; the coarse sector is derived with
the same config mapping as the profile stage, so cards look identical.
"""

from __future__ import annotations

import logging

from backend.config.sectors import SECTOR_MAP, coarse_sector
from backend.llm.client import LLMClient, Request
from backend.pipeline.profiles import log

logger = logging.getLogger("kap.sector_fill")

SECTORS = list(SECTOR_MAP)


def sector_request(custom_id: str, name: str, ticker: str, year: int) -> Request:
    system = ("Du klassifiserer amerikanske børsselskaper i Financial Modeling Preps 11 sektorer. "
              "Svar kun med JSON.")
    user = (f"Selskap: {name} ({ticker}), slik det var rundt {year}.\n"
            f"Velg `sector` fra {SECTORS} og oppgi `industry` som en kort engelsk bransjebetegnelse "
            "i FMP-stil (f.eks. 'Specialty Retail', 'Semiconductors', 'Banks - Regional').")
    schema = {"type": "object",
              "properties": {"sector": {"type": "string", "enum": SECTORS}, "industry": {"type": "string"}},
              "required": ["sector", "industry"], "additionalProperties": False}
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=200, effort="low", tags={"kind": "sector"})


def candidates(conn) -> list[tuple[int, str, str, int]]:
    """(company_id, name, ticker, representative year) for sectorless
    companies that have a covered alpha row."""
    rows = conn.execute(
        """select c.id, c.name, c.ticker, min(extract(year from a.decision_date))::int
           from companies c join alpha_table a on a.company_id=c.id
           where c.sector_coarse is null and a.coverage_ok
           group by c.id, c.name, c.ticker order by c.id"""
    ).fetchall()
    return [(i, n, t, y) for i, n, t, y in rows]


def fill_sectors(conn, llm: LLMClient) -> int:
    todo = candidates(conn)
    if not todo:
        return 0
    res = llm.run([sector_request(f"sf:{i}", n, t, y) for i, n, t, y in todo], label="sector_fill")
    n_ok = 0
    for i, name, ticker, _ in todo:
        out = res.get(f"sf:{i}") or {}
        coarse = coarse_sector(out.get("sector"), out.get("industry"))
        if not coarse:
            continue
        conn.execute("update companies set sector=%s, industry=%s, sector_coarse=%s where id=%s",
                     (out["sector"], out["industry"], coarse, i))
        log(conn, i, "profile", "ok", {"source": "llm", "sector": out["sector"], "industry": out["industry"]})
        n_ok += 1
    conn.commit()
    return n_ok
