"""Aggregate sim_plays into the markdown report (design §5)."""

from __future__ import annotations

import datetime as dt
import pathlib
import statistics
from collections import Counter, defaultdict

from backend.scoring import annualize, score_junior, BenchmarkTruth, CardTruth

REPORTS = pathlib.Path(__file__).resolve().parent.parent.parent / "docs" / "reports"


# --- pure aggregation ---------------------------------------------------------

def long_all_score(batch: dict) -> float:
    truth = [CardTruth(c["card_no"], c["ret_cum"]) for c in batch["cards"]]
    res = score_junior(truth, {c["card_no"]: "long" for c in batch["cards"]},
                       BenchmarkTruth(R_m=batch["r_m_cum"], R_f=batch["r_f_cum"], horizon_years=batch["horizon_years"]))
    return res.score


def cash_optimal_share(batch: dict) -> float:
    H = batch["horizon_years"]
    r_m, r_f = annualize(batch["r_m_cum"], H), annualize(batch["r_f_cum"], H)
    c = r_f - r_m
    n = sum(1 for card in batch["cards"] if c >= abs(card["alpha"]))
    return n / len(batch["cards"])


def aggregate(batches: list[dict], plays: list[dict]) -> dict:
    """plays = [{batch_id, persona, rep, score, hits}] (hits as stored)."""
    by_batch = {b["id"]: b for b in batches}
    per = defaultdict(list)          # (date, persona) -> scores
    hit_rates = defaultdict(list)    # (date, persona) -> hit rates
    ident = defaultdict(lambda: {"company": 0, "year": 0, "n": 0})  # date -> counts
    cues = Counter()
    revealing = Counter()            # (batch_id, card_no) -> company hits
    best_by_batch = defaultdict(float)
    for p in plays:
        b = by_batch.get(p["batch_id"])
        if not b:
            continue
        key = (b["decision_date"], p["persona"])
        per[key].append(float(p["score"]))
        hr = (p.get("hits") or {}).get("hit_rate")
        if hr is not None:
            hit_rates[key].append(float(hr))
        best_by_batch[b["id"]] = max(best_by_batch[b["id"]], float(p["score"]))
        if p["persona"] == "historiker":
            for g in (p.get("hits") or {}).get("guesses") or []:
                d = ident[b["decision_date"]]
                d["n"] += 1
                d["company"] += int(bool(g.get("company_hit")))
                d["year"] += int(bool(g.get("year_hit")))
                if g.get("company_hit"):
                    cues[g.get("cue") or "ukjent"] += 1
                    revealing[(b["id"], g["card_no"])] += 1
    long_all = {b["decision_date"]: [] for b in batches}
    beaten = 0
    for b in batches:
        la = long_all_score(b)
        long_all[b["decision_date"]].append(la)
        if la > best_by_batch.get(b["id"], float("-inf")):
            beaten += 1
    cash = defaultdict(list)
    for b in batches:
        cash[b["decision_date"]].append(cash_optimal_share(b))
    return {
        "per_persona": {k: (statistics.mean(v), len(v)) for k, v in per.items()},
        "hit_rates": {k: statistics.mean(v) for k, v in hit_rates.items() if v},
        "long_all": {d: statistics.mean(v) for d, v in long_all.items() if v},
        "long_all_beats_best_share": beaten / len(batches) if batches else 0.0,
        "cash_optimal": {d: statistics.mean(v) for d, v in cash.items()},
        "identification": dict(ident),
        "cues": dict(cues),
        "revealing": revealing.most_common(10),
    }


# --- markdown ------------------------------------------------------------------

def render(agg: dict, batches: list[dict], manual_review: dict[str, int], run_id: int, ledger_usd: float) -> str:
    by_batch = {b["id"]: b for b in batches}
    dates = sorted({b["decision_date"] for b in batches})
    personas = sorted({k[1] for k in agg["per_persona"]})
    L = [f"# Simulerte spillere — kjøring {run_id} ({dt.date.today().isoformat()})", ""]
    L += [f"{len(batches)} sealede batcher, {sum(n for _, n in agg['per_persona'].values())} spill, "
          f"LLM-forbruk totalt ${ledger_usd:.2f}.", ""]
    L += ["## Score per dato og persona (gjennomsnitt, 01 §3)", "",
          "| Dato | " + " | ".join(personas) + " | «Long alt» |", "|---|" + "---|" * (len(personas) + 1)]
    for d in dates:
        cells = []
        for p in personas:
            m = agg["per_persona"].get((d, p))
            cells.append(f"{m[0]:+.0f}" if m else "–")
        L.append(f"| {d} | " + " | ".join(cells) + f" | {agg['long_all'].get(d, float('nan')):+.0f} |")
    L += ["", f"«Long alt» slår beste persona i {agg['long_all_beats_best_share'] * 100:.0f} % av batchene "
          "(gulvet i 04 §3.2 skal holde dette lavt).", ""]
    L += ["## Treffprosent (retning) per dato og persona", "",
          "| Dato | " + " | ".join(personas) + " |", "|---|" + "---|" * len(personas)]
    for d in dates:
        L.append(f"| {d} | " + " | ".join(
            f"{agg['hit_rates'][(d, p)] * 100:.0f} %" if (d, p) in agg["hit_rates"] else "–" for p in personas) + " |")
    L += ["", "## Andel kort der cash er fasit (04 §4)", "", "| Dato | Andel |", "|---|---|"]
    for d in dates:
        L.append(f"| {d} | {agg['cash_optimal'].get(d, 0) * 100:.0f} % |")
    L += ["", "## Identifisering fra hele kortet (historikeren)", "",
          "| Dato | Kort vurdert | Selskap truffet | År truffet (±2) |", "|---|---|---|---|"]
    for d in dates:
        i = agg["identification"].get(d, {"n": 0, "company": 0, "year": 0})
        n = i["n"] or 1
        L.append(f"| {d} | {i['n']} | {i['company'] / n * 100:.0f} % | {i['year'] / n * 100:.0f} % |")
    L += ["", "Avgjørende spor ved selskapstreff: " +
          (", ".join(f"{k} {v}" for k, v in sorted(agg["cues"].items(), key=lambda x: -x[1])) or "ingen treff"), ""]
    L += ["## De ti mest avslørende kortene", "", "| Batch | Kort | Selskap | Treff |", "|---|---|---|---|"]
    for (bid, no), n in agg["revealing"]:
        card = next((c for c in by_batch[bid]["cards"] if c["card_no"] == no), None)
        L.append(f"| {bid} | {no} | {card['name'] if card else '?'} | {n} |")
    L += ["", "## Manuell gjennomgang", "", "Narrativer per status: " +
          ", ".join(f"{k}: {v}" for k, v in sorted(manual_review.items())), ""]
    return "\n".join(L)


def write_report(conn, run_id: int, ledger_usd: float) -> pathlib.Path:
    from backend.sim.play import load_sealed

    batches = load_sealed(conn)
    plays = [
        {"batch_id": b, "persona": p, "rep": r, "score": s, "hits": h}
        for b, p, r, s, h in conn.execute(
            "select batch_id, persona, rep, score, hits from sim_plays where run_id=%s", (run_id,)
        ).fetchall()
    ]
    manual = dict(conn.execute("select status, count(*) from narratives group by 1").fetchall())
    agg = aggregate(batches, plays)
    REPORTS.mkdir(parents=True, exist_ok=True)
    path = REPORTS / f"{dt.date.today().isoformat()}-simulering.md"
    path.write_text(render(agg, batches, manual, run_id, ledger_usd))
    return path
