from backend.llm.reevaluate import recover_attempt


def _checks(attempt, guesses, epoch_ok=True, text="Et konsern. Sektorsentiment: avventende."):
    return [
        {"attempt": attempt, "check": "regex", "passed": True, "verdict": {"hits": [], "text": "Et konsern."}},
        {"attempt": attempt, "check": "company", "passed": False, "verdict": {"guesses": guesses, "text": text}},
        {"attempt": attempt, "check": "epoch", "passed": epoch_ok, "verdict": {"year": 2001}},
    ]


def test_second_guess_hit_is_recovered_under_top1():
    g = [{"company": "3M", "ticker": "MMM"}, {"company": "Honeywell", "ticker": "HON"}, {"company": "GE", "ticker": "GE"}]
    out = recover_attempt(_checks(2, g), "Honeywell", "HON")
    assert out == {"attempt": 2, "narrative": "Et konsern.", "sector_sentiment": "avventende"}


def test_first_guess_hit_or_epoch_fail_is_not_recovered():
    g = [{"company": "Honeywell International", "ticker": "HON"}, {"company": "3M", "ticker": "MMM"}]
    assert recover_attempt(_checks(1, g), "Honeywell", "HON") is None
    g2 = [{"company": "3M", "ticker": "MMM"}, {"company": "Honeywell", "ticker": "HON"}]
    assert recover_attempt(_checks(1, g2, epoch_ok=False), "Honeywell", "HON") is None


def test_earliest_passing_attempt_wins():
    bad = [{"company": "Honeywell", "ticker": "HON"}]
    ok = [{"company": "3M", "ticker": "MMM"}, {"company": "Honeywell", "ticker": "HON"}]
    checks = _checks(1, bad) + _checks(2, ok, text="Tekst to. Sektorsentiment: optimistisk.") + _checks(3, ok)
    assert recover_attempt(checks, "Honeywell", "HON")["attempt"] == 2


def test_ignore_company_still_requires_regex_and_epoch():
    bad = [{"company": "Honeywell", "ticker": "HON"}]
    assert recover_attempt(_checks(1, bad), "Honeywell", "HON", ignore_company=True)["attempt"] == 1
    assert recover_attempt(_checks(1, bad, epoch_ok=False), "Honeywell", "HON", ignore_company=True) is None
