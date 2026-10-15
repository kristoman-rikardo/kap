"""Postgres connection pool (CP 2.3).

FastAPI is the service role (05 §2): it connects as the table owner via the
Supabase session pooler (IPv4; the direct host is IPv6-only) and therefore
bypasses RLS — which is exactly why *all* anonymization/stripping logic lives
in the API layer, never in the client.
"""

from __future__ import annotations

import os
from functools import lru_cache

from dotenv import load_dotenv
from psycopg_pool import ConnectionPool

load_dotenv()


@lru_cache
def pool() -> ConnectionPool:
    url = os.environ.get("SUPABASE_DB_URL")
    if not url:
        raise RuntimeError("SUPABASE_DB_URL mangler (sett den i .env)")
    # TCP keepalives: a connection the pooler drops while we wait on FMP must
    # fail fast instead of blocking forever in poll() (seen 2026-10-15).
    kwargs: dict = {
        "keepalives": 1, "keepalives_idle": 10,
        "keepalives_interval": 5, "keepalives_count": 3,
        "connect_timeout": 20,
    }
    port = os.environ.get("KAP_DB_PORT")
    if port:
        # KAP_DB_PORT=6543 selects the transaction pooler (PgBouncer
        # transaction mode) when the session pooler on 5432 is unreachable;
        # it does not support server-side prepared statements.
        url = url.replace(":5432/", f":{port}/")
        if port == "6543":
            kwargs["prepare_threshold"] = None
    # Liten pool: dev + hobby-trafikk; pooleren har egne tak.
    return ConnectionPool(
        url, min_size=0, max_size=4, open=True, kwargs=kwargs,
        check=ConnectionPool.check_connection,
    )
