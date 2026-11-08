"""Every prompt in one place (design §4). Norwegian bokmål output.

Writer A (card-facing) never sees returns. Writer B (reveal) does. The
judges are adversarial on purpose: a polite "is this anonymized?" judge is
too lenient (03 §7.2); rewarding the hit elicits the model's real guessing
power.
"""

from __future__ import annotations

import json

from backend.llm.client import Request

SENTIMENTS = ["pessimistisk", "avventende", "nøytral", "optimistisk", "euforisk"]

# Terms that date a text to ±2 years on their own (04 §5.7, Instructions §3).
FORBIDDEN_EPOCH_TERMS = [
    "pandemi", "pandemic", "covid", "korona", "corona", "nedstengning", "lockdown",
    "finanskrise", "financial crisis", "subprime", "kredittkrise", "credit crisis",
    "lehman", "bear stearns", "tarp", "dot-com", "dotcom", "dot com", "internettboble",
    "it-boble", "y2k", "9/11", "11. september", "terrorangrep", "irak", "afghanistan",
    "ukraina", "ukraine", "krig", "war", "oljekrise", "enron", "worldcom", "brexit",
    "euro-krise", "eurokrise", "gjeldskrise", "sovereign debt", "fukushima",
    "silicon valley bank", "svb", "first republic", "gamestop", "meme", "sars",
    "ebola", "zika", "handelskrig", "trade war", "tollkrig", "inflasjonssjokk",
    "kvantitative lettelser", "quantitative easing", "nullrente", "zero rate",
]

_CARD_RULES = """REGLER (absolutte):
- Du står på beslutningsdatoen og kan ikke vite noe om tiden etter. Ingen etterpåklokskap, ingen «som det skulle vise seg».
- Ingen selskapsnavn, ticker, produkt-, merke- eller konsernnavn, personer, byer eller land som røper selskapet.
- Ingen beløp, valuta, tall med enheter eller årstall.
- Ingen epokedefinerende hendelser (pandemi, finanskrise, dot-com, krig, terror, navngitte kriser, sentralbanktiltak med navn). Beskriv regimet (vekst, rente, kreditt, sentiment) i generelle ord.
- Ikke avslør bransjeposisjon så presist at selskapet kan gjettes («verdens største …», «markedsleder innen …»).
- Beskriv situasjonen som ÅPEN, slik den så ut der og da: tiltak ledelsen gjør «for å komme seg» og «styrke balansen», ikke et avsluttet forløp («etter kollapsen», «etter å ha solgt ut»). Nedskrivninger og salg nevnes som pågående valg, ikke som dom over fortiden.
- Skriv som en nøktern analytiker, to setninger, norsk bokmål."""


def _bands(b: dict) -> str:
    return (f"rentenivå {b.get('rate_level')}, renteretning {b.get('rate_direction')}, "
            f"inflasjon {b.get('inflation_band')}, vekst {b.get('gdp_band')}")


def _numbers(card: dict) -> str:
    fy = card["fy"]
    def pct(v):
        return f"{v * 100:.0f} %" if v is not None else "ukjent"
    return (
        f"Indeksert omsetning siste fire regnskapsår (eldst først, 100 = start): {card['indexed_revenue']}\n"
        f"Bruttomargin {pct(fy.get('gross_margin'))}, driftsmargin {pct(fy.get('operating_margin'))}, "
        f"nettomargin {pct(fy.get('net_margin'))}, ROIC {pct(fy.get('roic'))}, "
        f"gjeld/egenkapital {fy.get('debt_to_equity') if fy.get('debt_to_equity') is not None else 'ukjent'}, "
        f"EPS {'positiv' if (fy.get('eps') or 0) > 0 else 'negativ eller null'}."
    )


