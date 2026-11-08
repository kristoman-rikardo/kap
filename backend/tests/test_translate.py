"""Unit tests for the translator stage (docs/i18n.md). `translator_en`
prompt building is pure; `backend.llm.translate` is not run (no API
credits) — only checked for importability and its pure helper."""

from __future__ import annotations

from backend.llm.prompts import _TRANSLATOR_SYSTEM, translator_en

_DOC_SYSTEM = """You translate Norwegian (bokmål) text from a blind stock-picking game into English. On the card the player sees an anonymised company and decides long, short or cash; after the round a reveal names the company and explains what happened.

Translate faithfully: the same facts, the same level of certainty, the same tense. Add nothing. Never add a name, product, place, year, number or any detail that is not in the Norwegian text, and never make a vague description more specific than the source. Where the source describes a situation as still open, keep it open. In the card text (`narrative`, intro, macro) the company and the period must stay as anonymous as in the source.

In `clue` and `result_explanation` names are allowed; keep exactly the names the source uses. `clue` does not open with "It was <name>": the reveal already shows the name as a heading, so start directly with the description, and use the name later in the sentence only if it carries information, such as a former or later name.

Write plain, direct English, the way a good financial journalist writes: short concrete sentences, US financial terms (revenue, operating margin, return on invested capital, balance sheet, leverage only as a balance-sheet term). No em dashes. No filler ("notably", "it is worth noting", "in today's market"), no stacked hedges, no padding into lists of three, and none of these words: delve, robust, landscape, navigate, pivotal, underscore, testament, tapestry, realm, seamless.

Answer with JSON only, using the same keys as the input."""


def test_translator_system_prompt_matches_docs_i18n_verbatim():
    """docs/i18n.md: "System prompt, used verbatim by the pipeline"."""
    assert _TRANSLATOR_SYSTEM == _DOC_SYSTEM


def test_translator_en_uses_the_verbatim_system_prompt():
    req = translator_en("tr:narrative:1", {"narrative": "Et selskap vokser."})
    assert req.system == _DOC_SYSTEM


def test_translator_en_schema_mirrors_input_keys():
    req = translator_en("tr:narrative:1", {"narrative": "a", "clue": "b"})
    assert set(req.schema["properties"]) == {"narrative", "clue"}
    assert req.schema["required"] == ["narrative", "clue"]
    assert req.schema["additionalProperties"] is False


def test_translator_en_user_message_is_the_fields_as_json():
    req = translator_en("tr:intro:2026-01-01", {"note": "En note."})
    assert req.user == '{"note": "En note."}'


def test_translator_en_custom_id_and_tag():
    req = translator_en("tr:macro:2026-01-01", {"sentence": "x"})
    assert req.custom_id == "tr:macro:2026-01-01"
    assert req.tags == {"kind": "translator_en"}


def test_translator_en_never_calls_a_judge():
    """No judge-shaped keys (guesses/year) ever appear in the schema or
    prompt — translations are not leak-checked (docs/i18n.md)."""
    req = translator_en("tr:narrative:1", {"narrative": "a"})
    assert "guesses" not in req.schema["properties"]
    assert "judge" not in req.system.lower()


def test_translate_module_is_importable_and_not_run():
    """backend.llm.translate is wired into run_llm --translate but was not
    executed as part of this task (no API credits) — just import it and
    check the pure field filter."""
    from backend.llm.translate import nonempty_fields, translate_all  # noqa: F401

    assert nonempty_fields({"a": "x", "b": None, "c": ""}) == {"a": "x"}
