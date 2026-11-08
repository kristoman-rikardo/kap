"""docs/reveal.md §2: three levels to beat and the stars they give."""

from backend.scoring import LUCKY_PERSONAS, ScoringConfig, round_targets, stars_earned


def test_targets_scale_with_ideal():
    t = round_targets(320.0, batch_id=226)
    assert [(x.key, x.stars, x.score) for x in t] == [
        ("index", 1, 0.0), ("oracle", 2, 128.0), ("lucky", 3, 256.0)]
    assert t[0].persona is None and t[1].persona is None
    assert t[2].persona == LUCKY_PERSONAS[226 % 4]


def test_persona_rotates_over_batches():
    assert {round_targets(300.0, b)[2].persona for b in range(8)} == set(LUCKY_PERSONAS)


def test_negative_ideal_is_clamped():
    assert [x.score for x in round_targets(-5.0, 1)] == [0.0, 0.0, 0.0]


def test_shares_come_from_config():
    t = round_targets(100.0, 0, ScoringConfig(oracle_share=0.5, lucky_share=0.9))
    assert [x.score for x in t] == [0.0, 50.0, 90.0]


def test_stars_need_a_strict_win():
    t = round_targets(320.0, 0)
    assert stars_earned(-10.0, t) == 0
    assert stars_earned(0.0, t) == 0
    assert stars_earned(0.1, t) == 1
    assert stars_earned(128.0, t) == 1
    assert stars_earned(200.0, t) == 2
    assert stars_earned(300.0, t) == 3


def test_oracle_sits_above_the_best_blind_strategy():
    # A cash-heavy period: all-cash would score 180, more than 40 % of 320.
    t = round_targets(320.0, 0, blind_best=180.0)
    assert t[1].score == 181.0
    assert stars_earned(180.0, t) == 1
    assert t[2].score == 256.0


def test_lucky_stays_above_a_raised_oracle():
    t = round_targets(300.0, 0, blind_best=260.0)
    assert t[1].score == 261.0 and t[2].score == 262.0
