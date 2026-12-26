import 'dart:math' as math;

import '../models/reveal.dart';

/// Pure chart math for the reveal screen (docs/reveal.md §3): no widgets, no
/// context, no side effects — just the numbers behind "you vs. the index".
///
/// The horizon splits into [segmentCount] equal segments in card order
/// (card 1 first). Your line compounds per segment at `g_i = r_m + a_i`;
/// `a_i` is already the card's alpha contribution for the player's choice,
/// cash included (`RevealCard.a`: cash yields `r_f` because `a` is
/// `alphaCash` there). The index compounds smoothly at `r_m` throughout.
/// Both lines carry a deterministic "bridge" of noise seeded by the
/// session id — zero at every segment boundary, so the boundary values and
/// the end totals are always exact, no matter how the noise lands.
/// One sample on a chart line: x in years, y the value of 100 invested.
typedef ChartPoint = ({double x, double y});

const int segmentCount = 5;
const int samplesPerSegment = 12;
const int totalSamplePoints = segmentCount * samplesPerSegment + 1;

const double indexNoiseFraction = 0.015;
const double youNoiseFraction = 0.025;

const int _youStream = 1;
const int _indexStream = 2;

/// `g_i` for each of the five cards, sorted into card order.
List<double> segmentGrowthRates(List<RevealCard> cards, double rm) {
  final sorted = [...cards]..sort((a, b) => a.cardNo.compareTo(b.cardNo));
  return [for (final c in sorted) rm + c.a];
}

/// Exact end value of 100 invested, compounding through every segment at
/// its own `g_i`, with no noise. `100 · Π (1 + g_i)^(H/segmentCount)`.
double youEndValue(List<double> growthRates, int horizonYears) {
  final segmentYears = horizonYears / segmentCount;
  var value = 100.0;
  for (final g in growthRates) {
    value *= math.pow(1 + g, segmentYears);
  }
  return value;
}

/// Exact end value of 100 invested in the index, `100 · (1 + r_m)^H`.
double indexEndValue(double rm, int horizonYears) =>
    100.0 * math.pow(1 + rm, horizonYears).toDouble();

/// "You" value at sample index [j] (0..[totalSamplePoints] − 1), before
/// noise. Computed from the segment/sample counts directly — never from an
/// accumulated time float — so it lands exactly on [youEndValue] at the
/// final segment boundary.
double _youTrendAt(List<double> growthRates, int horizonYears, int j) {
  final lastSegment = growthRates.length - 1;
  final segIdx = math.min(j ~/ samplesPerSegment, lastSegment);
  final samplesIntoSeg = j - segIdx * samplesPerSegment;
  final segmentYears = horizonYears / segmentCount;
  final tInSeg = samplesIntoSeg / samplesPerSegment * segmentYears;
  var value = 100.0;
  for (var i = 0; i < segIdx; i++) {
    value *= math.pow(1 + growthRates[i], segmentYears);
  }
  return value * math.pow(1 + growthRates[segIdx], tInSeg);
}

/// Index value at sample index [j], before noise. Same integer-indexed
/// construction as [_youTrendAt], so it lands exactly on [indexEndValue].
double _indexTrendAt(double rm, int horizonYears, int j) {
  final t = horizonYears * j / (totalSamplePoints - 1);
  return 100.0 * math.pow(1 + rm, t);
}

/// A deterministic noise fraction per sample point for one line: exactly
/// zero at every segment boundary (every multiple of [samplesPerSegment],
/// including the first and last point), otherwise a seeded pseudo-random
/// value tapered to zero at both ends of its segment — the "bridge" shape.
/// [seed] mixes the session id with a per-line tag, so the index and "you"
/// noise are independent streams even for the same session.
List<double> _noiseFractions(int seed, double amplitude) {
  final rnd = math.Random(seed);
  return [
    for (var j = 0; j < totalSamplePoints; j++)
      () {
        final draw = rnd.nextDouble() * 2 - 1; // always draw: keep one stream
        final k = j % samplesPerSegment;
        if (k == 0) return 0.0; // segment boundary, incl. j == 0 and the end
        final u = k / samplesPerSegment;
        final window = math.sin(math.pi * u); // 0 at both ends of the segment
        return amplitude * window * draw;
      }(),
  ];
}

int _seed(int sessionId, int streamTag) => sessionId * 97 + streamTag;

/// Full noisy path for "you", as chart spots (x = years, y = value of 100).
List<ChartPoint> youChartPath({
  required List<RevealCard> cards,
  required double rm,
  required int horizonYears,
  required int sessionId,
}) {
  final growthRates = segmentGrowthRates(cards, rm);
  final noise = _noiseFractions(_seed(sessionId, _youStream), youNoiseFraction);
  return [
    for (var j = 0; j < totalSamplePoints; j++)
      (
        x: horizonYears * j / (totalSamplePoints - 1),
        y: _youTrendAt(growthRates, horizonYears, j) * (1 + noise[j]),
      ),
  ];
}

/// Full noisy path for the index, as chart spots.
List<ChartPoint> indexChartPath({
  required double rm,
  required int horizonYears,
  required int sessionId,
}) {
  final noise = _noiseFractions(
    _seed(sessionId, _indexStream),
    indexNoiseFraction,
  );
  return [
    for (var j = 0; j < totalSamplePoints; j++)
      (
        x: horizonYears * j / (totalSamplePoints - 1),
        y: _indexTrendAt(rm, horizonYears, j) * (1 + noise[j]),
      ),
  ];
}

/// The years at which a faint segment-boundary marker belongs (the interior
/// boundaries only; the chart's own edges already mark 0 and the horizon).
List<double> segmentBoundaryYears(int horizonYears) => [
  for (var k = 1; k < segmentCount; k++) horizonYears * k / segmentCount,
];
