"""M.O.A.T. backend — FastAPI application.

CP 2.3: the loop runs against the database. `/v1/daily` serves the live
daily batch from game_batches/batch_cards, and submit scores from the frozen
truth rows (02 §8.1) and logs game_sessions + decisions (02 §9). All DB
access goes through the Repo dependency — tests inject a FakeRepo.

CP 4.2: one attempt per user per daily (02 §9). A second submit on the same
daily returns 409 DAILY_ALREADY_PLAYED with the existing reveal (05 §4.3,
§6), and `/v1/daily` short-circuits to `already_played: true` + reveal
(05 §4.1) when the user already has a session on the live batch.
"""

import datetime as dt
import os

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from backend.auth import AuthError, current_user
from backend.career import ITEMS, LEVELS, SHOP, STARS_TO_NEXT, progress, round_money
from backend.i18n import localize_card_payload, localize_intro, localize_text, normalize_lang
from backend.repo import (
    AlreadyPlayed,
    BatchMeta,
    PlayedSession,
    Repo,
    TruthRow,
    get_repo,
)
from backend.schemas import (
    Benchmark,
    BuyRequest,
    Calls,
    Card,
    CardPayload,
    CardTools,
    Career,
    Certificate,
    DailyBatch,
    Ideal,
    IdealChoice,
    Intro,
    LevelState,
    MeStats,
    Others,
    Reveal,
    RevealCard,
    RevealTarget,
    SessionSummary,
    ShopItem,
    SubmitRequest,
)
from backend.stats import compute_streak
from backend.scoring import (
    BenchmarkTruth,
    CardTruth,
    blind_best_score,
    ideal_junior_choices,
    round_targets,
    score_junior,
    stars_earned,
)

# Fewer than this and "you beat 100% of 1 player" says nothing.
MIN_OTHERS = 5

app = FastAPI(title="M.O.A.T. API", version="0.1.0")

# The web build runs on another origin than the API. Auth is a bearer token, not
# a cookie, so an open default for localhost plus an explicit list is enough.
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o for o in os.environ.get("MOAT_WEB_ORIGINS", "").split(",") if o],
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_methods=["GET", "POST"],
    allow_headers=["Authorization", "Content-Type"],
)


class ApiError(Exception):
    """Feil med maskinlesbar 05 §6-konvolutt:
    `{ "error": { "code", "message", "detail" } }`."""

    def __init__(
        self, status_code: int, code: str, message: str, detail: dict | None = None
    ) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message
        self.detail = detail


@app.exception_handler(ApiError)
def api_error_handler(request: Request, exc: ApiError) -> JSONResponse:
    error: dict = {"code": exc.code, "message": exc.message}
    if exc.detail is not None:
        error["detail"] = exc.detail
    return JSONResponse(status_code=exc.status_code, content={"error": error})


@app.exception_handler(AuthError)
def auth_error_handler(request: Request, exc: AuthError) -> JSONResponse:
    """401 med maskinlesbar 05 §6-konvolutt."""
    return JSONResponse(
        status_code=401,
        content={"error": {"code": "INVALID_TOKEN", "message": exc.message}},
    )


@app.get("/health")
def health() -> dict[str, str]:
    """Liveness probe — returns 200 with a small JSON body."""
    return {"status": "ok"}


