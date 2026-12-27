"""Drafts and seal (04 §5–§6, 02 §8).

A draft is a `game_batches` row with `status='draft'` whose drawn cards
live in `curator_params` (no `batch_cards` yet). `seal_batch` computes the
price-dependent fields, freezes benchmark/risk-free from `period_benchmark`,
snapshots the anonymized payload + truth into `batch_cards` and sets
`status='sealed'`. Nothing here ever sets `live` (04 §9 is manual).
"""

from __future__ import annotations

import datetime as dt
import logging

from psycopg.types.json import Jsonb

from backend.config.bands import gdp_band, inflation_band
from backend.config.targets import Target, target_for
from backend.curator.cards import (
    difficulty,
    fundamentals_for,
    growth_for,
    macro_for_card,
)
from backend.curator.draw import DrawError, batch_seed, draw_batch, replacement_for
from backend.curator.universe import THETA, Candidate, qualified
from backend.pipeline.macro import macro_for
from backend.schemas import CardPayload, Intro

logger = logging.getLogger("kap.curator")

CURATOR_VERSION = "v2"  # v2: draw only playable cards, blind-strategy balance (docs/reveal.md §4)
EVENT_API = {"none": "none", "acquired": "acquired", "bankruptcy": "delisted"}


class SealError(Exception):
    pass


# --- drafts -----------------------------------------------------------------

def existing_seeds(conn, decision_date: dt.date) -> set[int]:
    return {
        r[0] for r in conn.execute(
            "select seed from game_batches where decision_date=%s and curator_version is not null",
            (decision_date,),
        )
    }


def playable(conn, target: Target, cands: list[Candidate]) -> list[Candidate]:
    """Only cards that can be sealed as drawn: passed narrative with reveal
    text in both languages. Drawing from these makes seal-time replacements
    unnecessary, so the balance checked at draw time is what gets played."""
    ids = {r[0] for r in conn.execute(
        """select company_id from narratives
           where decision_date=%s and horizon_years=%s and status='passed'
             and clue is not null and narrative_en is not null and clue_en is not null""",
        (target.decision_date, target.horizon_years))}
    return [c for c in cands if c.company_id in ids]


def draft_batches(conn, target: Target, n: int = 20,
                  cands: list[Candidate] | None = None, first: int = 0, accept=None) -> list[int]:
    """Draw rounds with seed numbers first..first+n-1. `accept` as in draw_batch."""
    if cands is None:
        cands, _ = qualified(conn, target)
        cands = playable(conn, target, cands)
    have = existing_seeds(conn, target.decision_date)
    ids: list[int] = []
    for k in range(first, first + n):
        seed = batch_seed(target.decision_date, k)
        if seed in have:
            continue
        try:
            cards = draw_batch(cands, seed, accept=accept)
        except DrawError as e:
            logger.warning("draft %s seed %s: %s", target.decision_date, seed, e)
            continue
        params = {
            "seed": seed, "theta": THETA, "n_qualified": len(cands),
            "cards": [
                {"company_id": c.company_id, "ticker": c.ticker, "alpha_ann": c.alpha_ann,
                 "cap_band": c.cap_band, "sector": c.sector}
                for c in cards
            ],
            "replacements": [],
        }
        bid = conn.execute(
            """insert into game_batches (mode, decision_date, horizon_years, seed,
                 is_daily, status, curator_version, curator_params)
               values ('junior', %s, %s, %s, false, 'draft', %s, %s) returning id""",
            (target.decision_date, target.horizon_years, seed, CURATOR_VERSION, Jsonb(params)),
        ).fetchone()[0]
        ids.append(bid)
    conn.commit()
    return ids


# --- seal -------------------------------------------------------------------

def build_intro(macro_row: dict, intro_row: dict | None) -> Intro:
    """Plan 3 supplies LLM intro text (`intro_row`); until then the bands
    carry the framing so seal is testable."""
    if intro_row:
        return Intro(**{k: intro_row[k] for k in ("market_sentiment", "rate_picture", "note")})
    lvl = {"low": "lav", "neutral": "nøytral", "high": "høy"}.get(macro_row.get("rate_level"), "ukjent")
    dr = {"rising": "stigende", "flat": "flat", "falling": "fallende"}.get(macro_row.get("rate_direction"), "ukjent")
    return Intro(
        market_sentiment=f"Vekst: {gdp_band(macro_row.get('gdp_growth'))}, inflasjon: {inflation_band(macro_row.get('inflation'))}",
        rate_picture=f"Rentenivå {lvl}, retning {dr}",
        note="Periodekontekst genereres",
    )


