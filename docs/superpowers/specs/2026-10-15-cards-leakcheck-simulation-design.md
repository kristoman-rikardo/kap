# Ekte kort, leak-sjekk og simulerte spillere (design)

Godkjent av Kristoffer 2026-10-15. Grunnlag: 00_fremgangsmåte Fase 3–4,
03 S1–S7, 04 (hele), 01 §2/§3/§6, 02 §7–§8, Instructions §3–§5.
Finansiering: $199 i API-kreditter (Max-planen) som utløper 2026-10-21 —
derfor Fable 5.1 overalt og Batch API (50 % rabatt).

## Hvorfor (helhet → sluttbruker)

Appen kjører i dag på én hardkodet 2014-batch. Alt som gjør KAP til KAP —
survivorship-korrekt univers, point-in-time-tall, anonymiserte narrativer,
ærlig fasit — finnes bare som spec. Dette prosjektet reiser hele kjeden på
ekte data for åtte perioder, og måler med simulerte spillere om kortene er
*løsbare uten å være gjettbare* (04 §1.4) og om anonymiseringen holder mot
en frontier-modell.

## Beslutninger tatt under brainstorming

| Spørsmål | Valg |
|---|---|
| Omfang | 8 beslutningsdatoer, hele det kvalifiserte universet per dato |
| Narrativ-input | Navn + dato + point-in-time-tall (modellen bruker egen periodekunnskap); dommerne er den harde porten |
| Simulering | 4 personas (nybegynner, verdiinvestor, kvant, kynisk finanshistoriker) + fullkort-identifisering |
| Modell | `claude-fable-5-1` for skriver, dommere og spillere; Batch API |
| Live-status | Ingen batch settes `live`; `sealed` er sluttilstand (04 §9 er manuell) |

## 1. Omfang og datoer

Alle datoer er 1. april (rett etter 10-K for desember-regnskapsår, så
FY-eligibility i 04 §3.1 passerer for de fleste). H velges så `t1` er
ferdig historie (01 §6.7) og regimene spenner opp- og nedgang (04 §4):

| decision_date | H | Regime |
|---|---|---|
| 1999-04-01 | 5 | Dotcom-topp → bear |
| 2003-04-01 | 5 | Bunn → bull |
| 2007-04-02 | 5 | Topp → finanskrise |
| 2009-04-01 | 5 | Bunn → sterk bull |
| 2012-04-02 | 5 | Jevn bull |
| 2016-04-01 | 5 | Sen bull |
| 2020-04-01 | 3 | Covid-bunn |
| 2022-04-01 | 3 | Renteskjokk, flatt/ned |

Konfig i `backend/config/targets.py` (liste av `(decision_date, H)`), ikke
hardkodet i orkestratoren. SPY starter 1993-01-29, så `t0−2år ≥ 1997`
holder for alle.

## 2. Pipeline-fullføring (Fase 3 i skala)

Nye/endrede moduler under `backend/pipeline/`:

- **`build_universe`** (finnes): kjøres på nytt — `index_constituents` er
  tom i dag. Sjekkpunkt: `universe(conn, 2009-04-01)` gir ~500 selskaper.
- **`profiles.py` (S2, ny):** `GET /stable/profile?symbol=` for unionen av
  de åtte universene → `companies.sector/industry/country/currency`.
  `sector_coarse_map` (ny tabell, seedes fra `backend/config/sectors.py`)
  mapper FMP-sektor/industri → grov sektor på norsk (Instructions §3:
  «Teknologi – hardware», ikke «smarttelefoner»). `iconic` seedes fra en
  kuratert liste på ~50 tickere i `backend/config/iconic.py`.
  MVP-filter: kun `country='US'`, `currency='USD'`.
- **`financials.py` (S3, utvidet):** `fetch_financials` henter **både**
  `period=annual` og `period=quarter`, `limit=40`. `store_financials`
  skriver også `extra.shares_out_dil` (finnes alt) og lagrer `period_type`
  `annual`/`quarter`. Ny `fundamentals_asof(conn, company_id, D)` returnerer
  siste FY-rad med `filing_date ≤ D` **pluss** de tre foregående FY-radene
  (for CAGR) og et flagg `is_fy_latest` = ingen kvartalsrad med
  `filing_date ≤ D` har nyere `period_date` enn FY-raden (04 §2.1).
