# TODO: Datapipeline-gjeld (backlog)

> Tekniske avveininger tatt bevisst under Fase 3, som skal revurderes senere.
> Ikke blokkerende for MVP.

## Delistet kursdekning ~76% (notert 2026-07-19, CP 3.3)

**Målt:** av 50 samplede delistede i 2016-universet har 38 (76%)
utbyttejusterte kurser i FMP; 24% mangler (YHOO, GMCR, TWC, CA, DNB, LLL,
ADT, NBL, …) — typisk eldre oppkjøp der FMP ikke beholdt serien.
2023-delistinger (SIVB/FRC/BBBY) har kurser; enkelte 2016-oppkjøp
(SNDK/MON/EMC/PCP) mangler helt.

**Håndtering i MVP:** `coverage_ok` ekskluderer selskaper uten hullfri serie
(ikke stille skip — 03 prinsipp 5), og dekningsraten rapporteres per ingest.
Survivorship-signalet er stort sett bevart (~121 av 159 delistede i 2016 er
fortsatt spillbare), men Curatoren har litt mindre å velge blant blant de
delistede.

**Fallback-kilde (backlog):** vurder en sekundær kursleverandør (eller manuell
backfill) for de manglende ~24%. Verifiser dekning/kvalitet før integrasjon.
Først aktuelt hvis Curator-constraintene (≥1 taper) blir vanskelige å møte for
enkelte perioder pga. for få prisede delistede.

## FMP-datakvalitet per selskap (notert 2026-10-15, Plan 1)

**Målt:** FMPs `BBBY` (Bed Bath & Beyond, navn og FY-slutt stemmer) har kurser
og aksjeantall som er ~1/10 av virkeligheten (2012: kurs 5,3 vs ~66; 23 M
aksjer vs ~250 M), og key-metrics `marketCap` på 0,3 mrd der virkeligheten
var ~15 mrd. Navnesjekken (`pipeline/names.py`) fanger *omdisponerte*
tickere, ikke dette.

**Håndtering (Plan 2, Curator-kvalifisering):** krev `mktcap_t0 ≥ 1 mrd
2026-USD` (CPI-deflatert) for S&P-medlemmer, og at
`price(t0)·shares / key-metrics marketCap` ligger i [0,33; 3]. En
indeksmedlem med implisert cap under terskelen betyr feil serie eller feil
aksjeantall — aldri et ekte småselskap. Noen få ærlige 2009-tilfeller
(banker/boligbyggere under 0,8 mrd) ryker også; akseptert og logget.

## Ingest 2026-10 (Plan 1, sjekkpunkt b) og Curator-utkast (Plan 2, sjekkpunkt c)

**Ingest:** 998 selskaper i unionen av de åtte universene. Profil: 655 ok,
206 uten FMP-profil (gamle delistede), 137 `name_mismatch` (ticker
omdisponert hos FMP — ekskludert). Finans: 857 ok. Kurser: 856 ok, 197 uten
serie (eldre delistede, konsentrert 2000–2009), 2 nullpris-feil (rettet).
24 profil-løse selskaper med full data fikk sektor fra LLM (`--sectors`).

**Kvalifisert per dato (04 §3.1 + datakvalitetsport):**

| Dato | Kvalifisert | W / L | Viktigste frafall |
|---|---|---|---|
| 1999 | 148 | 50 / 14 | no_sector 222 (ingen FMP-data for delistede), iconic 43 |
| 2003 | 203 | 50 / 34 | no_sector 163 |
| 2007 | 254 | 21 / 46 | no_sector 132 |
| 2009 | 258 | 53 / 34 | no_sector 113 |
| 2012 | 304 | 35 / 46 | no_sector 92 |
| 2016 | 344 | 27 / 106 | iconic 59, no_sector 49 |
| 2020 | 300 | 73 / 67 | interim_filed 82 (ikke-desember-regnskapsår) |
| 2022 | 330 | 37 / 127 | interim_filed 87 |

Målet på ≥ 300 nås ikke for 1999–2009. Årsaken er **FMP-dekning for
delistede**, ikke pipelinen: selskaper som forlot indeksen før ~2010 mangler
profil og ofte kurser. Konsekvens: universet i de tidlige periodene er
survivorship-skjevt (1999: 2 oppkjøp, 0 konkurser blant 399 utfall). Gulvet
(≥ 1 vinner, ≥ 1 taper) holder likevel i alle 160 utkast. **Backlog:**
sekundær kurskilde for delistede (allerede notert over) og en
rimelighetstest av long-bias per dato i simuleringsrapporten.

