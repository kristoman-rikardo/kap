"""API tests for the Fase 1 endpoints: contract shape, the golden round
through the real engine, and the anonymization boundary (05 §5)."""

from __future__ import annotations

import pytest
from fastapi.testclient import TestClient

from backend.main import app

client = TestClient(app)

GOLDEN_CHOICES = {
    "choices": [
        {"card_no": 1, "choice": "long", "response_ms": 3400},
        {"card_no": 2, "choice": "short", "response_ms": 2900},
        {"card_no": 3, "choice": "cash", "response_ms": 4100},
        {"card_no": 4, "choice": "long", "response_ms": 2200},
        {"card_no": 5, "choice": "short", "response_ms": 5000},
    ]
}


def test_daily_requires_auth():
    response = client.get("/v1/daily")
    assert response.status_code == 401
    assert response.json()["error"]["code"] == "INVALID_TOKEN"


def test_submit_requires_auth():
    response = client.post("/v1/batches/1/submit", json=GOLDEN_CHOICES)
    assert response.status_code == 401


def test_daily_rejects_garbage_token():
    response = client.get(
        "/v1/daily", headers={"Authorization": "Bearer not.a.jwt"}
    )
    assert response.status_code == 401


def test_health_stays_open():
    assert client.get("/health").status_code == 200


def test_daily_never_leaks_truth(auth_headers):
    """The GET side must carry no identity or era (05 §5). String-level check
    so a future field rename can't smuggle truth past a key-name test."""
    response = client.get("/v1/daily", headers=auth_headers)
    assert response.status_code == 200
    body = response.text.lower()
    for leak in ("ticker", '"name"', "corex", "meridian", "halvex",
                 "sterling", "brightloom", "decision_date", "alpha", "clue"):
        assert leak not in body, f"anonymiseringsbrudd: {leak!r} i GET /v1/daily"
    assert len(response.json()["cards"]) == 5


def test_submit_scores_the_golden_round(auth_headers):
    """The fake batch *is* the 01 §3.3 fixture — submit must reproduce it."""
    response = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert response.status_code == 200
    reveal = response.json()

    assert reveal["score"] == pytest.approx(-32, abs=1.0)
    assert reveal["hit_rate"] == 0.5
    assert reveal["bonus"] == 0.0
    spec_points = {1: 70, 2: 89, 3: -50, 4: -49, 5: -91}
    for card in reveal["cards"]:
        assert card["points"] == pytest.approx(spec_points[card["card_no"]], abs=1.0)

    # Truth appears here and only here.
    assert reveal["cards"][0]["ticker"] == "CORX"
    assert reveal["decision_date"] == "2014-06-02"
    # The ideal round earns the perfect bonus on top of five positive cards.
    assert reveal["ideal"]["score"] > 100

    # docs/reveal.md §2: three levels; -32 beats none of them.
    ideal = reveal["ideal"]["score"]
    assert [(t["key"], t["stars"]) for t in reveal["targets"]] == [
        ("index", 1), ("oracle", 2), ("lucky", 3)]
    assert reveal["targets"][0]["score"] == 0.0
    assert reveal["targets"][1]["score"] >= round(0.4 * ideal)
    assert reveal["targets"][2]["score"] >= round(0.8 * ideal)
    assert reveal["targets"][2]["score"] > reveal["targets"][1]["score"]
    assert reveal["targets"][2]["persona"] in (
        "kid_prodigy", "monkey_terminal", "day_trader", "redditor")
    assert reveal["stars"] == 0


def test_submit_rejects_incomplete_choices(auth_headers):
    response = client.post(
        "/v1/batches/1/submit",
        json={"choices": [{"card_no": 1, "choice": "long"}]},
        headers=auth_headers,
    )
    assert response.status_code == 400