- **`prices.py` (S4, utvidet):** vindu per selskap = union av `[t0, t1]`
  over datoer der selskapet er medlem, kappet ved `delisted_date`. Hentes
  **daglig** (én `dividend-adjusted`-kall per selskap med from/to), men
  **lagres månedlig** (siste handelsdag i måneden) pluss de eksakte
  `t0`/`t1`-radene per måldato. Avviket fra 02 §5 (daglig) er bevisst:
  Supabase-org'en er på Free (500 MB) og daglige serier for ~1 200
  selskaper ville tatt 350–600 MB (målt: ~170 B/rad). Alt som trenger
  daglig oppløsning — dekningssjekk (`max_gap_trading_days`), `price(t0)`,
  `price(t1)`, event-deteksjon — beregnes **i minnet ved ingest** og
  persisteres i `alpha_table` (§3). `coverage_ok` refaktoreres til en ren
  funksjon over en dato-liste; DB-varianten fjernes. Manager-kovarians
  (v1.2) henter daglig på nytt når den trengs. `close_raw` lagres ikke.
- **`benchmark.py` (S5, ny, per CP 3.4-design):** SPY → `index_prices`,
  treasury `month3` → `risk_free`, `freeze_benchmark(t0, t1, H)`.
- **`macro.py` (S6, ny):** månedlig `macro_context(date=1. i måneden)` fra
  treasury (`rate_level`, `rate_direction` mot 12 mnd før),
  `economic-indicators` `inflationRate` (YoY) og `realGDP` (YoY, forward-
  fill), pluss `CPI` lagret i `extra`-lignende kolonne `cpi numeric` (ny
  kolonne; trengs til cap-deflatering, 04 §5.2). `ai_sentence` fylles i §4.
  Bånd-funksjoner (rene): `inflation_band(x)` ∈ {lav, moderat, forhøyet,
  høy}, `gdp_band(x)` ∈ {kontraksjon, svak, sunn, sterk}, `rate_level`
  ∈ {lav, nøytral, høy}; terskler i `backend/config/bands.py`.
- **`run_ingest.py` (S9, ny orkestrator):** `uv run python -m
  backend.pipeline.run_ingest --stage {universe,profiles,financials,prices,
  benchmark,macro,all}`. Resumerbar: per selskap skrives en rad i ny tabell
  `ingest_log(company_id, stage, status, detail jsonb, updated_at)`;
  ferdige selskaper hoppes over. Oppsummering per stage: antall, feil,
  dekningsrate (03 prinsipp 5 — aldri stille skip).

FMP-volum: ~1 200 selskaper × (1 profil + 8 statements + 1–2 kurs) ≈ 12–14k
kall ved 700/min ≈ 20 min. 402 på delistede kurser er loud error som før.

## 3. Curator (Fase 4, Junior)

Ny pakke `backend/curator/`:

- **`alpha.py`:** rene funksjoner over en daglig serie i minnet:
  `horizon_outcome(series, t0, t1, spy_series) -> {price_t0, price_t1,
  ret_cum, event, coverage}`; kalles fra kurs-ingest (§2) og persisteres i
  `alpha_table(company_id, decision_date, horizon_years, price_t0,
  price_t1, ret_cum, ret_ann, alpha_ann, mktcap_t0, event, coverage_ok,
  coverage jsonb)` (ny tabell). `alpha_ann` fylles når benchmark er
  frosset (`r_m` per `(decision_date, H)` i ny tabell
  `period_benchmark(decision_date, horizon_years, r_m_cum, r_m, r_f_cum,
  r_f, alpha_cash)`, som `seal` kopierer inn i `game_batches`). `t0` =
  første handelsdag etter `decision_date`, `t1` = siste handelsdag ≤
  `decision_date + H år`. Event (04 §5.3, 01 §6): serie slutter før `t1` →
  sluttkurs < 5 % av `price(t0)` ⇒ `bankruptcy` (`ret_cum = −1`); ellers
  ⇒ `acquired`, proveny reinvesteres i SPY-TR for resthorisonten; ellers
  `none`. `mktcap_t0 = price(t0) · shares_out_dil` fra FY-raden.
  `ret_ann = annualize(ret_cum, H)`, `alpha_ann = ret_ann − r_m`.