Utkastene: 160 (20 per dato), 346 ulike selskaper, 29 % av kortene er
selskaper som senere forlot indeksen. Re-kjøring av `--draft` gir 0 nye.

## Narrativer, seal og simulering 2026-10-15/16 (Plan 3–4) — funn og avvik

**Avvik fra designet (budsjett):** narrativer ble generert for de **trukne**
kortene (ikke hele det kvalifiserte universet). Målt kostnad per narrativ
inkl. tre forsøk var ~$0,09 (dommerne tenker lenge); hele poolen hadde
kostet ~$190 alene. `--all-pool` i `run_llm` utvider når det er budsjett.

**Leak-sjekk (Fable 5.1 som adversariell dommer):** av 631 trukne
(selskap, dato) passerte 340 (54 %) innen tre forsøk, 303 gikk til manuell
gjennomgang (`docs/reports/manual_review.md`). Selskapsdommeren traff
topp-3 på 74 % av førsteutkastene; epokedommeren tidfestet 62 % innen
±2 år. Underkjente kort ble erstattet ved seal (`curator_params.
replacements`, 390 av 800 kort), så alle 160 batcher er `sealed` med gulv
og sektortak intakt, men bare 214 ulike selskaper er i spill.

**Fullkort-identifisering (historiker-persona, 1 430 kort):** selskap
27 %, år 58 % (±2), begge 22 %. Avgjørende spor ved selskapstreff:
nøkkeltall 211, narrativ 145, sektor 22, makro 4 — *tallene* lekker mer
enn teksten. År lekker nesten fullt i 2022 (100 %) og 2009 (78 %):
makro-båndene alene daterer krisene.

**Løsbarhet:** «long alt» slår beste persona i 21 % av batchene; cash er
fasit i 17 % av 1999-kortene og 0 % ellers (bare 1999-vinduet har
r_f > r_m). Personaenes snittscore er negativ i de fleste perioder — bunkene
er vanskelige; nybegynneren taper mest.

**Intro/makro-tekst:** 4 av 8 introkort og 7 av 8 makrosetninger passerte
epokedommeren; resten bruker bånd-fallback ved seal.

**Tekniske lærdommer:** `max_tokens` dekker adaptiv tenking (trunkering
ga «bad_json» til grensene ble hevet); Batch-API avviser `:` i custom_id og
`minItems > 1` i skjema; lange kjøringer trenger én DB-tilkobling per fase
og gjenoppretting av avbrutte batcher (`pending_batches.json`).

**LLM-forbruk totalt:** $189 av $199 (hovedbok i backend/.llm_cache).

## Oppdatering 2026-10-16: topp-1-dommer, gjenoppretting, bjørneår

- **Regel endret** (03 §7.2): selskapsdommeren teller bare *første* gjetning.
  Re-evaluering av lagrede dommer (`backend/llm/reevaluate.py`, ingen
  LLM-kall) gjenopprettet 106 av 303 underkjente narrativer. Etter avsegling
  og ny seal: 160 batcher sealed, 258 erstatninger (var 390), 270 ulike
  selskaper i spill (var 214). Reveal-tekst mangler for 2 kort (FITB, PNC
  1999) — Writer B rakk ikke før kredittene tok slutt.
- **Bjørneår lagt til** i `config/targets.py`: 2000-04-03, 2001-04-02,
  2008-04-01 (H=5). Ingest ferdig; kvalifisert 154 / 177 / 268
  (bare 12 tapere i 2000 og 2001 — trekningen lener seg på få selskaper).
  20 utkast per dato. 2008: 69 narrativer passert, 16 til review, **ingen
  reveal-tekst ennå**. 2000 og 2001: ingen narrativer (kredittene tok slutt
  ved første Writer A-batch for 2000).
- **Neste kjøring når kredittene fylles på (~28. okt), i denne rekkefølgen:**
  `run_llm --reveal --date 2008-04-01` → `run_curator --seal --date 2008-04-01`
  → `run_llm --aliases --narratives --date 2000-04-03` (så 2001) → reveal →
  seal → `run_llm --reveal` (fyller FITB/PNC) → `run_sim --run --report` for
  alle 220 batcher → eventuelt `--narratives --all-pool`.
- **Kreditt brukt:** $197,80 av $199 (hovedbok; den dobbelttalte
  ~$1 fra batch-gjenoppretting er inkludert).
- **Åpent spørsmål til Kristoffer:** epokedommeren som hard port i
  kriseår (04 §5.7) — regimet daterer seg selv i 2008/2009/2022.

## Manuell gjennomgang 2026-10-16 (04 §9, menneskelig port)