def load_narratives(conn, company_ids: list[int], target: Target) -> dict[int, dict]:
    rows = conn.execute(
        """select company_id, narrative, sector_sentiment, clue, result_explanation, status,
                  narrative_en, clue_en, result_explanation_en, short_nb, short_en
           from narratives where decision_date=%s and horizon_years=%s and company_id = any(%s)""",
        (target.decision_date, target.horizon_years, company_ids),
    ).fetchall()
    keys = ["company_id", "narrative", "sector_sentiment", "clue", "result_explanation", "status",
            "narrative_en", "clue_en", "result_explanation_en", "short_nb", "short_en"]
    return {r[0]: dict(zip(keys, r)) for r in rows}


def load_intro_row(conn, target: Target) -> dict | None:
    exists = conn.execute(
        "select 1 from information_schema.tables where table_name='period_intro'"
    ).fetchone()
    if not exists:
        return None
    row = conn.execute(
        """select market_sentiment, rate_picture, note,
                  market_sentiment_en, rate_picture_en, note_en
           from period_intro where decision_date=%s and status='passed'""",
        (target.decision_date,),
    ).fetchone()
    keys = ["market_sentiment", "rate_picture", "note",
            "market_sentiment_en", "rate_picture_en", "note_en"]
    return dict(zip(keys, row)) if row else None


def build_intro_en(intro_row: dict | None) -> dict | None:
    """English intro (i18n.md `game_batches.intro_en`), when seal has it.
    None when no English field is set — never a dict of empty strings."""
    if not intro_row:
        return None
    en = {f: intro_row.get(f"{f}_en") for f in ("market_sentiment", "rate_picture", "note")}
    return en if any(en.values()) else None


