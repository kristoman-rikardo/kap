"""Run the personas over sealed batches and score them (design §5)."""

from __future__ import annotations

import datetime as dt
import logging

from psycopg.types.json import Jsonb

from backend.llm.client import LLMClient
from backend.llm.judge import epoch_hit
from backend.pipeline.names import names_match
from backend.scoring import BenchmarkTruth, CardTruth, score_junior
from backend.sim.personas import PERSONAS, player_request

logger = logging.getLogger("kap.sim")


# --- pure --------------------------------------------------------------------

def _pct(v) -> str:
    return "ukjent" if v is None else f"{v * 100:.0f} %"


def render_batch(intro: dict, cards: list[dict]) -> str:
    """The Norwegian text a player sees. `cards` = [{card_no, payload}]."""
    lines = [
        "INTROKORT",
        f"- Markedsstemning: {intro.get('market_sentiment')}",
        f"- Rentebilde: {intro.get('rate_picture')}",
        f"- Merk: {intro.get('note')}",
    ]
    for c in cards:
        p = c["payload"]
        m, f, g = p["macro"], p["fundamentals"], p["growth"]
        pe = "neg." if f.get("pe") is None else f"{f['pe']:.1f}"
        eps = "–" if g.get("eps_cagr_3y") is None else _pct(g["eps_cagr_3y"])
        lines += [
            "",
            f"KORT {c['card_no']} — {p['sector_coarse']}, {p['cap']} cap",
            f"- Makro: rente {m['rate_level']} og {m['rate_direction']}, inflasjon {m['inflation_band']}, "
            f"vekst {m['gdp_band']}, sektorsentiment {m['sector_sentiment']}",
            f"- Verdsettelse: P/E {pe}, P/S {f['ps']:.1f}",
            f"- Kvalitet: gjeld/EK {f['debt_to_equity']:.2f}, bruttomargin {_pct(f['gross_margin'])}, "
            f"driftsmargin {_pct(f['operating_margin'])}, nettomargin {_pct(f['net_margin'])}, ROIC {_pct(f['roic'])}",
            f"- Vekst 3 år: omsetning {_pct(g['rev_cagr_3y'])} per år, EPS {eps} per år",
            f"- Situasjon: {p['narrative']}",
        ]
    return "\n".join(lines)


def score_play(cards: list[dict], choices: dict[int, str], r_m_cum: float, r_f_cum: float, H: int):
    """cards = [{card_no, ret_cum}] -> (score, hit_rate)."""
    truth = [CardTruth(card_no=c["card_no"], R=float(c["ret_cum"])) for c in cards]
    res = score_junior(truth, choices, BenchmarkTruth(R_m=r_m_cum, R_f=r_f_cum, horizon_years=H))
    return res.score, res.hit_rate


def parse_choices(out: dict) -> dict[int, str] | None:
    try:
        ch = {int(c["card_no"]): c["choice"] for c in out["choices"]}
    except (KeyError, TypeError, ValueError):
        return None
    return ch if set(ch) == {1, 2, 3, 4, 5} else None


def guess_hits(guesses: list[dict], cards: list[dict], decision_year: int) -> list[dict]:
    """cards = [{card_no, name, ticker}] -> per-card identification result."""
    by_no = {c["card_no"]: c for c in cards}
    out = []
    for g in guesses or []:
        c = by_no.get(int(g.get("card_no", 0)))
        if not c:
            continue
        gt = (g.get("ticker") or "").upper().replace(".", "-")
        company_hit = bool(gt and gt == c["ticker"].upper().replace(".", "-")) or names_match(c["name"], g.get("company"))
        out.append({
            "card_no": c["card_no"], "company_hit": company_hit,
            "year_hit": epoch_hit(g.get("year"), decision_year),
            "guess": g.get("company"), "year": g.get("year"),
            "confidence": g.get("confidence"), "cue": g.get("decisive_cue"),
        })
    return out


# --- DB ----------------------------------------------------------------------

def load_sealed(conn, dates: list[dt.date] | None = None) -> list[dict]:
    q = """select id, decision_date, horizon_years, intro, r_m_cum, r_f_cum
           from game_batches where status='sealed' and curator_version is not null"""
    params: tuple = ()
    if dates:
        q += " and decision_date = any(%s)"
        params = (dates,)
    batches = []
    for bid, d, H, intro, rm, rf in conn.execute(q + " order by decision_date, seed", params).fetchall():
        cards = [
            {"card_no": no, "payload": p, "name": name, "ticker": t, "ret_cum": float(r), "alpha": float(a)}
            for no, p, name, t, r, a in conn.execute(
                """select bc.card_no, bc.public_payload, bc.name, c.ticker, bc.ret_cum, bc.alpha
                   from batch_cards bc join companies c on c.id = bc.company_id
                   where bc.batch_id=%s order by bc.card_no""", (bid,)
            ).fetchall()
        ]
        batches.append({"id": bid, "decision_date": d, "horizon_years": H, "intro": intro or {},
                        "r_m_cum": float(rm), "r_f_cum": float(rf), "cards": cards})
    return batches


def requests_for(batches: list[dict], personas: list[str], reps: int):
    reqs = []
    for b in batches:
        text = render_batch(b["intro"], b["cards"])
        for p in personas:
            for rep in range(1, reps + 1):
                reqs.append(player_request(p, text, f"sp:{b['id']}:{p}:{rep}", rep))
    return reqs


def run(conn, llm: LLMClient, personas: list[str] | None = None, reps: int = 3,
        dates: list[dt.date] | None = None) -> int:
    personas = personas or list(PERSONAS)
    batches = load_sealed(conn, dates)
    if not batches:
        raise RuntimeError("ingen sealede batcher")
    reqs = requests_for(batches, personas, reps)
    results = llm.run(reqs, label=f"sim {len(batches)} batches")
    run_id = conn.execute(
        "insert into sim_runs (model, params) values (%s, %s) returning id",
        (llm.model, Jsonb({"personas": personas, "reps": reps, "n_batches": len(batches)})),
    ).fetchone()[0]
    rows = []
    for b in batches:
        for p in personas:
            for rep in range(1, reps + 1):
                out = results.get(f"sp:{b['id']}:{p}:{rep}") or {}
                choices = parse_choices(out)
                if choices is None:
                    logger.warning("ugyldig svar for batch %s %s rep %s", b["id"], p, rep)
                    continue
                score, hit_rate = score_play(b["cards"], choices, b["r_m_cum"], b["r_f_cum"], b["horizon_years"])
                hits = guess_hits(out.get("guesses", []), b["cards"], b["decision_date"].year) if p == "historiker" else None
                rows.append((run_id, b["id"], p, rep, Jsonb(out["choices"]),
                             Jsonb(out.get("guesses")) if p == "historiker" else None,
                             score, Jsonb({"hit_rate": hit_rate, "guesses": hits})))
    with conn.cursor() as cur:
        cur.executemany(
            """insert into sim_plays (run_id, batch_id, persona, rep, choices, guesses, score, hits)
               values (%s,%s,%s,%s,%s,%s,%s,%s)""", rows)
    conn.commit()
    logger.info("run %s: %d plays stored", run_id, len(rows))
    return run_id