- **Selskapsdommer:** 96 narrativer som bare feilet på selskapsgjetningen
  godkjent av Kristoffer (logget som `human:kristofferswik` i `leak_checks`).
  Begrunnelse: en frontier-modell som kjenner igjen et selskap fra generell
  prosa er ikke trusselen anonymiseringen beskytter mot.
- **Epokedommer, blindtest:** 10 tekster uten dato. Kristoffer traff 0/10
  innen ±2 år (tre «vet ikke»); modellen traff 10/10 på de samme tekstene.
  71 narrativer som bare feilet på epokedommeren godkjent.
- **Status:** 682 passert, 46 i kø (feiler på ordfilter/selskap på alle
  forsøk), 137 «pending» er ikke-trukne 1999-rester. 244 godkjente mangler
  reveal-tekst (Writer B) — første jobb når kredittene kommer.
- **Anbefaling, ikke besluttet:** gjør epokedommeren til logget metrikk i
  stedet for hard port (04 §5.7). Modellens ±2-års-treff sier ingenting om
  hva en spiller klarer.

## Manuell gjennomgang, siste runde 2026-10-17

- 41 av de 46 gjenværende godkjent (modellen gjenkjente forretningsmodellen,
  ikke en glipp i teksten). Fem holdt tilbake med strukturelt spor en
  spiller kan bruke: Charles Schwab 1999 (priskrig mot billigere utfordrere),
  Corning 2003 (største kundesegment falt bort), CME 2008 (børsmarginer
  etter fusjon), Twitter 2020 (eneste ikke-ikoniske annonseplattform),
  Moderna 2022 (gjeldfri helseaktør med ekstreme marginer).
- Kristoffers observasjon: enkelte tekster er etterpåkloke i tonen
  («store nedskrivninger og salg av ikke-kjernevirksomhet» som dom, ikke som
  et pågående valg). Writer A-prompten har fått en regel om å beskrive
  situasjonen som åpen. Gjelder nye kjøringer; eksisterende tekster er ikke
  regenerert.
- Status: 723 passert, 5 i kø, 285 godkjente mangler reveal-tekst.

## 2026-10-18: import av chat-svar, to datafeil rettet

- **Indeksexit bokført som oppkjøp** (funnet i §1-gjennomgangen): 72 tickere
  hadde to rader for samme selskap (stavevarianter fra endringsloggen), og
  «gjenbrukt ticker»-regelen kappet kursserien ved indeksexit. Rettet:
  gjenbruk krever et *annet* selskap (navnesjekk); 65 selskaper hentet på
  nytt med full horisont. 11 narrativer fikk ny fasit (f.eks. Helmerich &
  Payne 2016: oppkjøp → −34 % reell avkastning); deres reveal-tekst ble
  holdt tilbake og ligger i neste handoff.
- **Nøkkeltall som ikke passer forretningen** (forsikring/byrå/utility med
  bruttomargin 100 %/0 %, ROIC i tusener): ny port `ratio_sanity` i
  kvalifiseringen; kortene byttes ut ved seal.
- Importert: 280 reveal-tekster, 7 introkort, 4 makrosetninger, 1 aliasliste
  (`backend/llm/handoff_import.py`, tørrkjøring som standard).
- Avseglet og forseglet på nytt: 160 batcher.


## 2026-12-27: verdsettelsen på kortene var feil (funnet av testspiller)

- **Feilen:** P/E, P/S og størrelse brukte den utbyttejusterte kursen, som er trukket ned for alt utbytte
  fram til i dag. Kortene viste derfor median 53 % av riktig pris i 1999 og 94 % i 2022. Avkastningen
  (alpha) var aldri berørt.
- **Rettet:** `universe.market_value_at`: rapportert markedsverdi ved regnskapsårets slutt ganger
  selskapets egen kursbevegelse fram til beslutningsdatoen (indeksen hvis egen serie mangler og det er
  under 120 dager). `run_curator --refresh-valuation` oppdaterte alle forseglede kort. Live-runder er urørt.
- **Nye porter:** manglende regnskapsår, salg som tredobles på et år (to selskaper under én ticker),
  EPS som ikke passer resultatet, og kursserier som står stille (CSC 2012–2017: 10,04 hver måned).
- **Tekster:** 33 avsløringstekster som omtalte prisen feil er rettet. Alle spillbare kort har korttekst.
- **Uløst:** FMP-planen gir ikke lenger kurser eller regnskap (402). Nye datoer krever oppgradering.
- **Kjent svakhet:** ledd som "Writer A" skrev om verdsettelse i de lange narrativene bygger på de
  gamle tallene. De lange tekstene vises ikke lenger når korttekst finnes.
