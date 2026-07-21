# CP 3.4 — Benchmark + risikofri (design)

Godkjent av Kristoffer 2026-07-21. Grunnlag: 00_fremgangsmåte CP 3.4, 03 S5,
01_scoring §2/§6.6. Rent backend/pipeline — ingenting på appen ennå (kobles
inn når Curator seler ekte batcher, CP 3.6).

## Empirisk grunnlag (validert i dag mot ekte FMP)

- **SPY dividend-adjusted:** flat array `symbol,date,adjOpen/High/Low,
  adjClose,volume`. Tidligste rad **1993-01-29** (fondets oppstart). `adjClose`
  = ekte total return (03 S5.1, verifisert).
- **treasury-rates:** array m/ felt `date, month1, month2, **month3**, month6,
  year1…year30`. `month3` i **prosent/år** (0.04 = 0,04 %/år; nær-null i
  2014). Krever from/to.
- **Sanity mot golden fixture (01 §3.3):** konstant rente r% over H år gir
  `r_f ≈ r/100`; `(1.08)^(1/5)−1 = 1,55 %` matcher «R_f=+8 % ⇒ r_f=1,6 %».

## Hvorfor (helhet → sluttbruker)

`R_m/r_m/R_f/r_f/alpha_cash` er byggeklossene scoringen hviler på: alpha =
r_i − r_m, cash-bidrag = r_f − r_m. Fryses per batch så `alpha_cash` er
deterministisk og revisjonsbar (01 §6.6). Feil her forskyver hver eneste
score og cash-vurdering brukeren ser.

## Arkitektur — `backend/pipeline/benchmark.py`

### Henting + lagring (S5)

- `fetch_spy(client, start, end) -> list[dict]`: `dividend-adjusted`,
  symbol=SPY.
- `store_index_prices(conn, rows, index_code='SP500TR_SPY') -> int`: upsert
  `index_prices(index_code, date, tr_close=adjClose)`.
- `fetch_risk_free(client, start, end) -> list[dict]`: `treasury-rates`.
- `store_risk_free(conn, rows) -> int`: upsert `risk_free(date, tenor='3M',
  annual_rate=month3)`. **Lagrer rå prosentverdi** (1.54), som 01 §6.6
  forutsetter (`/100` i faktoren). **Schema-korreksjon:** kolonnekommentaren
  sier feilaktig «0.0175 = 1.75 %» (desimal); scoring §6.6 er normativ (rå
  prosent + /100). En `COMMENT ON COLUMN`-migrasjon retter kommentaren så
  konvensjonen ikke feiltolkes senere.

### Frysing (rene, testbare kjernefunksjoner)

- `cumulative_return(tr_start: float, tr_end: float) -> float` =
  `tr_end/tr_start − 1`.
- `daily_rf_factor(annual_rate_pct: float) -> float` =
  `(1 + annual_rate_pct/100)**(1/252) − 1` (NB /100, 01 §6.6).
- `compound_risk_free(daily_rates: list[tuple[date, float]], t0: date,
  t1: date) -> float`: geometrisk sammensetning av daglige faktorer over
  handelsdager i `(t0, t1]`. **Forward-fill** på hull (renten består til den
  endres — standard for rente-serier); ingen rate før første observasjon →
  bruk første tilgjengelige.
- `freeze_benchmark(conn, t0: date, t1: date, horizon_years: float) -> dict`:
  leser index_prices (tr_close på/nærmest ≤ t0 og ≤ t1) + risk_free-serien,
  bruker de rene funksjonene + eksisterende `scoring.annualize`, returnerer
  `{R_m, r_m, R_f, r_f, alpha_cash}`. `alpha_cash = r_f − r_m`.

### Gjenbruk

`scoring.annualize(R, H)` finnes alt — gjenbrukes, så benchmark-frysingen og
poengberegningen bruker nøyaktig samme annualisering.

## Edge cases (normativt)

- **t0/t1 ikke handelsdag:** bruk siste tr_close med `date <= t0` (hhv. t1).
  Feil (`ValueError`) hvis ingen rad ≤ t0 finnes (serie starter for sent).
- **Rente-hull:** forward-fill fra siste kjente observasjon.
- **Manglende benchmark-dekning** i `[t0, t1]`: `freeze_benchmark` reiser
  `ValueError` (aldri gjett) — Curator skal ikke kunne seale da (02 §13).

## Testing

- **Enhet (rene, fixtures):** `cumulative_return`; `daily_rf_factor`;
  `compound_risk_free` med konstant rente → `r_f ≈ rate/100`
  (golden-egenskapen) og med et hull (forward-fill); annualiserings-invariant.
- **Integrasjon (env-gated FMP+DB) — SJEKKPUNKTET:**
  1. SPY hentet tilbake til 1993 (tidligste rad ≤ 1993-02-01).
  2. Lagre SPY + treasury for et testvindu; `freeze_benchmark(t0=2014-06-02,
     t1=2019-06-03, H=5)` returnerer de fem størrelsene; `alpha_cash =
     r_f − r_m` (float-lik); i en bullperiode er `alpha_cash < 0` (trygghet
     koster, 01 §3.1).
  3. Rydder testdata (index_code='SP500TR_SPY' + risk_free-vindu).

## Avgrensninger + backlog

- Frysing kobles IKKE inn i seed/Curator her (CP 3.6).
- FRED-fallback for risikofri = backlog (FMP-serien er komplett tilbake til
  1990). Noteres i TODO_pipeline.md.
- Makro (economic-indicators) = S6, egen CP.