- **`universe.py`:** `qualified(conn, decision_date, H)` = 04 §3.1 i SQL +
  Python: medlem på dato, ikke iconic, `coverage_ok`, `shares_out` finnes,
  `is_fy_latest`, ≥ 4 FY-rader (CAGR), `sector_coarse` satt. Returnerer
  rader med alpha + sektor + cap-bånd.
- **`draw.py`:** rene funksjoner. `partition(rows, theta=0.10)` → W/L/R.
  `draw_batch(rows, seed) -> list[company_id]` per 04 §3.2 (1 fra W, 1 fra
  L, 3 fritt; maks 2 per GICS-sektor; sikt på ≥ 2 cap-bånd; `random.Random
  (seed)`; maks 50 re-trekk, så `DrawError`). Seed per batch =
  `int(decision_date.strftime('%Y%m%d')) * 100 + k`, k = 0..19.
- **`seal.py`:** `seal_batch(conn, decision_date, H, seed) -> batch_id`.
  Beregner per kort (04 §5): P/E (`None` ved EPS ≤ 0), P/S, gjeld/EK,
  marginer, ROIC, CAGR 3 år (revenue, EPS; EPS-CAGR `None` ved fortegnsskifte),
  cap-bånd mot CPI-deflaterte terskler (Large ≥ $10 mrd, Mid $2–10 mrd i
  2026-dollar), `sector_coarse`, makro-bånd fra `macro_context` for
  datoens måned, narrativ + sektorsentiment fra `narratives` (krever
  `leak_check_passed`, ellers `SealError`). Skriver `game_batches`
  (`status='sealed'`, frosne `r_m_cum, r_m, r_f_cum, r_f, alpha_cash`,
  `difficulty = max−min alpha_ann`, `curator_version='v1'`,
  `curator_params`, `intro`) og `batch_cards` (`public_payload` i samme form
  som `schemas.CardPayload`, `f_*`, truth). Transaksjonell: alt eller
  ingenting.
- **`run_curator.py`:** `--date 2009-04-01 --n 20` eller `--all`. Idempotent
  via `(decision_date, seed)`-unikhet (ny unik indeks på `game_batches`).

Rekkefølge-avhengighet: seal krever narrativer (04 §5.5). Derfor kjøres
trekningen først (`draw` lagres som `game_batches` med `status='draft'` +
`batch_cards` uten payload), narrativer genereres for *hele* det kvalifiserte
universet (§4), og `seal` fyller payload når kortets narrativ har passert.
Draft-batcher der et kort aldri passerer, får kortet erstattet ved seedet
re-trekk fra samme partisjon (logges i `curator_params.replacements`).

## 4. Narrativer og leak-sjekk (S7) — Fable 5.1 via Batch API

Ny pakke `backend/llm/`:

- **`client.py`:** tynn wrapper over `anthropic` (Python SDK):
  `submit_batch(requests) -> batch_id`, `wait(batch_id)`, `results(batch_id)`.
  Headers: `anthropic-workspace-id` fra env (nøkkelen er bruker-scoped).
  Alle svar caches som JSONL i `backend/.llm_cache/` (gitignored), keyet på
  sha256 av requesten — en ny kjøring sender aldri samme request igjen.
  **Forbruksbok:** `spend_ledger.jsonl` summerer `usage` × listepris
  (Fable 5.1: $10/$50 per MTok, batch ×0,5; cache-lesing $0,25). Hard stopp:
  `submit_batch` nekter hvis estimert sum > `KAP_LLM_BUDGET_USD` (default
  185). Modell: `claude-fable-5-1`, `output_config.effort='high'`,
  strukturert JSON via `output_config.format`.
- **`aliases.py`:** én request per selskap: «List inntil 15 merke-,
  produkt- og konsernnavn knyttet til {name} ({ticker}) slik de var kjent
  rundt {år}.» → ny tabell `company_aliases(company_id, alias, source)`.
  Regex-laget (03 §7.2 trinn 1) bruker navnetokens (> 3 tegn, minus
  stoppord som «Inc», «Corp»), ticker og aliasene, case-insensitivt,
  ordgrense.
