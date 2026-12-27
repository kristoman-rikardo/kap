import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kap/l10n/app_localizations_en.dart';
import 'package:kap/l10n/app_localizations_nb.dart';
import 'package:kap/screens/home_screen.dart';
import 'package:kap/services/first_time.dart';
import 'package:kap/services/share.dart';

import 'support.dart';

void main() {
  setUpAll(initializeDateFormatting);

  test('the shared result has squares, score and stars', () {
    final r = sampleReveal.copyWith(score: 145, stars: 2);
    expect(shareText(AppLocalizationsEn(), r, '2026-12-27'), 'M.O.A.T. · December 27\n🟩⬜ +145 ⭐⭐');
    expect(
      shareText(AppLocalizationsNb(), r, '2026-12-27'),
      'M.O.A.T. · 27. desember\n🟩⬜ +145 ⭐⭐',
    );
  });

  test('the shared result never names a company or the period', () {
    final text = shareText(AppLocalizationsEn(), sampleReveal, '2026-12-27');
    for (final c in sampleReveal.cards) {
      expect(text, isNot(contains(c.name)));
      expect(text, isNot(contains(c.ticker)));
    }
    expect(text, isNot(contains('2014')));
  });

  testWidgets('a new player reads the letter once', (tester) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await FirstTime.load();
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: FakeApi())));
    await tester.pumpAndSettle();
    expect(find.text('Your first day'), findsOneWidget);
    await tester.tap(find.text('Sit down'));
    await tester.pumpAndSettle();
    expect(find.text('Daily case'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(localizedApp(HomeScreen(apiClient: FakeApi())));
    await tester.pumpAndSettle();
    expect(find.text('Your first day'), findsNothing);
  });
}
