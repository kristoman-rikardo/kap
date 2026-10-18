"""Qualification rules are pure (04 §3.1 + data-quality gate)."""

from backend.curator.universe import cap_band, disqualify, ratios_plausible


def test_cap_band_is_in_real_terms():
    anchor = 320.0
    # Same real size -> same band across eras.
    assert cap_band(6e9, 165.0, anchor) == "large"    # 1999: threshold 5.16 bn
    assert cap_band(6e9, 288.0, anchor) == "mid"      # 2022: threshold 9.0 bn
    assert cap_band(3e9, 165.0, anchor) == "mid"
    assert cap_band(0.8e9, 165.0, anchor) == "small"  # mid threshold 1.03 bn
    assert cap_band(2.5e9, None, anchor) == "mid"     # nominal fallback


def _ok():
    return {
        "iconic": False, "country": "US", "currency": "USD", "sector_coarse": "Industri",
        "coverage_ok": True, "alpha_ann": 0.05, "is_fy_latest": True, "n_prior_fy": 3,
        "shares_out": 1e8, "mktcap_real_bn": 5.0, "km_ratio": 0.9,
        "fy": {"gross_margin": 0.4, "operating_margin": 0.15, "net_margin": 0.1, "roic": 0.12, "debt_to_equity": 0.6},
    }


def test_disqualify_in_rule_order():
    assert disqualify(_ok()) is None
    assert disqualify({**_ok(), "iconic": True}) == "iconic"
    assert disqualify({**_ok(), "country": "GB"}) == "not_us"
    assert disqualify({**_ok(), "sector_coarse": None}) == "no_sector"
    assert disqualify({**_ok(), "coverage_ok": False}) == "no_coverage"
    assert disqualify({**_ok(), "alpha_ann": None}) == "no_alpha"
    assert disqualify({**_ok(), "is_fy_latest": False}) == "interim_filed"
    assert disqualify({**_ok(), "is_fy_latest": None}) == "no_fy"
    assert disqualify({**_ok(), "n_prior_fy": 2}) == "short_history"
    assert disqualify({**_ok(), "cagr_base_ok": False}) == "no_cagr_base"
    assert disqualify({**_ok(), "shares_out": None}) == "no_shares"
    assert disqualify({**_ok(), "mktcap_real_bn": 0.4}) == "cap_too_small"
    assert disqualify({**_ok(), "km_ratio": 0.2}) == "cap_ratio"
    assert disqualify({**_ok(), "km_ratio": None}) is None


def test_ratio_sanity_rejects_fmp_artifacts():
    ok = {"gross_margin": 0.4, "operating_margin": 0.15, "net_margin": 0.1, "roic": 0.12, "debt_to_equity": 0.6}
    assert ratios_plausible(ok)
    assert not ratios_plausible({**ok, "gross_margin": 1.0})       # insurer: no COGS in FMP
    assert not ratios_plausible({**ok, "gross_margin": 0.0})       # utility artifact
    assert not ratios_plausible({**ok, "operating_margin": 0.5})   # above gross
    assert not ratios_plausible({**ok, "roic": 12.39})             # Cincinnati Financial 1 239 %
    assert not ratios_plausible({**ok, "roic": None})
    assert disqualify({**_ok(), "fy": {**ok, "gross_margin": 1.0}}) == "ratio_sanity"
