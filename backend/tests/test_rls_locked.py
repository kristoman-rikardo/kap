"""Every public table must have row level security on (02 §10). Found 2026-12-27:
the October tables, answers included, were readable and writable with the public key."""

import os

import pytest

pytestmark = pytest.mark.skipif(
    not os.environ.get("SUPABASE_DB_URL"), reason="needs the hosted database"
)


def test_every_public_table_has_rls():
    from backend.db import pool

    with pool().connection() as conn:
        rows = conn.execute(
            """select relname from pg_class
               where relnamespace = 'public'::regnamespace and relkind = 'r'
                 and not relrowsecurity"""
        ).fetchall()
    assert rows == []


def test_clients_cannot_write_sessions():
    from backend.db import pool

    with pool().connection() as conn:
        rows = conn.execute(
            """select tablename, cmd from pg_policies where schemaname = 'public'
               and tablename in ('game_sessions', 'decisions') and cmd <> 'SELECT'"""
        ).fetchall()
    assert rows == []
