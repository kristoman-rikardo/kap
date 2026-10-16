"""Four simulated players (design §5). They see exactly what the client
sees: intro + anonymized cards. Only the historian tries to identify the
company and the year — the full-card leak test."""

from __future__ import annotations

from backend.llm.client import Request

CUES = ["narrativ", "makro", "tall", "sektor", "intro"]

_COMMON = (
    "Du spiller et blindt investeringsspill. Du får et introkort om markedsklimaet og fem "
    "anonymiserte selskapskort med nøkkeltall fra en ukjent historisk periode. For hvert kort "
    "velger du long (du tror aksjen slår indeksen over horisonten), short (du tror den gjør det "
    "dårligere) eller cash (du tror risikofri rente slår indeksen og kortet er et myntkast). "
    "Poeng er annualisert alpha mot indeks: long gir +alpha, short gir −alpha, cash gir "
    "(risikofri − indeks). Svar kun med JSON."
)

PERSONAS: dict[str, str] = {
    "nybegynner": _COMMON + "\n\nDu er en nybegynner: du leser mest narrativet og stemningen, "
                  "forstår lite av nøkkeltallene og velger litt på magefølelse. Du blir lett revet "
                  "med av optimisme.",
    "verdiinvestor": _COMMON + "\n\nDu er en disiplinert verdiinvestor i Buffett-tradisjonen: "
                     "lave multipler, lav gjeld, høy ROIC og stabile marginer veier tyngst; dyre "
                     "vekstaksjer er du skeptisk til, og du bruker cash når markedet ser overpriset ut.",
    "kvant": _COMMON + "\n\nDu er en kvantitativ forvalter: du vekter vekst (CAGR), ROIC, "
             "marginendring og makroregime (rente, vekst) systematisk, bryr deg lite om narrativ, "
             "og er bevisst på at én garantert vinner og én garantert taper finnes i bunken.",
    "historiker": _COMMON + "\n\nDu er en kynisk finanshistoriker med encyklopedisk kunnskap om "
                  "S&P 500. Før du velger, prøver du å identifisere HVILKET selskap og HVILKET ÅR "
                  "hvert kort er, ut fra alt du ser (makro, tall, sektor, narrativ, intro). Du "
                  "belønnes for treff. Oppgi beste gjetning med ticker, årstall, sikkerhet 0–1 og "
                  "hvilket spor som var avgjørende. Bruk så kunnskapen din om hva som faktisk "
                  "skjedde til å velge.",
}

_CHOICE = {
    "type": "object",
    "properties": {
        "card_no": {"type": "integer"},
        "choice": {"type": "string", "enum": ["long", "short", "cash"]},
        "reasoning": {"type": "string"},
    },
    "required": ["card_no", "choice", "reasoning"],
    "additionalProperties": False,
}
_GUESS = {
    "type": "object",
    "properties": {
        "card_no": {"type": "integer"},
        "company": {"type": "string"},
        "ticker": {"type": "string"},
        "year": {"type": "integer"},
        "confidence": {"type": "number"},
        "decisive_cue": {"type": "string", "enum": CUES},
    },
    "required": ["card_no", "company", "ticker", "year", "confidence", "decisive_cue"],
    "additionalProperties": False,
}


def schema_for(persona: str) -> dict:
    # The API rejects minItems > 1; exactly-five is enforced by parse_choices.
    props = {"choices": {"type": "array", "items": _CHOICE}}
    req = ["choices"]
    if persona == "historiker":
        props["guesses"] = {"type": "array", "items": _GUESS}
        req.append("guesses")
    return {"type": "object", "properties": props, "required": req, "additionalProperties": False}


def player_request(persona: str, batch_text: str, custom_id: str, rep: int) -> Request:
    if persona not in PERSONAS:
        raise KeyError(persona)
    user = f"{batch_text}\n\n(Spilløkt {rep}.) Velg long/short/cash for kort 1–5."
    if persona == "historiker":
        user += " Gi også `guesses` for alle fem kortene."
    # max_tokens covers adaptive thinking: the historian reasons about five
    # identifications and truncated at 1500 (479/480 invalid on run 1).
    return Request(custom_id=custom_id, system=PERSONAS[persona], user=user,
                   schema=schema_for(persona), max_tokens=3500 if persona == "historiker" else 1500,
                   effort="medium", tags={"kind": "sim", "persona": persona})
