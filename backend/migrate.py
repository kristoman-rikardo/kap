"""Apply supabase/migrations/*.sql in order, idempotently.

Tracks applied versions in `kap_migrations` (our own table; the hosted DB
was migrated by hand in July, so the Supabase CLI's schema_migrations is not
assumed). Versions older than 2026-10-15 are marked applied without running.

Run:  uv run python -m backend.migrate
"""

from __future__ import annotations

import pathlib

from backend.db import pool

MIGRATIONS = (
    pathlib.Path(__file__).resolve().parent.parent / "supabase" / "migrations"
)
ALREADY_LIVE_BEFORE = "20261015"


def apply_all(conn) -> list[str]:
    conn.execute(
        "create table if not exists kap_migrations ("
        "version text primary key, applied_at timestamptz default now())"
    )
    done = {r[0] for r in conn.execute("select version from kap_migrations")}
    applied: list[str] = []
    for path in sorted(MIGRATIONS.glob("*.sql")):
        version = path.name.split("_", 1)[0]
        if version in done:
            continue
        if version < ALREADY_LIVE_BEFORE:
            conn.execute(
                "insert into kap_migrations (version) values (%s)", (version,)
            )
            continue
        conn.execute(path.read_text())
        conn.execute("insert into kap_migrations (version) values (%s)", (version,))
        applied.append(path.name)
    conn.commit()
    return applied


if __name__ == "__main__":
    with pool().connection() as conn:
        print("applied:", apply_all(conn))
    pool().close()
