"""Checkpoint (a): index_constituents is populated for every target date.
Env-gated on DB."""

from __future__ import annotations

import os

import pytest
from dotenv import load_dotenv

load_dotenv()
pytestmark = pytest.mark.skipif(
    not os.environ.get("SUPABASE_DB_URL"), reason="DB not configured"
)

from backend.config.targets import TARGETS  # noqa: E402
from backend.db import pool  # noqa: E402
from backend.pipeline.persist_universe import universe  # noqa: E402


def test_every_target_date_has_a_full_index():
    with pool().connection() as conn:
        sizes = {t.decision_date: len(universe(conn, t.decision_date)) for t in TARGETS}
    for d, n in sizes.items():
        assert 440 <= n <= 520, (d, n, sizes)
