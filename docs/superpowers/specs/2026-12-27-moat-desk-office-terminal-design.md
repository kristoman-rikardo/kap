# M.O.A.T.: case desk, career, office and terminal

2026-12-27. Built from Kristoffer's design direction the same day. He asked for the whole
path to be built without stops for approval, so open choices are decided here with a reason.

## Visual contract

1. Every piece of UI is a physical object on the desk or something on a CRT screen.
2. Matte paper, ink, forest green, wood. Hard offset shadows, never blurred ones.
3. No outcome colour, sound or hint before the choice is locked.
4. One thing moves at a time. The reveal is the only big moment.
5. Three typefaces: Newsreader (story), IBM Plex Mono (numbers), VT323 (terminal only).

## The round

Memo → five files → reveal → verdict.

- **Memo:** the market in two or three sentences, how long you hold, and the rule once.
- **File:** name and period blacked out; sector, size, the story, nine numbers in three
  groups, the climate. Tap a number for what it means. No definitions by default.
- **Choice:** three stamps, Buy / Sell / Cash. The choice can be taken back until the last
  file is stamped. API codes stay `long` / `short` / `cash`. "Sell" replaces "Underweight"
  (docs/reveal.md §5): the bet is that the stock does worse than the index.
- **Reveal:** file by file. Stamp, short wait, the ink lifts, years roll, result lands.
  Tap to go on; can be skipped.
- **Verdict:** score on a scale against the index, the Oracle and the lucky one; the chart;
  one line per company that opens to the full story. "M.O.A.T. achieved" is stamped at two
  stars, which no blind strategy can reach.

## Difficulty is measured on people-sized strategies

LLM players recognise companies, so they say little about humans. Each round is scored with
four rules of thumb a person can use (cheap, good business, growing, a mix). Their mean is
the round's **readability**. Rounds where every sensible rule loses badly are traps: they
teach that thinking does not pay. They are left out of the career and of new dailies.

## Career

Five levels. A level is a pool of rounds; easier rounds first. Stars open the next level.
A round is played once, because the reveal gives the answer. Among the rounds left, the
player gets the one with the fewest companies already seen from the same date.

## Office

Money comes from finished rounds and is computed by the server from logged sessions, never
sent by the client. Some items are decoration, three are tools:

- **Textbook:** pencil marks on the numbers that stand out for the sector.
- **Fax:** the typical numbers for the sector at that date.
- **Terminal:** five years of accounts, indexed so amounts cannot identify the company.

Tools use only what was public at the decision date. They never work in the daily case:
everyone must have the same information for shared results to mean anything.

## Left out on purpose

Knowledge-level picker (tap-for-meaning covers it), Manager mode, Kartoteket, real time,
push notifications, in-app purchases.