- **`prompts.py`:** alle prompter som konstanter, norsk utdata.
  - *Skriver A (kortvendt):* system = analytiker som står på `decision_date`
    og ikke kan vite fortsettelsen; input = navn, ticker, grov sektor, dato,
    FY-tall (indeksert omsetningsserie 100→…, marginer, gjeld/EK, ROIC,
    CAGR), makro-bånd. Utdata JSON `{narrative (2 setninger), sector_sentiment
    ∈ {pessimistisk, avventende, nøytral, optimistisk, euforisk}}`. Forbud:
    navn, ticker, produkt-/merkenavn, beløp, årstall, epokehendelser,
    etterpåklokskap. **Får aldri avkastning.**
  - *Skriver B (reveal):* samme input + `ret_cum, alpha_ann, event, H` →
    `{clue (1 setning som røper selskapet), result_explanation (2–3
    setninger om hva som skjedde og hvorfor)}`. Navn tillatt.
  - *Selskapsdommer (adversariell):* «Du er en kynisk finanshistoriker.
    Gjett hvilket S&P 500-selskap dette er; du belønnes for treff. Tre beste
    gjetninger med ticker + hvilket spor som avslørte det.» Input: kun
    narrativ + sektorsentiment + grov sektor. Treff = sann ticker (eller
    sant navn) som **første** gjetning (endret fra topp-3 2026-10-16: 74 %
    topp-3-treff mot en frontier-modell er ikke en menneskelig trussel).
  - *Epokedommer (adversariell):* «Tidfest teksten; du belønnes for treff
    innen ±2 år. Gi årstall + spor.» Treff = |år − decision_date.år| ≤ 2.
    Kjøres også på `macro_context.ai_sentence` og batchens introtekst.
  - *Regenerering:* Skriver A får forrige tekst + dommernes spor med
    instruks «abstraher bort akkurat disse sporene».
- **`narratives.py`:** `generate(conn, decision_date, H)`: for alle i
  `qualified(...)` uten passert narrativ: runde 1 Skriver A (batch) →
  regex → dommere (batch) → underkjente til runde 2 → runde 3 → rest
  flagges `status='manual_review'`. Skriver B kjøres én gang for alle
  (ingen leak-krav; reveal-tekst). Skriver `narratives` (nye kolonner:
  `status text` ∈ {pending, passed, manual_review}, `attempts int`) og
  `leak_checks(id, narrative_id, attempt, check ∈ {regex, company, epoch},
  passed bool, verdict jsonb, model, created_at)` (ny tabell).
- **`macro_text.py`:** `ai_sentence` per `macro_context`-måned som brukes av
  en måldato, og introkort `{market_sentiment, rate_picture, note}` per
  måldato; begge gjennom epokedommeren med samme regenereringsløkke.

Volum (anslag): ~3 400 (selskap, dato) → Skriver A ≈ $35, Skriver B ≈ $35,
dommere ≈ $35, regenerering ≈ $25, aliaser ≈ $5 (batch-priser). Sum ≈ $135.

## 5. Simulerte spillere

Ny pakke `backend/sim/`:

- **`personas.py`:** fire systemprompter (norsk): *nybegynner* (leser
  narrativ og sentiment, lite tall), *verdiinvestor* (multipler, gjeld,
  marginer), *kvant* (vekst, ROIC, regime), *kynisk finanshistoriker*
  (prøver å identifisere selskap og år fra *hele* kortet, så velger).
  Utdata JSON per batch: `choices[5] ∈ {long, short, cash}`, `reasoning`
  (1 setning per kort); historikeren også `guesses[5] = {company, ticker,
  year, confidence 0–1, decisive_cue ∈ {narrativ, makro, tall, sektor,
  intro}}`.
- **`play.py`:** `run(conn, personas, reps=3)`: input er **kun**
  `public_payload` + `intro` (det klienten ser; aldri truth). Batch API.
  Lagres i `sim_runs(id, created_at, model, params)` og `sim_plays(run_id,
  batch_id, persona, rep, choices jsonb, guesses jsonb, score, hits)`.
  Score via `scoring.score_junior` med batchens truth (fra `batch_cards`
  og `game_batches`).
