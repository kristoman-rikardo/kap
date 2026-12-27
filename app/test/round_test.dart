import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kap/l10n/app_localizations.dart';
import 'package:kap/l10n/app_localizations_en.dart';
import 'package:kap/models/choice.dart';
import 'package:kap/models/daily_batch.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/screens/home_screen.dart';
import 'package:kap/screens/reveal_screen.dart';
import 'package:kap/screens/round_screen.dart';
import 'package:kap/services/api_client.dart';
import 'package:kap/services/locale_controller.dart';
import 'package:kap/theme/moat.dart';
import 'package:kap/widgets/case_file.dart';
import 'package:kap/widgets/desk.dart';
import 'package:kap/widgets/stamp.dart';

import 'support.dart';

void phone(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> openFiles(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open the files'));
  await tester.pumpAndSettle();
}

Finder stamp(String label) => find.widgetWithText(StampTool, label);

void main() {
  testWidgets('full loop: memo, two files, reveal file by file, verdict', (tester) async {
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await tester.pumpAndSettle();
    expect(find.textContaining('You hold for 5 years'), findsOneWidget);
    await openFiles(tester);

    expect(find.text('File 1 of 2'), findsOneWidget);
    await tester.tap(stamp('BUY'));
    await tester.pumpAndSettle();
    expect(find.text('File 2 of 2'), findsOneWidget);
    await tester.tap(stamp('SELL'));
    await tester.pumpAndSettle();

    expect(api.submittedBatchId, 1);
    expect(api.submitted!.map((d) => (d.cardNo, d.choice)).toList(), [
      (1, Choice.long),
      (2, Choice.short),
    ]);

    expect(find.text('Corex Systems'), findsOneWidget);
    expect(find.text('It beat the index. Right to buy.'), findsOneWidget);
    await tester.tap(find.text('Next file'));
    await tester.pumpAndSettle();
    expect(find.text('Meridian Energy Partners'), findsOneWidget);
    await tester.tap(find.text('See the verdict'));
    await tester.pumpAndSettle();
    expect(find.text('−28 pts'), findsOneWidget);
  });

  testWidgets('the last stamp can be taken back before the round is sent', (tester) async {
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await openFiles(tester);
    await tester.tap(stamp('BUY'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Take back the last stamp'));
    await tester.pumpAndSettle();
    expect(find.text('File 1 of 2'), findsOneWidget);
    await tester.tap(stamp('CASH'));
    await tester.pumpAndSettle();
    await tester.tap(stamp('SELL'));
    await tester.pumpAndSettle();
    expect(api.submitted!.map((d) => d.choice).toList(), [Choice.cash, Choice.short]);
  });

  testWidgets('dragging a file far to the right buys, a short drag does nothing', (tester) async {
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await openFiles(tester);
    await tester.timedDrag(
      find.byType(CaseFile),
      const Offset(60, 0),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(find.text('File 1 of 2'), findsOneWidget);
    await tester.drag(find.byType(CaseFile), const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('File 2 of 2'), findsOneWidget);
  });

  testWidgets('a fast flick goes the way the paper went', (tester) async {
    // Found in a play test: a quick flick to the left bought instead of sold,
    // because no frame was drawn between the drag and the release.
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await openFiles(tester);
    for (final dx in [-240.0, 240.0]) {
      final g = await tester.startGesture(tester.getCenter(find.byType(CaseFile)));
      await g.moveBy(Offset(dx / 4, 0));
      await g.moveBy(Offset(dx, 0));
      await g.up(); // no pump in between
      await tester.pumpAndSettle();
    }
    expect(api.submitted!.map((d) => d.choice).toList(), [Choice.short, Choice.long]);
  });

  testWidgets('a short quick flick is enough', (tester) async {
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await openFiles(tester);
    await tester.fling(find.byType(CaseFile), const Offset(-80, 0), 1200);
    await tester.pumpAndSettle();
    await tester.fling(find.byType(CaseFile), const Offset(80, 0), 1200);
    await tester.pumpAndSettle();
    expect(api.submitted!.map((d) => d.choice).toList(), [Choice.short, Choice.long]);
  });

  testWidgets('nothing on a blind file hints at the outcome', (tester) async {
    phone(tester);
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: FakeApi())));
    await openFiles(tester);
    for (final c in Choice.values) {
      expect([Moat.oxblood, Moat.forest], isNot(contains(choiceInk(c)))); // win and loss
    }
    expect(find.bySemanticsLabel('Name blacked out'), findsOneWidget);
  });

  testWidgets('the reveal hides name and years until they are uncovered', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      localizedApp(
        Desk(
          child: RevealFlow(reveal: sampleReveal, onClose: () {}),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    double shown(Finder f) => tester
        .widgetList<Opacity>(find.ancestor(of: f, matching: find.byType(Opacity)))
        .map((o) => o.opacity)
        .fold(1, (a, b) => a * b);
    expect(shown(find.text('Corex Systems')), 0);
    expect(shown(find.text('to')), 0);
    await tester.pumpAndSettle();
    expect(shown(find.text('Corex Systems')), 1);
  });

  testWidgets('tapping a number explains it', (tester) async {
    phone(tester);
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: FakeApi())));
    await openFiles(tester);
    await tester.tap(find.text('P/E'));
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizationsEn().meaningPe), findsOneWidget);
  });

  testWidgets('a loss shows "neg." for P/E and a missing growth rate a dash', (tester) async {
    phone(tester);
    final card = sampleCard.copyWith.payload.growth(epsCagr3y: null);
    await tester.pumpWidget(localizedApp(Desk(child: CaseFile(card: card, total: 5))));
    expect(find.text('neg.'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('Small company'), findsOneWidget);
  });

  group('verdict', () {
    Future<void> show(WidgetTester tester, {required double score, required int stars}) async {
      phone(tester);
      final r = sampleReveal.copyWith(targets: revealTargets, stars: stars, score: score);
      await tester.pumpWidget(
        localizedApp(
          Desk(
            child: VerdictView(reveal: r, onClose: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    List<String> order(WidgetTester tester) {
      final names = ['The index', 'The Oracle', 'A redditor who went all in', 'You'];
      final at = {for (final n in names) n: tester.getTopLeft(find.text(n)).dy};
      return names..sort((a, b) => at[a]!.compareTo(at[b]!));
    }

    testWidgets('puts you between the levels you beat and the ones you did not', (tester) async {
      await show(tester, score: 60, stars: 2);
      expect(order(tester), ['A redditor who went all in', 'You', 'The Oracle', 'The index']);
      expect(find.byIcon(Icons.star_sharp), findsNWidgets(3)); // 1 + 2 lit
      expect(find.byIcon(Icons.star_border_sharp), findsNWidgets(3));
    });

    testWidgets('a tie does not beat the level', (tester) async {
      await show(tester, score: 50, stars: 1);
      expect(order(tester), ['A redditor who went all in', 'The Oracle', 'You', 'The index']);
    });

    testWidgets('the M.O.A.T. stamp needs two stars', (tester) async {
      await show(tester, score: 40, stars: 1);
      expect(find.bySemanticsLabel('M.O.A.T. achieved'), findsNothing);
      await show(tester, score: 60, stars: 2);
      expect(find.bySemanticsLabel('M.O.A.T. achieved'), findsOneWidget);
    });

    testWidgets('a company opens to its story', (tester) async {
      phone(tester);
      final r = sampleReveal.copyWith(
        cards: [sampleReveal.cards.first.copyWith(story: 'the whole story')],
      );
      await tester.pumpWidget(
        localizedApp(
          Desk(
            child: VerdictView(reveal: r, onClose: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('the whole story'), findsNothing);
      await tester.tap(find.text('Corex Systems'));
      await tester.pumpAndSettle();
      expect(find.text('the whole story'), findsOneWidget);
    });
  });

  test('the outcome line matches the call', () {
    final l = AppLocalizationsEn();
    final c = sampleReveal.cards.first;
    expect(outcomeLine(l, c.copyWith(choice: Choice.long, alpha: 0.1)), l.outcomeBuyRight);
    expect(outcomeLine(l, c.copyWith(choice: Choice.long, alpha: -0.1)), l.outcomeBuyWrong);
    expect(outcomeLine(l, c.copyWith(choice: Choice.short, alpha: 0.1)), l.outcomeSellWrong);
    expect(
      outcomeLine(l, c.copyWith(choice: Choice.short, alpha: -0.1, rCum: 0.2)),
      l.outcomeSellRightRose,
    );
    expect(
      outcomeLine(l, c.copyWith(choice: Choice.short, alpha: -0.1, rCum: -0.2)),
      l.outcomeSellRight,
    );
    expect(outcomeLine(l, c.copyWith(choice: Choice.cash, points: 5)), l.outcomeCashGood);
    expect(
      outcomeLine(l, c.copyWith(choice: Choice.cash, points: -5, rCum: -0.2)),
      l.outcomeCashSaved,
    );
    expect(
      outcomeLine(l, c.copyWith(choice: Choice.cash, points: -5, rCum: 0.2)),
      l.outcomeCashMissed,
    );
  });

  group('round states', () {
    const played = DailyBatch(
      batchId: 1,
      mode: 'junior',
      isDaily: true,
      horizonYears: 5,
      intro: Intro(marketSentiment: 'g', ratePicture: 'r', note: 'n'),
      alreadyPlayed: true,
      reveal: sampleReveal,
    );

    testWidgets('no daily case is an empty state, not an error', (tester) async {
      final api = FakeApi(dailyError: const NoDailyRoundException(message: 'x'));
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await tester.pumpAndSettle();
      expect(find.text('No case today'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
    });

    testWidgets('an already played case opens on the verdict', (tester) async {
      phone(tester);
      final api = FakeApi()..daily = played;
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await tester.pumpAndSettle();
      expect(find.text('−28 pts'), findsOneWidget);
      expect(find.byType(StampTool), findsNothing);
      expect(api.submitted, isNull);
    });

    testWidgets('409 with the stored result shows it', (tester) async {
      phone(tester);
      final api = FakeApi(
        submitError: const AlreadyPlayedException(message: 'x', reveal: sampleReveal),
      );
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await openFiles(tester);
      await tester.tap(stamp('BUY'));
      await tester.pumpAndSettle();
      await tester.tap(stamp('SELL'));
      await tester.pumpAndSettle();
      expect(find.text('Corex Systems'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
    });

    testWidgets('409 without a result fetches the case again', (tester) async {
      phone(tester);
      final api = FakeApi(submitError: const AlreadyPlayedException(message: 'x'));
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await openFiles(tester);
      await tester.tap(stamp('BUY'));
      await tester.pumpAndSettle();
      api.daily = played;
      await tester.tap(stamp('SELL'));
      await tester.pumpAndSettle();
      expect(find.text('−28 pts'), findsOneWidget);
    });

    testWidgets('a failed submit keeps the choices and can be sent again', (tester) async {
      phone(tester);
      final api = FakeApi(submitError: const KapApiException(statusCode: null, message: 'x'));
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await openFiles(tester);
      await tester.tap(stamp('BUY'));
      await tester.pumpAndSettle();
      await tester.tap(stamp('SELL'));
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);
      api.submitError = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(api.submitted!.length, 2);
      expect(find.text('Corex Systems'), findsOneWidget);
    });
  });

  for (final locale in const [Locale('en'), Locale('nb')]) {
    for (final size in const [Size(320, 568), Size(390, 844), Size(1200, 800)]) {
      testWidgets('nothing overflows: ${locale.languageCode} $size', (tester) async {
        phone(tester, size);
        final l = lookupAppLocalizations(locale);
        await tester.pumpWidget(localizedApp(RoundScreen(apiClient: FakeApi()), locale: locale));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.memoOpenButton));
        await tester.pumpAndSettle();
        for (final c in [l.choiceLong, l.choiceShort]) {
          await tester.tap(stamp(c.toUpperCase()));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text(l.revealSkip));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('home', () {
    testWidgets('shows today\'s folder and the logbook, and reloads after a round', (tester) async {
      phone(tester, const Size(390, 1700));
      const before = MeStats(
        streak: 1,
        roundsPlayed: 1,
        dailyPlayedToday: false,
        recent: [SessionSummary(sessionId: 7, dailyDate: '2026-12-26', score: 41)],
      );
      final after = before.copyWith(dailyPlayedToday: true, todayScore: -28, streak: 2);
      final api = FakeApi(statsSequence: [before, after]);
      await tester.pumpWidget(localizedApp(HomeScreen(apiClient: api)));
      await tester.pumpAndSettle();
      expect(find.text('December 26'), findsOneWidget);
      expect(find.text('+41'), findsOneWidget);
      await tester.tap(find.text('Open the case'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('You scored −28 today. New case tomorrow.'), findsOneWidget);
      expect(find.text('See the verdict'), findsOneWidget);
      expect(find.bySemanticsLabel('2 day streak'), findsOneWidget);
    });

    testWidgets('the language switch is remembered', (tester) async {
      phone(tester);
      SharedPreferences.setMockInitialValues({});
      final locale = LocaleController(const Locale('en'));
      await tester.pumpWidget(
        localizedApp(HomeScreen(apiClient: FakeApi(), localeController: locale)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Norsk'));
      await tester.pumpAndSettle();
      expect(locale.value.languageCode, 'nb');
      expect((await SharedPreferences.getInstance()).getString('kap_locale'), 'nb');
    });
  });
}
