import datetime as dt

from backend.pipeline.ranges import chunked_ranges, fetch_chunked


def test_chunked_ranges_cover_without_overlap():
    rs = chunked_ranges(dt.date(2020, 1, 1), dt.date(2020, 3, 15), 30)
    assert rs[0] == (dt.date(2020, 1, 1), dt.date(2020, 1, 30))
    assert rs[-1][1] == dt.date(2020, 3, 15)
    for (a1, b1), (a2, _) in zip(rs, rs[1:]):
        assert a2 == b1 + dt.timedelta(days=1)


def test_fetch_chunked_merges_and_dedupes():
    calls = []
    def fetch(a, b):
        calls.append((a, b))
        return [(a, 1.0), (b, 2.0)]
    out = fetch_chunked(fetch, dt.date(2020, 1, 1), dt.date(2020, 1, 20), 10)
    assert len(calls) == 2
    assert out == [(dt.date(2020, 1, 1), 1.0), (dt.date(2020, 1, 10), 2.0),
                   (dt.date(2020, 1, 11), 1.0), (dt.date(2020, 1, 20), 2.0)]
