"""Batch client for Fable 5.1 with a content-addressed cache and a spend
ledger (design §4).

Every LLM call in the project goes through `LLMClient.run`: cached results
are served from `backend/.llm_cache/<key>.json`; the rest is submitted as
one Message Batch (50 % price), polled, and written to the cache. The
ledger (`spend_ledger.jsonl`) sums usage × batch list price and `run`
refuses to submit when the estimate would cross `KAP_LLM_BUDGET_USD`.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import logging
import os
import pathlib
import re
import time
from dataclasses import dataclass, field

logger = logging.getLogger("kap.llm")

MODEL = "claude-fable-5-1"
# Batch prices (half of $10 / $50 per MTok).
USD_PER_INPUT_TOKEN = 5.0 / 1e6
USD_PER_OUTPUT_TOKEN = 25.0 / 1e6
DEFAULT_BUDGET_USD = 185.0
CACHE_DIR = pathlib.Path(__file__).resolve().parent.parent / ".llm_cache"


class BudgetExceeded(Exception):
    pass


@dataclass(frozen=True)
class Request:
    custom_id: str
    system: str
    user: str
    schema: dict
    max_tokens: int = 800
    effort: str = "medium"
    tags: dict = field(default_factory=dict, compare=False, hash=False)

    def key(self, model: str = MODEL) -> str:
        blob = json.dumps(
            [model, self.system, self.user, self.schema, self.max_tokens, self.effort],
            sort_keys=True, ensure_ascii=False,
        )
        return hashlib.sha256(blob.encode()).hexdigest()


_SAFE = re.compile(r"[^a-zA-Z0-9_-]")


def safe_id(custom_id: str) -> str:
    """Batch custom_id must match ^[a-zA-Z0-9_-]{1,64}$; our ids use ':'.
    Collisions are impossible for our id grammar (':' only ever becomes '_')
    and the caller keeps the original id."""
    out = _SAFE.sub("_", custom_id)
    if len(out) > 64:
        out = out[:40] + "_" + hashlib.sha1(custom_id.encode()).hexdigest()[:20]
    return out


def batch_params(req: Request, model: str = MODEL) -> dict:
    """Exact Messages params shape (probed 2026-10-15): structured JSON via
    output_config.format, effort via output_config.effort, thinking omitted
    (always on for Fable 5.1)."""
    return {
        "custom_id": safe_id(req.custom_id),
        "params": {
            "model": model,
            "max_tokens": req.max_tokens,
            "output_config": {
                "effort": req.effort,
                "format": {"type": "json_schema", "schema": req.schema},
            },
            "system": req.system,
            "messages": [{"role": "user", "content": req.user}],
        },
    }


def parse_json_text(message) -> dict:
    """First text block -> dict. Refusals and truncations become `_error`."""
    if getattr(message, "stop_reason", None) == "refusal":
        return {"_error": "refusal"}
    text = next((b.text for b in message.content if getattr(b, "type", None) == "text"), None)
    if text is None:
        return {"_error": "no_text"}
    try:
        out = json.loads(text)
    except json.JSONDecodeError:
        return {"_error": "bad_json", "_text": text[:500]}
    if message.stop_reason == "max_tokens":
        out["_error"] = "max_tokens"
    return out


def estimate_usd(requests: list[Request]) -> float:
    """Upper-bound estimate: input chars / 4 as tokens, full max_tokens out."""
    inp = sum((len(r.system) + len(r.user) + len(json.dumps(r.schema))) / 4 for r in requests)
    out = sum(r.max_tokens for r in requests)
    return inp * USD_PER_INPUT_TOKEN + out * USD_PER_OUTPUT_TOKEN


class LLMClient:
    def __init__(self, cache_dir: pathlib.Path = CACHE_DIR, budget_usd: float | None = None,
                 model: str = MODEL, client=None, poll_seconds: float = 15.0):
        self.cache_dir = pathlib.Path(cache_dir)
        self.cache_dir.mkdir(parents=True, exist_ok=True)
        self.ledger_path = self.cache_dir / "spend_ledger.jsonl"
        self.budget_usd = budget_usd if budget_usd is not None else float(
            os.environ.get("KAP_LLM_BUDGET_USD", DEFAULT_BUDGET_USD)
        )
        self.model = model
        self._client = client
        self.poll_seconds = poll_seconds

    # --- cache / ledger ----------------------------------------------------
    def _cache_path(self, req: Request) -> pathlib.Path:
        return self.cache_dir / f"{req.key(self.model)}.json"

    def cached(self, req: Request) -> dict | None:
        p = self._cache_path(req)
        if p.exists():
            return json.loads(p.read_text())
        return None

    # --- pending batches (crash recovery) -----------------------------------
    @property
    def _pending_path(self) -> pathlib.Path:
        return self.cache_dir / "pending_batches.json"

    def _pending(self) -> dict:
        p = self._pending_path
        return json.loads(p.read_text()) if p.exists() else {}

    def _write_pending(self, data: dict) -> None:
        self._pending_path.write_text(json.dumps(data))

    def _recover(self, requests: list[Request]) -> int:
        """A run that died while polling leaves a submitted batch behind. If
        any of `requests` belongs to such a batch, fetch its results now and
        fill the cache. Returns the number of results recovered."""
        pending = self._pending()
        if not pending:
            return 0
        by_key = {r.key(self.model): r for r in requests}
        by_sid = {safe_id(r.custom_id): r for r in requests}
        recovered = 0
        for batch_id, mapping in list(pending.items()):
            # An empty mapping (written by hand after a crash) matches on
            # custom_id alone; custom_ids are deterministic in this project.
            if mapping and not any(k in by_key for k in mapping.values()):
                continue
            api = self._api()
            b = self._retry(lambda: api.messages.batches.retrieve(batch_id))
            if b.processing_status != "ended":
                continue
            for res in self._retry(lambda: list(api.messages.batches.results(batch_id))):
                key = mapping.get(res.custom_id)
                req = (by_key.get(key) if key else None) or by_sid.get(res.custom_id)
                if req is None or res.result.type != "succeeded":
                    continue
                msg = res.result.message
                self._record(req.custom_id, msg.usage)
                parsed = parse_json_text(msg)
                if "_error" not in parsed:
                    self._cache_path(req).write_text(json.dumps(parsed, ensure_ascii=False))
                    recovered += 1
            del pending[batch_id]
            self._write_pending(pending)
        if recovered:
            logger.info("recovered %d results from an interrupted batch", recovered)
        return recovered

    @staticmethod
    def _retry(fn, attempts: int = 12, wait: float = 30.0):
        """Transient API/network errors must not kill an hours-long run."""
        last = None
        for i in range(attempts):
            try:
                return fn()
            except Exception as e:  # noqa: BLE001
                last = e
                logger.warning("API-kall feilet (%s), forsøk %d/%d", e, i + 1, attempts)
                time.sleep(wait)
        raise last

    def ledger_total(self) -> float:
        if not self.ledger_path.exists():
            return 0.0
        return sum(json.loads(line)["usd"] for line in self.ledger_path.read_text().splitlines() if line)

    def _record(self, custom_id: str, usage) -> float:
        usd = usage.input_tokens * USD_PER_INPUT_TOKEN + usage.output_tokens * USD_PER_OUTPUT_TOKEN
        with self.ledger_path.open("a") as f:
            f.write(json.dumps({
                "ts": dt.datetime.now(dt.timezone.utc).isoformat(), "custom_id": custom_id,
                "input_tokens": usage.input_tokens, "output_tokens": usage.output_tokens,
                "usd": round(usd, 6),
            }) + "\n")
        return usd

    # --- API ---------------------------------------------------------------
    def _api(self):
        if self._client is None:
            import anthropic
            from dotenv import load_dotenv

            load_dotenv(pathlib.Path(__file__).resolve().parent.parent / ".env.anthropic")
            ws = os.environ.get("ANTHROPIC_WORKSPACE_ID")
            headers = {"anthropic-workspace-id": ws} if ws else {}
            self._client = anthropic.Anthropic(default_headers=headers)
        return self._client

    def run(self, requests: list[Request], label: str = "") -> dict[str, dict]:
        """custom_id -> parsed JSON. Cached first; the rest in one batch."""
        out: dict[str, dict] = {}
        todo: list[Request] = []
        seen: set[str] = set()
        self._recover(requests)
        for r in requests:
            if r.custom_id in seen:
                raise ValueError(f"duplisert custom_id: {r.custom_id}")
            seen.add(r.custom_id)
            hit = self.cached(r)
            if hit is not None:
                out[r.custom_id] = hit
            else:
                todo.append(r)
        if not todo:
            return out
        est = estimate_usd(todo)
        total = self.ledger_total()
        if total + est > self.budget_usd:
            raise BudgetExceeded(
                f"budsjett: brukt ${total:.2f} + estimat ${est:.2f} > ${self.budget_usd:.2f}"
            )
        logger.info("%s: %d cached, %d to submit (est. $%.2f, spent $%.2f)",
                    label or "batch", len(out), len(todo), est, total)
        api = self._api()
        by_id = {safe_id(r.custom_id): r for r in todo}
        if len(by_id) != len(todo):
            raise ValueError("custom_id-kollisjon etter sanering")
        batch = self._retry(lambda: api.messages.batches.create(
            requests=[batch_params(r, self.model) for r in todo]))
        pending = self._pending()
        pending[batch.id] = {sid: r.key(self.model) for sid, r in by_id.items()}
        self._write_pending(pending)
        started = time.time()
        while True:
            b = self._retry(lambda: api.messages.batches.retrieve(batch.id))
            if b.processing_status == "ended":
                break
            time.sleep(self.poll_seconds)
        logger.info("%s: batch %s ended after %.0fs: %s", label or "batch", batch.id,
                    time.time() - started, b.request_counts)
        spent = 0.0
        for res in self._retry(lambda: list(api.messages.batches.results(batch.id))):
            req = by_id.get(res.custom_id)
            if req is None:
                continue
            if res.result.type != "succeeded":
                err = getattr(res.result, "error", None)
                logger.warning("%s failed: %s %s", req.custom_id, res.result.type, err)
                out[req.custom_id] = {"_error": res.result.type}
                continue
            msg = res.result.message
            spent += self._record(req.custom_id, msg.usage)
            parsed = parse_json_text(msg)
            if "_error" not in parsed:
                self._cache_path(req).write_text(json.dumps(parsed, ensure_ascii=False))
            out[req.custom_id] = parsed
        pending = self._pending()
        pending.pop(batch.id, None)
        self._write_pending(pending)
        logger.info("%s: spent $%.2f this batch, $%.2f total", label or "batch", spent, self.ledger_total())
        return out
