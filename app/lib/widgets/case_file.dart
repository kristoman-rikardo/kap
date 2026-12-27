import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/code_labels.dart';
import '../l10n/number_format.dart';
import '../models/game_card.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import 'desk.dart';
import 'redaction.dart';

/// The numbers on a file, in reading order. The key names the definition.
enum Metric { pe, ps, debt, gross, operating, net, roic, revenue, eps }

String metricLabel(AppLocalizations l, Metric m) => switch (m) {
  Metric.pe => l.metricPe,
  Metric.ps => l.metricPs,
  Metric.debt => l.metricDebtEquity,
  Metric.gross => l.metricGrossMargin,
  Metric.operating => l.metricOperatingMargin,
  Metric.net => l.metricNetMargin,
  Metric.roic => l.metricRoic,
  Metric.revenue => l.metricRevenueGrowth,
  Metric.eps => l.metricEpsGrowth,
};

String metricMeaning(AppLocalizations l, Metric m) => switch (m) {
  Metric.pe => l.meaningPe,
  Metric.ps => l.meaningPs,
  Metric.debt => l.meaningDebt,
  Metric.gross => l.meaningGross,
  Metric.operating => l.meaningOperating,
  Metric.net => l.meaningNet,
  Metric.roic => l.meaningRoic,
  Metric.revenue => l.meaningRevenue,
  Metric.eps => l.meaningEps,
};

String metricValue(AppLocalizations l, AppNumberFormat f, CardPayload p, Metric m) {
  final x = p.fundamentals;
  return switch (m) {
    Metric.pe =>
      x.pe == null ? l.metricPeNegative : f.decimal(x.pe!, decimals: x.pe! >= 100 ? 0 : 1),
    Metric.ps => f.decimal(x.ps),
    Metric.debt => x.debtToEquity < 0 ? l.metricPeNegative : f.decimal(x.debtToEquity),
    Metric.gross => f.percent(x.grossMargin),
    Metric.operating => f.percent(x.operatingMargin),
    Metric.net => f.percent(x.netMargin),
    Metric.roic => f.percent(x.roic),
    Metric.revenue => f.percent(p.growth.revCagr3y),
    Metric.eps => p.growth.epsCagr3y == null ? l.dashPlaceholder : f.percent(p.growth.epsCagr3y!),
  };
}

/// One anonymous company as a typed file. Everything fits one phone screen in
/// most cases; if it does not, the paper scrolls.
class CaseFile extends StatelessWidget {
  const CaseFile({
    super.key,
    required this.card,
    required this.total,
    this.hint,
    this.marks,
    this.scroll,
  });

  final GameCard card;
  final int total;
  final ScrollController? scroll;

  /// A pencil note at the bottom, only on the very first file.
  final String? hint;

  /// The textbook's pencil marks: metric name → `high`, `low` or `loss`.
  final Map<String, String>? marks;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = card.payload;
    return PaperSheet(
      seed: card.cardNo * 31 + 5,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) {
          // On a short screen the numbers come first, so nothing vital hides.
          final short = box.maxHeight < 500;
          final story = Text(p.narrative, style: Moat.serif(17, height: 1.34));
          final numbers = _Numbers(payload: p, marks: marks ?? const {});
          return SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      l.caseNumber(card.cardNo, total),
                      style: Moat.mono(13, bold: true, color: Moat.inkSoft),
                    ),
                    const Spacer(),
                    Flexible(
                      child: Redacted(width: 128, height: 19, semanticLabel: l.caseNameHidden),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  sectorCoarseLabel(l, p.sectorCoarse),
                  style: Moat.serif(29, weight: 600, height: 1.05),
                ),
                const SizedBox(height: 2),
                Text(capLabel(l, p.cap), style: Moat.serif(16, color: Moat.inkSoft, italic: true)),
                const SizedBox(height: 10),
                short ? numbers : story,
                const SizedBox(height: 14),
                short ? story : numbers,
                const SizedBox(height: 12),
                _Climate(macro: p.macro),
                if (hint != null) ...[
                  const SizedBox(height: 14),
                  Text(hint!, style: Moat.serif(17, italic: true, color: Moat.graphite)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.payload, required this.marks});

