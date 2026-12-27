"""i18n (docs/i18n.md, decided 2026-11-08): English default, Norwegian (`nb`)
stays the source language for generation. Pure module — no DB, no network —
so the nb-label -> code maps and the fallback rule are unit-testable on
their own (backend/tests/test_i18n.py).

Label fields (macro bands, sector_sentiment, sector_coarse) are always
language-neutral codes, in both languages: the client turns a code into
words. Text fields (narrative, intro, clue, ...) are picked per `lang`,
falling back to the Norwegian text when the English one is missing or
empty — never an empty string.
"""

from __future__ import annotations

DEFAULT_LANG = "en"
LANGS = ("en", "nb")

UNKNOWN_BAND = "unknown"

RATE_LEVEL: dict[str, str] = {"lav": "low", "nøytral": "neutral", "høy": "high"}
RATE_DIRECTION: dict[str, str] = {
    "stigende": "rising", "flat": "flat", "fallende": "falling",
}
INFLATION_BAND: dict[str, str] = {
    "lav": "low", "moderat": "moderate", "forhøyet": "elevated", "høy": "high",
}
GDP_BAND: dict[str, str] = {
    "kontraksjon": "contraction", "svak": "weak", "sunn": "healthy", "sterk": "strong",
}
SECTOR_SENTIMENT: dict[str, str] = {
    "pessimistisk": "pessimistic",
    "avventende": "cautious",
    "nøytral": "neutral",
    "optimistisk": "optimistic",
    "euforisk": "euphoric",
}

# docs/i18n.md's table, plus "Teknologi – annet" (config/sectors.py's tech
# fallback) as `tech_other`. Anything else, such as the fixture-only
# "Forbruksvarer", falls back to SECTOR_COARSE_FALLBACK.
SECTOR_COARSE: dict[str, str] = {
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
SECTOR_COARSE_FALLBACK = "other"

# `cap` is already a code (mega/large/mid/small/...) and passes through
# unchanged (docs/i18n.md).

INTRO_FIELDS = ("market_sentiment", "rate_picture", "note")


def normalize_lang(lang: str | None) -> str:
    """Missing or unknown `lang` means `en` (docs/i18n.md)."""
    return lang if lang in LANGS else DEFAULT_LANG


def _code(value, table: dict[str, str]) -> str:
    return table.get(value, UNKNOWN_BAND)


def code_for_sector_coarse(value) -> str:
    return SECTOR_COARSE.get(value, SECTOR_COARSE_FALLBACK)


def localize_text(nb: str | None, en: str | None, lang: str) -> str:
    """Never an empty string when `nb` has text: English only when `lang`
    is `en` and the English text is present and non-empty."""
    nb = nb or ""
    if lang == "en" and en:
        return en
    return nb


def localize_card_payload(payload: dict, lang: str) -> dict:
    """Map the frozen `public_payload` (nb labels, optional `narrative_en`
    written at seal) to the API shape: label fields become codes, the
    narrative is picked for `lang`. Returns a new dict; does not mutate
    `payload`."""
    out = dict(payload)
    macro = dict(payload.get("macro") or {})
    macro["rate_level"] = _code(macro.get("rate_level"), RATE_LEVEL)
    macro["rate_direction"] = _code(macro.get("rate_direction"), RATE_DIRECTION)
    macro["inflation_band"] = _code(macro.get("inflation_band"), INFLATION_BAND)
    macro["gdp_band"] = _code(macro.get("gdp_band"), GDP_BAND)
    macro["sector_sentiment"] = _code(macro.get("sector_sentiment"), SECTOR_SENTIMENT)
    out["macro"] = macro
    out["sector_coarse"] = code_for_sector_coarse(payload.get("sector_coarse"))
    # The short story when there is one in the player's language, else the long original.
    short = payload.get("short_en" if lang == "en" else "short")
    out["narrative"] = short or localize_text(payload.get("narrative"), payload.get("narrative_en"), lang)
    for key in ("narrative_en", "short", "short_en"):
        out.pop(key, None)
    return out


def localize_intro(intro: dict, intro_en: dict | None, lang: str) -> dict:
    """`intro` and `intro_en` (possibly None/partial) -> the three text
    fields the API sends, per-field fallback to nb."""
    en = intro_en or {}
    return {
        field: localize_text(intro.get(field), en.get(field), lang)
        for field in INTRO_FIELDS
    }
