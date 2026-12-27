"""Career, office and tools: the rules, and the whole API flow on made-up rounds."""

import datetime as dt

import pytest
from fastapi.testclient import TestClient

from backend.career import ITEMS, SHOP, STARS_TO_NEXT, pick_round, progress, round_money, why_not_buy
from backend.curator.career_rounds import MAX_PER_DATE, assign_levels, history, marks, sector_medians
from backend.curator.readability import metrics, misleading, readability
from backend.devserver import LocalRepo
from backend.main import app
from backend.repo import get_repo

PAYLOAD = {
    "macro": {"rate_level": "lav", "rate_direction": "flat", "inflation_band": "lav",
              "gdp_band": "sunn", "sector_sentiment": "nøytral"},
    "fundamentals": {"pe": 12.0, "ps": 0.8, "debt_to_equity": 0.4, "gross_margin": 0.5,
                     "operating_margin": 0.2, "net_margin": 0.12, "roic": 0.2},
    "growth": {"rev_cagr_3y": 0.12, "eps_cagr_3y": 0.15},
    "cap": "mid", "sector_coarse": "Industri", "narrative": "n",
}


def make_round(i, level, date="2003-04-01", companies=None, rets=(3.0, -0.6, 1.5, -0.3, 1.2), daily=False):
    companies = companies or [i * 10 + n for n in range(5)]
    return {
        "id": i, "mode": "junior", "decision_date": date, "horizon_years": 5, "is_daily": daily,
        "daily_date": dt.date.today().isoformat() if daily else None, "r_m_cum": 0.5, "r_f_cum": 0.1,
        "intro": {"market_sentiment": "a", "rate_picture": "b", "note": "c"}, "intro_en": None,
        "level": None if daily else level, "level_order": i,
        "cards": [
            {"card_no": n + 1, "company_id": companies[n], "ticker": f"T{n}", "name": f"Co{companies[n]}",
             "ret_cum": rets[n], "clue": "c", "clue_en": None, "result_explanation": "s",
             "result_explanation_en": None, "event": "none", "public_payload": PAYLOAD,
             "dossier": {"sector": {"pe": 20.0}, "marks": [{"metric": "pe", "level": "low"}],
                         "history": [{"year": 0, "sales": 100.0}]}}
            for n in range(5)
        ],
    }


@pytest.fixture
def world():
    repo = LocalRepo([make_round(100, None, daily=True)] + [make_round(i, 1) for i in range(1, 6)]
                     + [make_round(i, 2) for i in range(11, 14)])
    app.dependency_overrides[get_repo] = lambda: repo
    yield repo, TestClient(app)


GOOD = ["long", "short", "long", "short", "long"]


def play(client, headers, level=1, calls=GOOD):
    r = client.get(f"/v1/levels/{level}/next", headers=headers)
    assert r.status_code == 200, r.text
    batch = r.json()
    body = {"choices": [{"card_no": i + 1, "choice": c} for i, c in enumerate(calls)]}
    return batch, client.post(f"/v1/batches/{batch['batch_id']}/submit", json=body, headers=headers)


# --- rules -------------------------------------------------------------------


def test_a_finished_round_always_pays_and_a_bad_score_never_costs():
    assert round_money(-300, 0) == 50
    assert round_money(120, 1) == 50 + 120 + 75


def test_levels_open_in_order_and_daily_stars_do_not_count():
    assert progress([], []).level == 1
    assert progress([(None, 3, 0)] * 9, []).level == 1
    assert progress([(1, 3, 0), (1, 1, 0)], []).level == 2
    assert progress([(2, 3, 0)] * 5, []).level == 1  # level 1 still closed


def test_money_is_earned_minus_spent():
    p = progress([(1, 1, 300), (None, 2, 400)], [200])
    assert p.money == 500


def test_shop_codes():
    p = progress([(1, 0, 700)], [])
    assert why_not_buy(None, p, []) == "UNKNOWN_ITEM"
    assert why_not_buy(ITEMS["lamp"], p, ["lamp"]) == "ALREADY_OWNED"
    assert why_not_buy(ITEMS["terminal"], p, []) == "LEVEL_TOO_LOW"
    assert why_not_buy(ITEMS["textbook"], progress([(1, 0, ITEMS["textbook"].price - 1)], []), []) == "NOT_ENOUGH_MONEY"
    assert why_not_buy(ITEMS["textbook"], p, []) is None


