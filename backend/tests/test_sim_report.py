import datetime as dt

from backend.sim.report import aggregate, cash_optimal_share, long_all_score, render


def _batch(bid, d, cards, rm=0.6, rf=0.08, H=5):
    return {"id": bid, "decision_date": d, "horizon_years": H, "intro": {}, "r_m_cum": rm, "r_f_cum": rf,
            "cards": [{"card_no": i + 1, "name": n, "ticker": t, "ret_cum": R, "alpha": a}
                      for i, (n, t, R, a) in enumerate(cards)]}


CARDS = [("Alpha Co", "AAA", 1.8, 0.13), ("Beta Co", "BBB", -0.45, -0.21), ("Gamma", "GGG", 0.75, 0.019),
         ("Delta", "DDD", 0.10, -0.08), ("Eps", "EEE", 3.2, 0.233)]


def test_long_all_and_cash_share():
    b = _batch(1, dt.date(2009, 4, 1), CARDS)
    assert long_all_score(b) < 100  # a loser in the deck caps the long-all score
    bear = _batch(2, dt.date(1999, 4, 1), CARDS, rm=-0.08, rf=0.18)
    assert cash_optimal_share(bear) > cash_optimal_share(b)


def test_aggregate_and_render():
    b = _batch(1, dt.date(2009, 4, 1), CARDS)
    plays = [
        {"batch_id": 1, "persona": "kvant", "rep": 1, "score": 120.0, "hits": {"hit_rate": 0.8, "guesses": None}},
        {"batch_id": 1, "persona": "historiker", "rep": 1, "score": 50.0,
         "hits": {"hit_rate": 0.6, "guesses": [
             {"card_no": 1, "company_hit": True, "year_hit": True, "cue": "narrativ"},
             {"card_no": 2, "company_hit": False, "year_hit": True, "cue": "makro"}]}},
    ]
    agg = aggregate([b], plays)
    assert agg["per_persona"][(dt.date(2009, 4, 1), "kvant")] == (120.0, 1)
    assert agg["identification"][dt.date(2009, 4, 1)] == {"company": 1, "year": 2, "n": 2}
    assert agg["cues"] == {"narrativ": 1}
    assert agg["revealing"][0] == ((1, 1), 1)
    md = render(agg, [b], {"passed": 10, "manual_review": 1}, run_id=7, ledger_usd=12.5)
    assert "| 2009-04-01 |" in md and "Alpha Co" in md and "$12.50" in md
