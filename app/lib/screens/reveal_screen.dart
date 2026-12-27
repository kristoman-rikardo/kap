import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/code_labels.dart';
import '../l10n/number_format.dart';
import '../models/choice.dart';
import '../models/game_card.dart';
import '../models/reveal.dart';
import '../services/first_time.dart';
import '../services/sfx.dart';
import '../services/share.dart';
import '../theme/moat.dart';
import '../widgets/case_file.dart';
import '../widgets/desk.dart';
import '../widgets/redaction.dart';
import '../widgets/stamp.dart';
import 'career_screen.dart' show moneyText;
import 'reveal_chart_math.dart';

/// The reveal, file by file, then the verdict. The only place truth is shown
/// (06 §10), and the only place green and red mean anything.
class RevealFlow extends StatefulWidget {
  const RevealFlow({
    super.key,
    required this.reveal,
    required this.onClose,
    this.dailyDate,
    this.cards = const [],
  });

  /// The files as they were played, to look at again from the verdict.
  final List<GameCard> cards;

  final Reveal reveal;
  final String? dailyDate;
  final VoidCallback onClose;

  @override
  State<RevealFlow> createState() => _RevealFlowState();
}

class _RevealFlowState extends State<RevealFlow> {
  int _index = 0;
  late final bool _explainPoints = !FirstTime.knowsPoints;

  @override
  void initState() {
    super.initState();
    if (_explainPoints) FirstTime.pointsLearned();
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.reveal.cards;
    if (_index >= cards.length) {
      return VerdictView(
        reveal: widget.reveal,
        cards: widget.cards,
        dailyDate: widget.dailyDate,
        onClose: widget.onClose,
        fresh: true,
      );
    }
    return RevealFile(
      key: ValueKey(_index),
      reveal: widget.reveal,
      card: cards[_index],
      total: cards.length,
      pointsNote: _index == 0 && _explainPoints,
      onNext: () {
        Sfx.play('paper');
        setState(() => _index++);
      },
      onSkip: () => setState(() => _index = cards.length),
    );
  }
}

/// One file opening: wait, ink lifts, years roll, result lands.
class RevealFile extends StatefulWidget {
  const RevealFile({
    super.key,
    required this.reveal,
    required this.card,
    required this.total,
    required this.onNext,
    required this.onSkip,
    this.pointsNote = false,
  });

  /// First file ever: say what the points are instead of who the company was.
  final bool pointsNote;

  final Reveal reveal;
  final RevealCard card;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  State<RevealFile> createState() => _RevealFileState();
}

