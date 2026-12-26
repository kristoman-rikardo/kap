/// Shared fixtures and an in-process API for the app tests.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:kap/l10n/app_localizations.dart';
import 'package:kap/models/choice.dart';
import 'package:kap/models/decision.dart';
import 'package:kap/models/game_card.dart';
import 'package:kap/models/daily_batch.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/models/reveal.dart';
import 'package:kap/services/api_client.dart';

/// Every widget test needs [AppLocalizations] wired up, so this stands in
/// for the real app's `MaterialApp` (06 §14's theme is irrelevant here).
Widget localizedApp(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

// Card payload fields are language-neutral codes (docs/i18n.md); the app
// turns them into words, so the fixtures below use codes, not Norwegian or
// English words.
const sampleCard = GameCard(
  cardNo: 4,
  payload: CardPayload(
    macro: MacroBox(
      rateLevel: 'low',
      rateDirection: 'falling',
      inflationBand: 'moderate',
      gdpBand: 'healthy',
      sectorSentiment: 'pessimistic',
    ),
    fundamentals: Fundamentals(
      pe: null,
      ps: 2.4,
      debtToEquity: 0.9,
      grossMargin: 0.52,
      operatingMargin: -0.05,
      netMargin: -0.08,
      roic: -0.04,
    ),
    growth: Growth(revCagr3y: 0.31, epsCagr3y: 0.0),
    cap: 'small',
    sectorCoarse: 'consumer_cyclical',
    narrative: "A fast-growing company that doesn't turn a profit yet.",
  ),
);

// A realistic /v1/daily payload (decoded exactly like the live response).
// Macro bands and sector_coarse are codes (docs/i18n.md); market_sentiment
// stays free text because the server already localizes it.
const dailyJson = '''
{
  "batch_id": 1, "mode": "junior", "is_daily": true,
  "daily_date": "2026-06-20", "horizon_years": 5,
  "intro": {"market_sentiment": "grådig", "rate_picture": "lave, fallende renter", "note": "n"},
  "cards": [
    {"card_no": 1, "payload": {
      "macro": {"rate_level": "low", "rate_direction": "falling",
                "inflation_band": "moderate", "gdp_band": "healthy", "sector_sentiment": "optimistic"},
      "fundamentals": {"pe": 18.4, "ps": 3.1, "debt_to_equity": 0.6,
                       "gross_margin": 0.41, "operating_margin": 0.22, "net_margin": 0.15, "roic": 0.19},
      "growth": {"rev_cagr_3y": 0.12, "eps_cagr_3y": 0.09},
      "cap": "mid", "sector_coarse": "technology", "narrative": "n1"}},
    {"card_no": 2, "payload": {
      "macro": {"rate_level": "low", "rate_direction": "falling",
                "inflation_band": "moderate", "gdp_band": "healthy", "sector_sentiment": "pessimistic"},
      "fundamentals": {"pe": null, "ps": 2.4, "debt_to_equity": 0.9,
                       "gross_margin": 0.52, "operating_margin": -0.05, "net_margin": -0.08, "roic": -0.04},
      "growth": {"rev_cagr_3y": 0.31, "eps_cagr_3y": 0.0},
      "cap": "small", "sector_coarse": "consumer_cyclical", "narrative": "n2"}}
  ]
}
''';

const sampleReveal = Reveal(
  sessionId: 1,
  score: -28,
  bonus: 0,
  hitRate: 0.5,
  benchmark: Benchmark(rmCum: 0.60, rm: 0.0986, rf: 0.0155, alphaCash: -0.0830),
  decisionDate: '2014-06-02',
  horizonYears: 5,
  cards: [
    RevealCard(
      cardNo: 1,
      ticker: 'CORX',
      name: 'Corex Systems',
      choice: Choice.long,
      rCum: 1.80,
      r: 0.2287,
      alpha: 0.1301,
      a: 0.1301,
      points: 70,
      clue: 'clue-1',
      companyId: 101,
    ),
    RevealCard(
      cardNo: 2,
      ticker: 'MERI',
      name: 'Meridian Energy Partners',
      choice: Choice.cash,
      rCum: -0.45,
      r: -0.1127,
      alpha: -0.2113,
      a: -0.0830,
      points: -50,
      clue: 'clue-2',
      companyId: 102,
    ),
  ],
  ideal: Ideal(
    choices: [
      IdealChoice(cardNo: 1, choice: Choice.long),
      IdealChoice(cardNo: 2, choice: Choice.short),
    ],
    score: 160,
  ),
);

// The three levels to beat (docs/reveal.md §2). Scores sit above
// sampleReveal.score (-28) so none is beaten and the row text never grows
// a trailing checkmark, which keeps the label/score assertions exact.
const revealTargets = [
  RevealTarget(key: 'index', stars: 1, score: 0),
  RevealTarget(key: 'oracle', stars: 2, score: 50),
  RevealTarget(key: 'lucky', stars: 3, score: 100, persona: 'redditor'),
];

const revealJson = '''
    {"session_id": 9, "score": -28.0, "bonus": 0.0, "hit_rate": 0.5,
     "benchmark": {"R_m": 0.60, "r_m": 0.0986, "r_f": 0.0155, "alpha_cash": -0.0830},
     "decision_date": "2014-06-02", "horizon_years": 5,
     "cards": [
       {"card_no": 1, "ticker": "CORX", "name": "Corex Systems",
        "choice": "long", "R": 1.80, "r": 0.2287, "alpha": 0.1301,
        "a": 0.1301, "points": 70, "clue": "clue-1", "event": null,
        "company_id": 101}
     ],
     "ideal": {"choices": [{"card_no": 1, "choice": "long"}], "score": 70},
     "manager_extra": null}
  ''';

/// In-process stand-in for the backend so the full loop can run in a widget
/// test without networking. Records what was submitted.
class FakeApi extends ApiClient {
  FakeApi({this.stats, this.statsSequence, this.dailyError, this.submitError});

  int? submittedBatchId;
  List<Decision>? submitted;
  MeStats? stats;

  /// When set, getDaily() throws this instead of returning the fixture.
  Object? dailyError;

  /// When set, submitBatch() throws this (after recording the submission).
  Object? submitError;

  /// When set, getDaily() returns this instead of the fixture.
  DailyBatch? daily;

  /// When set, successive getStats() calls return successive entries (the
  /// last repeats) — models the count changing after a round is played.
  List<MeStats>? statsSequence;
  int statsCalls = 0;

  @override
  Future<DailyBatch> getDaily() async {
    if (dailyError != null) throw dailyError!;
    return daily ??
        DailyBatch.fromJson(jsonDecode(dailyJson) as Map<String, dynamic>);
  }

  @override
  Future<Reveal> submitBatch(int batchId, List<Decision> decisions) async {
    submittedBatchId = batchId;
    submitted = decisions;
    if (submitError != null) throw submitError!;
    return sampleReveal;
  }

  @override
  Future<MeStats> getStats() async {
    final seq = statsSequence;
    if (seq != null) {
      final value = seq[statsCalls.clamp(0, seq.length - 1)];
      statsCalls++;
      return value;
    }
    return stats ?? const MeStats(streak: 0, roundsPlayed: 0, dailyPlayedToday: false, recent: []);
  }
}

/// Captures the request instead of hitting the network and answers with a
/// configurable status + JSON body.
class CapturingAdapter implements HttpClientAdapter {
  CapturingAdapter({this.status = 200, this.body = '{"status":"ok"}'});

  final int status;
  final String body;
  RequestOptions? captured;

  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async {
    captured = options;
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
