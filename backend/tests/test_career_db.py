"""Career SQL against the hosted database: what a made-up test proves nothing about.
Makes one throwaway user and one throwaway live round, and removes both."""

import os
from concurrent.futures import ThreadPoolExecutor

import pytest

pytestmark = pytest.mark.skipif(
    not (os.environ.get("SUPABASE_DB_URL") and os.environ.get("SUPABASE_URL")),
    reason="hosted DB not configured",
)


@pytest.fixture
def user():
    from backend.db import pool
    from backend.tests.test_db_integration import anon_user

    uid, _ = anon_user()
    yield uid
    with pool().connection() as conn:
        conn.execute("delete from auth.users where id = %s", (uid,))


@pytest.fixture
def round_id():
    """A copy of a sealed level-1 round, live only while the test runs."""
    from backend.db import pool

    with pool().connection() as conn:
        src, bid = conn.execute(
            """with src as (select * from game_batches where level = 1 order by level_order limit 1),
               ins as (insert into game_batches (mode, decision_date, horizon_years, seed, status, level,
                         level_order, r_m_cum, r_m, r_f_cum, r_f, alpha_cash, intro)
                       select mode, decision_date, horizon_years, -1, 'live', 1, 999, r_m_cum, r_m,
                              r_f_cum, r_f, alpha_cash, intro from src returning id)
               select src.id, ins.id from src, ins"""
        ).fetchone()
        conn.execute(
            """insert into batch_cards (batch_id, card_no, company_id, public_payload, name, alpha, ret_cum,
                                        ret_ann, event, clue, result_explanation)
               select %s, card_no, company_id, public_payload, name, alpha, ret_cum, ret_ann, event, clue,
                      result_explanation from batch_cards where batch_id = %s""",
            (bid, src),
        )
        conn.execute(
            """insert into card_dossiers select %s, card_no, sector, marks, history
               from card_dossiers where batch_id = %s""",
            (bid, src),
        )
    yield bid
    with pool().connection() as conn:
        conn.execute("delete from game_sessions where batch_id = %s", (bid,))
        conn.execute("delete from game_batches where id = %s", (bid,))


def test_career_round_shop_and_certificates(user, round_id):
    from backend.career import ITEMS
    from backend.repo import AlreadyPlayed, PgRepo
    from backend.schemas import ChoiceIn

    repo = PgRepo()
    meta, cards = repo.next_level_round(user, 1)
    assert meta.level == 1 and len(cards) == 5
    d = repo.get_dossiers(round_id)
    assert sorted(d) == [1, 2, 3, 4, 5] and d[1]["history"][-1]["year"] == 0

    calls = [ChoiceIn(card_no=n, choice="long") for n in range(1, 6)]
    args = dict(user_id=user, batch_id=round_id, mode="junior", score=1, bonus=0, hit_rate=1.0,
                choices=calls, level=1, stars=2, money=250)
    repo.record_session(**args)
    with pytest.raises(AlreadyPlayed):
        repo.record_session(**args)
    played, total = repo.level_counts(user)[1]
    assert played == 1 and total >= 1
    assert repo.get_user_sessions(user)[0].money == 250
    assert all(r >= 1 for _, r in repo.best_buys(user))

    right, total = repo.call_record(user)["long"]
    assert total == 5 and 0 <= right <= 5
    assert repo.others(user, round_id, 1) == (0, 0)
    assert len(repo.get_cards(round_id)) == 5

    # 250 pays for one lamp and not for a plant after it. Four taps at the same moment must buy exactly one.
    with ThreadPoolExecutor(3) as ex:
        results = list(ex.map(lambda _: repo.buy_item(user, ITEMS["lamp"]), range(4)))
    assert results.count(None) == 1 and results.count("ALREADY_OWNED") == 3
    assert repo.get_items(user) == {"lamp": ITEMS["lamp"].price}
    assert repo.buy_item(user, ITEMS["plant"]) == "NOT_ENOUGH_MONEY"
