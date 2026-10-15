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