def test_every_tool_comes_no_later_than_the_level_that_needs_it():
    assert {i.key: i.min_level for i in SHOP if i.tool} == {"textbook": 1, "fax": 2, "terminal": 3}


def test_pick_round_avoids_known_answers_worn_periods_and_old_friends():
    a = {"id": 1, "order": 0, "date": "2003", "companies": [1, 2]}
    b = {"id": 2, "order": 1, "date": "2003", "companies": [3, 4]}
    c = {"id": 3, "order": 2, "date": "2009", "companies": [1, 2]}
    d = {"id": 4, "order": 3, "date": "2009", "companies": [5, 6]}
    assert pick_round([a, b, c, d], set(), {})["id"] == 1  # the easiest first
    assert pick_round([a, b, c], {("2003", 1)}, {"2003": 1})["id"] == 3  # period worn: 2009, one friend
    assert pick_round([a, b, c, d], {("2003", 1)}, {"2003": 1})["id"] == 4  # better still: nobody known
    assert pick_round([a, b], {("2003", 1)}, {"2003": 3})["id"] == 2  # never the known answer
    assert pick_round([], set(), {}) is None


# --- difficulty ----------------------------------------------------------------


def test_readability_rewards_rounds_where_sense_pays():
    good = metrics(PAYLOAD)
    bad = {**good, "pe": None, "ps": 9.0, "debt": 4.0, "operating": -0.1, "roic": -0.1, "revenue": 0.0, "eps": None}
    cards = [good, good, bad, bad, bad]
    fair = readability(cards, [3, 3, -0.5, -0.5, -0.5], 0.5, 0.1, 5)
    trap = readability(cards, [-0.5, -0.5, 3, 3, 3], 0.5, 0.1, 5)
    assert fair > 200 and trap < -200
    assert misleading(cards, [0.2, 0.2, -0.2, -0.2, -0.2]) == 0
    assert misleading(cards, [-0.2, 0.2, 0.2, -0.2, 0.01]) == 2  # a near tie misleads nobody


def test_levels_get_harder_leave_traps_out_and_mix_periods():
    rounds = [{"id": i, "date": i % 4, "readability": 200 - 2 * i, "misleading": 3 if i == 5 else 0} for i in range(150)]
    lv = assign_levels(rounds)
    read = {r["id"]: r["readability"] for r in rounds}
    assert all(read[i] >= -20 for i in lv) and 5 not in lv
    mean = [sum(read[i] for i, (x, _) in lv.items() if x == k) / sum(1 for x, _ in lv.values() if x == k) for k in range(1, 6)]
    assert mean == sorted(mean, reverse=True)
    for k in range(1, 6):
        dates = [i % 4 for i, (x, _) in lv.items() if x == k]
        assert max(dates.count(d) for d in set(dates)) <= MAX_PER_DATE


# --- tools ---------------------------------------------------------------------


def test_marks_point_at_what_stands_out_and_stop_at_three():
    sector = {"pe": 20.0, "ps": 1.0, "debt": 0.5, "gross": 0.3, "operating": 0.1, "roic": 0.1}
    card = {"pe": None, "ps": 5.0, "debt": 3.0, "gross": 0.31, "operating": 0.3, "roic": 0.3}
    m = marks(card, sector)
    assert len(m) == 3
    assert {"metric": "gross", "level": "high"} not in m
    assert {"metric": "pe", "level": "loss"} in m
    assert marks({"debt": 0.3}, {"debt": 0.02}) == []  # harmless debt in a debt-free sector
    assert marks({"pe": 61.0}, {"pe": 45.0}) == [{"metric": "pe", "level": "high"}]


def test_valuation_uses_what_a_share_cost_and_broken_accounts_are_out():
    from backend.curator.universe import accounts_broken, market_value_at

    assert market_value_at(10e9, 0.8) == 8e9

    def y(year, sales=100.0, **kw):
        return {"period_date": dt.date(year, 12, 31), "revenue": sales, "eps": 2.0,
                "shares_out_dil": 10.0, "net_income": 20.0} | kw
    assert accounts_broken(y(2011), [y(2010), y(2009), y(2008)]) is None
    assert accounts_broken(y(2011), [y(2009), y(2008), y(2007)]) == "year_missing"
    assert accounts_broken(y(2011, 922.0), [y(2010, 182.0), y(2009), y(2008)]) == "sales_jump"
    assert accounts_broken(y(2011, net_income=60.0), [y(2010), y(2009), y(2008)]) == "per_share_mismatch"


