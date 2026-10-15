from backend.pipeline.names import names_match


def test_names_match_tolerates_suffixes_and_case():
    assert names_match("Honeywell", "Honeywell International Inc.")
    assert names_match("Sandisk Corporation", "SanDisk Corp")
    assert names_match("Alphabet Inc. (Class A)", "Alphabet Inc.")
    assert names_match("Meta Platforms", "Meta Platforms, Inc.")
    assert names_match("AT&T", "AT&T Inc.")
    assert names_match("SVB Financial Group", "SVB Financial Group")


def test_names_match_rejects_reassigned_ticker():
    assert not names_match("Bed Bath & Beyond Inc", "Beyond Inc")
    assert not names_match("Bed Bath & Beyond Inc", "Blue Bird Corp")
    assert not names_match("", "Anything")
    assert not names_match("Yahoo! Inc", None)
