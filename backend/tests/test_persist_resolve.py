"""Matching built companies to existing rows tolerates renames without
creating a second active row per ticker (uq_companies_active_ticker)."""

import datetime as dt

from backend.pipeline.persist_universe import ExistingRow, resolve
from backend.pipeline.sp500 import Company


def test_exact_match_and_rename_of_active_company():
    existing = [ExistingRow(1, "KHC", "Kraft Heinz", False, None),
                ExistingRow(2, "HON", "Honeywell", False, None)]
    companies = [Company("KHC", "The Kraft Heinz Company", False, None),
                 Company("HON", "Honeywell", False, None)]
    matched, to_insert = resolve(existing, companies)
    assert matched == {("KHC", "The Kraft Heinz Company"): 1, ("HON", "Honeywell"): 2}
    assert to_insert == []


def test_ticker_reuse_stays_separate_for_delisted():
    d1, d2 = dt.date(2023, 5, 3), dt.date(2016, 1, 1)
    existing = [ExistingRow(1, "BBBY", "Bed Bath & Beyond", True, d1)]
    companies = [Company("BBBY", "Bed Bath & Beyond", True, d1),
                 Company("BBBY", "Something Older", True, d2)]
    matched, to_insert = resolve(existing, companies)
    assert matched == {("BBBY", "Bed Bath & Beyond"): 1}
    assert to_insert == [Company("BBBY", "Something Older", True, d2)]


def test_delisted_rename_matches_on_delisted_date():
    d = dt.date(2008, 9, 15)
    existing = [ExistingRow(9, "LEH", "Lehman Bros", True, d)]
    matched, to_insert = resolve(existing, [Company("LEH", "Lehman Brothers Holdings", True, d)])
    assert matched == {("LEH", "Lehman Brothers Holdings"): 9} and to_insert == []