class _RevealFileState extends State<RevealFile> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3700),
  );
  // One thing at a time: the stock, the index, the stamp, then the words.
  static const _stockAt = 0.60;
  static const _indexAt = 0.70;
  static const _stampAt = 0.81;
  static const _wordsAt = 0.90;

  final List<Timer> _cues = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (calmMotion(context)) {
        _c.value = 1;
        return;
      }
      _c.forward();
      void cue(double at, String sound, [double volume = 0.7]) =>
          _cues.add(Timer(_c.duration! * at, () => Sfx.play(sound, volume: volume)));
      cue(0.12, 'tick', 0.4);
      cue(0.16, 'tick', 0.45);
      cue(0.20, 'tick', 0.5);
      cue(0.24, 'wipe', 0.6);
      for (var i = 0; i < 7; i++) {
        cue(0.37 + i * 0.024, 'tick', 0.35);
      }
      cue(_stockAt, 'key', 0.5);
      cue(_indexAt, 'key', 0.5);
      cue(_stampAt + 0.03, widget.card.points > 0 ? 'good' : 'bad');
      _cues.add(Timer(_c.duration! * (_stampAt + 0.03), Sfx.thump));
    });
  }

  void _stopCues() {
    for (final t in _cues) {
      t.cancel();
    }
    _cues.clear();
  }

  @override
  void dispose() {
    _stopCues();
    _c.dispose();
    super.dispose();
  }

  double _span(double from, double to, [Curve curve = Curves.linear]) =>
      curve.transform(((_c.value - from) / (to - from)).clamp(0.0, 1.0));

  void _tap() {
    if (_c.value < _wordsAt) {
      _stopCues();
      Sfx.play(widget.card.points > 0 ? 'good' : 'bad');
      _c.value = 1;
    } else {
      widget.onNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final card = widget.card;
    final r = widget.reveal;
    final start = DateTime.parse(r.decisionDate).year;
    final last = card.cardNo == widget.total;
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [QuietLink(label: l.revealSkip, onTap: widget.onSkip)],
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final enter = _span(0, 0.10, Curves.easeOutBack);
                    final ink = _span(0.24, 0.35, Curves.easeInOut);
                    final years = _span(0.37, 0.56);
                    final land = _span(_stampAt, _stampAt + 0.03, Curves.easeIn);
                    return Transform.translate(
                      offset: Offset(0, (1 - enter) * 500),
                      child: PaperSheet(
                        seed: card.cardNo * 31 + 5,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.caseNumber(card.cardNo, widget.total),
                                  style: Moat.mono(13, bold: true, color: Moat.inkSoft),
                                ),
                                const Spacer(),
                                StampMark(
                                  text: choiceLabel(l, card.choice),
                                  color: choiceInk(card.choice),
                                  size: 20,
                                  angle: 0.07,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Redacted(
                                progress: ink,
                                child: Text(
                                  card.name,
                                  style: Moat.serif(
                                    MediaQuery.sizeOf(context).width < 350 ? 24 : 31,
                                    weight: 650,
                                    height: 1.08,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Hidden until the wheels turn: the period is part of the answer.
                            Opacity(
                              opacity: years > 0 ? 1 : 0,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  children: [
                                    RollingYear(year: start, t: years),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: Text(
                                        l.revealYearsTo,
                                        style: Moat.serif(18, color: Moat.inkSoft),
                                      ),
                                    ),
                                    RollingYear(year: start + r.horizonYears, t: years),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Opacity(
                              opacity: _c.value >= _stockAt ? 1 : 0,
                              child: _Ledger(
                                l.revealStockRow,
                                f.signedPercent(card.rCum, decimals: 0),
                                bold: true,
                              ),
                            ),
                            Opacity(
                              opacity: _c.value >= _indexAt ? 1 : 0,
                              child: _Ledger(
                                l.revealIndexRow,
                                f.signedPercent(r.benchmark.rmCum, decimals: 0),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Opacity(
                                    opacity: land,
                                    child: Text(
                                      outcomeLine(l, card),
                                      style: Moat.serif(19, height: 1.25),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Opacity(
                                  opacity: land,
                                  child: Transform.scale(
                                    scale: 1.9 - 0.9 * land,
                                    child: StampMark(
                                      text: f.signedDecimal(
                                        shownPoints(r)[card.cardNo]!.toDouble(),
                                      ),
                                      color: Moat.outcome(card.points),
                                      size: 30,
                                      seed: card.cardNo,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Opacity(
                              opacity: _span(_wordsAt, 0.98),
                              child: Text(
                                widget.pointsNote ? l.pointsNote : card.clue,
                                style: Moat.serif(
                                  17,
                                  italic: true,
                                  color: widget.pointsNote ? Moat.graphite : Moat.inkSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16, top: 6),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CardButton(
              label: last ? l.revealVerdictButton : l.revealNextButton,
              onPressed: _c.value < _wordsAt ? null : widget.onNext,
            ),
          ),
        ),
      ],
    );
  }
}

class _Ledger extends StatelessWidget {
  const _Ledger(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 7),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Moat.paperEdge, width: 1.2)),
    ),
    child: Row(
      children: [
        Expanded(child: Text(label, style: Moat.serif(18))),
        Text(value, style: Moat.mono(20, bold: bold)),
      ],
    ),
  );
}

/// What happened, in one sentence that names the call and why it paid or not.
String outcomeLine(AppLocalizations l, RevealCard c) {
  if (c.choice == Choice.cash) {
    if (c.points > 0) return l.outcomeCashGood;
    return c.rCum < 0 ? l.outcomeCashSaved : l.outcomeCashMissed;
  }
  final beat = c.alpha > 0;
  if (c.choice == Choice.long) return beat ? l.outcomeBuyRight : l.outcomeBuyWrong;
  if (beat) return l.outcomeSellWrong;
  return c.rCum > 0 ? l.outcomeSellRightRose : l.outcomeSellRight;
}

/// The verdict sheet. Also what a returning player sees for a played round.
class VerdictView extends StatefulWidget {
  const VerdictView({
    super.key,
    required this.reveal,
    required this.onClose,
    this.dailyDate,
    this.cards = const [],
    this.fresh = false,
  });

  final List<GameCard> cards;

  final Reveal reveal;
  final String? dailyDate;
  final VoidCallback onClose;

  /// True right after the reveal: count up, land the stamp, make a sound.
  final bool fresh;

  @override
  State<VerdictView> createState() => _VerdictViewState();
}

class _VerdictViewState extends State<VerdictView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
    value: widget.fresh ? 0 : 1,
  );
  Timer? _cue;
  final List<Timer> _starCues = [];
  bool _copied = false;
  bool _chart = false;

  @override
  void initState() {
    super.initState();
    if (!widget.fresh) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (calmMotion(context)) {
        _c.value = 1;
        return;
      }
      _c.forward();
      Sfx.play('printer', volume: 0.5);
      for (var i = 0; i < widget.reveal.stars; i++) {
        _starCues.add(Timer(_c.duration! * (0.60 + i * 0.05), () => Sfx.play('key')));
      }
      if (widget.reveal.stars >= 2) {
        _cue = Timer(_c.duration! * 0.84, () {
          Sfx.play('moat');
          Sfx.thump();
        });
      }
    });
  }

  /// After the count: first star at 0.60, then one more for each 0.05.
  int _starsInked(double t) => ((t - 0.60) / 0.05 + 1).floor().clamp(0, 3);

  @override
  void dispose() {
    for (final c in _starCues) {
      c.cancel();
    }
    _cue?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final r = widget.reveal;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
      children: [
        PaperSheet(
          seed: r.sessionId,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final count = Curves.easeOutCubic.transform((_c.value / 0.55).clamp(0, 1));
              final land = Curves.easeIn.transform(((_c.value - 0.80) / 0.05).clamp(0, 1));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.verdictTitle, style: Moat.mono(13, bold: true, color: Moat.inkSoft)),
                  const SizedBox(height: 4),
                  Text(
                    l.homeScorePointsShort(f.signedDecimal(r.score * count)),
                    style: Moat.mono(40, bold: true, color: Moat.outcome(r.score), height: 1.15),
                  ),
                  if (r.bonus > 0)
                    Text(
                      l.revealPerfectRoundBonus(f.decimal(r.bonus, decimals: 0)),
                      style: Moat.serif(16, italic: true, color: Moat.inkSoft),
                    ),
                  const SizedBox(height: 14),
                  Standings(reveal: r, inked: _starsInked(_c.value)),
                  if (r.others case final o?) ...[
                    const SizedBox(height: 10),
                    Text(
                      l.othersLine(f.percent(o.beaten), o.players),
                      style: Moat.serif(18, weight: 600, height: 1.25),
                    ),
                  ],
                  if (r.money > 0) ...[
                    const SizedBox(height: 8),
                    _Ledger(l.verdictPay, '+${moneyText((r.money * count).round())}', bold: true),
                  ],
                  // The stamp has its own strip of paper, so it never covers a number.
                  if (r.stars >= 2) ...[
                    const SizedBox(height: 20),
                    Center(
                      child: Opacity(
                        opacity: land,
                        child: Transform.scale(
                          scale: 2.2 - 1.2 * land,
                          child: FittedBox(
                            child: StampMark(
                              text: l.moatAchieved,
                              color: Moat.forest,
                              size: 20,
                              angle: -0.06,
                              seed: 9,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l.moatMeaning,
                      textAlign: TextAlign.center,
                      style: Moat.serif(16, italic: true, color: Moat.inkSoft),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        for (final c in r.cards)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CompanyLine(
              card: c,
              points: shownPoints(r)[c.cardNo]!,
              onSeeFile: switch (widget.cards.where((x) => x.cardNo == c.cardNo).firstOrNull) {
                null => null,
                final file => () => showFileAgain(context, file, widget.cards.length),
              },
            ),
          ),
        const SizedBox(height: 8),
        if (_chart)
          PaperSheet(
            seed: r.sessionId + 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.chartTitle, style: Moat.serif(18, weight: 600)),
                const SizedBox(height: 10),
                SizedBox(height: 120, child: CustomPaint(painter: _InkChart(r, 1))),
                const SizedBox(height: 6),
                const _ChartKey(),
              ],
            ),
          )
        else
          Center(
            child: QuietLink(
              label: l.showChart,
              onTap: () {
                Sfx.play('paper', volume: 0.4);
                setState(() => _chart = true);
              },
            ),
          ),
        const SizedBox(height: 20),
        if (widget.dailyDate != null) ...[
          Center(
            child: CardButton(
              label: _copied ? l.shareCopied : l.shareButton,
              onPressed: () async {
                final copied = await shareResult(shareText(l, r, widget.dailyDate!));
                if (mounted && copied) setState(() => _copied = true);
              },
            ),
          ),
          const SizedBox(height: 10),
        ],
        Center(
          child: CardButton(
            label: l.verdictDone,
            primary: widget.dailyDate == null,
            onPressed: widget.onClose,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l.disclaimer,
          textAlign: TextAlign.center,
          style: Moat.serif(14, color: Moat.paper.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}

/// Who you beat: the three levels and you, best first.
class Standings extends StatelessWidget {
  const Standings({super.key, required this.reveal, this.inked = 3});

  /// How many of the won levels have their stars yet; they are inked one by one.
  final int inked;

  final Reveal reveal;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final rows =
        <(String, double, int?)>[
          for (final t in reveal.targets) (revealTargetLabel(l, t), t.score, t.stars),
          (l.standingsYou, reveal.score, null),
        ]..sort((a, b) {
          final by = b.$2.compareTo(a.$2);
          // A level must be strictly beaten, so on a tie the level stays above.
          return by != 0 ? by : (a.$3 == null ? 1 : -1);
        });
    return Column(
      children: [
        for (final (name, score, stars) in rows)
          Container(
            color: stars == null ? Moat.folder.withValues(alpha: 0.55) : null,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: stars == null
                      ? null
                      : Stars(count: stars, lit: reveal.score > score && stars <= inked, size: 14),
                ),
                Expanded(
                  child: Text(
                    name,
                    style: Moat.serif(17.5, weight: stars == null ? 700 : 400, height: 1.15),
                  ),
                ),
                const SizedBox(width: 8),
                Text(f.signedDecimal(score), style: Moat.mono(16, bold: stars == null)),
              ],
            ),
          ),
      ],
    );
  }
}

class Stars extends StatelessWidget {
  const Stars({super.key, required this.count, this.lit = true, this.size = 16});

  final int count;
  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).starsLabel(count),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Icon(
            lit ? Icons.star_sharp : Icons.star_border_sharp,
            size: size,
            color: lit ? Moat.forest : Moat.inkSoft.withValues(alpha: 0.7),
          ),
      ],
    ),
  );
}

class _ChartKey extends StatelessWidget {
  const _ChartKey();

  /// No totals: the line goes through the choices one after another to show
  /// where the round turned, which is not what a real portfolio would earn.
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Wrap(
      spacing: 16,
      children: [
        Text(l.revealLegendYouTotal, style: Moat.mono(13, bold: true)),
        Text(l.revealIndexRow, style: Moat.mono(13, color: Moat.inkSoft)),
      ],
    );
  }
}

/// You against the index, drawn with a pen from left to right.
class _InkChart extends CustomPainter {
  _InkChart(this.reveal, this.t);

  final Reveal reveal;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final you = youChartPath(
      cards: reveal.cards,
      rm: reveal.benchmark.rm,
      horizonYears: reveal.horizonYears,
      sessionId: reveal.sessionId,
    );
    final index = indexChartPath(
      rm: reveal.benchmark.rm,
      horizonYears: reveal.horizonYears,
      sessionId: reveal.sessionId,
    );
    final all = [...you, ...index].map((p) => p.y);
    final lo = all.reduce((a, b) => a < b ? a : b), hi = all.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).abs() < 1 ? 1.0 : hi - lo;
    Offset at(ChartPoint p) => Offset(
      p.x / reveal.horizonYears * s.width,
      s.height - 6 - (p.y - lo) / span * (s.height - 12),
    );
    final rule = Paint()
      ..color = Moat.paperEdge
      ..strokeWidth = 1;
    for (var y = 0; y <= reveal.horizonYears; y++) {
      final x = y / reveal.horizonYears * s.width;
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), rule);
    }
    void line(List<ChartPoint> pts, Color color, double width) {
      final n = (pts.length * t).ceil().clamp(1, pts.length);
      final path = Path()..moveTo(at(pts.first).dx, at(pts.first).dy);
      for (final p in pts.take(n).skip(1)) {
        path.lineTo(at(p).dx, at(p).dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }

    line(index, Moat.inkSoft.withValues(alpha: 0.6), 1.6);
    line(you, Moat.ink, 2.6);
  }

  @override
  bool shouldRepaint(_InkChart old) => old.t != t || old.reveal != reveal;
}

