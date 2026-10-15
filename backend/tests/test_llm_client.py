"""LLMClient is exercised with a fake Anthropic client: cache, ledger, budget
stop and JSON parsing never touch the network."""

from __future__ import annotations

import json
from types import SimpleNamespace as NS

import pytest

from backend.llm.client import (
    BudgetExceeded, LLMClient, Request, batch_params, estimate_usd, parse_json_text, safe_id,
)

SCHEMA = {"type": "object", "properties": {"x": {"type": "string"}}, "required": ["x"]}


def _req(cid="a", user="hei"):
    return Request(custom_id=cid, system="sys", user=user, schema=SCHEMA, max_tokens=100)


class FakeBatches:
    def __init__(self, replies: dict[str, str], stop="end_turn"):
        self.replies, self.stop, self.created = replies, stop, []

    def create(self, requests):
        self.created.append(requests)
        return NS(id="b1", processing_status="in_progress")

    def retrieve(self, bid):
        return NS(id=bid, processing_status="ended", request_counts=NS(succeeded=len(self.replies)))

    def results(self, bid):
        for cid, text in self.replies.items():
            msg = NS(stop_reason=self.stop, content=[NS(type="text", text=text)],
                     usage=NS(input_tokens=1000, output_tokens=100))
            yield NS(custom_id=cid, result=NS(type="succeeded", message=msg))


def _fake(replies, stop="end_turn"):
    return NS(messages=NS(batches=FakeBatches(replies, stop)))


def test_safe_id_matches_api_pattern():
    import re
    sid = safe_id("na:123:2009-04-01:5:1")
    assert re.fullmatch(r"[a-zA-Z0-9_-]{1,64}", sid) and sid == "na_123_2009-04-01_5_1"
    assert len(safe_id("x" * 100)) <= 64


def test_run_maps_sanitized_ids_back(tmp_path):
    fake = _fake({"na_1_x": json.dumps({"x": "ok"})})
    c = LLMClient(cache_dir=tmp_path, budget_usd=10, client=fake, poll_seconds=0)
    assert c.run([_req("na:1:x")]) == {"na:1:x": {"x": "ok"}}


def test_batch_params_shape():
    p = batch_params(_req())
    assert p["custom_id"] == "a"
    assert p["params"]["output_config"]["format"]["type"] == "json_schema"
    assert p["params"]["output_config"]["effort"] == "medium"
    assert "thinking" not in p["params"]


def test_run_uses_cache_and_records_ledger(tmp_path):
    fake = _fake({"a": json.dumps({"x": "1"})})
    c = LLMClient(cache_dir=tmp_path, budget_usd=10, client=fake, poll_seconds=0)
    assert c.run([_req()]) == {"a": {"x": "1"}}
    assert len(fake.messages.batches.created) == 1
    assert abs(c.ledger_total() - (1000 * 5e-6 + 100 * 25e-6)) < 1e-9
    # Second run: served from cache, no new batch.
    assert c.run([_req()]) == {"a": {"x": "1"}}
    assert len(fake.messages.batches.created) == 1


def test_budget_stop_before_submit(tmp_path):
    fake = _fake({"a": "{}"})
    c = LLMClient(cache_dir=tmp_path, budget_usd=0.0001, client=fake, poll_seconds=0)
    with pytest.raises(BudgetExceeded):
        c.run([_req()])
    assert fake.messages.batches.created == []


def test_refusal_and_bad_json_are_errors_and_not_cached(tmp_path):
    fake = _fake({"a": "not json"})
    c = LLMClient(cache_dir=tmp_path, budget_usd=10, client=fake, poll_seconds=0)
    out = c.run([_req()])
    assert out["a"]["_error"] == "bad_json"
    assert c.cached(_req()) is None
    msg = NS(stop_reason="refusal", content=[])
    assert parse_json_text(msg) == {"_error": "refusal"}


def test_estimate_is_positive_and_scales():
    one, two = estimate_usd([_req()]), estimate_usd([_req("a"), _req("b")])
    assert 0 < one < two


def test_interrupted_batch_is_recovered_on_next_run(tmp_path, monkeypatch):
    """Run 1 submits and dies before fetching; run 2 recovers from pending."""
    fake = _fake({"a": json.dumps({"x": "1"})})
    c = LLMClient(cache_dir=tmp_path, budget_usd=10, client=fake, poll_seconds=0)
    # Simulate the crash: submission recorded in pending, results never fetched.
    from backend.llm.client import batch_params, safe_id
    fake.messages.batches.create([batch_params(_req())])
    c._write_pending({"b1": {safe_id("a"): _req().key()}})
    out = c.run([_req()])
    assert out == {"a": {"x": "1"}}
    assert len(fake.messages.batches.created) == 1  # no second submission
    assert c._pending() == {}


def test_retry_survives_transient_errors(monkeypatch):
    calls = {"n": 0}
    def flaky():
        calls["n"] += 1
        if calls["n"] < 3:
            raise ConnectionError("boom")
        return "ok"
    monkeypatch.setattr("backend.llm.client.time.sleep", lambda s: None)
    assert LLMClient._retry(flaky, attempts=5, wait=0) == "ok" and calls["n"] == 3