@app.get("/v1/daily", response_model=DailyBatch)
def daily(
    lang: str = "en",
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> DailyBatch:
    """Dagens runde fra databasen (05 §4.1). Aldri navn/ticker/epoke i
    kort-grenen. Har brukeren alt spilt dagens batch, kortsluttes det til
    `already_played: true` + eksisterende reveal (ingen ny scoring).

    `lang` (docs/i18n.md): `en` (default) or `nb`; missing/unknown -> `en`.
    Label fields (macro bands, sector_coarse) are always codes; text fields
    are picked per lang, falling back to Norwegian when English is missing.
    """
    lang = normalize_lang(lang)
    live = repo.get_live_daily()
    if live is None:
        raise ApiError(404, "NO_DAILY", "Ingen aktiv daglig runde")
    meta, cards = live
    played = repo.get_user_session_for_batch(user_id, meta.batch_id)
    return DailyBatch(
        batch_id=meta.batch_id,
        mode=meta.mode,
        is_daily=True,
        daily_date=str(meta.daily_date),
        horizon_years=meta.horizon_years,
        intro=Intro(**localize_intro(meta.intro, meta.intro_en, lang)),
        cards=_localize_cards(cards, lang),
        already_played=played is not None,
        reveal=(
            None
            if played is None
            else _with_others(
                repo, user_id, meta,
                _reveal_for_session(meta, repo.get_batch_truth(meta.batch_id), played, lang),
            )
        ),
    )


def _localize_cards(cards: list[dict], lang: str) -> list[Card]:
    return [
        Card(card_no=c["card_no"], payload=CardPayload(**localize_card_payload(c["payload"], lang)))
        for c in cards
    ]


@app.get("/v1/me/stats", response_model=MeStats)
def me_stats(
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> MeStats:
    """Streak, historikk og dagens tilstand (05 §4.5) — hjemskjermens kilde.

    «Spilt i dag» = sesjonen på dagens live daily-batch (maks én, 02 §9).
    """
    sessions = repo.get_user_sessions(user_id)
    today = dt.date.today()
    live = repo.get_live_daily()
    today_batch_id = live[0].batch_id if live else None
    todays = [s for s in sessions if s.batch_id == today_batch_id]
    return MeStats(
        streak=compute_streak(
            {s.daily_date for s in sessions if s.daily_date}, today
        ),
        rounds_played=len(sessions),
        daily_played_today=bool(todays),
        today_score=todays[0].score if todays else None,
        recent=[
            SessionSummary(
                session_id=s.session_id,
                batch_id=s.batch_id,
                daily_date=None if s.daily_date is None else str(s.daily_date),
                submitted_at=(
                    None if s.submitted_at is None else s.submitted_at.isoformat()
                ),
                score=s.score,
                hit_rate=s.hit_rate,
                level=s.level,
            )
            for s in sessions[:10]
        ],
    )


@app.post("/v1/batches/{batch_id}/submit", response_model=Reveal)
def submit(
    batch_id: int,
    request: SubmitRequest,
    lang: str = "en",
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> Reveal:
    """Scorer valgene mot frossen fasit og logger sesjonen (05 §4.3).

    Daily: ett forsøk per bruker (02 §9). Re-submit gir 409
    DAILY_ALREADY_PLAYED med den eksisterende revealen i `detail` — samme
    reveal, ikke ny scoring. Øvingsbatcher (is_daily=false) har fri replay.

    `lang` (docs/i18n.md): localizes the reveal's `clue` text, including in
    the 409 `detail`.
    """
    lang = normalize_lang(lang)
    meta = repo.get_batch_meta(batch_id)
    if meta is None:
        raise HTTPException(status_code=404, detail="Ukjent batch")
    if meta.status != "live":
        raise HTTPException(status_code=409, detail="Batchen er ikke aktiv")

    if meta.level is not None and meta.level > _progress(repo, user_id).level:
        raise ApiError(403, "LEVEL_LOCKED", "Nivået er ikke åpnet ennå")

    truth = repo.get_batch_truth(batch_id)
    if meta.is_daily or meta.level is not None:
        played = repo.get_user_session_for_batch(user_id, batch_id)
        if played is not None:
            raise _already_played(meta, truth, played, lang)

    expected = {t.card_no for t in truth}
    got = [c.card_no for c in request.choices]
    if sorted(got) != sorted(expected):
        raise HTTPException(
            status_code=400,
            detail=f"Forventet ett valg for hvert av kortene {sorted(expected)}",
        )

    benchmark = BenchmarkTruth(
        R_m=meta.R_m_cum, R_f=meta.R_f_cum, horizon_years=meta.horizon_years
    )
    card_truths = [CardTruth(card_no=t.card_no, R=t.ret_cum) for t in truth]
    result = score_junior(
        card_truths,
        {c.card_no: c.choice for c in request.choices},
        benchmark,
    )
    ideal = ideal_junior_choices(card_truths, benchmark)
    ideal_result = score_junior(card_truths, ideal, benchmark)
    stars = stars_earned(result.score, _targets(meta, truth, ideal_result))

    try:
        session_id = repo.record_session(
            user_id=user_id,
            batch_id=batch_id,
            mode=meta.mode,
            score=result.score,
            bonus=result.bonus,
            hit_rate=result.hit_rate,
            choices=request.choices,
            is_daily=meta.is_daily,
            level=meta.level,
            stars=stars,
            money=round_money(result.score, stars),
        )
    except AlreadyPlayed:
        # Tapte kappløpet mot en samtidig submit: uq_session_daily avviste
        # raden. Svar som om den vinnende sesjonen var den første.
        played = repo.get_user_session_for_batch(user_id, batch_id)
        if played is None:  # pragma: no cover — kan ikke skje etter en kollisjon
            raise HTTPException(status_code=409, detail="Dagens runde er alt spilt")
        raise _already_played(meta, truth, played, lang)
    return _with_others(
        repo, user_id, meta, _build_reveal(session_id, meta, truth, result, ideal, ideal_result, lang)
    )


def _with_others(repo: Repo, user_id: str, meta: BatchMeta, reveal: Reveal) -> Reveal:
    if not meta.is_daily:
        return reveal
    players, below = repo.others(user_id, meta.batch_id, reveal.score)
    if players < MIN_OTHERS:
        return reveal
    return reveal.model_copy(update={"others": Others(players=players, beaten=below / players)})


@app.get("/v1/batches/{batch_id}/result", response_model=DailyBatch)
def result(
    batch_id: int,
    lang: str = "en",
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> DailyBatch:
    """A round the player has finished, with files and answers, for the logbook."""
    lang = normalize_lang(lang)
    meta = repo.get_batch_meta(batch_id)
    played = meta and repo.get_user_session_for_batch(user_id, batch_id)
    if not played:
        raise ApiError(404, "NOT_PLAYED", "Du har ikke spilt denne runden")
    reveal = _reveal_for_session(meta, repo.get_batch_truth(batch_id), played, lang)
    return DailyBatch(
        batch_id=batch_id, mode=meta.mode, is_daily=meta.is_daily, level=meta.level,
        daily_date=None if meta.daily_date is None else str(meta.daily_date),
        horizon_years=meta.horizon_years,
        intro=Intro(**localize_intro(meta.intro, meta.intro_en, lang)),
        cards=_localize_cards(repo.get_cards(batch_id), lang),
        already_played=True, reveal=_with_others(repo, user_id, meta, reveal),
    )


def _already_played(
    meta: BatchMeta, truth: list[TruthRow], played: PlayedSession, lang: str
) -> ApiError:
    """409 + eksisterende reveal (05 §4.3, konvolutt 05 §6)."""
    reveal = _reveal_for_session(meta, truth, played, lang)
    return ApiError(
        409,
        "DAILY_ALREADY_PLAYED",
        "Dagens runde er allerede spilt — her er resultatet ditt",
        detail=reveal.model_dump(mode="json"),
    )


def _reveal_for_session(
    meta: BatchMeta, truth: list[TruthRow], played: PlayedSession, lang: str
) -> Reveal:
    """Gjenskap revealen for en lagret sesjon. Motoren er deterministisk
    over frossen truth, så re-scoring av de lagrede valgene gir nøyaktig
    samme reveal som ved første submit — uten å lagre reveal-JSON."""
    benchmark = BenchmarkTruth(
        R_m=meta.R_m_cum, R_f=meta.R_f_cum, horizon_years=meta.horizon_years
    )
    card_truths = [CardTruth(card_no=t.card_no, R=t.ret_cum) for t in truth]
    result = score_junior(
        card_truths, {c.card_no: c.choice for c in played.choices}, benchmark
    )
    ideal = ideal_junior_choices(card_truths, benchmark)
    ideal_result = score_junior(card_truths, ideal, benchmark)
    return _build_reveal(
        played.session_id, meta, truth, result, ideal, ideal_result, lang
    )


def _build_reveal(
    session_id: int,
    meta: BatchMeta,
    truth: list[TruthRow],
    result,
    ideal: dict[int, str],
    ideal_result,
    lang: str,
) -> Reveal:
    """01 §7-kontrakten fra frosne truth-rader + scoringmotorens output."""
    truth_by_no = {t.card_no: t for t in truth}
    targets = _targets(meta, truth, ideal_result)
    stars = stars_earned(result.score, targets)
    return Reveal(
        session_id=session_id,
        score=result.score,
        bonus=result.bonus,
        hit_rate=result.hit_rate,
        benchmark=Benchmark(
            R_m=meta.R_m_cum,
            r_m=result.r_m,
            r_f=result.r_f,
            alpha_cash=result.alpha_cash,
        ),
        decision_date=str(meta.decision_date),
        horizon_years=meta.horizon_years,
        cards=[
            RevealCard(
                card_no=c.card_no,
                ticker=truth_by_no[c.card_no].ticker,
                name=truth_by_no[c.card_no].name,
                choice=c.choice,  # type: ignore[arg-type]  # validert av motoren
                R=c.R,
                r=c.r,
                alpha=c.alpha,
                a=c.a,
                points=c.points,
                clue=localize_text(
                    truth_by_no[c.card_no].clue, truth_by_no[c.card_no].clue_en, lang
                ),
                story=localize_text(
                    truth_by_no[c.card_no].story, truth_by_no[c.card_no].story_en, lang
                ),
                event=(
                    None
                    if truth_by_no[c.card_no].event == "none"
                    else truth_by_no[c.card_no].event  # type: ignore[arg-type]
                ),
                company_id=truth_by_no[c.card_no].company_id,
            )
            for c in result.cards
        ],
        ideal=Ideal(
            choices=[
                IdealChoice(card_no=no, choice=choice)  # type: ignore[arg-type]
                for no, choice in sorted(ideal.items())
            ],
            score=ideal_result.score,
        ),
        targets=[
            RevealTarget(key=t.key, stars=t.stars, score=t.score, persona=t.persona)  # type: ignore[arg-type]
            for t in targets
        ],
        stars=stars,
        money=round_money(result.score, stars),
        level=meta.level,
    )


def _targets(meta: BatchMeta, truth: list[TruthRow], ideal_result):
    blind = blind_best_score(
        [CardTruth(card_no=t.card_no, R=t.ret_cum) for t in truth],
        BenchmarkTruth(R_m=meta.R_m_cum, R_f=meta.R_f_cum, horizon_years=meta.horizon_years),
    )
    return round_targets(ideal_result.score, meta.batch_id, blind_best=blind)


# --- Career and office (backend/career.py has the rules) ---------------------


def _progress(repo: Repo, user_id: str, items: dict[str, int] | None = None):
    sessions = repo.get_user_sessions(user_id, limit=100_000)
    prices = (repo.get_items(user_id) if items is None else items).values()
    return progress(((s.level, s.stars, s.money) for s in sessions), prices)


@app.get("/v1/career", response_model=Career)
def career(user_id: str = Depends(current_user), repo: Repo = Depends(get_repo)) -> Career:
    items = repo.get_items(user_id)
    p = _progress(repo, user_id, items)
    counts = repo.level_counts(user_id)
    return Career(
        level=p.level,
        money=p.money,
        levels=[
            LevelState(
                level=lv, open=lv <= p.level, stars=p.stars[lv],
                stars_to_next=STARS_TO_NEXT.get(lv),
                played=counts.get(lv, (0, 0))[0], rounds=counts.get(lv, (0, 0))[1],
            )
            for lv in LEVELS
        ],
        shop=[
            ShopItem(key=i.key, price=i.price, min_level=i.min_level, tool=i.tool, owned=i.key in items)
            for i in SHOP
        ],
        certificates=[Certificate(name=n, ret=r) for n, r in repo.best_buys(user_id)],
        calls=[Calls(choice=c, right=a, total=b) for c, (a, b) in sorted(repo.call_record(user_id).items())],  # type: ignore[arg-type]
    )


@app.get("/v1/levels/{level}/next", response_model=DailyBatch)
def next_round(
    level: int,
    lang: str = "en",
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> DailyBatch:
    """The player's next round on an open level, with what their tools show."""
    lang = normalize_lang(lang)
    items = repo.get_items(user_id)
    if level not in LEVELS or level > _progress(repo, user_id, items).level:
        raise ApiError(403, "LEVEL_LOCKED", "Nivået er ikke åpnet ennå")
    found = repo.next_level_round(user_id, level)
    if found is None:
        raise ApiError(404, "LEVEL_EMPTY", "Ingen flere saker på dette nivået")
    meta, cards = found
    tools = []
    if items.keys() & {"textbook", "fax", "terminal"}:
        tools = [
            CardTools(
                card_no=no,
                marks=d["marks"] if "textbook" in items else None,
                sector=d["sector"] if "fax" in items else None,
                history=d["history"] if "terminal" in items else None,
            )
            for no, d in sorted(repo.get_dossiers(meta.batch_id).items())
        ]
    return DailyBatch(
        batch_id=meta.batch_id, mode=meta.mode, is_daily=False, level=level,
        horizon_years=meta.horizon_years,
        intro=Intro(**localize_intro(meta.intro, meta.intro_en, lang)),
        cards=_localize_cards(cards, lang), tools=tools,
    )


@app.post("/v1/office/buy", response_model=Career)
def buy(
    request: BuyRequest,
    user_id: str = Depends(current_user),
    repo: Repo = Depends(get_repo),
) -> Career:
    item = ITEMS.get(request.item)
    why = "UNKNOWN_ITEM" if item is None else repo.buy_item(user_id, item)
    if why is not None:
        raise ApiError(404 if why == "UNKNOWN_ITEM" else 409, why, "Kan ikke kjøpe denne")
    return career(user_id, repo)
