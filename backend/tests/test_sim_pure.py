from backend.scoring import BenchmarkTruth, CardTruth, score_junior
from backend.sim.personas import player_request, schema_for
from backend.sim.play import guess_hits, parse_choices, render_batch, score_play


def _payload(pe=18.4, eps_cagr=0.09):
    return {
        "macro": {"rate_level": "lav", "rate_direction": "fallende", "inflation_band": "moderat",
                  "gdp_band": "sunn", "sector_sentiment": "optimistisk"},
        "fundamentals": {"pe": pe, "ps": 3.1, "debt_to_equity": 0.6, "gross_margin": 0.41,
                         "operating_margin": 0.22, "net_margin": 0.15, "roic": 0.19},
        "growth": {"rev_cagr_3y": 0.12, "eps_cagr_3y": eps_cagr},
        "cap": "mid", "sector_coarse": "Teknologi", "narrative": "Selskapet vokser raskt.",
    }


def test_render_has_no_truth_and_handles_nulls():
    text = render_batch({"market_sentiment": "a", "rate_picture": "b", "note": "c"},
                        [{"card_no": 1, "payload": _payload()}, {"card_no": 2, "payload": _payload(pe=None, eps_cagr=None)}])
    assert "KORT 1" in text and "KORT 2" in text
    assert "P/E neg." in text and "EPS – per år" in text
    assert "Honeywell" not in text and "HON" not in text


def test_schema_and_request():
    assert schema_for("kvant")["required"] == ["choices"]
    assert schema_for("historiker")["required"] == ["choices", "guesses"]
    r = player_request("kvant", "tekst", "sp:1:kvant:2", 2)
    assert "Spilløkt 2" in r.user and r.schema["properties"]["choices"]["type"] == "array"


def test_score_play_matches_scoring_engine():
    cards = [{"card_no": i, "ret_cum": R} for i, R in enumerate([1.8, -0.45, 0.75, 0.10, 3.2], start=1)]
    choices = {1: "long", 2: "short", 3: "cash", 4: "long", 5: "short"}
    s, hr = score_play(cards, choices, 0.6, 0.08, 5)
    ref = score_junior([CardTruth(c["card_no"], c["ret_cum"]) for c in cards], choices,
                       BenchmarkTruth(R_m=0.6, R_f=0.08, horizon_years=5))
    assert s == ref.score and hr == ref.hit_rate


def test_parse_choices_requires_all_five():
    assert parse_choices({"choices": [{"card_no": i, "choice": "long"} for i in range(1, 6)]}) == {i: "long" for i in range(1, 6)}
    assert parse_choices({"choices": [{"card_no": 1, "choice": "long"}]}) is None
    assert parse_choices({}) is None


def test_guess_hits():
    cards = [{"card_no": 1, "name": "Honeywell", "ticker": "HON"}, {"card_no": 2, "name": "Target Corp", "ticker": "TGT"}]
    g = [{"card_no": 1, "company": "Honeywell International", "ticker": "HONY", "year": 2010, "confidence": 0.7, "decisive_cue": "narrativ"},
         {"card_no": 2, "company": "Walmart", "ticker": "WMT", "year": 2000, "confidence": 0.3, "decisive_cue": "tall"}]
    h = guess_hits(g, cards, 2009)
    assert h[0]["company_hit"] and h[0]["year_hit"]
    assert not h[1]["company_hit"] and not h[1]["year_hit"]
