from backend.i18n import localize_card_payload
from backend.llm.short_stories import problems

GOOD = ("A bank that earns well and grows steadily, but makes less and less on each loan. Management has to "
        "hold costs down and be picky about borrowers to protect the profit.")


def test_a_good_story_passes():
    assert problems(GOOD, "Fifth Third Bancorp", "FITB", ["Fifth Third"]) == []


def test_names_numbers_length_and_jargon_are_stopped():
    assert problems(GOOD.replace("A bank", "Fifth Third"), "Fifth Third Bancorp", "FITB", ["Fifth Third"])
    assert "digit" in problems(GOOD.replace("less and less", "9 percent less"), "X", "X", [])
    assert any(p.startswith("words:") for p in problems("Too short.", "X", "X", []))
    assert any("leverage" in p for p in problems(GOOD.replace("costs", "leverage"), "X", "X", []))


def test_the_card_shows_the_short_story_in_the_right_language_and_hides_the_rest():
    p = {"narrative": "lang", "narrative_en": "long", "short": "kort", "short_en": "short"}
    assert localize_card_payload(p, "en")["narrative"] == "short"
    assert localize_card_payload(p, "nb")["narrative"] == "kort"
    assert localize_card_payload({k: p[k] for k in ("narrative", "narrative_en", "short")}, "en")["narrative"] == "long"
    assert not {"short", "short_en", "narrative_en"} & localize_card_payload(p, "en").keys()
