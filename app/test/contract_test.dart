import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kap/l10n/app_localizations_en.dart';
import 'package:kap/l10n/app_localizations_nb.dart';
import 'package:kap/l10n/code_labels.dart';
import 'package:kap/l10n/number_format.dart';
import 'package:kap/models/choice.dart';
import 'package:kap/models/daily_batch.dart';
import 'package:kap/models/decision.dart';
import 'package:kap/models/game_card.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/models/reveal.dart';
import 'package:kap/services/api_client.dart';

import 'support.dart';

/// What the app agrees on with the API, and how codes and numbers become text.
void main() {
  test('ApiClient applies the dev base URL', () {
    expect(ApiClient().baseUrl, 'http://127.0.0.1:8000');
  });

  test('ApiClient attaches the Supabase bearer token to requests', () async {
    final adapter = CapturingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = adapter;
    final api = ApiClient(dio: dio, tokenProvider: () async => 'jwt-123');

    await api.health();

    expect(adapter.captured!.headers['Authorization'], 'Bearer jwt-123');
  });

  test(
    'ApiClient sends ?lang= on getDaily and submitBatch (docs/i18n.md)',
    () async {
      final dailyAdapter = CapturingAdapter(body: dailyJson);
      final dailyDio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = dailyAdapter;
      final dailyApi = ApiClient(dio: dailyDio, tokenProvider: () async => 't')
        ..lang = 'nb';
      await dailyApi.getDaily();
      expect(dailyAdapter.captured!.queryParameters['lang'], 'nb');

      final submitAdapter = CapturingAdapter(body: revealJson);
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
      jsonDecode(dailyJson) as Map<String, dynamic>,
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
      }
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
      'reveal': jsonDecode(revealJson),
    };
    final batch = DailyBatch.fromJson(json);
    expect(batch.alreadyPlayed, isTrue);
    expect(batch.cards, isEmpty);
    expect(batch.reveal!.sessionId, 9);
    expect(batch.reveal!.score, -28.0);

    // The playable branch defaults already_played to false, reveal to null.
    final playable = DailyBatch.fromJson(
      jsonDecode(dailyJson) as Map<String, dynamic>,
    );
    expect(playable.alreadyPlayed, isFalse);
    expect(playable.reveal, isNull);
  });

  test('ApiClient maps /v1/daily 404 to NoDailyRoundException', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = CapturingAdapter(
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
        'detail': jsonDecode(revealJson),
      },
    });
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = CapturingAdapter(status: 409, body: body);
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
        ..httpClientAdapter = CapturingAdapter(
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
}
