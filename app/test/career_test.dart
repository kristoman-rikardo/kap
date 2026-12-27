import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kap/models/career.dart';
import 'package:kap/models/me_stats.dart';
import 'package:kap/l10n/app_localizations.dart';
import 'package:kap/screens/career_screen.dart';
import 'package:kap/screens/home_screen.dart';
import 'package:kap/screens/round_screen.dart';
import 'package:kap/widgets/desk.dart';
import 'package:kap/widgets/office.dart';
import 'package:kap/widgets/terminal.dart';

import 'support.dart';

const _veteran = MeStats(streak: 0, roundsPlayed: 3, dailyPlayedToday: false, recent: []);

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a new player gets the easy case first, a returning one the daily', (tester) async {
    phone(tester);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: FakeApi())));
    await tester.pumpAndSettle();
    expect(y('The basement'), lessThan(y('Daily case')));
    expect(find.textContaining('Catalogue'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: FakeApi(stats: _veteran))));
    await tester.pumpAndSettle();
    expect(y('Daily case'), lessThan(y('The basement')));
    expect(find.text('2 more stars and you move up.'), findsOneWidget);
  });

  testWidgets('taking a case asks for the open level', (tester) async {
    phone(tester);
    final api = FakeApi(stats: _veteran);
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a case'));
    await tester.pumpAndSettle();
    expect(api.levelAsked, 1);
    expect(find.text('Open the files'), findsOneWidget);
  });

  testWidgets('a finished level offers what is left on earlier ones', (tester) async {
    phone(tester);
    final api = FakeApi(stats: _veteran)
      ..career = sampleCareer.copyWith(
        level: 2,
        levels: const [
          LevelState(level: 1, open: true, stars: 9, starsToNext: 4, played: 20, rounds: 28),
          LevelState(level: 2, open: true, stars: 0, starsToNext: 5, played: 28, rounds: 28),
        ],
      );
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a case'));
    await tester.pumpAndSettle();
    expect(api.levelAsked, 1);
  });

  testWidgets('opening a level shows the new room once', (tester) async {
    phone(tester);
    final api = FakeApi(stats: _veteran);
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a case'));
    await tester.pumpAndSettle();
    api.career = sampleCareer.copyWith(
      level: 2,
      levels: [sampleCareer.levels.first, sampleCareer.levels.last.copyWith(open: true)],
    );
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('You move up'), findsOneWidget);
    await tester.tap(find.text('Move in'));
    await tester.pumpAndSettle();
    expect(find.text('You move up'), findsNothing);
    expect(find.text('Level 2'), findsOneWidget);
  });

  testWidgets('the catalogue sells what you can afford and nothing else', (tester) async {
    phone(tester);
    final api = FakeApi();
    await tester.pumpWidget(localizedApp(CatalogueScreen(api: api, career: sampleCareer)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(r'$900')); // too expensive
    await tester.pumpAndSettle();
    expect(api.bought, isEmpty);
    expect(find.text(r'$100'), findsNothing); // locked: no price button
    await tester.tap(find.text(r'$200'));
    await tester.pumpAndSettle();
    expect(api.bought, ['lamp']);
    expect(find.text('Yours'), findsOneWidget);
    expect(find.text(r'$500'), findsOneWidget);
  });

  testWidgets('every room and item draws', (tester) async {
    for (var level = 1; level <= 5; level++) {
      await tester.pumpWidget(
        localizedApp(
          Desk(
            child: OfficeView(
              level: level,
              owned: OfficePainter.order.toSet(),
              certificates: 3,
              arriving: 'lamp',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the daily case never shows tools', (tester) async {
    phone(tester);
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: FakeApi())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open the files'));
    await tester.pumpAndSettle();
    expect(find.text('Fax'), findsNothing);
  });

  testWidgets('textbook rings a number and the fax shows the sector', (tester) async {
    phone(tester);
    final api = FakeApi();
    api.daily = (await api.getDaily()).copyWith(
      tools: const [
        CardTools(
          cardNo: 1,
          marks: [Mark(metric: 'pe', level: 'low')],
          sector: {'pe': 31.5},
        ),
      ],
    );
    await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open the files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('P/E'));
    await tester.pumpAndSettle();
    expect(find.text('Lower than most in the sector.'), findsOneWidget);
    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fax'));
    await tester.pumpAndSettle();
    expect(find.text('31.5'), findsOneWidget);
  });

  group('terminal', () {
    const history = [
      AccountYear(year: -2, sales: 100, operating: 10, net: -4, debt: 1.5, roic: 0.05),
      AccountYear(year: -1, sales: 130, operating: 26, net: 9, debt: 1.1, roic: 0.12),
      AccountYear(year: 0, sales: 180, operating: 54, net: 30, debt: null, roic: 0.21),
    ];

    test('each key shows its own number; margin is per sale', () {
      expect(
        [for (final p in TerminalPage.values) pageValue(history.last, p)],
        [180, 30, 0.3, null, 0.21],
      );
    });

    for (final locale in const [Locale('en'), Locale('nb')]) {
      testWidgets('all keys work and fit a small phone (${locale.languageCode})', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final l = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          localizedApp(const TerminalScreen(history: history), locale: locale),
        );
        await tester.pumpAndSettle();
        expect(find.text('180'), findsOneWidget);
        for (final (key, title) in [
          (l.keyProfit, l.pageProfit),
          (l.keyMargin, l.pageMargin),
          (l.keyDebt, l.pageDebt),
          (l.keyReturn, l.pageReturn),
          (l.keySales, l.pageSales),
        ]) {
          await tester.tap(find.text(key));
          await tester.pumpAndSettle();
          expect(find.text(title.toUpperCase()), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('opens from a file and switches off again', (tester) async {
      phone(tester);
      final api = FakeApi();
      api.daily = (await api.getDaily()).copyWith(
        tools: const [CardTools(cardNo: 1, history: history)],
      );
      await tester.pumpWidget(localizedApp(RoundScreen(apiClient: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open the files'));
      await tester.pumpAndSettle();
      expect(find.text('Fax'), findsNothing);
      await tester.tap(find.text('Terminal'));
      await tester.pumpAndSettle();
      expect(find.byType(TerminalScreen), findsOneWidget);
      await tester.tap(find.text('Off'));
      await tester.pumpAndSettle();
      expect(find.text('File 1 of 2'), findsOneWidget);
    });
  });
}
