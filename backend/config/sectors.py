"""FMP sector/industry -> anonymization-safe coarse sector (03 S2, Q36).

FMP's 11 sectors are already coarse enough to show directly, except
Technology, where the industry level ("Consumer Electronics") fingerprints
the company. Technology is therefore split only on hardware / software /
semiconductors / services (Instructions §3: «Teknologi – hardware», never
«smarttelefoner»).
"""

from __future__ import annotations

SECTOR_MAP: dict[str, str] = {
    "Basic Materials": "Materialer",
    "Communication Services": "Kommunikasjon",
    "Consumer Cyclical": "Forbruk – syklisk",
    "Consumer Defensive": "Forbruk – defensivt",
    "Energy": "Energi",
    "Financial Services": "Finans",
    "Healthcare": "Helse",
    "Industrials": "Industri",
    "Real Estate": "Eiendom",
    "Technology": "Teknologi",
    "Utilities": "Kraft og forsyning",
}

TECH_OVERRIDES: list[tuple[str, str]] = [
    ("semiconductor", "Teknologi – halvledere"),
    ("software", "Teknologi – programvare"),
    ("information technology services", "Teknologi – tjenester"),
    ("hardware", "Teknologi – hardware"),
    ("electronics", "Teknologi – hardware"),
    ("computer", "Teknologi – hardware"),
    ("communication equipment", "Teknologi – hardware"),
]


def coarse_sector(sector: str | None, industry: str | None) -> str | None:
    if not sector:
        return None
    base = SECTOR_MAP.get(sector)
    if base is None:
        return None
    if sector == "Technology" and industry:
        low = industry.lower()
        for needle, label in TECH_OVERRIDES:
            if needle in low:
                return label
        return "Teknologi – annet"
    return base
