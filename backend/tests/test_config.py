"""Config tables are pure data + tiny pure functions (spec §1–§2)."""

import datetime as dt

from backend.config.bands import (
    gdp_band,
    inflation_band,
    rate_direction_band,
    rate_level_band,
)
from backend.config.iconic import ICONIC_TICKERS
from backend.config.sectors import coarse_sector
from backend.config.targets import TARGETS, target_for


def test_targets_are_eight_april_dates_with_finished_history():
    assert len(TARGETS) == 11
    for t in TARGETS:
        assert t.decision_date.month == 4
        assert t.horizon_years in (3, 5)
        assert t.t1_nominal <= dt.date(2025, 6, 1)
    assert target_for(dt.date(2009, 4, 1)).horizon_years == 5


def test_bands_cover_the_spec_labels():
    assert inflation_band(1.0) == "lav"
    assert inflation_band(2.5) == "moderat"
    assert inflation_band(4.0) == "forhøyet"
    assert inflation_band(8.0) == "høy"
    assert gdp_band(-1.0) == "kontraksjon"
    assert gdp_band(1.0) == "svak"
    assert gdp_band(2.5) == "sunn"
    assert gdp_band(4.0) == "sterk"
    assert rate_level_band(0.5) == "lav"
    assert rate_level_band(3.0) == "nøytral"
    assert rate_level_band(5.5) == "høy"
    assert rate_direction_band(5.0, 3.0) == "stigende"
    assert rate_direction_band(3.0, 5.0) == "fallende"
    assert rate_direction_band(3.1, 3.0) == "flat"


def test_bands_tolerate_missing_values():
    assert inflation_band(None) == "ukjent"
    assert gdp_band(None) == "ukjent"
    assert rate_direction_band(None, 1.0) == "ukjent"


def test_coarse_sector_hides_revealing_industries():
    assert coarse_sector("Technology", "Consumer Electronics") == "Teknologi – hardware"
    assert coarse_sector("Technology", "Software - Application") == "Teknologi – programvare"
    assert coarse_sector("Financial Services", "Banks - Diversified") == "Finans"
    assert coarse_sector("Healthcare", "Drug Manufacturers - General") == "Helse"
    assert coarse_sector(None, None) is None


def test_iconic_list_contains_the_obvious_names():
    for t in ("AAPL", "MSFT", "AMZN", "TSLA", "KO", "NVDA"):
        assert t in ICONIC_TICKERS
    assert len(ICONIC_TICKERS) >= 40
