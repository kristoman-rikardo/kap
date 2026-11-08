# Reveal: clue text, levels to beat, chart

Decided 2026-11-08 by Kristoffer after playing the first real daily on the simulator.

## 1. Clue text without the name

The reveal tile already shows "It was {name} ({ticker})" as its header, so the clue must not
start with "It was {name}" / "Det var {name}". `clue` is one standalone sentence that
describes the company: what it was and what it was known for. The name may appear later in
the sentence only where it carries information (a former or later name, a spin-off). Same
rule in both languages. Existing clues are rewritten once (chat handoff); `writer_b` and
`translator_en` in `backend/llm/prompts.py` follow the new rule for future runs.

Example: "It was The Goodyear Tire & Rubber Company, the tire maker from Akron, Ohio, known
for ..." becomes "The tire maker from Akron, Ohio, known for the blue and gold winged foot
and the Goodyear blimp."

## 2. Three levels to beat

Scores are in points (01 §3: ±100 per card, +25 perfect bonus). Each reveal carries three
targets; a star is earned for every target the player's score strictly exceeds.

| Stars | Key | Target score | Shown as |
|---|---|---|---|
| 1 | `index` | 0 (matching the market) | "The index" / "Indeksen" |
| 2 | `oracle` | `round(ORACLE_SHARE × ideal)`, ORACLE_SHARE = 0.40 | "The Oracle" / "Orakelet", a legendary value investor. No real person's name |
| 3 | `lucky` | `round(LUCKY_SHARE × ideal)`, LUCKY_SHARE = 0.80 | a persona who got lucky, rotating per batch |

`ideal` is the hindsight score (01 §8), always ≥ 0, so the targets scale with how much the
round could pay. Shares live in `ScoringConfig` and are tuned later against simulation data.

`lucky` persona = `LUCKY_PERSONAS[batch_id % 4]`, keys:
`kid_prodigy`, `monkey_terminal`, `day_trader`, `redditor`.

API (`Reveal`, both submit and the already-played branch):

```json
"targets": [
  {"key": "index",  "stars": 1, "score": 0.0,   "persona": null},
  {"key": "oracle", "stars": 2, "score": 128.0, "persona": null},
  {"key": "lucky",  "stars": 3, "score": 256.0, "persona": "redditor"}
],
"stars": 2
```

## 3. Chart: your path follows your picks

x axis: the horizon in years, split into five equal segments in card order (card 1 first).
y axis: value of 100 invested.

- **You:** in segment i the value compounds at `g_i = r_m + a_i`, where `a_i` is the card's
  alpha contribution for the player's choice (01 §3.1; cash gives `g = r_f`). So the line
  climbs on good picks and falls on bad ones. End value `100 · Π (1 + g_i)^(H/5)`.
- **Index:** `100 · (1 + r_m)^t`, as before.
- **Noise:** both lines get deterministic noise seeded by `session_id` (index: also seeded,
  separate stream), shaped as a bridge that is zero at every segment boundary, so the
  segment endpoints and the end values stay exact. Amplitude about 1.5 % of the value for the
  index and 2.5 % for you, about 12 samples per segment. Same session always draws the same
  chart.
- Segment boundaries get a faint marker; the end values in the legend are the exact end
  values above.
