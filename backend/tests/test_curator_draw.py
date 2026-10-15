import datetime as dt

import pytest

from backend.curator.draw import DrawError, batch_seed, draw_batch, partition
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
