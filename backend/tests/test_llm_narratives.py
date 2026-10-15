import datetime as dt

from backend.config.targets import Target
from backend.curator.universe import Candidate
import pytest

from backend.llm.narratives import JudgeError, card_inputs, evaluate, indexed, judge_ok, split_verdict


def _cand():
    return Candidate(
        company_id=7, ticker="HON", name="Honeywell", sector="Industrials", sector_coarse="Industri",
        alpha_ann=0.05, ret_cum=0.5, ret_ann=0.08, event="none", price_t0=40.0, mktcap_t0=3e10,
        cap_band="large", fy={"revenue": 1200.0, "gross_margin": 0.3, "eps": 2.0},
        prior_fy=[{"revenue": 1100.0}, {"revenue": 1050.0}, {"revenue": 1000.0}],
    )


def test_indexed_revenue_starts_at_100_oldest_first():
    assert indexed([1000.0, 1050.0, 1100.0, 1200.0]) == [100, 105, 110, 120]
    assert indexed([None, 50.0, 100.0]) == [0, 100, 200]
    assert indexed([None, None]) == []


def test_card_inputs_shape():
    ci = card_inputs(_cand(), Target(dt.date(2009, 4, 1), 5),
                     {"rate_level": "low", "rate_direction": "falling", "inflation": -0.4, "gdp_growth": -3.0},
                     "na:7:x")
    assert ci["indexed_revenue"] == [100, 105, 110, 120]
    assert ci["macro_bands"]["rate_level"] == "lav" and ci["decision_date"] == "2009-04-01"
    assert "ret_cum" not in str(ci)


def test_evaluate_regex_short_circuits_and_judges_decide():
    c = _cand()
    ok, fb, checks = evaluate("Honeywell er sterkt.", c, [], 2009, None, None)
    assert not ok and [x["check"] for x in checks] == ["regex"] and "honeywell" in fb[0]
    ok, fb, checks = evaluate("Et konglomerat med stabile marginer.", c, [], 2009,
                              {"guesses": [{"company": "3M", "ticker": "MMM", "cue": "x"}] * 3},
                              {"year": 2015, "cue": "ingenting"})
    assert ok and fb == [] and all(x["passed"] for x in checks)
    ok, fb, checks = evaluate("Et konglomerat med stabile marginer.", c, [], 2009,
                              {"guesses": [{"company": "Honeywell International", "ticker": "HON", "cue": "luftfart"}]},
                              {"year": 2010, "cue": "kredittkrise"})
    assert not ok and len(fb) == 2 and [x["passed"] for x in checks] == [True, False, False]


def test_judge_errors_never_pass():
    c = _cand()
    assert not judge_ok({"_error": "errored"}, {"year": 2010, "cue": "x"})
    assert not judge_ok({"guesses": [{"company": "a", "ticker": "A", "cue": "x"}]}, {"year": None, "cue": None})
    assert judge_ok({"guesses": [{"company": "a", "ticker": "A", "cue": "x"}]}, {"year": 2010, "cue": "x"})
    with pytest.raises(JudgeError):
        evaluate("Et konglomerat.", c, [], 2009, {"guesses": []}, {"year": 2010, "cue": "x"})


def test_split_verdict():
    cj, ej = split_verdict({"guesses": [{"company": "x", "ticker": "X", "cue": "c"}], "year": 2011, "year_cue": "q"})
    assert cj == {"guesses": [{"company": "x", "ticker": "X", "cue": "c"}]} and ej == {"year": 2011, "cue": "q"}
    assert split_verdict(None) == (None, None)
    assert not judge_ok(*split_verdict({"_error": "errored"}))
