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
    Metric.debt => f.decimal(x.debtToEquity),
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
  const CaseFile({super.key, required this.card, required this.total, this.hint});

  final GameCard card;
  final int total;

  /// A pencil note at the bottom, only on the very first file.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = card.payload;
    return PaperSheet(
      seed: card.cardNo * 31 + 5,
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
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
                Flexible(child: Redacted(width: 128, height: 19, semanticLabel: l.caseNameHidden)),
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
            Text(p.narrative, style: Moat.serif(16.5, height: 1.32)),
            const SizedBox(height: 14),
            _Numbers(payload: p),
            const SizedBox(height: 12),
            _Climate(macro: p.macro),
            if (hint != null) ...[
              const SizedBox(height: 14),
              Text(hint!, style: Moat.serif(17, italic: true, color: Moat.pencil)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.payload});

  final CardPayload payload;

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
                      child: _Number(metric: m, payload: payload),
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
  const _Number({required this.metric, required this.payload});

  final Metric metric;
  final CardPayload payload;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final label = metricLabel(l, metric);
    final value = metricValue(l, f, payload, metric);
    void open() => showMeaning(context, title: label, value: value, body: metricMeaning(l, metric));
    return Semantics(
      container: true,
      button: true,
      label: '$label $value',
      hint: l.meaningHint,
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Moat.serif(14, color: Moat.inkSoft),
            ),
            Text(value, maxLines: 1, style: Moat.mono(19, bold: true)),
          ],
        ),
      ),
    );
  }
}

/// The market climate as one typed sentence. Same for all five files.
class _Climate extends StatelessWidget {
  const _Climate({required this.macro});

  final MacroBox macro;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Text(
      l.climateLine(
        macroRateLevelLabel(l, macro.rateLevel),
        macroRateDirectionLabel(l, macro.rateDirection),
        macroInflationBandLabel(l, macro.inflationBand),
        macroGdpBandLabel(l, macro.gdpBand),
        sectorSentimentLabel(l, macro.sectorSentiment),
      ),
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
}) {
  Sfx.play('paper', volume: 0.4);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x55000000),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: Desk.maxWidth),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: PaperSheet(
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
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
