"""Dagens Runde: planlegging, godkjenning og status (04 §7, §9; CP 4.1).

Én global batch per kalenderdag. `seed = daily_date` som heltall YYYYMMDD
(04 §7), så alle får samme (H, decision_date, 5 kort). Beslutningsdatoen
roteres deterministisk over `TARGETS` ut fra kalenderdatoen; feiler trekning
eller seal for én dato prøves neste i rotasjonen (04 §11-1: seedet re-pick av
dato, begrenset antall forsøk, ellers logg og hopp – aldri en halv batch).

Planlegging gjenbruker draft/seal-stien i `seal.py` og stopper på `sealed`.
`sealed → live` er alltid et manuelt steg (`publish_daily`, 04 §9) som
nekter hvis batchen ikke er sealed, et narrativ ikke har passert leak-
sjekken, eller reveal-tekst (clue/result_explanation) mangler for et kort.

Rene funksjoner (seed, rotasjon, publiserings-preconditions, status-
formatering) står øverst og testes uten database.
"""

from __future__ import annotations

import datetime as dt
import logging
from dataclasses import dataclass

from psycopg.types.json import Jsonb

from backend.config.targets import TARGETS, Target
from backend.curator.draw import DrawError, draw_batch
from backend.curator.readability import fair_daily
from backend.curator.seal import CURATOR_VERSION, SealError, playable, seal_batch, unseal
from backend.curator.universe import THETA, Candidate, qualified

logger = logging.getLogger("kap.curator.daily")

DEFAULT_LEAD_DAYS = 7
STATUS_DAYS = 14
BATCH_SIZE = 5


class PublishError(Exception):
    pass


# --- rene funksjoner ---------------------------------------------------------

def daily_seed(daily_date: dt.date) -> int:
    """04 §7: seed = daily_date som heltall YYYYMMDD. Åtte sifre, så den
    kolliderer aldri med `batch_seed` (ti sifre) for øvingsbatcher."""
    return int(daily_date.strftime("%Y%m%d"))


def rotation_for(daily_date: dt.date, targets: list[Target] | None = None) -> list[Target]:
    """Beslutningsdatoer i den rekkefølgen de skal prøves for `daily_date`.

    Første element er dagens primærvalg: ren rotasjon over datoene (hver
    beslutningsdato brukes én gang per `len(targets)` dager, så regimene
    oppgang/nedgang/flatt fordeles jevnt). Resten er fallback i rotasjons-
    rekkefølge for 04 §11-1."""
    ts = sorted(targets if targets is not None else TARGETS, key=lambda t: t.decision_date)
    if not ts:
        raise ValueError("ingen beslutningsdatoer konfigurert")
    start = daily_date.toordinal() % len(ts)
    return ts[start:] + ts[:start]


def plan_dates(start: dt.date, days: int) -> list[dt.date]:
    return [start + dt.timedelta(days=i) for i in range(max(days, 0))]


@dataclass(frozen=True)
class DailyCard:
    card_no: int
    company_id: int
    narrative_status: str | None   # fra `narratives`; None = mangler rad
    clue: str | None               # fra `batch_cards` (det som faktisk vises)
    result_explanation: str | None

    @property
    def reveal_missing(self) -> bool:
        return not (self.clue or "").strip() or not (self.result_explanation or "").strip()


def publish_blockers(status: str | None, cards: list[DailyCard],
                     expected: int = BATCH_SIZE) -> list[str]:
    """Hvorfor en daily *ikke* kan gå live. Tom liste = klar."""
    if status is None:
        return ["ingen daily-batch for datoen"]
    out: list[str] = []
    if status != "sealed":
        out.append(f"status er {status}, ikke sealed")
    if len(cards) != expected:
        out.append(f"{len(cards)} kort, forventet {expected}")
    for c in cards:
        if c.narrative_status != "passed":
            out.append(f"kort {c.card_no} (company {c.company_id}): narrativ {c.narrative_status or 'mangler'}")
        if c.reveal_missing:
            out.append(f"kort {c.card_no} (company {c.company_id}): reveal-tekst mangler")
    return out