def test_submit_rejects_unknown_batch(auth_headers):
    response = client.post(
        "/v1/batches/99/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert response.status_code == 404


def test_submit_rejects_invalid_choice_value(auth_headers):
    bad = {"choices": [{**c, "choice": "hold"} for c in GOLDEN_CHOICES["choices"]]}
    response = client.post("/v1/batches/1/submit", json=bad, headers=auth_headers)
    assert response.status_code == 422  # Pydantic Literal validation


def test_submit_records_session_and_decisions(auth_headers, fake_repo):
    """CP 2.3: submit is the source of game_sessions + decisions (05 §4.3)."""
    from backend.tests.conftest import TEST_USER_ID

    response = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert response.status_code == 200

    (session,) = fake_repo.sessions
    assert session["user_id"] == TEST_USER_ID
    assert session["batch_id"] == 1
    assert session["score"] == pytest.approx(-31.58, abs=0.1)
    assert session["hit_rate"] == 0.5
    assert [c.card_no for c in session["choices"]] == [1, 2, 3, 4, 5]
    assert session["choices"][2].response_ms == 4100
    # session_id i reveal kommer fra DB-innsettingen
    assert response.json()["session_id"] == 1


def test_submit_rejects_non_live_batch(auth_headers, fake_repo):
    fake_repo.status = "sealed"
    response = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert response.status_code == 409


def test_daily_serves_batch_metadata_from_repo(auth_headers):
    body = client.get("/v1/daily", headers=auth_headers).json()
    assert body["horizon_years"] == 5
    assert body["intro"]["market_sentiment"] == "grådig"
    assert body["is_daily"] is True


def test_daily_404_when_no_live_batch(auth_headers, fake_repo):
    fake_repo.status = "archived"
    response = client.get("/v1/daily", headers=auth_headers)
    assert response.status_code == 404
    assert response.json()["error"]["code"] == "NO_DAILY"


def test_stats_requires_auth():
    assert client.get("/v1/me/stats").status_code == 401


def test_stats_for_fresh_user(auth_headers):
    body = client.get("/v1/me/stats", headers=auth_headers).json()
    assert body == {
        "streak": 0,
        "rounds_played": 0,
        "daily_played_today": False,
        "today_score": None,
        "recent": [],
    }


def test_stats_reflect_a_played_round(auth_headers, fake_repo):
    """Hjemskjermens persistensbevis: spilt runde -> synlig i stats."""
    client.post("/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers)
    body = client.get("/v1/me/stats", headers=auth_headers).json()

    assert body["rounds_played"] == 1
    assert body["daily_played_today"] is True
    assert body["today_score"] == pytest.approx(-31.58, abs=0.1)
    assert body["streak"] == 1
    (recent,) = body["recent"]
    assert recent["session_id"] == 1
    assert recent["hit_rate"] == 0.5


def test_stats_only_count_own_sessions(auth_headers, fake_repo):
    """En annen brukers sesjon skal ikke lekke inn i mine stats."""
    from backend.schemas import ChoiceIn

    fake_repo.record_session(
        user_id="99999999-0000-0000-0000-000000000000",
        batch_id=1,
        mode="junior",
        score=100.0,
        bonus=0.0,
        hit_rate=1.0,
        choices=[ChoiceIn(card_no=n, choice="long") for n in range(1, 6)],
    )
    body = client.get("/v1/me/stats", headers=auth_headers).json()
    assert body["rounds_played"] == 0
    assert body["daily_played_today"] is False


# --- CP 4.2: ett forsøk per bruker per daily (02 §9, 05 §4.1/§4.3/§6) --------


def test_daily_not_played_has_no_reveal(auth_headers):
    body = client.get("/v1/daily", headers=auth_headers).json()
    assert body["already_played"] is False
    assert body["reveal"] is None


def test_second_submit_on_daily_is_409_with_same_reveal(auth_headers, fake_repo):
    """05 §4.3: «re-submit på en alt-submittet daily → 409 med samme reveal
    (ikke ny scoring)». Konvolutt per 05 §6 med code DAILY_ALREADY_PLAYED."""
    first = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert first.status_code == 200

    # Andre forsøk med ANDRE valg: skal ikke scores, bare avvises med fasiten.
    flipped = {"choices": [{**c, "choice": "cash"} for c in GOLDEN_CHOICES["choices"]]}
    second = client.post(
        "/v1/batches/1/submit", json=flipped, headers=auth_headers
    )
    assert second.status_code == 409
    error = second.json()["error"]
    assert error["code"] == "DAILY_ALREADY_PLAYED"
    assert error["message"]
    assert error["detail"] == first.json()
    # Ingen ny sesjon ble logget.
    assert len(fake_repo.sessions) == 1
    assert fake_repo.sessions[0]["is_daily"] is True


def test_submit_race_loser_gets_409_from_unique_index(auth_headers, fake_repo):
    """Atomisk vakt: om forhåndssjekken passerer men uq_session_daily avviser
    innsettingen (samtidig submit), svarer API-et fortsatt 409 + reveal."""
    first = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert first.status_code == 200

    # Skjul sesjonen for forhåndssjekken, men la record_session kollidere.
    real_lookup = fake_repo.get_user_session_for_batch
    calls = {"n": 0}

    def flaky_lookup(user_id, batch_id):
        calls["n"] += 1
        return None if calls["n"] == 1 else real_lookup(user_id, batch_id)

    fake_repo.get_user_session_for_batch = flaky_lookup
    second = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert second.status_code == 409
    assert second.json()["error"]["code"] == "DAILY_ALREADY_PLAYED"
    assert second.json()["error"]["detail"]["session_id"] == 1
    assert len(fake_repo.sessions) == 1


def test_daily_short_circuits_to_reveal_when_played(auth_headers):
    """05 §4.1: «Hvis brukeren alt har submittet i dag → returnér resultatet
    i stedet (felt already_played: true + reveal)»."""
    reveal = client.post(
        "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
    ).json()

    response = client.get("/v1/daily", headers=auth_headers)
    assert response.status_code == 200
    body = response.json()
    assert body["already_played"] is True
    assert body["batch_id"] == 1
    assert body["reveal"] == reveal
    assert body["reveal"]["cards"][0]["ticker"] == "CORX"


def test_daily_already_played_is_per_user(auth_headers, fake_repo):
    """En annen brukers sesjon skal ikke kortslutte min daily."""
    from backend.schemas import ChoiceIn

    fake_repo.record_session(
        user_id="99999999-0000-0000-0000-000000000000",
        batch_id=1,
        mode="junior",
        score=100.0,
        bonus=0.0,
        hit_rate=1.0,
        choices=[ChoiceIn(card_no=n, choice="long") for n in range(1, 6)],
        is_daily=True,
    )
    body = client.get("/v1/daily", headers=auth_headers).json()
    assert body["already_played"] is False
    assert body["reveal"] is None
    # ... og submit går fortsatt gjennom for meg.
    assert (
        client.post(
            "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
        ).status_code
        == 200
    )


# --- i18n (docs/i18n.md): lang=en default, lang=nb, English fallback -------


def test_daily_default_lang_is_en_label_fields_are_codes(auth_headers):
    body = client.get("/v1/daily", headers=auth_headers).json()
    card = body["cards"][0]["payload"]
    assert card["macro"]["rate_level"] in {"low", "neutral", "high", "unknown"}
    assert card["sector_coarse"] == "technology"  # fake card 1 is "Teknologi"


def test_daily_lang_en_falls_back_to_nb_narrative_when_english_missing(auth_headers):
    """No narrative_en in the fake fixture -> English request still gets the
    (non-empty) Norwegian narrative, never an empty string."""
    body = client.get("/v1/daily?lang=en", headers=auth_headers).json()
    card = body["cards"][0]["payload"]
    assert card["narrative"]
    assert "raskt i et marked" in card["narrative"]  # the nb text


def test_daily_lang_en_uses_english_narrative_when_present(auth_headers, fake_repo):
    fake_repo._cards[0]["payload"]["narrative_en"] = "The company is growing fast."
    body = client.get("/v1/daily?lang=en", headers=auth_headers).json()
    assert body["cards"][0]["payload"]["narrative"] == "The company is growing fast."


def test_daily_lang_nb_keeps_norwegian_narrative_even_if_english_present(
    auth_headers, fake_repo
):
    fake_repo._cards[0]["payload"]["narrative_en"] = "The company is growing fast."
    body = client.get("/v1/daily?lang=nb", headers=auth_headers).json()
    assert body["cards"][0]["payload"]["narrative"] != "The company is growing fast."
    assert "raskt i et marked" in body["cards"][0]["payload"]["narrative"]


def test_daily_lang_en_uses_english_intro_when_present(auth_headers, fake_repo):
    fake_repo._meta_kwargs["intro_en"] = {
        "market_sentiment": "greedy",
        "rate_picture": "low, falling rates",
        "note": "Enter a market marked by optimism and falling rates.",
    }
    body = client.get("/v1/daily?lang=en", headers=auth_headers).json()
    assert body["intro"]["market_sentiment"] == "greedy"


def test_daily_lang_unknown_defaults_to_en(auth_headers, fake_repo):
    fake_repo._meta_kwargs["intro_en"] = {"market_sentiment": "greedy"}
    body = client.get("/v1/daily?lang=fr", headers=auth_headers).json()
    assert body["intro"]["market_sentiment"] == "greedy"


def test_submit_lang_en_falls_back_to_nb_clue_when_english_missing(auth_headers):
    response = client.post(
        "/v1/batches/1/submit?lang=en", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert response.status_code == 200
    assert response.json()["cards"][0]["clue"]  # non-empty, nb fallback


def test_second_submit_409_detail_is_localized_too(auth_headers, fake_repo):
    first = client.post(
        "/v1/batches/1/submit?lang=en", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert first.status_code == 200
    second = client.post(
        "/v1/batches/1/submit?lang=en", json=GOLDEN_CHOICES, headers=auth_headers
    )
    assert second.status_code == 409
    assert second.json()["error"]["detail"] == first.json()


def test_practice_batch_allows_replay(auth_headers, fake_repo):
    """Ett-forsøk gjelder kun daily (02 §9: «Øvingsbatcher: fri replay»)."""
    fake_repo._meta_kwargs["is_daily"] = False
    for _ in range(2):
        response = client.post(
            "/v1/batches/1/submit", json=GOLDEN_CHOICES, headers=auth_headers
        )
        assert response.status_code == 200
    assert len(fake_repo.sessions) == 2
