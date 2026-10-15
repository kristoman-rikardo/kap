import pytest

from backend.curator.cards import difficulty, fundamentals_for, growth_for, macro_for_card


FY = {"eps": 2.0, "revenue": 1_000.0, "shares_out_dil": 100.0, "debt_to_equity": 0.6,
      "gross_margin": 0.41, "operating_margin": 0.22, "net_margin": 0.15, "roic": 0.19}


def test_fundamentals_multiples():
    f = fundamentals_for(FY, price_t0=36.8)
    assert f.pe == 18.4
    assert f.ps == 3.68  # 36.8 / (1000/100)
    assert f.debt_to_equity == 0.6 and f.roic == 0.19


def test_negative_eps_gives_no_pe():
    assert fundamentals_for({**FY, "eps": -0.5}, 10.0).pe is None


def test_fundamentals_require_revenue_and_shares():
    with pytest.raises(ValueError):
        fundamentals_for({**FY, "shares_out_dil": None}, 10.0)


def test_growth_uses_third_prior_fy():
    prior = [{"revenue": 900.0, "eps": 1.8}, {"revenue": 800.0, "eps": 1.5}, {"revenue": 729.0, "eps": 1.0}]
    g = growth_for({"revenue": 1000.0, "eps": 2.0}, prior)
    assert abs(g.rev_cagr_3y - ((1000 / 729) ** (1 / 3) - 1)) < 1e-4
    assert abs(g.eps_cagr_3y - (2.0 ** (1 / 3) - 1)) < 1e-4
    g2 = growth_for({"revenue": 1000.0, "eps": 2.0}, [*prior[:2], {"revenue": 729.0, "eps": -1.0}])
    assert g2.eps_cagr_3y is None
    with pytest.raises(ValueError):
        growth_for({"revenue": 1000.0, "eps": 2.0}, prior[:2])


def test_macro_bands_in_norwegian():
    m = macro_for_card({"rate_level": "low", "rate_direction": "falling", "inflation": -0.4, "gdp_growth": -3.2}, "pessimistisk")
    assert (m.rate_level, m.rate_direction, m.inflation_band, m.gdp_band) == ("lav", "fallende", "lav", "kontraksjon")
    assert m.sector_sentiment == "pessimistisk"


def test_difficulty_is_spread():
    assert difficulty([0.13, -0.21, 0.02, -0.08, 0.23]) == 0.44
