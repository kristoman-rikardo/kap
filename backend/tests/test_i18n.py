"""Unit tests for backend/i18n.py (docs/i18n.md). Pure module: no DB, no app."""

from __future__ import annotations

from backend.i18n import (
    GDP_BAND,
    INFLATION_BAND,
    RATE_DIRECTION,
    RATE_LEVEL,
    SECTOR_COARSE,
    SECTOR_COARSE_FALLBACK,
    SECTOR_SENTIMENT,
    UNKNOWN_BAND,
    code_for_sector_coarse,
    localize_card_payload,
    localize_intro,
    localize_text,
    normalize_lang,
)


def test_normalize_lang_defaults_to_en():
    assert normalize_lang(None) == "en"
    assert normalize_lang("") == "en"
    assert normalize_lang("fr") == "en"
    assert normalize_lang("en") == "en"
    assert normalize_lang("nb") == "nb"


def test_every_rate_level_code_in_table():
    assert RATE_LEVEL == {"lav": "low", "nøytral": "neutral", "høy": "high"}


def test_every_rate_direction_code_in_table():
    assert RATE_DIRECTION == {"stigende": "rising", "flat": "flat", "fallende": "falling"}


def test_every_inflation_band_code_in_table():
    assert INFLATION_BAND == {
        "lav": "low", "moderat": "moderate", "forhøyet": "elevated", "høy": "high",
    }


def test_every_gdp_band_code_in_table():
    assert GDP_BAND == {
        "kontraksjon": "contraction", "svak": "weak", "sunn": "healthy", "sterk": "strong",
    }


def test_every_sector_sentiment_code_in_table():
    assert SECTOR_SENTIMENT == {
        "pessimistisk": "pessimistic",
        "avventende": "cautious",
        "nøytral": "neutral",
        "optimistisk": "optimistic",
        "euforisk": "euphoric",
    }


def test_every_sector_coarse_code_in_table():
    assert SECTOR_COARSE == {
        "Materialer": "materials",
        "Kommunikasjon": "communication",
        "Forbruk – syklisk": "consumer_cyclical",
        "Forbruk – defensivt": "consumer_defensive",
        "Energi": "energy",
        "Finans": "financials",
        "Helse": "healthcare",
        "Industri": "industrials",
        "Eiendom": "real_estate",
        "Teknologi": "technology",
        "Teknologi – halvledere": "tech_semiconductors",
        "Teknologi – programvare": "tech_software",
        "Teknologi – tjenester": "tech_services",
        "Teknologi – hardware": "tech_hardware",
        "Teknologi – annet": "tech_other",
        "Kraft og forsyning": "utilities",
    }


def test_unknown_macro_band_falls_back_to_unknown_code():
    for table in (RATE_LEVEL, RATE_DIRECTION, INFLATION_BAND, GDP_BAND):
        assert table.get("ukjent", UNKNOWN_BAND) == UNKNOWN_BAND


def test_sector_coarse_not_in_table_falls_back():
    assert code_for_sector_coarse("Forbruksvarer") == SECTOR_COARSE_FALLBACK
    assert code_for_sector_coarse("noe helt annet") == SECTOR_COARSE_FALLBACK


def test_localize_text_prefers_english_when_lang_en():
    assert localize_text("nb-tekst", "en-text", "en") == "en-text"


def test_localize_text_falls_back_to_nb_when_english_missing():
    assert localize_text("nb-tekst", None, "en") == "nb-tekst"
    assert localize_text("nb-tekst", "", "en") == "nb-tekst"


def test_localize_text_never_returns_empty_when_nb_has_text():
    assert localize_text("nb-tekst", None, "en") != ""


def test_localize_text_nb_lang_ignores_english():
    assert localize_text("nb-tekst", "en-text", "nb") == "nb-tekst"


_PAYLOAD = {
    "macro": {
        "rate_level": "lav",
        "rate_direction": "fallende",
        "inflation_band": "moderat",
        "gdp_band": "sunn",
        "sector_sentiment": "optimistisk",
    },
    "fundamentals": {"pe": 18.4, "ps": 3.1, "debt_to_equity": 0.6,
                      "gross_margin": 0.41, "operating_margin": 0.22,
                      "net_margin": 0.15, "roic": 0.19},
    "growth": {"rev_cagr_3y": 0.12, "eps_cagr_3y": 0.09},
    "cap": "mid",
    "sector_coarse": "Teknologi",
    "narrative": "nb narrativ",
}


def test_localize_card_payload_maps_labels_to_codes_regardless_of_lang():
    for lang in ("en", "nb"):
        out = localize_card_payload(_PAYLOAD, lang)
        assert out["macro"] == {
            "rate_level": "low",
            "rate_direction": "falling",
            "inflation_band": "moderate",
            "gdp_band": "healthy",
            "sector_sentiment": "optimistic",
        }
        assert out["sector_coarse"] == "technology"
        assert out["cap"] == "mid"  # already a code, unchanged


def test_localize_card_payload_picks_narrative_by_lang():
    payload = {**_PAYLOAD, "narrative_en": "en narrative"}
    assert localize_card_payload(payload, "en")["narrative"] == "en narrative"
    assert localize_card_payload(payload, "nb")["narrative"] == "nb narrativ"


def test_localize_card_payload_falls_back_when_narrative_en_missing():
    out = localize_card_payload(_PAYLOAD, "en")
    assert out["narrative"] == "nb narrativ"


def test_localize_card_payload_drops_narrative_en_key():
    payload = {**_PAYLOAD, "narrative_en": "en narrative"}
    out = localize_card_payload(payload, "en")
    assert "narrative_en" not in out


def test_localize_card_payload_does_not_mutate_input():
    payload = {**_PAYLOAD, "narrative_en": "en narrative"}
    before = {k: (dict(v) if isinstance(v, dict) else v) for k, v in payload.items()}
    localize_card_payload(payload, "en")
    assert payload["macro"] == before["macro"]
    assert payload == {**before, "narrative_en": "en narrative"}


def test_localize_intro_english_when_present():
    intro = {"market_sentiment": "grådig", "rate_picture": "lave renter", "note": "nb note"}
    intro_en = {"market_sentiment": "greedy", "rate_picture": "low rates", "note": "en note"}
    assert localize_intro(intro, intro_en, "en") == intro_en


def test_localize_intro_falls_back_per_field():
    intro = {"market_sentiment": "grådig", "rate_picture": "lave renter", "note": "nb note"}
    intro_en = {"market_sentiment": "greedy"}  # rate_picture/note missing
    out = localize_intro(intro, intro_en, "en")
    assert out == {
        "market_sentiment": "greedy",
        "rate_picture": "lave renter",
        "note": "nb note",
    }


def test_localize_intro_none_english_falls_back_entirely():
    intro = {"market_sentiment": "grådig", "rate_picture": "lave renter", "note": "nb note"}
    assert localize_intro(intro, None, "en") == intro


def test_localize_intro_nb_lang_ignores_english():
    intro = {"market_sentiment": "grådig", "rate_picture": "lave renter", "note": "nb note"}
    intro_en = {"market_sentiment": "greedy", "rate_picture": "low rates", "note": "en note"}
    assert localize_intro(intro, intro_en, "nb") == intro