@dataclass(frozen=True)
class DailyStatusRow:
    daily_date: dt.date
    decision_date: dt.date | None
    status: str | None
    cards: int
    missing_reveal: int


def format_status(rows: list[DailyStatusRow]) -> str:
    head = f"{'daily_date':<12}{'decision_date':<15}{'status':<9}{'cards':>6}{'missing_reveal':>16}"
    lines = [head, "-" * len(head)]
    for r in rows:
        lines.append(
            f"{r.daily_date.isoformat():<12}"
            f"{(r.decision_date.isoformat() if r.decision_date else '-'):<15}"
            f"{(r.status or 'missing'):<9}{r.cards:>6}{r.missing_reveal:>16}"
        )
    return "\n".join(lines)


# --- database ----------------------------------------------------------------

def existing_daily(conn, start: dt.date, end: dt.date) -> dict[dt.date, tuple[int, dt.date, str]]:
    """daily_date -> (batch_id, decision_date, status) for dager i [start, end]."""
    rows = conn.execute(
        """select daily_date, id, decision_date, status from game_batches
           where is_daily and daily_date between %s and %s""",
        (start, end),
    ).fetchall()
    return {r[0]: (r[1], r[2], r[3]) for r in rows}


def draft_daily(conn, target: Target, daily_date: dt.date, cands: list[Candidate],
                attempt: int) -> int:
    """Samme draft-form som `seal.draft_batches`, men is_daily=true og
    seed = daily_date. Kaster DrawError hvis trekningen ikke går opp."""
    seed = daily_seed(daily_date)
    alpha_cash = conn.execute(
        "select alpha_cash from period_benchmark where decision_date=%s and horizon_years=%s",
        (target.decision_date, target.horizon_years),
    ).fetchone()
    if not alpha_cash:
        raise DrawError(f"period_benchmark mangler for {target.decision_date}")
    cards = draw_batch(cands, seed, accept=fair_daily(float(alpha_cash[0])))
    params = {
        "seed": seed, "theta": THETA, "n_qualified": len(cands),
        "daily_date": daily_date.isoformat(), "rotation_attempt": attempt,
        "cards": [
            {"company_id": c.company_id, "ticker": c.ticker, "alpha_ann": c.alpha_ann,
             "cap_band": c.cap_band, "sector": c.sector}
            for c in cards
        ],
        "replacements": [],
    }
    return conn.execute(
        """insert into game_batches (mode, decision_date, horizon_years, seed,
             is_daily, daily_date, status, curator_version, curator_params)
           values ('junior', %s, %s, %s, true, %s, 'draft', %s, %s) returning id""",
        (target.decision_date, target.horizon_years, seed, daily_date, CURATOR_VERSION, Jsonb(params)),
    ).fetchone()[0]


def plan_daily(conn, start: dt.date, days: int = DEFAULT_LEAD_DAYS,
               targets: list[Target] | None = None) -> dict:
    """Sørg for at hver dag i [start, start+days) har en sealet daily.
    Idempotent: dager som alt har en daily-batch (uansett status) rører vi
    ikke. Returnerer {'created': [...], 'skipped': [...], 'failed': [...]}."""
    dates = plan_dates(start, days)
    if not dates:
        return {"created": [], "skipped": [], "failed": []}
    have = existing_daily(conn, dates[0], dates[-1])
    cands_cache: dict[dt.date, list[Candidate]] = {}
    out: dict[str, list] = {"created": [], "skipped": [], "failed": []}
    for day in dates:
        if day in have:
            out["skipped"].append(day)
            continue
        made = False
        for attempt, target in enumerate(rotation_for(day, targets)):
            if target.decision_date not in cands_cache:
                q, _ = qualified(conn, target)
                cands_cache[target.decision_date] = playable(conn, target, q)
            cands = cands_cache[target.decision_date]
            try:
                bid = draft_daily(conn, target, day, cands, attempt)
                seal_batch(conn, bid, allow_missing_narratives=False,
                           cands_by_id={c.company_id: c for c in cands})
                conn.commit()
            except (DrawError, SealError, ValueError) as e:
                conn.rollback()  # aldri en halv batch
                logger.warning("daily %s @ %s: %s", day, target.decision_date, e)
                continue
            out["created"].append((day, target.decision_date, bid))
            made = True
            break
        if not made:
            out["failed"].append(day)
            logger.error("daily %s: ingen beslutningsdato gikk opp", day)
    return out