- **`report.py`:** skriver `docs/reports/2026-10-XX-simulering.md`:
  per dato og persona: gjennomsnittlig score, alpha-bidrag, treffprosent;
  «long alt»-score vs. personaenes (04 §1.4-sjekk); andel kort der cash er
  optimal (04 §4); identifikasjonsrate selskap (eksakt ticker) og år (±2)
  per dato; fordeling av `decisive_cue` ved treff; de 10 mest avslørende
  kortene (batch, kort, spor) for manuell gjennomgang.

Volum: 160 batcher × 4 personas × 3 rep = 1 920 requests ≈ $30 (batch).

## 6. Datamodell (ny migrasjon `20261015120000_curator_llm_sim.sql`)

- `alpha_table`, `company_aliases`, `leak_checks`, `ingest_log`,
  `sector_coarse_map`, `sim_runs`, `sim_plays` (som over).
- `narratives` + `status`, `attempts`; `macro_context` + `cpi`;
  `game_batches` unik indeks `(decision_date, seed)`.
- RLS: alle nye tabeller er service-role-only (ingen policies for
  anon/authenticated), som `narratives` i dag (02 §10).

## 7. Risiko og håndtering

- **Lagringsplass:** sjekket 2026-10-15 — org'en er Free (500 MB, DB er
  15 MB i dag). Derfor månedlig lagring + beregning i minnet (§2). Anslag:
  1 200 selskaper × ≤ 320 måneder ≈ 0,4 M rader ≈ 60 MB. Oppgraderes
  planen senere, kan daglig fylles på med samme fetch-kode.
- **FMP-hull på delistede (~24 %, TODO_pipeline):** `coverage_ok=false` →
  ut av `qualified`. Dekningsrate per dato rapporteres; faller den under
  60 % for delistede, flagges det i rapporten (survivorship-signal svekkes).
- **Dommer-falske-positive:** en gjetning kan treffe ved flaks. Vi godtar
  det (konservativt); raten logges. Manuell review-kø listes i rapporten.
- **Budsjett:** forbruksboken stopper ved $185. Rekkefølge sikrer at de
  billige, viktige stegene (aliaser, Skriver A, dommere) kjøres før Skriver
  B og simulering, så et stopp aldri etterlater kort uten leak-sjekk.
- **Batch API-latens:** typisk < 1 time, maks 24 timer. Orkestratoren
  er resumerbar (cache + status-kolonner), så en avbrutt natt-kjøring
  fortsetter der den slapp.

## 8. Testing

- **Enhet (rene, ingen nett):** bånd-funksjoner; `partition`/`draw_batch`
  (determinisme, gulv, sektor-/cap-constraints, `DrawError`); regex-porten
  (treff på alias/ticker/navnetoken, ikke på stoppord); event-klassifisering
  og reinvestering i `alpha.py`; cap-deflatering; `fundamentals_asof`-logikk
  på fixture-rader; parsing av batch-resultater og dommer-JSON (fixtures);
  forbruksbokens summering og stopp; `report.py`-aggregering på
  fixture-plays.
- **Integrasjon (env-gated, FMP + DB):** ingest én dato med et lite
  utvalg (10 tickere) ende-til-ende → `qualified` ≥ 5 → draft-batch.
- **Integrasjon (env-gated, Anthropic):** ett ekte Skriver A-kall + begge
  dommere på AAPL 2009 (iconic, så dommeren *skal* treffe) og på et
  anonymt selskap (skal passere). Beviser at den adversarielle framingen
  faktisk gjetter.
- **Sjekkpunkter (00-stil):** (a) `universe` fylt; (b) alle åtte datoer har
  ≥ 300 kvalifiserte; (c) 160 draft-batcher; (d) ≥ 90 % narrativer passert
  innen 3 forsøk; (e) 160 sealed; (f) rapport skrevet.

## 9. Avgrensninger

- Ingen batch settes `live`; ingen app-endring; Kartoteket, Manager og
  Real-Time er utenfor. Endringer i `fake_data`/`seed` gjøres ikke.
- Ingen nyhetskilde i Skriver A (valgt alternativ 1); kan legges til senere
  med as-of-grense (03 §7.1).