def test_medians_need_enough_peers():
    p = metrics(PAYLOAD)
    assert sector_medians([p] * 3) == {}
    assert sector_medians([p] * 6)["pe"] == 12.0


def test_history_shows_shape_never_size():
    def fy(rev, nm):
        return {"revenue": rev, "gross_margin": 0.4, "operating_margin": 0.2, "net_margin": nm,
                "debt_to_equity": 1.234, "roic": 0.1}
    h = history(fy(3e9, 0.1), [fy(2e9, 0.05), fy(1e9, -0.1)])
    assert [y["year"] for y in h] == [-2, -1, 0]
    assert [y["sales"] for y in h] == [100, 200, 300]
    assert [y["net"] for y in h] == [-10, 10, 30]
    small = history(fy(3e6, 0.1), [fy(2e6, 0.05), fy(1e6, -0.1)])
    assert small == h


# --- the API -------------------------------------------------------------------


def test_new_player_starts_on_level_one_with_nothing(world, auth_headers):
    _, client = world
    c = client.get("/v1/career", headers=auth_headers).json()
    assert (c["level"], c["money"], c["certificates"]) == (1, 0, [])
    assert [x["open"] for x in c["levels"]] == [True, False, False, False, False]
    assert not any(i["owned"] for i in c["shop"])


def test_stars_open_the_next_level(world, auth_headers):
    _, client = world
    assert client.get("/v1/levels/2/next", headers=auth_headers).json()["error"]["code"] == "LEVEL_LOCKED"
    _, r = play(client, auth_headers)
    assert r.json()["stars"] == 3 and r.json()["level"] == 1
    assert client.get("/v1/career", headers=auth_headers).json()["level"] == 1
    play(client, auth_headers)
    c = client.get("/v1/career", headers=auth_headers).json()
    assert c["level"] == 2 and c["levels"][0]["stars"] >= STARS_TO_NEXT[1]
    assert client.get("/v1/levels/2/next", headers=auth_headers).status_code == 200


def test_a_locked_round_cannot_be_submitted(world, auth_headers):
    _, client = world
    body = {"choices": [{"card_no": i, "choice": "cash"} for i in range(1, 6)]}
    r = client.post("/v1/batches/11/submit", json=body, headers=auth_headers)
    assert r.status_code == 403


def test_a_career_round_counts_once(world, auth_headers):
    _, client = world
    batch, first = play(client, auth_headers)
    body = {"choices": [{"card_no": i, "choice": "cash"} for i in range(1, 6)]}
    again = client.post(f"/v1/batches/{batch['batch_id']}/submit", json=body, headers=auth_headers)
    assert again.status_code == 409
    assert again.json()["error"]["detail"]["score"] == first.json()["score"]
    assert client.get("/v1/career", headers=auth_headers).json()["money"] == first.json()["money"]


def test_an_empty_level_says_so(world, auth_headers):
    _, client = world
    for _ in range(5):
        play(client, auth_headers)
    r = client.get("/v1/levels/1/next", headers=auth_headers)
    assert (r.status_code, r.json()["error"]["code"]) == (404, "LEVEL_EMPTY")


def test_buying_takes_the_money_once(world, auth_headers):
    _, client = world
    assert client.post("/v1/office/buy", json={"item": "lamp"}, headers=auth_headers).status_code == 409
    _, r = play(client, auth_headers)
    c = client.post("/v1/office/buy", json={"item": "lamp"}, headers=auth_headers).json()
    assert c["money"] == r.json()["money"] - ITEMS["lamp"].price
    again = client.post("/v1/office/buy", json={"item": "lamp"}, headers=auth_headers)
    assert again.json()["error"]["code"] == "ALREADY_OWNED"
    assert client.post("/v1/office/buy", json={"item": "yacht"}, headers=auth_headers).status_code == 404


def test_tools_show_only_what_you_own_and_never_in_the_daily(world, auth_headers):
    repo, client = world
    assert client.get("/v1/levels/1/next", headers=auth_headers).json()["tools"] == []
    from backend.tests.conftest import TEST_USER_ID

    repo.items[TEST_USER_ID] = {"fax": 0}
    tools = client.get("/v1/levels/1/next", headers=auth_headers).json()["tools"]
    assert tools[0]["sector"] == {"pe": 20.0}
    assert tools[0]["marks"] is None and tools[0]["history"] is None
    assert client.get("/v1/daily", headers=auth_headers).json()["tools"] == []