def load_daily(conn, daily_date: dt.date) -> tuple[int | None, str | None, list[DailyCard]]:
    """(batch_id, status, kort) for dagens daily, eller (None, None, [])."""
    meta = conn.execute(
        "select id, status from game_batches where is_daily and daily_date=%s", (daily_date,)
    ).fetchone()
    if not meta:
        return None, None, []
    bid, status = meta
    rows = conn.execute(
        """select bc.card_no, bc.company_id, n.status, bc.clue, bc.result_explanation
           from batch_cards bc
           join game_batches b on b.id = bc.batch_id
           left join narratives n on n.company_id = bc.company_id
             and n.decision_date = b.decision_date and n.horizon_years = b.horizon_years
           where bc.batch_id = %s order by bc.card_no""",
        (bid,),
    ).fetchall()
    return bid, status, [DailyCard(*r) for r in rows]


def publish_daily(conn, daily_date: dt.date) -> int:
    """sealed -> live etter menneskelig godkjenning (04 §9). Kaster
    PublishError med alle grunnene hvis preconditions ikke holder."""
    bid, status, cards = load_daily(conn, daily_date)
    blockers = publish_blockers(status, cards)
    if blockers:
        raise PublishError(f"daily {daily_date} kan ikke publiseres: " + "; ".join(blockers))
    conn.execute(
        "update game_batches set status='live' where id=%s and status='sealed'", (bid,)
    )
    conn.commit()
    return bid


def reseal_daily(conn, daily_date: dt.date) -> int:
    """Regenerer en sealed (ikke live) daily, typisk fordi reveal-tekst kom
    etter at den ble forseglet (04 §9: alt som ikke er live kan regenereres)."""
    bid, status, _ = load_daily(conn, daily_date)
    if bid is None:
        raise SealError(f"ingen daily for {daily_date}")
    if status == "live":
        raise SealError(f"daily {daily_date} er live og kan ikke regenereres")
    if status == "sealed":
        unseal(conn, bid)
    decision_date = conn.execute(
        "select decision_date from game_batches where id=%s", (bid,)).fetchone()[0]
    target = next(t for t in TARGETS if t.decision_date == decision_date)
    cands, _ = qualified(conn, target)
    seal_batch(conn, bid, allow_missing_narratives=False,
               cands_by_id={c.company_id: c for c in cands})
    conn.commit()
    return bid


def daily_status(conn, start: dt.date, days: int = STATUS_DAYS) -> list[DailyStatusRow]:
    dates = plan_dates(start, days)
    if not dates:
        return []
    rows = conn.execute(
        """select b.daily_date, b.decision_date, b.status,
                  count(bc.card_no),
                  count(bc.card_no) filter (where coalesce(bc.clue, '') = ''
                                            or coalesce(bc.result_explanation, '') = '')
           from game_batches b
           left join batch_cards bc on bc.batch_id = b.id
           where b.is_daily and b.daily_date between %s and %s
           group by b.daily_date, b.decision_date, b.status""",
        (dates[0], dates[-1]),
    ).fetchall()
    by_day = {r[0]: r for r in rows}
    out = []
    for day in dates:
        r = by_day.get(day)
        out.append(DailyStatusRow(day, r[1], r[2], int(r[3]), int(r[4])) if r
                   else DailyStatusRow(day, None, None, 0, 0))
    return out
