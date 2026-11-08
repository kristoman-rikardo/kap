import datetime as dt

import pytest

from backend.curator.draw import DrawError, batch_seed, draw_batch, partition, replacement_for
from backend.curator.universe import Candidate


def _c(i, alpha, sector="Industrials", cap="mid"):
    return Candidate(
        company_id=i, ticker=f"T{i}", name=f"Co {i}", sector=sector, sector_coarse="Industri",
        alpha_ann=alpha, ret_cum=0.1, ret_ann=0.02, event="none", price_t0=10.0,
        mktcap_t0=5e9, cap_band=cap, fy={}, prior_fy=[],
    )


def _universe():
    sectors = ["Industrials", "Technology", "Healthcare", "Energy", "Financial Services", "Utilities"]
    caps = ["small", "mid", "large"]
    out = []
    for i in range(60):
        alpha = (i % 7 - 3) * 0.08  # -0.24 .. +0.24
        out.append(_c(i, alpha, sectors[i % 6], caps[i % 3]))
    return out


def test_partition():
    W, L, R = partition(_universe())
    assert all(c.alpha_ann >= 0.10 for c in W) and all(c.alpha_ann <= -0.10 for c in L)
    assert len(W) + len(L) + len(R) == 60


def test_draw_is_deterministic_and_satisfies_floor_and_constraints():
    u = _universe()
    a = draw_batch(u, batch_seed(dt.date(2009, 4, 1), 3))
    b = draw_batch(u, batch_seed(dt.date(2009, 4, 1), 3))
    assert [c.company_id for c in a] == [c.company_id for c in b]
    assert len(a) == 5 and len({c.company_id for c in a}) == 5
    assert any(c.alpha_ann >= 0.10 for c in a) and any(c.alpha_ann <= -0.10 for c in a)
    sectors = [c.sector for c in a]
    assert max(sectors.count(s) for s in sectors) <= 2
    assert len({c.cap_band for c in a}) >= 2
    other = draw_batch(u, batch_seed(dt.date(2009, 4, 1), 4))
    assert [c.company_id for c in other] != [c.company_id for c in a]


def test_draw_relaxes_cap_before_failing():
    u = [_c(i, (i % 3 - 1) * 0.2, sector=f"S{i}", cap="mid") for i in range(12)]  # one cap band only
    cards = draw_batch(u, 42)
    assert len(cards) == 5


def test_draw_errors_without_floor():
    u = [_c(i, 0.2, sector=f"S{i}") for i in range(10)]  # no losers
    with pytest.raises(DrawError):
        draw_batch(u, 1)


def test_replacement_keeps_partition_and_sector_cap():
    cards = [_c(1, 0.2, "Technology"), _c(2, -0.2, "Energy"), _c(3, 0.0, "Technology"), _c(4, 0.0, "Healthcare"), _c(5, 0.0, "Utilities")]
    pool = [_c(10, 0.3, "Technology"), _c(11, 0.25, "Industrials"), _c(12, -0.3, "Energy"), _c(13, 0.01, "Energy")]
    # Replace the winner (card 1): must be a winner; Technology already has card 3 (<2) so both 10/11 allowed.
    r = replacement_for(cards[0], cards, pool, seed=7)
    assert r.company_id in (10, 11) and replacement_for(cards[0], cards, pool, seed=7).company_id == r.company_id
    # Replace card 4 (rest): only 13 is 'rest' in the pool.
    assert replacement_for(cards[3], cards, pool, seed=7).company_id == 13
    # Loser with nothing left in the pool -> None.
    assert replacement_for(cards[1], cards, [_c(20, 0.4, "Energy")], seed=1) is None


# --- balance (docs/reveal.md §4) -------------------------------------------

from backend.curator.draw import balanced, blind_scores, long_all_up  # noqa: E402
from backend.scoring import DEFAULT_CONFIG  # noqa: E402


def _skewed_universe():
    """Most stocks beat the index, as in the survivorship-biased early years."""
    sectors = ["Industrials", "Technology", "Healthcare", "Energy", "Financial Services", "Utilities"]
    caps = ["small", "mid", "large"]
    alphas = [0.25, 0.18, 0.12, 0.08, 0.05, 0.03, -0.02, -0.12]
    return [_c(i, alphas[i % len(alphas)], sectors[i % 6], caps[i % 3]) for i in range(80)]


def test_blind_scores_match_scoring_rules():
    long_all, short_all, ideal = blind_scores([0.1, 0.1, 0.1, 0.1, 0.1])
    assert long_all > 0 and short_all < 0
    assert ideal == pytest.approx(long_all)  # all winners: long-all is the hindsight round
    assert long_all == pytest.approx(5 * 100 * __import__("math").tanh(0.1 / 0.15) + 25)


def test_every_draw_keeps_blind_strategies_below_the_oracle():
    u = _skewed_universe()
    for k in range(60):
        cards = draw_batch(u, batch_seed(dt.date(2001, 4, 2), k))
        long_all, short_all, ideal = blind_scores([c.alpha_ann for c in cards])
        oracle = DEFAULT_CONFIG.oracle_share * ideal
        assert long_all < oracle and short_all < oracle


def test_long_all_beats_the_index_in_about_half_the_draws():
    u = _skewed_universe()
    ups = 0
    n = 200
    for k in range(n):
        cards = draw_batch(u, batch_seed(dt.date(2009, 4, 1), k))
        ups += blind_scores([c.alpha_ann for c in cards])[0] > 0
    assert 0.35 < ups / n < 0.65


def test_draw_follows_the_seeded_coin():
    u = _universe()
    for k in range(30):
        seed = batch_seed(dt.date(2016, 4, 1), k)
        cards = draw_batch(u, seed)
        assert balanced(cards, long_all_up(seed))