  final CardPayload payload;
  final Map<String, String> marks;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final groups = [
      (l.groupPrice, [Metric.pe, Metric.ps, Metric.debt]),
      (l.groupProfit, [Metric.gross, Metric.operating, Metric.net]),
      (l.groupGrowth, [Metric.roic, Metric.revenue, Metric.eps]),
    ];
    return Column(
      children: [
        for (final (title, metrics) in groups)
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Moat.ink, width: 1.2)),
            ),
            padding: const EdgeInsets.only(top: 5, bottom: 7),
            child: Semantics(
              label: title,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final m in metrics)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _Number(metric: m, payload: payload, mark: marks[m.name]),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.metric, required this.payload, this.mark});

  final Metric metric;
  final CardPayload payload;
  final String? mark;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final label = metricLabel(l, metric);
    final value = metricValue(l, f, payload, metric);
    final note = switch (mark) {
      'high' => l.markHigh,
      'low' => l.markLow,
      'loss' => l.markLoss,
      _ => null,
    };
    void open() => showMeaning(
      context,
      title: label,
      value: value,
      body: metricMeaning(l, metric),
      note: note,
    );
    return Semantics(
      container: true,
      button: true,
      label: note == null ? '$label $value' : '$label $value. $note',
      hint: l.meaningHint,
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, maxLines: 1, style: Moat.serif(14, color: Moat.inkSoft)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  CustomPaint(
                    foregroundPainter: mark == null ? null : const _PencilRing(),
                    child: Text(value, maxLines: 1, style: Moat.mono(19, bold: true)),
                  ),
                  if (mark != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 11),
                      child: Text(switch (mark) {
                        'low' => l.markLowShort,
                        'loss' => l.markLossShort,
                        _ => l.markHighShort,
                      }, style: Moat.serif(14, italic: true, color: Moat.graphite)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quick pencil ring around a number that stands out.
class _PencilRing extends CustomPainter {
  const _PencilRing();

  @override
  void paint(Canvas canvas, Size s) {
    final pen = Paint()
      ..color = Moat.graphite
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final r = Rect.fromLTRB(-7, -2, s.width + 7, s.height + 1);
    canvas.drawPath(
      Path()
        ..moveTo(r.left + 5, r.top + 5)
        ..cubicTo(r.width * 0.3, r.top - 3, r.right, r.top - 1, r.right, r.center.dy)
        ..cubicTo(r.right, r.bottom + 3, r.left, r.bottom + 4, r.left, r.center.dy + 1)
        ..cubicTo(r.left, r.top + 2, r.width * 0.2, r.top - 1, r.width * 0.55, r.top + 1),
      pen,
    );
  }

  @override
  bool shouldRepaint(_PencilRing old) => false;
}

/// The fax: this company's numbers next to the typical ones in its sector.
Future<void> showFax(BuildContext context, CardPayload payload, Map<String, double> sector) {
  Sfx.play('printer', volume: 0.5);
  final l = AppLocalizations.of(context);
  final f = AppNumberFormat(Localizations.localeOf(context).toString());
  String typical(Metric m) {
    final v = sector[m.name];
    if (v == null) return l.dashPlaceholder;
    return switch (m) {
      Metric.pe || Metric.ps || Metric.debt => f.decimal(v),
      _ => f.percent(v),
    };
  }

  Widget row(String a, String b, String c, {bool head = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2.5),
    child: Row(
      children: [
        Expanded(
          child: Text(a, style: Moat.mono(14, bold: head)),
        ),
        SizedBox(
          width: 78,
          child: Text(b, textAlign: TextAlign.right, style: Moat.mono(14, bold: true)),
        ),
        SizedBox(
          width: 78,
          child: Text(
            c,
            textAlign: TextAlign.right,
            style: Moat.mono(14, bold: head),
          ),
        ),
      ],
    ),
  );
  return _slideUp(
    context,
    PaperSheet(
      color: const Color(0xFFF7F4EA),
      tilt: false,
      seed: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.faxTitle(sectorCoarseLabel(l, payload.sectorCoarse)),
            style: Moat.mono(15, bold: true),
          ),
          const SizedBox(height: 8),
          row('', l.faxThis, l.faxTypical, head: true),
          for (final m in Metric.values)
            row(metricLabel(l, m), metricValue(l, f, payload, m), typical(m)),
        ],
      ),
    ),
  );
}

/// The one thing about the climate that differs between files. Rates and
/// inflation are the same for all five and stand in the memo.
class _Climate extends StatelessWidget {
  const _Climate({required this.macro});

  final MacroBox macro;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Text(
      l.moodLine(sectorSentimentLabel(l, macro.sectorSentiment)),
      style: Moat.serif(14, color: Moat.inkSoft, italic: true, height: 1.3),
    );
  }
}

/// An index card slid in from the bottom: one term, in plain words.
Future<void> showMeaning(
  BuildContext context, {
  required String title,
  required String value,
  required String body,
  String? note,
}) {
  Sfx.play('paper', volume: 0.4);
  return _slideUp(
    context,
    PaperSheet(
      color: Moat.card,
      ruled: true,
      seed: title.length + 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(title, style: Moat.serif(22, weight: 600))),
              Text(value, style: Moat.mono(20, bold: true)),
            ],
          ),
          const SizedBox(height: 8),
          Text(body, style: Moat.serif(18, height: 1.35)),
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(note, style: Moat.serif(18, italic: true, color: Moat.graphite)),
          ],
        ],
      ),
    ),
  );
}

/// The file as it looked before the reveal, to look at with the answer in hand.
Future<void> showFileAgain(BuildContext context, GameCard card, int total) => _slideUp(
  context,
  SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.72,
    child: CaseFile(card: card, total: total),
  ),
);

Future<void> _slideUp(BuildContext context, Widget sheet) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierLabel: AppLocalizations.of(context).closeLabel,
    barrierColor: const Color(0x55000000),
    elevation: 0,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: Desk.maxWidth),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: SingleChildScrollView(child: sheet),
        ),
      ),
    ),
  );
}