/// One company in the verdict. Closed: the result. Open: the story.
class _CompanyLine extends StatefulWidget {
  const _CompanyLine({required this.card, required this.points, this.onSeeFile});

  final RevealCard card;
  final int points;

  /// Opens the file as it looked before the answer.
  final VoidCallback? onSeeFile;

  @override
  State<_CompanyLine> createState() => _CompanyLineState();
}

class _CompanyLineState extends State<_CompanyLine> with AutomaticKeepAliveClientMixin {
  bool _open = false;

  /// An opened story stays open when it scrolls out of sight.
  @override
  bool get wantKeepAlive => _open;

  void _toggle() {
    Sfx.play('paper', volume: 0.4);
    setState(() => _open = !_open);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final c = widget.card;
    return Semantics(
      container: true,
      button: true,
      expanded: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: PaperSheet(
          color: Moat.card,
          tilt: false,
          seed: c.cardNo + 40,
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: Moat.serif(19, weight: 600, height: 1.15)),
                        Text(
                          l.companyLine(
                            choiceLabel(l, c.choice),
                            f.signedPercent(c.rCum, decimals: 0),
                          ),
                          style: Moat.serif(15.5, color: Moat.inkSoft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    f.signedDecimal(widget.points.toDouble()),
                    style: Moat.mono(20, bold: true, color: Moat.outcome(c.points)),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    color: Moat.inkSoft,
                    size: 20,
                  ),
                ],
              ),
              if (_open) ...[
                const SizedBox(height: 8),
                if (c.event != null)
                  Text(
                    c.event == 'acquired' ? l.revealEventAcquired : l.revealEventDelisted,
                    style: Moat.serif(16, weight: 600),
                  ),
                Text(c.story.isEmpty ? c.clue : c.story, style: Moat.serif(17, height: 1.36)),
                if (widget.onSeeFile != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: QuietLink(
                      label: l.seeFileAgain,
                      onDesk: false,
                      onTap: widget.onSeeFile!,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