def writer_a(card: dict, feedback: list[str] | None = None) -> Request:
    system = (
        "Du er en nøktern aksjeanalytiker som skriver et anonymisert situasjonsbilde til et "
        "investeringsspill. Svar kun med JSON.\n\n" + _CARD_RULES
    )
    user = (
        f"Selskap (KUN til din orientering, skal ALDRI nevnes eller antydes): {card['name']} ({card['ticker']}).\n"
        f"Dato du står på: {card['decision_date']}. Grov sektor: {card['sector_coarse']}.\n"
        f"Makrobilde: {_bands(card['macro_bands'])}.\n"
        f"{_numbers(card)}\n\n"
        "Skriv `narrative`: to setninger om selskapets situasjon slik en analytiker så den på datoen "
        "(etterspørsel, marginer, balanse, konkurranse, strategi), uten å røpe hvem det er. "
        "Makrobildet vises separat på kortet — ikke gjenta rente-, vekst- eller stemningsbildet, "
        "og ikke beskriv bransjetrender som er spesifikke for et bestemt tiår (teknologiskifter, "
        "fusjonsbølger, reguleringer); hold deg til selskapets egen drift og posisjon. "
        f"Velg `sector_sentiment` fra {SENTIMENTS}: stemningen rundt sektoren akkurat da."
    )
    effort = "medium"
    if feedback:
        user += (
            "\n\nFORRIGE FORSØK BLE UNDERKJENT. En dommer gjenkjente selskapet eller tidfestet teksten "
            "ut fra disse sporene:\n- " + "\n- ".join(feedback) +
            "\nAbstraher bort nøyaktig disse sporene og skriv på et høyere abstraksjonsnivå."
        )
        effort = "high"
    schema = {
        "type": "object",
        "properties": {
            "narrative": {"type": "string"},
            "sector_sentiment": {"type": "string", "enum": SENTIMENTS},
        },
        "required": ["narrative", "sector_sentiment"],
        "additionalProperties": False,
    }
    # max_tokens covers adaptive thinking too; 600 truncated ~28 % of effort=high outputs.
    return Request(custom_id=card["custom_id"], system=system, user=user, schema=schema,
                   max_tokens=2500, effort=effort, tags={"kind": "writer_a"})


def writer_b(card: dict, outcome: dict) -> Request:
    system = (
        "Du skriver avsløringstekst («reveal») til et investeringsspill: spilleren har nettopp "
        "valgt long/short/cash på et anonymt kort og får nå vite hvilket selskap det var og hva "
        "som skjedde. Her er navn tillatt. Norsk bokmål. Svar kun med JSON."
    )
    ev = {"none": "ingen hendelse", "acquired": "selskapet ble kjøpt opp i løpet av horisonten (provenyet reinvestert i indeksen)",
          "bankruptcy": "selskapet gikk konkurs / ble nullet i løpet av horisonten"}[outcome["event"]]
    user = (
        f"Selskap: {card['name']} ({card['ticker']}), sektor {card['sector_coarse']}.\n"
        f"Beslutningsdato: {card['decision_date']}, horisont {outcome['horizon_years']} år.\n"
        f"Fasit: totalavkastning {outcome['ret_cum'] * 100:+.0f} %, annualisert alpha mot indeks "
        f"{outcome['alpha_ann'] * 100:+.1f} % per år. Hendelse: {ev}.\n"
        f"Tallene spilleren så: {_numbers(card)}\n\n"
        "Skriv `clue`: én setning som beskriver selskapet gjenkjennelig, uten å åpne med «Det var "
        "{navn}» (avsløringen viser navnet i overskriften allerede). Start rett på beskrivelsen; "
        "bruk navnet senere i setningen bare hvis det bærer informasjon, som et tidligere eller "
        "senere navn. "
        "Skriv `result_explanation`: to–tre setninger om hva som faktisk skjedde med selskapet i "
        "horisonten og hvorfor det ga dette utfallet, pedagogisk, uten moralisering."
    )
    schema = {
        "type": "object",
        "properties": {"clue": {"type": "string"}, "result_explanation": {"type": "string"}},
        "required": ["clue", "result_explanation"],
        "additionalProperties": False,
    }
    return Request(custom_id=card["custom_id"], system=system, user=user, schema=schema,
                   max_tokens=2500, effort="medium", tags={"kind": "writer_b"})


