import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kap/l10n/app_localizations.dart';
import 'package:kap/l10n/app_localizations_en.dart';
import 'package:kap/l10n/app_localizations_nb.dart';
import 'package:kap/l10n/code_labels.dart';
import 'package:kap/l10n/number_format.dart';
import 'package:kap/models/choice.dart';
import 'package:kap/models/decision.dart';
import 'package:kap/models/game_card.dart';
import 'package:kap/models/daily_batch.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/models/reveal.dart';
import 'package:kap/screens/daily_screen.dart';
import 'package:kap/screens/home_screen.dart';
import 'package:kap/screens/reveal_screen.dart';
import 'package:kap/services/api_client.dart';
import 'package:kap/services/locale_controller.dart';
import 'package:kap/widgets/game_card_view.dart';

/// Every widget test needs [AppLocalizations] wired up, so this stands in
/// for the real app's `MaterialApp` (06 §14's theme is irrelevant here).
Widget _localizedApp(Widget home, {Locale locale = const Locale('en')}) {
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
const _sampleCard = GameCard(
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
const _dailyJson = '''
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

const _sampleReveal = Reveal(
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
// _sampleReveal.score (-28) so none is beaten and the row text never grows
// a trailing checkmark, which keeps the label/score assertions exact.
const _revealTargets = [
  RevealTarget(key: 'index', stars: 1, score: 0),
  RevealTarget(key: 'oracle', stars: 2, score: 50),
  RevealTarget(key: 'lucky', stars: 3, score: 100, persona: 'redditor'),
];

const _revealJson = '''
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
class _FakeApi extends ApiClient {
  _FakeApi({this.stats, this.statsSequence, this.dailyError, this.submitError});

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
        DailyBatch.fromJson(jsonDecode(_dailyJson) as Map<String, dynamic>);
  }

  @override
  Future<Reveal> submitBatch(int batchId, List<Decision> decisions) async {
    submittedBatchId = batchId;
    submitted = decisions;
    if (submitError != null) throw submitError!;
    return _sampleReveal;
  }

  @override
  Future<MeStats> getStats() async {
    final seq = statsSequence;
    if (seq != null) {
      final value = seq[statsCalls.clamp(0, seq.length - 1)];
      statsCalls++;
      return value;
    }
    return stats!;
  }
}

/// Captures the request instead of hitting the network and answers with a
/// configurable status + JSON body.
class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter({this.status = 200, this.body = '{"status":"ok"}'});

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

void main() {
  test('ApiClient applies the dev base URL', () {
    expect(ApiClient().baseUrl, 'http://127.0.0.1:8000');
  });

  test('ApiClient attaches the Supabase bearer token to requests', () async {
    final adapter = _CapturingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = adapter;
    final api = ApiClient(dio: dio, tokenProvider: () async => 'jwt-123');

    await api.health();

    expect(adapter.captured!.headers['Authorization'], 'Bearer jwt-123');
  });

  test(
    'ApiClient sends ?lang= on getDaily and submitBatch (docs/i18n.md)',
    () async {
      final dailyAdapter = _CapturingAdapter(body: _dailyJson);
      final dailyDio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = dailyAdapter;
      final dailyApi = ApiClient(dio: dailyDio, tokenProvider: () async => 't')
        ..lang = 'nb';
      await dailyApi.getDaily();
      expect(dailyAdapter.captured!.queryParameters['lang'], 'nb');

      final submitAdapter = _CapturingAdapter(body: _revealJson);
      final submitDio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = submitAdapter;
      final submitApi = ApiClient(
        dio: submitDio,
        tokenProvider: () async => 't',
      )..lang = 'en';
      await submitApi.submitBatch(1, const [
        Decision(cardNo: 1, choice: Choice.long),
      ]);
      expect(submitAdapter.captured!.queryParameters['lang'], 'en');
    },
  );

  test('DailyBatch.fromJson maps snake_case keys, *_cagr_3y, and null pe', () {
    final batch = DailyBatch.fromJson(
      jsonDecode(_dailyJson) as Map<String, dynamic>,
    );

    expect(batch.batchId, 1);
    expect(batch.isDaily, true);
    expect(batch.horizonYears, 5);
    expect(batch.intro.marketSentiment, 'grådig');
    expect(batch.cards.length, 2);

    final c1 = batch.cards[0].payload;
    expect(c1.sectorCoarse, 'technology');
    expect(c1.fundamentals.pe, 18.4);
    expect(
      c1.growth.revCagr3y,
      0.12,
    ); // would be null if the @JsonKey were wrong

    final c2 = batch.cards[1].payload;
    expect(c2.fundamentals.pe, isNull); // negative-EPS card
    expect(c2.growth.epsCagr3y, 0.0);
  });

  test(
    'Reveal.fromJson maps R vs r, benchmark keys, choice enum and nulls',
    () {
      const revealJson = '''
    {
      "session_id": 1, "score": -28.0, "bonus": 0.0, "hit_rate": 0.5,
      "benchmark": {"R_m": 0.60, "r_m": 0.0986, "r_f": 0.0155, "alpha_cash": -0.0830},
      "decision_date": "2014-06-02", "horizon_years": 5,
      "cards": [
        {"card_no": 3, "ticker": "HLVX", "name": "Halvex Pharmaceuticals",
         "choice": "cash", "R": 0.75, "r": 0.1184, "alpha": 0.0199,
         "a": -0.0830, "points": -42.0, "clue": "c",
         "event": null, "company_id": 103}
      ],
      "ideal": {"choices": [{"card_no": 3, "choice": "long"}], "score": 338.0}
    }
    ''';
      final reveal = Reveal.fromJson(
        jsonDecode(revealJson) as Map<String, dynamic>,
      );

      expect(reveal.score, -28.0);
      expect(reveal.hitRate, 0.5);
      expect(reveal.decisionDate, '2014-06-02');
      expect(reveal.benchmark.rmCum, 0.60); // "R_m", not the snake-cased guess
      expect(reveal.benchmark.rm, 0.0986);
      expect(reveal.benchmark.alphaCash, -0.0830);

      final card = reveal.cards.single;
      expect(card.choice, Choice.cash);
      expect(card.rCum, 0.75); // capital "R"
      expect(card.r, 0.1184); // lower "r" stays distinct
      expect(card.event, isNull);
      expect(reveal.ideal.choices.single.choice, Choice.long);
    },
  );

  test('Decision.toJson writes snake_case keys and the enum by name', () {
    const decision = Decision(cardNo: 2, choice: Choice.short, responseMs: 900);
    expect(decision.toJson(), {
      'card_no': 2,
      'choice': 'short',
      'weight': null,
      'response_ms': 900,
    });
  });

  test('AppNumberFormat: nb uses a comma and a spaced "%", en does not '
      '(docs/i18n.md)', () {
    final en = AppNumberFormat('en');
    final nb = AppNumberFormat('nb');

    expect(en.percent(0.12), '12%');
    // nb's CLDR percent pattern separates the number from "%" with a
    // non-breaking space (U+00A0), not an ordinary space.
    expect(nb.percent(0.12), '12 %');
    expect(en.decimal(2.4), '2.4');
    expect(nb.decimal(2.4), '2,4');
    expect(en.signedPercent(0.13), '+13.0%');
    expect(en.signedPercent(-0.08), '−8.0%');
    expect(en.signedDecimal(70), '+70');
    expect(en.signedDecimal(-50), '−50');
  });

  test(
    'code-to-label mappers cover every code in docs/i18n.md, both languages, '
    'and fall back to the raw value for an unknown code',
    () {
      for (final l10n in [AppLocalizationsEn(), AppLocalizationsNb()]) {
        expect(macroRateLevelLabel(l10n, 'low'), l10n.macroRateLevelLow);
        expect(
          macroRateLevelLabel(l10n, 'neutral'),
          l10n.macroRateLevelNeutral,
        );
        expect(macroRateLevelLabel(l10n, 'high'), l10n.macroRateLevelHigh);
        expect(macroRateLevelLabel(l10n, 'unknown'), l10n.macroBandUnknown);
        expect(macroRateLevelLabel(l10n, 'made_up'), 'made_up');

        expect(
          macroRateDirectionLabel(l10n, 'rising'),
          l10n.macroRateDirectionRising,
        );
        expect(
          macroRateDirectionLabel(l10n, 'flat'),
          l10n.macroRateDirectionFlat,
        );
        expect(
          macroRateDirectionLabel(l10n, 'falling'),
          l10n.macroRateDirectionFalling,
        );
        expect(
          macroRateDirectionLabel(l10n, 'unknown'),
          l10n.macroBandUnknown,
        );
        expect(macroRateDirectionLabel(l10n, 'made_up'), 'made_up');

        expect(
          macroInflationBandLabel(l10n, 'low'),
          l10n.macroInflationBandLow,
        );
        expect(
          macroInflationBandLabel(l10n, 'moderate'),
          l10n.macroInflationBandModerate,
        );
        expect(
          macroInflationBandLabel(l10n, 'elevated'),
          l10n.macroInflationBandElevated,
        );
        expect(
          macroInflationBandLabel(l10n, 'high'),
          l10n.macroInflationBandHigh,
        );
        expect(
          macroInflationBandLabel(l10n, 'unknown'),
          l10n.macroBandUnknown,
        );
        expect(macroInflationBandLabel(l10n, 'made_up'), 'made_up');

        expect(
          macroGdpBandLabel(l10n, 'contraction'),
          l10n.macroGdpBandContraction,
        );
        expect(macroGdpBandLabel(l10n, 'weak'), l10n.macroGdpBandWeak);
        expect(macroGdpBandLabel(l10n, 'healthy'), l10n.macroGdpBandHealthy);
        expect(macroGdpBandLabel(l10n, 'strong'), l10n.macroGdpBandStrong);
        expect(macroGdpBandLabel(l10n, 'unknown'), l10n.macroBandUnknown);
        expect(macroGdpBandLabel(l10n, 'made_up'), 'made_up');

        expect(
          sectorSentimentLabel(l10n, 'pessimistic'),
          l10n.sectorSentimentPessimistic,
        );
        expect(
          sectorSentimentLabel(l10n, 'cautious'),
          l10n.sectorSentimentCautious,
        );
        expect(
          sectorSentimentLabel(l10n, 'neutral'),
          l10n.sectorSentimentNeutral,
        );
        expect(
          sectorSentimentLabel(l10n, 'optimistic'),
          l10n.sectorSentimentOptimistic,
        );
        expect(
          sectorSentimentLabel(l10n, 'euphoric'),
          l10n.sectorSentimentEuphoric,
        );
        expect(sectorSentimentLabel(l10n, 'made_up'), 'made_up');

        const sectorCoarseCodes = [
          'materials',
          'communication',
          'consumer_cyclical',
          'consumer_defensive',
          'energy',
          'financials',
          'healthcare',
          'industrials',
          'real_estate',
          'technology',
          'tech_semiconductors',
          'tech_software',
          'tech_services',
          'tech_hardware',
          'utilities',
          'tech_other',
          'other', // legacy labels without a mapping (backend contract addition)
        ];
        for (final code in sectorCoarseCodes) {
          final label = sectorCoarseLabel(l10n, code);
          expect(label, isNot(code)); // actually mapped, not a fallthrough
          expect(label, isNotEmpty);
        }
        expect(sectorCoarseLabel(l10n, 'made_up'), 'made_up');

        for (final code in ['mega', 'large', 'mid', 'small']) {
          expect(capLabel(l10n, code), isNot(code));
        }
        expect(capLabel(l10n, 'made_up'), 'made_up');

        expect(choiceLabel(l10n, Choice.long), l10n.choiceLong);
        expect(choiceLabel(l10n, Choice.short), l10n.choiceShort);
        expect(choiceLabel(l10n, Choice.cash), l10n.choiceCash);
        // docs/reveal.md §5: the relative bet is never called "Short".
        expect(l10n.choiceShort, isNot('Short'));
        expect(l10n.dailyShortButton, l10n.choiceShort);
      }
    },
  );

  test(
    'stripTrailingSentencePunctuation never doubles a full stop '
    '(coordinator-reported bug: "kjøpsmuligheter..")',
    () {
      expect(
        stripTrailingSentencePunctuation('Growing optimism.'),
        'Growing optimism',
      );
      expect(
        stripTrailingSentencePunctuation('kjøpsmuligheter..'),
        'kjøpsmuligheter',
      );
      expect(
        stripTrailingSentencePunctuation('No trailing punctuation'),
        'No trailing punctuation',
      );
      expect(stripTrailingSentencePunctuation('Excited!'), 'Excited');
      expect(stripTrailingSentencePunctuation('  padded.  '), 'padded');
    },
  );

  testWidgets(
    'DailyScreen intro never doubles punctuation when market_sentiment '
    'already ends with a period, in either locale',
    (WidgetTester tester) async {
      final batch = const DailyBatch(
        batchId: 1,
        mode: 'junior',
        isDaily: true,
        dailyDate: '2026-11-08',
        horizonYears: 5,
        intro: Intro(
          marketSentiment: 'Growing optimism.',
          ratePicture: 'r',
          note: 'Cards reflect a mild recovery.',
        ),
        cards: [_sampleCard],
      );

      await tester.pumpWidget(
        _localizedApp(DailyScreen(apiClient: _FakeApi()..daily = batch)),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Market: Growing optimism. Cards reflect a mild recovery.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.textContaining('..', findRichText: true), findsNothing);

      await tester.pumpWidget(
        _localizedApp(
          DailyScreen(apiClient: _FakeApi()..daily = batch),
          locale: const Locale('nb'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Marked: Growing optimism. Cards reflect a mild recovery.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.textContaining('..', findRichText: true), findsNothing);
    },
  );

  testWidgets('RevealView shows score, names, cash badge and fasit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(body: RevealView(reveal: _sampleReveal, onReplay: () {})),
      ),
    );
    // Let the staggered flips run to completion so face-up content exists.
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Chart-first: the alpha headline and the you-vs-index chart lead.
    expect(find.textContaining('/yr'), findsWidgets);
    expect(find.text('You vs. the index'), findsOneWidget);
    // The game score is a compact strip, not the headline.
    expect(find.textContaining('−28 points'), findsOneWidget);
    expect(find.textContaining('Corex Systems'), findsOneWidget);
    expect(find.text('You picked Long'), findsOneWidget);
    // Each card carries its own fasit; a matching call gets the check mark.
    expect(find.text('Best call: Long ✓'), findsOneWidget);
    expect(find.text('Best call: Underweight'), findsOneWidget);
    // Cash on a falling stock earns the avoided-loss marker (01 §3.2).
    expect(find.text('✓ Avoided a loss'), findsOneWidget);
  });

  testWidgets('RevealView renders in Norwegian too', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(body: RevealView(reveal: _sampleReveal, onReplay: () {})),
        locale: const Locale('nb'),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('Deg mot indeksen'), findsOneWidget);
    expect(find.textContaining('−28 poeng'), findsOneWidget);
    expect(find.text('Du valgte Long'), findsOneWidget);
    expect(find.text('Fasit: Long ✓'), findsOneWidget);
    expect(find.text('✓ Unngikk et tap'), findsOneWidget);
  });

  // ---- Levels to beat (docs/reveal.md §2) -------------------------------

  for (final stars in [0, 1, 2, 3]) {
    testWidgets('RevealView: $stars earned star(s) render as $stars filled '
        'stars', (WidgetTester tester) async {
      final reveal = _sampleReveal.copyWith(
        targets: _revealTargets,
        stars: stars,
      );
      await tester.pumpWidget(
        _localizedApp(Scaffold(body: RevealView(reveal: reveal))),
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // The three level rows always show 1 + 2 + 3 = 6 filled stars between
      // them; the header adds [stars] more on top of that fixed baseline.
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(6 + stars));
      expect(
        find.byIcon(Icons.star_outline_rounded),
        findsNWidgets(6 - stars),
      );
    });
  }

  testWidgets(
    'RevealView: levels list shows the index, the Oracle and the lucky '
    'persona, each with its target score',
    (WidgetTester tester) async {
      final reveal = _sampleReveal.copyWith(
        targets: _revealTargets,
        stars: 0,
      );
      await tester.pumpWidget(
        _localizedApp(Scaffold(body: RevealView(reveal: reveal))),
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Levels to beat'), findsOneWidget);
      expect(find.text('The index'), findsOneWidget);
      expect(find.text('The Oracle'), findsOneWidget);
      expect(find.text('A redditor who went all in'), findsOneWidget);
      expect(find.text('0 pts'), findsOneWidget);
      expect(find.text('50 pts'), findsOneWidget);
      expect(find.text('100 pts'), findsOneWidget);
    },
  );

  testWidgets(
    'RevealView: levels list renders in Norwegian too, persona included',
    (WidgetTester tester) async {
      final reveal = _sampleReveal.copyWith(
        targets: _revealTargets,
        stars: 0,
      );
      await tester.pumpWidget(
        _localizedApp(
          Scaffold(body: RevealView(reveal: reveal)),
          locale: const Locale('nb'),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Nivåer å slå'), findsOneWidget);
      expect(find.text('Indeksen'), findsOneWidget);
      expect(find.text('Orakelet'), findsOneWidget);
      expect(find.text('En redditor som satset alt'), findsOneWidget);
      expect(find.text('0 p'), findsOneWidget);
      expect(find.text('50 p'), findsOneWidget);
      expect(find.text('100 p'), findsOneWidget);
    },
  );

  testWidgets(
    'RevealView: an old payload without targets still renders, levels card '
    'just stays off',
    (WidgetTester tester) async {
      // _sampleReveal never sets targets/stars, so it defaults to the
      // pre-docs/reveal.md-§2 shape (empty targets, 0 stars).
      expect(_sampleReveal.targets, isEmpty);
      expect(_sampleReveal.stars, 0);

      await tester.pumpWidget(
        _localizedApp(
          Scaffold(body: RevealView(reveal: _sampleReveal, onReplay: () {})),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('You vs. the index'), findsOneWidget);
      expect(find.textContaining('−28 points'), findsOneWidget);
      expect(find.text('Levels to beat'), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
    },
  );

  test(
    'Reveal.fromJson parses targets + stars (docs/reveal.md §2)',
    () {
      const json = '''
      {
        "session_id": 1, "score": 10.0, "bonus": 0.0,
        "benchmark": {"R_m": 0.60, "r_m": 0.0986, "r_f": 0.0155, "alpha_cash": -0.0830},
        "decision_date": "2014-06-02", "horizon_years": 5,
        "cards": [],
        "ideal": {"choices": [], "score": 0.0},
        "targets": [
          {"key": "index", "stars": 1, "score": 0.0, "persona": null},
          {"key": "oracle", "stars": 2, "score": 8.0, "persona": null},
          {"key": "lucky", "stars": 3, "score": 16.0, "persona": "redditor"}
        ],
        "stars": 2
      }
      ''';
      final reveal = Reveal.fromJson(jsonDecode(json) as Map<String, dynamic>);
      expect(reveal.stars, 2);
      expect(reveal.targets, hasLength(3));
      expect(reveal.targets[2].persona, 'redditor');
      expect(reveal.targets[2].stars, 3);
    },
  );

  test('MeStats.fromJson maps snake_case and null today_score', () {
    const statsJson = '''
    {"streak": 2, "rounds_played": 5, "daily_played_today": false,
     "today_score": null,
     "recent": [{"session_id": 7, "daily_date": "2026-07-06",
                 "submitted_at": "2026-07-06T13:10:46+00:00",
                 "score": -31.58, "hit_rate": 0.5}]}
    ''';
    final stats = MeStats.fromJson(
      jsonDecode(statsJson) as Map<String, dynamic>,
    );
    expect(stats.streak, 2);
    expect(stats.roundsPlayed, 5);
    expect(stats.dailyPlayedToday, false);
    expect(stats.todayScore, isNull);
    expect(stats.recent.single.sessionId, 7);
    expect(stats.recent.single.score, -31.58);
  });

  testWidgets('HomeScreen: not played -> CTA; history rows render', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi(
      stats: const MeStats(
        streak: 2,
        roundsPlayed: 3,
        dailyPlayedToday: false,
        recent: [
          SessionSummary(
            sessionId: 7,
            dailyDate: '2026-07-06',
            score: -31.58,
            hitRate: 0.5,
          ),
        ],
      ),
    );
    await tester.pumpWidget(_localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();

    expect(find.text("Play today's round"), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // streak
    expect(find.text('Recent rounds'), findsOneWidget);
    expect(find.text('2026-07-06'), findsOneWidget);
    expect(find.text('hit rate 50%'), findsOneWidget);
  });

  testWidgets('HomeScreen: played today shows score and practice replay', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi(
      stats: const MeStats(
        streak: 1,
        roundsPlayed: 1,
        dailyPlayedToday: true,
        todayScore: -31.58,
        recent: [],
      ),
    );
    await tester.pumpWidget(_localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();

    expect(find.textContaining('Played today: −32 points'), findsOneWidget);
    expect(find.text('See the result'), findsOneWidget);
    expect(find.text("Play today's round"), findsNothing);
  });

  testWidgets('HomeScreen navigates into the daily round', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi(
      stats: const MeStats(
        streak: 0,
        roundsPlayed: 0,
        dailyPlayedToday: false,
        recent: [],
      ),
    );
    await tester.pumpWidget(_localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.text("Play today's round"));
    await tester.pumpAndSettle();
    expect(
      find.text('Card 1 of 2'),
      findsOneWidget,
    ); // DailyScreen (fake batch)
  });

  testWidgets('HomeScreen reloads stats after returning from a round', (
    WidgetTester tester,
  ) async {
    // Before the round: 0 rounds. After (on the reload triggered by popping
    // back): 1 round. This is exactly the "does it update?" scenario.
    final api = _FakeApi(
      statsSequence: const [
        MeStats(
          streak: 0,
          roundsPlayed: 0,
          dailyPlayedToday: false,
          recent: [],
        ),
        MeStats(
          streak: 1,
          roundsPlayed: 1,
          dailyPlayedToday: true,
          todayScore: -31.58,
          recent: [],
        ),
      ],
    );
    await tester.pumpWidget(_localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsWidgets); // streak + rounds both 0

    // Into the round and straight back out (simulates finishing + back).
    await tester.tap(find.text("Play today's round"));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await tester.pumpAndSettle();

    // The reload must have run: rounds now 1, streak 1.
    expect(find.text('1'), findsWidgets);
    expect(find.text('See the result'), findsOneWidget);
  });

  testWidgets(
    'HomeScreen language toggle switches locale and persists the choice',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = LocaleController(const Locale('en'));
      final api = _FakeApi(
        stats: const MeStats(
          streak: 0,
          roundsPlayed: 0,
          dailyPlayedToday: false,
          recent: [],
        ),
      );
      await tester.pumpWidget(
        _localizedApp(
          HomeScreen(apiClient: api, localeController: controller),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Norsk (bokmål)'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(controller.value.languageCode, 'nb');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('kap_locale'), 'nb');
    },
  );

  testWidgets('DailyScreen intro is slim: sentiment + note, no regime chips', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: _FakeApi())));
    await tester.pumpAndSettle();

    // Batch framing is present (RichText spans)...
    expect(
      find.textContaining('Market: grådig', findRichText: true),
      findsOneWidget,
    );
    // ...but the regime facts that duplicated the card strip are gone.
    expect(find.text('BNP sunn'), findsNothing);
    expect(find.text('inflasjon moderat'), findsNothing);
  });

  for (final locale in const [Locale('en'), Locale('nb')]) {
    testWidgets('choice buttons fit a 320 pt wide phone (${locale.languageCode})', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _localizedApp(DailyScreen(apiClient: _FakeApi()), locale: locale),
      );
      await tester.pumpAndSettle();
      // A RenderFlex overflow would fail the test with a FlutterError.
      final l10n = lookupAppLocalizations(locale);
      expect(find.text(l10n.dailyShortButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('full loop: choose on every card, auto-submit, see the reveal', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi();
    await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: api)));
    await tester.pumpAndSettle();

    expect(find.text('Card 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Long'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Underweight'));
    await tester.pumpAndSettle();

    // The round auto-submitted with one decision per card, in card order.
    expect(api.submittedBatchId, 1);
    expect(api.submitted!.map((d) => (d.cardNo, d.choice)).toList(), [
      (1, Choice.long),
      (2, Choice.short),
    ]);

    // ... and the reveal took over the screen, chart first.
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('You vs. the index'), findsOneWidget);
    expect(find.textContaining('−28 points'), findsOneWidget);
    expect(find.textContaining('Corex Systems'), findsOneWidget);
  });

  testWidgets('GameCardView renders sector, narrative, "neg." P/E and cap', (
    WidgetTester tester,
  ) async {
    // Render at a real phone-card envelope so a layout overflow fails the test.
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 560,
              child: GameCardView(card: _sampleCard),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Consumer cyclical'), findsOneWidget);
    expect(find.textContaining("doesn't turn a profit"), findsOneWidget);
    expect(find.text('neg.'), findsOneWidget); // null pe
    expect(find.text('Small cap'), findsOneWidget);
  });

  testWidgets('GameCardView renders in Norwegian too', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 560,
              child: GameCardView(card: _sampleCard),
            ),
          ),
        ),
        locale: const Locale('nb'),
      ),
    );

    expect(find.text('Forbruk, syklisk'), findsOneWidget);
    // Section labels render uppercased (see _SectionLabel).
    expect(find.text('NØKKELTALL'), findsOneWidget);
    expect(find.text('SITUASJON'), findsOneWidget);
    expect(find.text('Small cap'), findsOneWidget);
  });

  // ---- CP 4.2: real sealed batches -------------------------------------

  test('Growth.fromJson accepts null eps_cagr_3y (04 §5.2)', () {
    final g = Growth.fromJson({'rev_cagr_3y': 0.12, 'eps_cagr_3y': null});
    expect(g.revCagr3y, 0.12);
    expect(g.epsCagr3y, isNull);
    // Integer-valued JSON numbers must also land as doubles.
    final g2 = Growth.fromJson({'rev_cagr_3y': 0, 'eps_cagr_3y': 1});
    expect(g2.epsCagr3y, 1.0);
  });

  test('DailyBatch.fromJson: already_played branch (05 §4.1) and no cards', () {
    final json = <String, dynamic>{
      'batch_id': 42,
      'mode': 'junior',
      'is_daily': true,
      'daily_date': '2026-11-07',
      'horizon_years': 5,
      'intro': {
        'market_sentiment': 'nøytral',
        'rate_picture': 'x',
        'note': 'n',
      },
      'already_played': true,
      'reveal': jsonDecode(_revealJson),
    };
    final batch = DailyBatch.fromJson(json);
    expect(batch.alreadyPlayed, isTrue);
    expect(batch.cards, isEmpty);
    expect(batch.reveal!.sessionId, 9);
    expect(batch.reveal!.score, -28.0);

    // The playable branch defaults already_played to false, reveal to null.
    final playable = DailyBatch.fromJson(
      jsonDecode(_dailyJson) as Map<String, dynamic>,
    );
    expect(playable.alreadyPlayed, isFalse);
    expect(playable.reveal, isNull);
  });

  test('ApiClient maps /v1/daily 404 to NoDailyRoundException', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = _CapturingAdapter(
        status: 404,
        body: '{"detail":"Ingen aktiv daglig runde"}',
      );
    final api = ApiClient(dio: dio, tokenProvider: () async => 't');
    await expectLater(
      api.getDaily(),
      throwsA(
        isA<NoDailyRoundException>()
            .having((e) => e.message, 'message', 'Ingen aktiv daglig runde')
            .having((e) => e.code, 'code', 'NO_DAILY'),
      ),
    );
  });

  test('ApiClient maps submit 409 DAILY_ALREADY_PLAYED (05 §6 envelope) '
      'to AlreadyPlayedException with the stored reveal', () async {
    final body = jsonEncode({
      'error': {
        'code': 'DAILY_ALREADY_PLAYED',
        'message': 'Du har allerede spilt dagens runde',
        'detail': jsonDecode(_revealJson),
      },
    });
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = _CapturingAdapter(status: 409, body: body);
    final api = ApiClient(dio: dio, tokenProvider: () async => 't');
    await expectLater(
      api.submitBatch(1, const [Decision(cardNo: 1, choice: Choice.long)]),
      throwsA(
        isA<AlreadyPlayedException>()
            .having((e) => e.code, 'code', 'DAILY_ALREADY_PLAYED')
            .having((e) => e.reveal?.sessionId, 'reveal.sessionId', 9),
      ),
    );
  });

  test(
    'ApiClient: plain 409 (batch not live) is a generic KapApiException',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = _CapturingAdapter(
          status: 409,
          body: '{"detail":"Batchen er ikke aktiv"}',
        );
      final api = ApiClient(dio: dio, tokenProvider: () async => 't');
      await expectLater(
        api.submitBatch(1, const [Decision(cardNo: 1, choice: Choice.long)]),
        throwsA(
          isA<KapApiException>()
              .having(
                (e) => e is AlreadyPlayedException,
                'alreadyPlayed',
                false,
              )
              .having((e) => e.message, 'message', 'Batchen er ikke aktiv'),
        ),
      );
    },
  );

  testWidgets('GameCardView shows «–» for null EPS growth', (
    WidgetTester tester,
  ) async {
    const card = GameCard(
      cardNo: 1,
      payload: CardPayload(
        macro: MacroBox(
          rateLevel: 'high',
          rateDirection: 'rising',
          inflationBand: 'high',
          gdpBand: 'weak',
          sectorSentiment: 'neutral',
        ),
        fundamentals: Fundamentals(
          pe: 12.0,
          ps: 1.1,
          debtToEquity: 0.3,
          grossMargin: 0.30,
          operatingMargin: 0.10,
          netMargin: 0.05,
          roic: 0.08,
        ),
        growth: Growth(revCagr3y: 0.07, epsCagr3y: null),
        cap: 'large',
        sectorCoarse: 'industrials',
        narrative: 'n',
      ),
    );
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 560,
              child: GameCardView(card: card),
            ),
          ),
        ),
      ),
    );
    expect(find.text('EPS growth'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('7%'), findsOneWidget); // rev growth still rendered
  });

  testWidgets('DailyScreen: 404 no daily round -> empty state, not an error', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi(
      dailyError: const NoDailyRoundException(
        message: 'Ingen aktiv daglig runde',
      ),
    );
    await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: api)));
    await tester.pumpAndSettle();

    expect(find.text('No round today'), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text('Something went wrong'), findsNothing);
    expect(find.byType(CardSwiper), findsNothing);
  });

  testWidgets('DailyScreen: already_played -> stored reveal, no replay', (
    WidgetTester tester,
  ) async {
    final api = _FakeApi()
      ..daily = const DailyBatch(
        batchId: 1,
        mode: 'junior',
        isDaily: true,
        dailyDate: '2026-11-07',
        horizonYears: 5,
        intro: Intro(marketSentiment: 'grådig', ratePicture: 'r', note: 'n'),
        alreadyPlayed: true,
        reveal: _sampleReveal,
      );
    await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: api)));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('You vs. the index'), findsOneWidget);
    expect(find.textContaining('Corex Systems'), findsOneWidget);
    expect(find.text('Play again'), findsNothing); // one attempt per day
    expect(find.byType(CardSwiper), findsNothing);
    expect(api.submitted, isNull); // nothing was (re)submitted
  });

  testWidgets(
    'DailyScreen: submit 409 with stored reveal -> shows that reveal',
    (WidgetTester tester) async {
      final api = _FakeApi(
        submitError: const AlreadyPlayedException(
          message: 'Du har allerede spilt dagens runde',
          reveal: _sampleReveal,
        ),
      );
      await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Long'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Underweight'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('You vs. the index'), findsOneWidget);
      expect(find.textContaining('−28 points'), findsOneWidget);
    },
  );

  testWidgets(
    'DailyScreen: submit 409 without body reveal -> re-fetches daily',
    (WidgetTester tester) async {
      final api = _FakeApi(
        submitError: const AlreadyPlayedException(message: 'allerede spilt'),
      );
      await tester.pumpWidget(_localizedApp(DailyScreen(apiClient: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Long'));
      await tester.pumpAndSettle();
      // Second getDaily() returns the already_played branch (what a real
      // backend does after the first submit).
      api.daily = const DailyBatch(
        batchId: 1,
        mode: 'junior',
        isDaily: true,
        horizonYears: 5,
        intro: Intro(marketSentiment: 'g', ratePicture: 'r', note: 'n'),
        alreadyPlayed: true,
        reveal: _sampleReveal,
      );
      await tester.tap(find.text('Underweight'));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('You vs. the index'), findsOneWidget);
    },
  );
}
