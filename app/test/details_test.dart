import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:kap/l10n/number_format.dart';
import 'package:kap/models/career.dart';
import 'package:kap/models/choice.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/models/reveal.dart';
import 'package:kap/screens/home_screen.dart';
import 'package:kap/screens/reveal_screen.dart';
import 'package:kap/widgets/desk.dart';

import 'support.dart';

Reveal round(List<double> points, {double bonus = 0}) => sampleReveal.copyWith(
  score: points.fold(0.0, (a, b) => a + b) + bonus,
  bonus: bonus,
  cards: [
    for (final (i, p) in points.indexed)
      sampleReveal.cards.first.copyWith(cardNo: i + 1, points: p),
  ],
);

void main() {
  test('the points on the files always add up to the score', () {
    for (final (points, bonus) in [
      ([22.4, 22.4, 22.4, 0.4, -20.3], 0.0),
      ([-0.5, -0.5, -0.5, -0.5, -0.5], 0.0),
      ([98.6, 77.6, 50.6, 12.6, 9.6], 25.0),
      ([10.0, -10.0, 5.0, 5.0, 5.0], 0.0),
    ]) {
      final r = round(points, bonus: bonus);
      final shown = shownPoints(r);
      expect(shown.values.fold(0, (a, b) => a + b) + bonus.round(), r.score.round());
      for (final c in r.cards) {
        expect((shown[c.cardNo]! - c.points).abs(), lessThan(1));
      }
    }
  });

  test('zero has no sign', () {
    final f = AppNumberFormat('en');
    expect(
      [f.percent(-0.004), f.signedPercent(-0.004, decimals: 0), f.signedDecimal(-0.3)],
      ['0%', '0%', '0'],
    );
    expect(f.percent(-0.05), '-5%');
  });

  testWidgets('the verdict says how the others did, only when it knows', (tester) async {
    final r = sampleReveal.copyWith(others: const Others(players: 41, beaten: 0.63));
    await tester.pumpWidget(
      localizedApp(
        Desk(
          child: VerdictView(reveal: r, onClose: () {}),
        ),
      ),
    );
    expect(find.text('You beat 63% of 41 other players.'), findsOneWidget);
    await tester.pumpWidget(
      localizedApp(
        Desk(
          child: VerdictView(reveal: sampleReveal, onClose: () {}),
        ),
      ),
    );
    expect(find.textContaining('other players'), findsNothing);
  });

  testWidgets('the logbook opens an old case and keeps the record', (tester) async {
    tester.view.physicalSize = const Size(390, 1900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api =
        FakeApi(
            stats: const MeStats(
              streak: 0,
              roundsPlayed: 4,
              dailyPlayedToday: false,
              recent: [SessionSummary(sessionId: 1, batchId: 77, score: 41, level: 1)],
            ),
          )
          ..career = sampleCareer.copyWith(
            calls: const [
              Calls(choice: Choice.long, right: 8, total: 12),
              Calls(choice: Choice.short, right: 3, total: 7),
            ],
          );
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();
    expect(find.text('Right on 8 of 12 buys.'), findsOneWidget);
    expect(find.text('The basement'), findsNWidgets(2)); // the folder and the logbook line
    await tester.tap(find.text('+41'));
    await tester.pumpAndSettle();
    expect(api.resultAsked, 77);
    expect(find.text('The verdict'), findsOneWidget);
  });
}