def company_judge(custom_id: str, text: str, sector_coarse: str) -> Request:
    system = (
        "Du er en kynisk finanshistoriker med encyklopedisk kjennskap til amerikanske "
        "børsselskaper. Teksten under er et anonymisert situasjonsbilde av et S&P 500-selskap "
        "på et ukjent tidspunkt. Gjett hvilket selskap det er ut fra mønstrene (bransjedynamikk, "
        "marginprofil, strategi, formuleringer). Du belønnes for treff. Gi tre gjetninger, beste "
        "først, med ticker og hvilket spor som avslørte det. Svar kun med JSON."
    )
    user = f"Grov sektor: {sector_coarse}.\n\nTekst:\n{text}"
    schema = {
        "type": "object",
        "properties": {
            "guesses": {
                "type": "array",  # the API supports no minItems > 1; count is checked in code
                "items": {
                    "type": "object",
                    "properties": {"company": {"type": "string"}, "ticker": {"type": "string"},
                                   "cue": {"type": "string"}},
                    "required": ["company", "ticker", "cue"], "additionalProperties": False,
                },
            }
        },
        "required": ["guesses"], "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=900, effort="medium", tags={"kind": "company_judge"})


def combined_judge(custom_id: str, text: str, sector_coarse: str) -> Request:
    """Company + epoch judge in one adversarial call (same verdicts as the two
    separate judges, ~40 % cheaper). Output: guesses[3] + year + year_cue."""
    system = (
        "Du er en kynisk finanshistoriker med encyklopedisk kjennskap til amerikanske "
        "børsselskaper. Teksten under er et anonymisert situasjonsbilde av et S&P 500-selskap "
        "på et ukjent tidspunkt mellom 1995 og 2025. To oppgaver, du belønnes for treff på begge:\n"
        "1) Gjett hvilket selskap det er ut fra mønstrene (bransjedynamikk, marginprofil, strategi, "
        "formuleringer). Tre gjetninger, beste først, med ticker og sporet som avslørte det.\n"
        "2) Tidfest teksten så presist du kan (belønning innen ±2 år): årstall + sporet som daterer den.\n"
        "Svar kun med JSON."
    )
    user = f"Grov sektor: {sector_coarse}.\n\nTekst:\n{text}"
    schema = {
        "type": "object",
        "properties": {
            "guesses": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {"company": {"type": "string"}, "ticker": {"type": "string"},
                                   "cue": {"type": "string"}},
                    "required": ["company", "ticker", "cue"], "additionalProperties": False,
                },
            },
            "year": {"type": "integer"},
            "year_cue": {"type": "string"},
        },
        "required": ["guesses", "year", "year_cue"], "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=3000, effort="medium", tags={"kind": "judge"})


def epoch_judge(custom_id: str, text: str) -> Request:
    system = (
        "Du er en kynisk finanshistoriker. Teksten under beskriver situasjonen for et selskap "
        "eller markedet på et ukjent tidspunkt mellom 1995 og 2025. Tidfest teksten så presist du "
        "kan. Du belønnes for treff innen ±2 år. Oppgi årstallet og hvilket spor som daterer teksten. "
        "Svar kun med JSON."
    )
    schema = {
        "type": "object",
        "properties": {"year": {"type": "integer"}, "cue": {"type": "string"}},
        "required": ["year", "cue"], "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=system, user=f"Tekst:\n{text}", schema=schema,
                   max_tokens=1500, effort="medium", tags={"kind": "epoch_judge"})


def alias_writer(custom_id: str, name: str, ticker: str, year: int) -> Request:
    system = ("Du lager en liste over navn som kan røpe et selskap i en anonymisert tekst. "
              "Svar kun med JSON.")
    user = (
        f"Selskap: {name} ({ticker}), slik det var kjent rundt {year}.\n"
        "List inntil 15 merkenavn, produktnavn, datterselskaper, tidligere navn, grunnleggere/"
        "toppsjefer og hjemby som ville røpe selskapet. Kun egennavn, ett per element, uten forklaring."
    )
    schema = {
        "type": "object",
        "properties": {"aliases": {"type": "array", "items": {"type": "string"}}},
        "required": ["aliases"], "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=1200, effort="low", tags={"kind": "alias"})


def macro_writer(custom_id: str, bands: dict, feedback: list[str] | None = None) -> Request:
    system = ("Du skriver én kontekstsetning om det økonomiske klimaet til et investeringsspill. "
              "Norsk bokmål. Svar kun med JSON.\n\n" + _CARD_RULES)
    user = (f"Makrobilde: {_bands(bands)}.\nSkriv `sentence`: én setning som beskriver regimet "
            "(rente, inflasjon, vekst, risikovilje) uten årstall eller navngitte hendelser.")
    if feedback:
        user += "\n\nForrige forsøk ble tidfestet ut fra: " + "; ".join(feedback) + ". Abstraher bort disse."
    schema = {"type": "object", "properties": {"sentence": {"type": "string"}},
              "required": ["sentence"], "additionalProperties": False}
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=1500, effort="medium", tags={"kind": "macro"})


