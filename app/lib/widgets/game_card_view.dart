import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/code_labels.dart';
import '../l10n/number_format.dart';
import '../models/game_card.dart';

/// Renders one anonymized blind card — the three layers from Instructions §3.
///
/// The shared batch regime lives in the intro banner (one macro picture per
/// batch, 04 §5.6), so the card itself only carries a slim, expandable macro
/// strip — icon chips that unfold to the full grid on tap. That frees the
/// vertical space for what varies per card: fundamentals and situation.
///
/// The body scrolls vertically so the full card fits any screen size without
/// overflow (the card swiper only claims horizontal drags). Term-chips,
/// knowledge-level definitions and motion come later (06 §8).
class GameCardView extends StatelessWidget {
  const GameCardView({super.key, required this.card});

  final GameCard card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final p = card.payload;

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    sectorCoarseLabel(l10n, p.sectorCoarse),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _CapChip(cap: p.cap),
              ],
            ),
            const SizedBox(height: 10),
            MacroStrip(macro: p.macro),
            const SizedBox(height: 16),
            _SectionLabel(l10n.cardSectionFundamentals),
            const SizedBox(height: 10),
            _MetricsGrid(fundamentals: p.fundamentals, growth: p.growth),
            const SizedBox(height: 16),
            _SectionLabel(l10n.cardSectionSituation),
            const SizedBox(height: 6),
            Text(
              p.narrative,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icons shared by the macro strip and the intro banner. Keyed off the
/// language-neutral codes the API sends (docs/i18n.md), not translated
/// words — the whole point of codes is that this switch never needs a
/// locale check.
IconData rateDirectionIcon(String code) => switch (code) {
  'rising' => Icons.north_east,
  'falling' => Icons.south_east,
  _ => Icons.east,
};

IconData sentimentIcon(String code) => switch (code) {
  'optimistic' || 'euphoric' => Icons.sentiment_satisfied,
  'pessimistic' => Icons.sentiment_dissatisfied,
  _ => Icons.sentiment_neutral,
};

/// Slim one-line macro summary; tap unfolds the detailed 2×2 grid. The regime
/// is batch-shared and already presented in the intro — this is a reminder,
/// not the primary display, so it defaults to collapsed.
class MacroStrip extends StatefulWidget {
  const MacroStrip({super.key, required this.macro});

  final MacroBox macro;

  @override
  State<MacroStrip> createState() => _MacroStripState();
}

class _MacroStripState extends State<MacroStrip> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final m = widget.macro;
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          // Icons carry the dimension (rate arrow, inflation
                          // flame, sector mood); words only carry the band —
                          // that's what keeps this to a single line.
                          _MacroChip(
                            icon: rateDirectionIcon(m.rateDirection),
                            text: l10n.macroChipRate(
                              macroRateLevelLabel(l10n, m.rateLevel),
                            ),
                          ),
                          _MacroChip(
                            icon: Icons.local_fire_department_outlined,
                            text: macroInflationBandLabel(
                              l10n,
                              m.inflationBand,
                            ),
                          ),
                          _MacroChip(
                            icon: sentimentIcon(m.sectorSentiment),
                            text: sectorSentimentLabel(
                              l10n,
                              m.sectorSentiment,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (_expanded) ...[
                  const SizedBox(height: 12),
                  _MacroGrid(macro: m),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    );
  }
}

class _CapChip extends StatelessWidget {
  const _CapChip({required this.cap});

  final String cap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        capLabel(l10n, cap),
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

/// 2×2 of label-over-value macro cells — the expanded state of [MacroStrip],
/// which provides the surrounding chrome.
class _MacroGrid extends StatelessWidget {
  const _MacroGrid({required this.macro});

  final MacroBox macro;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _Cell(
                label: l10n.macroCellRatesLabel,
                value: l10n.macroRateCellValue(
                  macroRateLevelLabel(l10n, macro.rateLevel),
                  macroRateDirectionLabel(l10n, macro.rateDirection),
                ),
              ),
            ),
            Expanded(
              child: _Cell(
                label: l10n.macroCellInflationLabel,
                value: macroInflationBandLabel(l10n, macro.inflationBand),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _Cell(
                label: l10n.macroCellGdpLabel,
                value: macroGdpBandLabel(l10n, macro.gdpBand),
              ),
            ),
            Expanded(
              child: _Cell(
                label: l10n.macroCellSectorLabel,
                value: sectorSentimentLabel(l10n, macro.sectorSentiment),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The nine fundamentals as thematic rows:
/// valuation + leverage / margins / returns + growth.
class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.fundamentals, required this.growth});

  final Fundamentals fundamentals;
  final Growth growth;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final f = fundamentals;
    String mult(double v) => '${format.decimal(v)}×';
    String pct(double v) => format.percent(v);
    String pctOrDash(double? v) => v == null ? l10n.dashPlaceholder : pct(v);

    final rows = <List<(String, String)>>[
      [
        (l10n.metricPe, f.pe == null ? l10n.metricPeNegative : format.decimal(f.pe!)),
        (l10n.metricPs, mult(f.ps)),
        (l10n.metricDebtEquity, mult(f.debtToEquity)),
      ],
      [
        (l10n.metricGrossMargin, pct(f.grossMargin)),
        (l10n.metricOperatingMargin, pct(f.operatingMargin)),
        (l10n.metricNetMargin, pct(f.netMargin)),
      ],
      [
        (l10n.metricRoic, pct(f.roic)),
        (l10n.metricRevenueGrowth, pct(growth.revCagr3y)),
        (l10n.metricEpsGrowth, pctOrDash(growth.epsCagr3y)),
      ],
    ];

    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, value) in rows[i])
                  Expanded(
                    child: _Cell(label: label, value: value),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A muted label over a prominent value — the basic readable unit.
class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