def test_the_round_leaks_no_answer_or_period(world, auth_headers):
    _, client = world
    text = client.get("/v1/levels/1/next", headers=auth_headers).text
    for secret in ("2003", "Co10", "ret_cum", "decision_date"):
        assert secret not in text


def test_certificates_are_the_best_buys(world, auth_headers):
    _, client = world
    batch, _ = play(client, auth_headers)
    certs = client.get("/v1/career", headers=auth_headers).json()["certificates"]
    assert [c["ret"] for c in certs] == [3.0, 1.5, 1.2]


def test_a_daily_case_is_drawn_fair():
    import random

    from backend.curator.draw import DrawError, draw_batch
    from backend.curator.readability import fair, rule_scores, candidate_metrics
    from backend.curator.universe import Candidate

    rng = random.Random(1)
    cands = [
        Candidate(company_id=i, ticker=str(i), name=str(i), sector=f"s{i % 9}", sector_coarse="x",
                  alpha_ann=rng.uniform(-0.3, 0.3), ret_cum=0, ret_ann=0, event="none", price_t0=10,
                  mktcap_t0=1, cap_band=("mid", "large")[i % 2],
                  fy={"eps": rng.uniform(0.1, 2), "revenue": 100.0, "shares_out_dil": 10,
                      "debt_to_equity": rng.uniform(0, 3), "gross_margin": 0.4,
                      "operating_margin": rng.uniform(0, 0.3), "net_margin": 0.05, "roic": rng.uniform(0, 0.3)},
                  prior_fy=[{"revenue": 90.0, "eps": 1.0}] * 3)
        for i in range(80)
    ]
    for seed in range(12):
        cards = draw_batch(cands, seed, accept=fair(-0.05))
        s = rule_scores([candidate_metrics(c) for c in cards], [c.alpha_ann for c in cards], -0.05)
        assert sum(s) / len(s) >= 0
        assert cards == draw_batch(cands, seed, accept=fair(-0.05))
    with pytest.raises(DrawError):
        draw_batch(cands, 1, accept=lambda _: False)


def submit_as(client, name, batch_id, calls):
    import time

    import jwt

    from backend.tests.conftest import KEY

    now = int(time.time())
    token = jwt.encode({"sub": name, "aud": "authenticated", "iat": now, "exp": now + 600}, KEY, algorithm="ES256")
    body = {"choices": [{"card_no": i + 1, "choice": c} for i, c in enumerate(calls)]}
    return client.post(f"/v1/batches/{batch_id}/submit", json=body, headers={"Authorization": f"Bearer {token}"})


def test_the_daily_compares_you_with_the_others_once_there_are_enough(world, auth_headers):
    _, client = world
    bad = ["short", "long", "short", "long", "short"]
    for i in range(4):
        assert submit_as(client, f"p{i}", 100, bad).json()["others"] is None
    submit_as(client, "p4", 100, GOOD)
    mine = submit_as(client, "me", 100, ["long", "short", "long", "short", "cash"]).json()
    assert mine["others"] == {"players": 5, "beaten": 0.8}
    assert play(client, auth_headers)[1].json()["others"] is None  # never in the career


def test_a_finished_round_can_be_opened_again_and_an_unplayed_one_cannot(world, auth_headers):
    _, client = world
    assert client.get("/v1/batches/1/result", headers=auth_headers).status_code == 404
    batch, first = play(client, auth_headers)
    again = client.get(f"/v1/batches/{batch['batch_id']}/result", headers=auth_headers).json()
    assert again["already_played"] and len(again["cards"]) == 5
    assert again["reveal"]["score"] == first.json()["score"]
    recent = client.get("/v1/me/stats", headers=auth_headers).json()["recent"]
    assert recent[0]["batch_id"] == batch["batch_id"]


def test_the_record_counts_the_right_side_of_the_index(world, auth_headers):
    _, client = world
    play(client, auth_headers, calls=["long", "long", "short", "short", "cash"])
    calls = {c["choice"]: (c["right"], c["total"]) for c in client.get("/v1/career", headers=auth_headers).json()["calls"]}
    assert calls == {"long": (1, 2), "short": (1, 2)}