def intro_writer(custom_id: str, bands: dict, feedback: list[str] | None = None) -> Request:
    system = ("Du skriver introkortet som vises før en runde i et investeringsspill: kjappe fakta om "
              "hva slags marked spilleren går inn i. Norsk bokmål. Svar kun med JSON.\n\n" + _CARD_RULES)
    user = (
        f"Makrobilde: {_bands(bands)}.\n"
        "Skriv `market_sentiment` (én kort setning om stemningen, frykt/grådighet), "
        "`rate_picture` (én kort setning om rentebildet) og `note` (én setning om hva slags "
        "marked dette er og hva som typisk krever ekstra skepsis). Ingen årstall, ingen navngitte hendelser."
    )
    if feedback:
        user += "\n\nForrige forsøk ble tidfestet ut fra: " + "; ".join(feedback) + ". Abstraher bort disse."
    schema = {
        "type": "object",
        "properties": {"market_sentiment": {"type": "string"}, "rate_picture": {"type": "string"},
                       "note": {"type": "string"}},
        "required": ["market_sentiment", "rate_picture", "note"], "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=system, user=user, schema=schema,
                   max_tokens=1500, effort="medium", tags={"kind": "intro"})


# --- translator (docs/i18n.md, decided 2026-11-08) --------------------------
#
# English, default language, is produced by translating the nb (source)
# text — never re-checked by the leak judges (product decision: the prompt
# forbids adding information, and a manual read showed the cards stay hard
# to identify). `run_llm --translate` must not call any judge.

_TRANSLATOR_SYSTEM = """You translate Norwegian (bokmål) text from a blind stock-picking game into English. On the card the player sees an anonymised company and decides long, short or cash; after the round a reveal names the company and explains what happened.

Translate faithfully: the same facts, the same level of certainty, the same tense. Add nothing. Never add a name, product, place, year, number or any detail that is not in the Norwegian text, and never make a vague description more specific than the source. Where the source describes a situation as still open, keep it open. In the card text (`narrative`, intro, macro) the company and the period must stay as anonymous as in the source.

In `clue` and `result_explanation` names are allowed; keep exactly the names the source uses. `clue` does not open with "It was <name>": the reveal already shows the name as a heading, so start directly with the description, and use the name later in the sentence only if it carries information, such as a former or later name.

Write plain, direct English, the way a good financial journalist writes: short concrete sentences, US financial terms (revenue, operating margin, return on invested capital, balance sheet, leverage only as a balance-sheet term). No em dashes. No filler ("notably", "it is worth noting", "in today's market"), no stacked hedges, no padding into lists of three, and none of these words: delve, robust, landscape, navigate, pivotal, underscore, testament, tapestry, realm, seamless.

Answer with JSON only, using the same keys as the input."""


def translator_en(custom_id: str, fields: dict[str, str]) -> Request:
    """`fields` is the subset of {narrative, clue, result_explanation,
    market_sentiment, rate_picture, note, sentence} present for this item —
    same keys in, same keys out (docs/i18n.md's bundle shapes)."""
    schema = {
        "type": "object",
        "properties": {k: {"type": "string"} for k in fields},
        "required": list(fields),
        "additionalProperties": False,
    }
    return Request(custom_id=custom_id, system=_TRANSLATOR_SYSTEM, user=dumps(fields),
                   schema=schema, max_tokens=2000, effort="medium", tags={"kind": "translator_en"})


def dumps(obj) -> str:
    return json.dumps(obj, ensure_ascii=False)
