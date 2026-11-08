import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/code_labels.dart';
import '../l10n/number_format.dart';
import '../models/choice.dart';
import '../models/reveal.dart';
import 'reveal_chart_math.dart';

/// The reveal — the only place truth (names, alpha, points) is shown (06 §10).
///
/// Order follows the truth-layer-first principle (01 §3.2: alpha is the truth
/// layer, points are the game layer): first you vs the index as a chart, then
/// the compact game score, then the per-card flips — each carrying its own
/// fasit so the lesson sits next to the outcome. Outcome colour (green/red)
/// is deliberately allowed here and only here (06 §1/§14).
class RevealView extends StatelessWidget {
  const RevealView({
    super.key,
    required this.reveal,
    this.onReplay,
    this.onClose,
  });

  final Reveal reveal;

  /// «Spill igjen» — only offered for practice rounds. The daily round is one
  /// attempt per user (05 §4.1), so the daily reveal passes null here.
  final VoidCallback? onReplay;

  /// «Tilbake» — shown when there is nothing to replay.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final idealByCard = {
      for (final c in reveal.ideal.choices) c.cardNo: c.choice,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ChartCard(reveal: reveal),
        const SizedBox(height: 12),
        _ScoreStrip(reveal: reveal),
        const SizedBox(height: 12),
        _LevelsCard(reveal: reveal),
        const SizedBox(height: 16),
        for (final (i, card) in reveal.cards.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _FlipTile(
              delay: Duration(milliseconds: 250 + 350 * i),
              card: card,
              idealChoice: idealByCard[card.cardNo],
            ),
          ),
        _PerfectRoundNote(reveal: reveal),
        const SizedBox(height: 24),
        if (onReplay != null)
          Center(
            child: FilledButton(
              onPressed: onReplay,
              child: Text(l10n.revealPlayAgainButton),
            ),
          )
        else if (onClose != null)
          Center(
            child: FilledButton.tonal(
              onPressed: onClose,
              child: Text(l10n.revealBackButton),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Reveal is where outcome colour lives. Green has no Material 3 scheme slot,
/// so the pair is defined once here (moves to theme tokens with 06 §14).
Color _outcomeColor(BuildContext context, double value) {
  if (value == 0) return Theme.of(context).colorScheme.onSurfaceVariant;
  return value > 0
      ? const Color(0xFF2E7D32)
      : Theme.of(context).colorScheme.error;
}

/// You vs the index over the horizon — the first thing the player sees.
///
/// Junior has no weighting, so "your portfolio" is the equal-weight reading of
/// the five choices: the index return plus the average alpha contribution
/// (mean of a_i, 01 §3.1). Real daily series replace this stylized compounding
/// when the pipeline lands.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.reveal});

  final Reveal reveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final b = reveal.benchmark;
    final meanA =
        reveal.cards.fold(0.0, (sum, c) => sum + c.a) / reveal.cards.length;
    final years = reveal.horizonYears;
    final youColor = _outcomeColor(context, meanA);
    final indexColor = theme.colorScheme.onSurfaceVariant;

    // Segment-by-segment compounding + deterministic bridge noise
    // (docs/reveal.md §3), not the old smooth 100·(1+r)^t curve.
    final growthRates = segmentGrowthRates(reveal.cards, b.rm);
    final youEnd = youEndValue(growthRates, years);
    final indexEnd = indexEndValue(b.rm, years);
    final youSpots = youChartPath(
      cards: reveal.cards,
      rm: b.rm,
      horizonYears: years,
      sessionId: reveal.sessionId,
    );
    final indexSpots = indexChartPath(
      rm: b.rm,
      horizonYears: years,
      sessionId: reveal.sessionId,
    );
    final boundaryYears = segmentBoundaryYears(years);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.revealChartTitle, style: theme.textTheme.labelLarge),
          const SizedBox(height: 2),
          Text(
            l10n.revealPerYear(format.signedPercent(meanA)),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: youColor,
            ),
          ),
          Text(
            l10n.revealAlphaCaption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (v) => FlLine(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.4,
                    ),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          l10n.revealChartYearLabel(value.toInt()),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    for (final x in boundaryYears)
                      VerticalLine(
                        x: x,
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                        strokeWidth: 1,
                      ),
                  ],
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: indexSpots,
                    color: indexColor,
                    barWidth: 2,
                    dashArray: [6, 4],
                    dotData: const FlDotData(show: false),
                  ),
                  LineChartBarData(
                    spots: youSpots,
                    color: youColor,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            children: [
              _LegendEntry(
                color: youColor,
                label: l10n.revealLegendYouTotal(
                  format.signedPercent(youEnd / 100.0 - 1.0),
                ),
              ),
              _LegendEntry(
                color: indexColor,
                label: l10n.revealLegendIndexTotal(
                  format.signedPercent(indexEnd / 100.0 - 1.0),
                ),
                dashed: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendEntry extends StatelessWidget {
  const _LegendEntry({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// The game-layer score, demoted to a compact strip under the chart
/// (points are the squashed play-number; alpha above is the truth).
class _ScoreStrip extends StatelessWidget {
  const _ScoreStrip({required this.reveal});

  final Reveal reveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final hitRate = reveal.hitRate;
    final parts = [
      l10n.revealScorePoints(format.signedDecimal(reveal.score)),
      if (hitRate != null) l10n.homeHitRate(format.percent(hitRate)),
      if (reveal.bonus > 0)
        l10n.revealPerfectRoundBonus(format.decimal(reveal.bonus, decimals: 0)),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.sports_esports_outlined,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              parts.join('  ·  '),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The three levels to beat (docs/reveal.md §2): the index, the Oracle, and
/// a rotating lucky persona, each worth one more star than the last. Hidden
/// entirely for a payload from before targets existed (`targets` empty) so
/// an old cached reveal still renders cleanly.
class _LevelsCard extends StatelessWidget {
  const _LevelsCard({required this.reveal});

  final Reveal reveal;

  @override
  Widget build(BuildContext context) {
    if (reveal.targets.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final targets = [...reveal.targets]
      ..sort((a, b) => a.stars.compareTo(b.stars));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.revealLevelsTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              _StarRow(filled: reveal.stars, total: 3, size: 20),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.revealStarsCaption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (final target in targets)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _LevelRow(target: target, reveal: reveal, format: format),
            ),
        ],
      ),
    );
  }
}

/// One row: the target's star count, who it is, its target score, and
/// whether this round's score strictly beat it (docs/reveal.md §2).
class _LevelRow extends StatelessWidget {
  const _LevelRow({required this.target, required this.reveal, required this.format});

  final RevealTarget target;
  final Reveal reveal;
  final AppNumberFormat format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final beaten = reveal.score > target.score;
    final scoreText = l10n.homeScorePointsShort(
      format.decimal(target.score, decimals: 0),
    );
    return Row(
      children: [
        _StarRow(filled: target.stars, total: 3, size: 13),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            revealTargetLabel(l10n, target),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        Text(
          beaten ? '$scoreText ✓' : scoreText,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: beaten ? FontWeight.w700 : FontWeight.w400,
            color: beaten
                ? _outcomeColor(context, 1)
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// [filled] of [total] stars, filled left to right — used both for the
/// round's earned stars and for a level's star count.
class _StarRow extends StatelessWidget {
  const _StarRow({required this.filled, required this.total, this.size = 18});

  final int filled;
  final int total;
  final double size;

  static const _starColor = Color(0xFFF2A900);

  @override
  Widget build(BuildContext context) {
    final emptyColor = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < total; i++)
          Icon(
            i < filled ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: i < filled ? _starColor : emptyColor,
          ),
      ],
    );
  }
}

/// One revealed card: starts face-down, flips up after [delay].
class _FlipTile extends StatefulWidget {
  const _FlipTile({
    required this.delay,
    required this.card,
    required this.idealChoice,
  });

  final Duration delay;
  final RevealCard card;
  final Choice? idealChoice;

  @override
  State<_FlipTile> createState() => _FlipTileState();
}

class _FlipTileState extends State<_FlipTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  late final Animation<double> _flip = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _flip,
      builder: (context, _) {
        final showingBack = _flip.value < 0.5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(_flip.value * math.pi),
          child: showingBack
              ? _TileFaceDown(cardNo: widget.card.cardNo)
              // The face-up side renders inside a half-turned parent, so it
              // gets its own half-turn to read upright.
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateX(math.pi),
                  child: _TileFaceUp(
                    card: widget.card,
                    idealChoice: widget.idealChoice,
                  ),
                ),
        );
      },
    );
  }
}

class _TileFaceDown extends StatelessWidget {
  const _TileFaceDown({required this.cardNo});

  final int cardNo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      height: 96,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        l10n.revealCardLabel(cardNo),
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _TileFaceUp extends StatelessWidget {
  const _TileFaceUp({required this.card, required this.idealChoice});

  final RevealCard card;
  final Choice? idealChoice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final pointsColor = _outcomeColor(context, card.points);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  l10n.revealItWas(card.name, card.ticker),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                format.signedDecimal(card.points),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: pointsColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Tag(text: l10n.revealYouPicked(choiceLabel(l10n, card.choice))),
              ..._fasitTags(context, l10n),
              Text(
                l10n.revealStockLine(
                  format.signedPercent(card.r),
                  format.signedPercent(card.alpha),
                ),
                style: theme.textTheme.bodySmall,
              ),
              if (card.event != null)
                _Tag(
                  text: card.event == 'acquired'
                      ? l10n.revealEventAcquired
                      : l10n.revealEventDelisted,
                  emphasized: true,
                ),
              ..._cashTags(l10n),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            card.clue,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontStyle: FontStyle.italic,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  /// The optimal call, shown on the card itself so the lesson lands where the
  /// outcome is. Cash is named as a valid alternative when the stock actually
  /// fell (01 §8's two-way cash nuance) — alpha-wise short beat it, but
  /// capital preservation was a defensible call.
  List<Widget> _fasitTags(BuildContext context, AppLocalizations l10n) {
    final ideal = idealChoice;
    if (ideal == null) return const [];
    final hit = card.choice == ideal;
    final cashWasDecent = card.rCum < 0 && card.choice != Choice.cash;
    return [
      _Tag(
        text: '${l10n.revealBestCall(choiceLabel(l10n, ideal))}${hit ? ' ✓' : ''}',
        emphasized: true,
        outline: hit ? _outcomeColor(context, 1) : null,
      ),
      if (cashWasDecent) _Tag(text: l10n.revealCashAlsoFine),
    ];
  }

  /// Cash gets a psychological marker separate from its (alpha) score:
  /// avoided a real loss vs missed a rise (01 §3.2 / 06 §10).
  List<Widget> _cashTags(AppLocalizations l10n) {
    if (card.choice != Choice.cash) return const [];
    return [
      card.rCum < 0
          ? _Tag(text: l10n.revealCashAvoidedLoss, emphasized: true)
          : _Tag(text: l10n.revealCashMissedGain),
    ];
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.emphasized = false, this.outline});

  final String text;
  final bool emphasized;
  final Color? outline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: emphasized
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: outline ?? theme.colorScheme.outlineVariant,
          width: outline == null ? 1 : 1.5,
        ),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: emphasized
              ? theme.colorScheme.onSecondaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Footer: what a perfect round was worth, plus the ex-ante cash lesson that
/// must accompany any hindsight framing (01 §8).
class _PerfectRoundNote extends StatelessWidget {
  const _PerfectRoundNote({required this.reveal});

  final Reveal reveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        l10n.revealFooterNote(format.signedDecimal(reveal.ideal.score)),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          height: 1.4,
        ),
      ),
    );
  }
}
