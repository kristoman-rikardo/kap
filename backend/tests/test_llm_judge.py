from backend.llm.judge import company_hit, epoch_hit, regex_hits
from backend.llm.prompts import writer_a, writer_b


def test_regex_catches_name_ticker_alias_epoch_year_money():
    text = ("Honeywell leverer til luftfart; HON-aksjen falt etter finanskrisen i 2009, "
            "da Garrett-divisjonen tapte $2 mrd.")
    hits = regex_hits(text, "Honeywell International", "HON", ["Garrett", "Aerospace"])
    kinds = {h.split(":")[0] for h in hits}
    assert kinds == {"navn", "ticker", "alias", "epoke", "årstall", "beløp"}


def test_regex_ignores_short_tokens_and_clean_text():
    clean = "Selskapet har solide marginer og lav gjeld, men etterspørselen svekkes."
    assert regex_hits(clean, "GP Strategies", "GP", ["GP"]) == []
    # 'Inc' and 'Co' are stop-words, three-letter name tokens are skipped.
    assert regex_hits("Et konsern med bred portefølje.", "Co Inc", "ABC") == []


def test_company_hit_by_ticker_or_name():
    guesses = [{"company": "General Electric", "ticker": "GE", "cue": "x"},
               {"company": "Honeywell International Inc.", "ticker": "HONY", "cue": "y"},
               {"company": "3M", "ticker": "MMM", "cue": "z"}]
    assert company_hit(guesses, "Honeywell", "HON") is None          # second guess: no hit under top-1
    assert company_hit(guesses, "Honeywell", "HON", top_n=3)["ticker"] == "HONY"
    assert company_hit(guesses, "General Electric Co", "GE")["ticker"] == "GE"
    assert company_hit(guesses, "Caterpillar", "CAT") is None
    assert company_hit(guesses, "Berkshire Hathaway", "BRK.B") is None


def test_epoch_hit_tolerance():
    assert epoch_hit(2010, 2009) and epoch_hit(2007, 2009) and not epoch_hit(2006, 2009)
    assert not epoch_hit(None, 2009)


def _card():
    return {"custom_id": "n:1:2009-04-01", "name": "Honeywell", "ticker": "HON",
            "sector_coarse": "Industri", "decision_date": "2009-04-01",
            "macro_bands": {"rate_level": "lav", "rate_direction": "fallende",
                            "inflation_band": "lav", "gdp_band": "kontraksjon"},
            "fy": {"gross_margin": 0.25, "operating_margin": 0.1, "net_margin": 0.07,
                   "roic": 0.12, "debt_to_equity": 0.8, "eps": 2.0},
            "indexed_revenue": [100, 108, 117, 120]}


def test_writer_a_never_includes_outcome_and_feedback_raises_effort():
    r = writer_a(_card())
    assert "avkastning" not in r.user and "alpha" not in r.user.lower()
    assert r.effort == "medium" and r.schema["required"] == ["narrative", "sector_sentiment"]
    r2 = writer_a(_card(), feedback=["nevnte luftfart"])
    assert r2.effort == "high" and "luftfart" in r2.user
    assert r2.key() != r.key()


def test_writer_b_includes_outcome():
    r = writer_b(_card(), {"ret_cum": 1.5, "alpha_ann": 0.05, "event": "none", "horizon_years": 5})
    assert "+150 %" in r.user and "clue" in r.schema["properties"]
