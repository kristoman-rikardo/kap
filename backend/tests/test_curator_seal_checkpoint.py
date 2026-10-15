"""Plan 2 checkpoint (env-gated DB): a draft from real data satisfies the
floor and sector cap, and sealing it (narratives allowed missing) produces
five anonymized payloads with no name or ticker. Cleans up after itself."""

from __future__ import annotations

import datetime as dt
import os

import pytest
from dotenv import load_dotenv

load_dotenv()
pytestmark = pytest.mark.skipif(
    not os.environ.get("SUPABASE_DB_URL"), reason="DB not configured"
)

from backend.config.targets import target_for  # noqa: E402
from backend.curator.draw import draw_batch  # noqa: E402
from backend.curator.seal import seal_batch  # noqa: E402
from backend.curator.universe import qualified  # noqa: E402
from backend.db import pool  # noqa: E402
from backend.schemas import CardPayload  # noqa: E402

TEST_SEED = 99_999_999  # never collides with batch_seed(date, k<20)


def test_draft_and_seal_roundtrip():
    target = target_for(dt.date(2016, 4, 1))
    with pool().connection() as conn:
        cands, reasons = qualified(conn, target)
        if len(cands) < 10:
            pytest.skip(f"ingest not far enough: {reasons}")
        cards = draw_batch(cands, TEST_SEED)
        assert any(c.alpha_ann >= 0.10 for c in cards) and any(c.alpha_ann <= -0.10 for c in cards)
        sectors = [c.sector for c in cards]
        assert max(sectors.count(s) for s in sectors) <= 2
        from psycopg.types.json import Jsonb
        bid = conn.execute(
            """insert into game_batches (mode, decision_date, horizon_years, seed, status,
                 curator_version, curator_params)
               values ('junior', %s, %s, %s, 'draft', 'test', %s) returning id""",
            (target.decision_date, target.horizon_years, TEST_SEED,
             Jsonb({"cards": [{"company_id": c.company_id} for c in cards]})),
        ).fetchone()[0]
        conn.commit()
        try:
            seal_batch(conn, bid, allow_missing_narratives=True,
                       cands_by_id={c.company_id: c for c in cands})
            conn.commit()
            rows = conn.execute(
                "select public_payload, name, event from batch_cards where batch_id=%s order by card_no",
                (bid,),
            ).fetchall()
            assert len(rows) == 5
            for payload, name, event in rows:
                CardPayload.model_validate(payload)  # schema-valid
                text = str(payload).lower()
                first = name.lower().split()[0]
                assert first not in text, (name, text)
                assert event in ("none", "acquired", "delisted")
            meta = conn.execute(
                "select status, r_m, alpha_cash, difficulty, intro from game_batches where id=%s", (bid,)
            ).fetchone()
            assert meta[0] == "sealed" and meta[1] is not None and meta[3] is not None
            assert set(meta[4]) == {"market_sentiment", "rate_picture", "note"}
        finally:
            conn.execute("delete from game_batches where id=%s", (bid,))
            conn.commit()