def seal_batch(conn, batch_id: int, allow_missing_narratives: bool = False,
               cands_by_id: dict[int, Candidate] | None = None) -> None:
    meta = conn.execute(
        "select decision_date, horizon_years, status, curator_params from game_batches where id=%s",
        (batch_id,),
    ).fetchone()
    if not meta:
        raise SealError(f"batch {batch_id} finnes ikke")
    decision_date, H, status, params = meta
    if status != "draft":
        raise SealError(f"batch {batch_id} er {status}, ikke draft")
    target = target_for(decision_date)
    if cands_by_id is None:
        cands, _ = qualified(conn, target)
        cands_by_id = {c.company_id: c for c in cands}
    ids = [c["company_id"] for c in params["cards"]]
    # A drawn card that no longer qualifies (tightened data gate) is treated
    # like one without a narrative: replaced from the same partition below.
    stale = {
        c["company_id"]: Candidate(
            company_id=c["company_id"], ticker=c.get("ticker", "?"), name="?", sector=c.get("sector", "?"),
            sector_coarse="?", alpha_ann=float(c["alpha_ann"]), ret_cum=0.0, ret_ann=0.0, event="none",
            price_t0=0.0, mktcap_t0=0.0, cap_band=c.get("cap_band", "mid"), fy={}, prior_fy=[],
        )
        for c in params["cards"] if c["company_id"] not in cands_by_id
    }
    if stale and allow_missing_narratives:
        raise SealError(f"kort ikke lenger kvalifisert: {sorted(stale)}")
    bench = conn.execute(
        "select r_m_cum, r_m, r_f_cum, r_f, alpha_cash from period_benchmark where decision_date=%s and horizon_years=%s",
        (decision_date, H),
    ).fetchone()
    if not bench:
        raise SealError("period_benchmark mangler — kjør ingest --stage benchmark")
    macro = macro_for(conn, decision_date)
    if not macro:
        raise SealError("macro_context mangler for datoen")
    narr = load_narratives(conn, ids, target)
    if not allow_missing_narratives:
        # 04 §11-7: a card whose narrative never passed is replaced by a seeded
        # re-draw from the same partition among candidates with a passed
        # narrative. Recorded in curator_params.replacements.
        sealable = {
            r[0] for r in conn.execute(
                """select company_id from narratives where decision_date=%s and horizon_years=%s
                   and status='passed'""", (decision_date, H),
            )
        }
        pool = [c for c in cands_by_id.values() if c.company_id in sealable]
        cards = [cands_by_id.get(i) or stale[i] for i in ids]
        replacements = list(params.get("replacements", []))
        for pos, i in enumerate(list(ids)):
            if i in sealable and i in cands_by_id:
                continue
            new = replacement_for(cards[pos], cards, pool, params.get("seed", batch_id))
            if new is None:
                raise SealError(f"narrativ mangler for company {i} og ingen erstatning i partisjonen")
            replacements.append({"card_no": pos + 1, "from": i, "to": new.company_id,
                                 "reason": "not_qualified" if i in stale else "narrative_not_passed"})
            cards[pos] = new
            ids[pos] = new.company_id
        if replacements != params.get("replacements", []):
            params = {**params, "replacements": replacements,
                      "cards": [{"company_id": c.company_id, "ticker": c.ticker, "alpha_ann": c.alpha_ann,
                                 "cap_band": c.cap_band, "sector": c.sector} for c in cards]}
            conn.execute("update game_batches set curator_params=%s where id=%s", (Jsonb(params), batch_id))
            narr = load_narratives(conn, ids, target)
        if any(narr.get(i, {}).get("status") != "passed" for i in ids):
            raise SealError("erstatning uten passert narrativ")

    rows = []
    for no, cid in enumerate(ids, start=1):
        c = cands_by_id[cid]
        n = narr.get(cid) or {}
        payload = CardPayload(
            macro=macro_for_card(macro, n.get("sector_sentiment") or "nøytral"),
            fundamentals=fundamentals_for(c.fy, c.price_t0),
            growth=growth_for(c.fy, c.prior_fy),
            cap=c.cap_band,
            sector_coarse=c.sector_coarse,
            narrative=n.get("narrative") or "",
        )
        # i18n.md: narrative_en lives in public_payload next to narrative (no
        # re-seal needed when a translation lands later) — not a CardPayload
        # field, so it is added to the dict after model_dump, when present.
        payload_dict = payload.model_dump()
        if n.get("narrative_en"):
            payload_dict["narrative_en"] = n["narrative_en"]
        if n.get("short_nb") and n.get("short_en"):
            payload_dict |= {"short": n["short_nb"], "short_en": n["short_en"]}
        rows.append((
            batch_id, no, cid, Jsonb(payload_dict),
            payload.fundamentals.pe, payload.fundamentals.debt_to_equity,
            payload.growth.rev_cagr_3y, c.sector_coarse, c.cap_band,
            c.name, c.alpha_ann, c.ret_cum, c.ret_ann, EVENT_API[c.event],
            n.get("clue"), n.get("result_explanation"),
            n.get("clue_en"), n.get("result_explanation_en"),
        ))
    intro_row = load_intro_row(conn, target)
    intro = build_intro(macro, intro_row)
    intro_en = build_intro_en(intro_row)
    with conn.transaction():
        conn.execute("delete from batch_cards where batch_id=%s", (batch_id,))
        with conn.cursor() as cur:
            cur.executemany(
                """insert into batch_cards (batch_id, card_no, company_id, public_payload,
                     f_pe, f_debt_to_equity, f_rev_cagr, f_sector, f_cap,
                     name, alpha, ret_cum, ret_ann, event, clue, result_explanation,
                     clue_en, result_explanation_en)
                   values (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
                rows,
            )
        conn.execute(
            """update game_batches set r_m_cum=%s, r_m=%s, r_f_cum=%s, r_f=%s, alpha_cash=%s,
                 difficulty=%s, intro=%s, intro_en=%s, status='sealed', sealed_at=now()
               where id=%s""",
            (*bench, difficulty([cands_by_id[i].alpha_ann for i in ids]),
             Jsonb(intro.model_dump()), Jsonb(intro_en) if intro_en else None, batch_id),
        )


def seal_all(conn, target: Target, allow_missing_narratives: bool = False) -> dict:
    cands, _ = qualified(conn, target)
    by_id = {c.company_id: c for c in cands}
    drafts = [r[0] for r in conn.execute(
        "select id from game_batches where decision_date=%s and status='draft' and curator_version is not null order by seed",
        (target.decision_date,),
    )]
    counts = {"sealed": 0, "failed": 0}
    for bid in drafts:
        try:
            seal_batch(conn, bid, allow_missing_narratives, by_id)
            counts["sealed"] += 1
        except (SealError, ValueError) as e:
            logger.warning("seal %s: %s", bid, e)
            counts["failed"] += 1
    return counts


def unseal(conn, batch_id: int) -> None:
    """Return a sealed (never live) batch to draft with its originally drawn
    cards, so a later seal can re-run replacements under new rules.
    Replacements are reversed via curator_params.replacements (04 §9:
    a batch that is not live can be regenerated freely)."""
    status, params = conn.execute(
        "select status, curator_params from game_batches where id=%s", (batch_id,)
    ).fetchone()
    if status == "live":
        raise SealError(f"batch {batch_id} er live og kan ikke avsegles")
    cards = list(params.get("cards", []))
    for r in reversed(params.get("replacements", [])):
        pos = r["card_no"] - 1
        orig = conn.execute(
            """select c.id, c.ticker, a.alpha_ann, c.sector from companies c
               left join alpha_table a on a.company_id=c.id and a.decision_date=%s and a.horizon_years=%s
               where c.id=%s""",
            (params.get("decision_date") or conn.execute("select decision_date from game_batches where id=%s", (batch_id,)).fetchone()[0],
             conn.execute("select horizon_years from game_batches where id=%s", (batch_id,)).fetchone()[0], r["from"]),
        ).fetchone()
        cards[pos] = {"company_id": r["from"], "ticker": orig[1] if orig else "?",
                      "alpha_ann": float(orig[2]) if orig and orig[2] is not None else cards[pos]["alpha_ann"],
                      "cap_band": cards[pos].get("cap_band"), "sector": orig[3] if orig else cards[pos].get("sector")}
    params = {**params, "cards": cards, "replacements": []}
    with conn.transaction():
        conn.execute("delete from batch_cards where batch_id=%s", (batch_id,))
        conn.execute(
            """update game_batches set status='draft', sealed_at=null, intro=null, difficulty=null,
               curator_params=%s where id=%s""", (Jsonb(params), batch_id),
        )


def backfill_en(conn) -> dict:
    """`run_curator --backfill-en` (docs/i18n.md): copy `*_en` text from
    `narratives`/`period_intro` into already sealed AND live batches, and
    fill Norwegian reveal text a snapshot lacks —
    text only; cards, truth and seeds are untouched. `seal_batch` already
    writes this for batches sealed after a translation exists; this catches
    ones sealed earlier. Idempotent: re-running only touches rows whose
    frozen text differs from the current source, so a no-op run updates 0."""
    with conn.transaction():
        cards = conn.execute(
            """update batch_cards bc
               set clue_en = n.clue_en,
                   result_explanation_en = n.result_explanation_en,
                   public_payload = case when n.narrative_en is not null
                       then jsonb_set(bc.public_payload, '{narrative_en}', to_jsonb(n.narrative_en))
                       else bc.public_payload end
               from game_batches gb, narratives n
               where bc.batch_id = gb.id and gb.status in ('sealed', 'live')
                 and n.company_id = bc.company_id and n.decision_date = gb.decision_date
                 and n.horizon_years = gb.horizon_years
                 and (n.narrative_en is not null or n.clue_en is not null
                      or n.result_explanation_en is not null)
                 and (bc.clue_en is distinct from n.clue_en
                      or bc.result_explanation_en is distinct from n.result_explanation_en
                      or (n.narrative_en is not null
                          and bc.public_payload ->> 'narrative_en' is distinct from n.narrative_en))"""
        ).rowcount
        # Reveal text that arrived after sealing (docs/reveal.md): fill
        # Norwegian clue/explanation that the snapshot lacks. Never overwrites.
        nb_cards = conn.execute(
            """update batch_cards bc
               set clue = n.clue, result_explanation = n.result_explanation
               from game_batches gb, narratives n
               where bc.batch_id = gb.id and gb.status in ('sealed', 'live')
                 and n.company_id = bc.company_id and n.decision_date = gb.decision_date
                 and n.horizon_years = gb.horizon_years
                 and bc.clue is null and n.clue is not null"""
        ).rowcount
        batches = conn.execute(
            """update game_batches gb
               set intro_en = jsonb_build_object(
                     'market_sentiment', pi.market_sentiment_en,
                     'rate_picture', pi.rate_picture_en,
                     'note', pi.note_en)
               from period_intro pi
               where gb.decision_date = pi.decision_date and gb.status in ('sealed', 'live')
                 and (pi.market_sentiment_en is not null or pi.rate_picture_en is not null
                      or pi.note_en is not null)
                 and gb.intro_en is distinct from jsonb_build_object(
                       'market_sentiment', pi.market_sentiment_en,
                       'rate_picture', pi.rate_picture_en,
                       'note', pi.note_en)"""
        ).rowcount
    return {"cards": cards, "nb_cards": nb_cards, "batches": batches}


def redraw_batch(conn, batch_id: int, cands: list[Candidate],
                 by_id: dict[int, Candidate]) -> str:
    """Draw a non-live batch again under the current draw rules (same seed)
    and seal it. Batches that are live or have sessions are never touched.
    Returns 'redrawn' or 'skipped:<reason>'."""
    status, seed, params = conn.execute(
        "select status, seed, curator_params from game_batches where id=%s", (batch_id,)
    ).fetchone()
    if status == "live":
        return "skipped:live"
    if conn.execute("select 1 from game_sessions where batch_id=%s limit 1", (batch_id,)).fetchone():
        return "skipped:sessions"
    if status == "sealed":
        unseal(conn, batch_id)
    cards = draw_batch(cands, seed)
    params = {**(params or {}), "n_qualified": len(cands), "replacements": [],
              "cards": [{"company_id": c.company_id, "ticker": c.ticker, "alpha_ann": c.alpha_ann,
                         "cap_band": c.cap_band, "sector": c.sector} for c in cards]}
    conn.execute("update game_batches set curator_params=%s, curator_version=%s where id=%s",
                 (Jsonb(params), CURATOR_VERSION, batch_id))
    seal_batch(conn, batch_id, False, by_id)
    return "redrawn"


def redraw_date(conn, target: Target) -> dict:
    """`run_curator --redraw --date`: every non-live batch for the date."""
    cands, _ = qualified(conn, target)
    by_id = {c.company_id: c for c in cands}
    cands = playable(conn, target, cands)
    out: dict[str, int] = {}
    ids = [r[0] for r in conn.execute(
        "select id from game_batches where decision_date=%s and status in ('draft','sealed') order by id",
        (target.decision_date,))]
    for bid in ids:
        try:
            res = redraw_batch(conn, bid, cands, by_id)
            conn.commit()
        except (DrawError, SealError, ValueError) as e:
            conn.rollback()
            logger.warning("redraw %s: %s", bid, e)
            res = "failed"
        out[res] = out.get(res, 0) + 1
    return out


def unseal_all(conn) -> int:
    """Øvingsbatcher bare; en daily (04 §9) regenereres eksplisitt, ikke i bulk."""
    ids = [r[0] for r in conn.execute(
        "select id from game_batches where status='sealed' and not is_daily and curator_version=%s",
        (CURATOR_VERSION,))]
    for bid in ids:
        unseal(conn, bid)
    return len(ids)


def refresh_valuation(conn) -> tuple[int, int]:
    """Recompute P/E, P/S and size on every sealed card that is still in the universe, after a
    change in how the price is found. Live rounds are left as they were played. Returns
    (updated, no longer in the universe)."""
    rows = conn.execute(
        """select b.decision_date, bc.batch_id, bc.card_no, bc.company_id
           from batch_cards bc join game_batches b on b.id = bc.batch_id
           where b.status = 'sealed' and b.curator_version is not null"""
    ).fetchall()
    updates, gone = [], 0
    for date in sorted({r[0] for r in rows}):
        by_id = {c.company_id: c for c in qualified(conn, target_for(date))[0]}
        for _, bid, no, cid in (r for r in rows if r[0] == date):
            c = by_id.get(cid)
            if c is None:
                gone += 1
                continue
            f = fundamentals_for(c.fy, c.price_t0)
            updates.append((Jsonb({"pe": f.pe, "ps": f.ps}), Jsonb(c.cap_band), f.pe, c.cap_band, bid, no))
    with conn.cursor() as cur:
        cur.executemany(
            """update batch_cards set public_payload = jsonb_set(jsonb_set(public_payload, '{fundamentals}',
                 public_payload->'fundamentals' || %s), '{cap}', %s), f_pe = %s, f_cap = %s
               where batch_id = %s and card_no = %s""",
            updates,
        )
    conn.commit()
    return len(updates), gone
