import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:kap/models/choice.dart';
import 'package:kap/models/reveal.dart';
import 'package:kap/screens/reveal_chart_math.dart';

/// A minimal [RevealCard] fixture: only `cardNo` and `a` matter to the chart
/// math, so the rest are filler values.
RevealCard _card(int cardNo, double a, {Choice choice = Choice.long}) =>
    RevealCard(
      cardNo: cardNo,
      ticker: 'T$cardNo',
      name: 'Company $cardNo',
      choice: choice,
      rCum: 0,
      r: 0,
      alpha: 0,
      a: a,
      points: 0,
      clue: 'clue',
      companyId: cardNo,
    );

void main() {
  const rm = 0.08;
  const horizonYears = 5;
  final cards = [
    _card(1, 0.10),
    _card(2, -0.05),
    _card(3, 0.0),
    _card(4, 0.20),
    _card(5, -0.10),
  ];

  test('segmentGrowthRates sorts into card order and adds r_m + a_i', () {
    final shuffled = [cards[3], cards[0], cards[4], cards[1], cards[2]];
    final rates = segmentGrowthRates(shuffled, rm);
    expect(rates, [rm + 0.10, rm - 0.05, rm + 0.0, rm + 0.20, rm - 0.10]);
  });

  test(
    'path endpoints are exact: start at 100, end at the closed-form value',
    () {
      final growth = segmentGrowthRates(cards, rm);
      final exactYou = youEndValue(growth, horizonYears);
      final exactIndex = indexEndValue(rm, horizonYears);

      final youPath = youChartPath(
        cards: cards,
        rm: rm,
        horizonYears: horizonYears,
        sessionId: 123,
      );
      final indexPath = indexChartPath(
        rm: rm,
        horizonYears: horizonYears,
        sessionId: 123,
      );

      expect(youPath.first.y, closeTo(100.0, 1e-9));
      expect(indexPath.first.y, closeTo(100.0, 1e-9));
      expect(youPath.last.y, closeTo(exactYou, 1e-9));
      expect(indexPath.last.y, closeTo(exactIndex, 1e-9));
      // Sanity: the closed forms aren't accidentally flat.
      expect(exactYou, isNot(closeTo(100.0, 1.0)));
      expect(exactIndex, isNot(closeTo(100.0, 1.0)));
    },
  );

  test('every interior segment boundary is exact too, not just the ends', () {
    final growth = segmentGrowthRates(cards, rm);
    final segmentYears = horizonYears / segmentCount;
    final youPath = youChartPath(
      cards: cards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 7,
    );
    final indexPath = indexChartPath(
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 7,
    );

    var expectedYou = 100.0;
    for (var k = 0; k <= segmentCount; k++) {
      final sampleIndex = k * samplesPerSegment;
      expect(youPath[sampleIndex].y, closeTo(expectedYou, 1e-6));
      final expectedIndex = 100.0 * math.pow(1 + rm, k * segmentYears);
      expect(indexPath[sampleIndex].y, closeTo(expectedIndex, 1e-6));
      if (k < segmentCount) {
        expectedYou *= math.pow(1 + growth[k], segmentYears);
      }
    }
  });

  test('deterministic: the same session id always draws the same path', () {
    final a = youChartPath(
      cards: cards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 42,
    );
    final b = youChartPath(
      cards: cards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 42,
    );
    expect(a.map((s) => s.y).toList(), b.map((s) => s.y).toList());

    final indexA = indexChartPath(
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 42,
    );
    final indexB = indexChartPath(
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 42,
    );
    expect(indexA.map((s) => s.y).toList(), indexB.map((s) => s.y).toList());
  });

  test('different session ids draw different noise', () {
    final a = youChartPath(
      cards: cards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 1,
    );
    final b = youChartPath(
      cards: cards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 2,
    );
    // Boundaries are always exact (zero noise) regardless of seed, so
    // compare an interior point instead.
    final interior = samplesPerSegment ~/ 2;
    expect(a[interior].y, isNot(closeTo(b[interior].y, 1e-9)));

    final indexA = indexChartPath(
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 1,
    );
    final indexB = indexChartPath(
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 2,
    );
    expect(indexA[interior].y, isNot(closeTo(indexB[interior].y, 1e-9)));
  });

  test(
    'your line goes down in a strongly negative segment, up in a strongly '
    'positive one',
    () {
      final sharpCards = [
        _card(1, 0.0),
        _card(2, -0.90), // strongly negative alpha: this segment must fall
        _card(3, 0.0),
        _card(4, 0.90), // strongly positive alpha: this segment must rise
        _card(5, 0.0),
      ];
      final path = youChartPath(
        cards: sharpCards,
        rm: rm,
        horizonYears: horizonYears,
        sessionId: 99,
      );
      // Boundary sample indices are noise-free, so this holds exactly
      // regardless of how the noise for this seed happens to fall.
      final seg1Start = path[1 * samplesPerSegment].y;
      final seg1End = path[2 * samplesPerSegment].y;
      final seg3Start = path[3 * samplesPerSegment].y;
      final seg3End = path[4 * samplesPerSegment].y;

      expect(seg1End, lessThan(seg1Start));
      expect(seg3End, greaterThan(seg3Start));
    },
  );

  test('a cash segment (a_i set so g_i = r_f) compounds at r_f', () {
    const rf = 0.015;
    final alphaCash = rf - rm; // matches RevealCard.a's documented meaning
    final cashCards = [
      _card(1, 0.0),
      _card(2, alphaCash, choice: Choice.cash),
      _card(3, 0.0),
      _card(4, 0.0),
      _card(5, 0.0),
    ];
    final path = youChartPath(
      cards: cashCards,
      rm: rm,
      horizonYears: horizonYears,
      sessionId: 5,
    );
    final segmentYears = horizonYears / segmentCount;
    final segStart = path[1 * samplesPerSegment].y;
    final segEnd = path[2 * samplesPerSegment].y;

    expect(segEnd / segStart, closeTo(math.pow(1 + rf, segmentYears), 1e-9));
  });

  test('segmentBoundaryYears returns the four interior boundaries', () {
    expect(segmentBoundaryYears(5), [1.0, 2.0, 3.0, 4.0]);
    expect(segmentBoundaryYears(10), [2.0, 4.0, 6.0, 8.0]);
  });
}
