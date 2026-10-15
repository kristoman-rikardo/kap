"""S2 profile transformation is pure; the FMP/DB wrapper is exercised by the
ingest checkpoint."""

from backend.pipeline.profiles import apply_profile, profile_row


def test_profile_row_extracts_the_four_fields():
    p = {
        "sector": "Industrials",
        "industry": "Conglomerates",
        "country": "US",
        "currency": "USD",
        "isActivelyTrading": True,
    }
    assert profile_row(p) == {
        "sector": "Industrials",
        "industry": "Conglomerates",
        "country": "US",
        "currency": "USD",
        "is_active": True,
    }


def test_apply_profile_derives_coarse_sector_and_iconic():
    row = profile_row(
        {"sector": "Technology", "industry": "Consumer Electronics",
         "country": "US", "currency": "USD"}
    )
    out = apply_profile("AAPL", row)
    assert out["sector_coarse"] == "Teknologi – hardware"
    assert out["iconic"] is True
    out2 = apply_profile(
        "HON",
        profile_row({"sector": "Industrials", "industry": "x",
                     "country": "US", "currency": "USD"}),
    )
    assert out2["iconic"] is False and out2["sector_coarse"] == "Industri"
