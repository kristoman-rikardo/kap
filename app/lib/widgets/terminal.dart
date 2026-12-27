import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/number_format.dart';
import '../models/career.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import 'desk.dart';

/// What a key on the terminal shows: one question, five years, five bars.
enum TerminalPage { sales, profit, margin, debt, returns }

/// Opens the used terminal over the desk.
Future<void> showTerminal(BuildContext context, List<AccountYear> history) {
  Sfx.play('key');
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xB0000000),
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, _, _) => TerminalScreen(history: history),
      transitionsBuilder: (_, a, _, child) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key, required this.history});

  /// Oldest first.
  final List<AccountYear> history;

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> with SingleTickerProviderStateMixin {
  /// Tube warming up first, then one sweep per page.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  TerminalPage _page = TerminalPage.sales;
  bool _warm = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sweep());
  }

  void _sweep() {
    if (!mounted) return;
    if (calmMotion(context)) {
      _warm = true;
      _c.value = 1;
      return;
    }
    _c.forward(from: 0).whenComplete(() => _warm = true);
  }

  void _press(TerminalPage page) {
    Sfx.play('key');
    Sfx.tap();
    setState(() => _page = page);
    _warm = true;
    _c.duration = const Duration(milliseconds: 420);
    _sweep();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Desk.maxWidth, maxHeight: 640),
            child: Container(
              margin: const EdgeInsets.all(10),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: BoxDecoration(
                color: Moat.plastic,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Moat.plasticDark, width: 3),
                boxShadow: const [BoxShadow(color: Moat.shadow, offset: Offset(5, 8))],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Moat.crt,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFF3A3428), width: 7),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: AnimatedBuilder(
                          animation: _c,
                          builder: (context, _) {
                            final open = _warm
                                ? 1.0
                                : Curves.easeOut.transform((_c.value / 0.4).clamp(0, 1));
                            final t = _warm ? _c.value : ((_c.value - 0.4) / 0.6).clamp(0.0, 1.0);
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                Center(
                                  child: ClipRect(
                                    child: Align(
                                      heightFactor: math.max(0.01, open),
                                      child: _Readout(history: widget.history, page: _page, t: t),
                                    ),
                                  ),
                                ),
                                if (open < 1)
                                  Center(child: Container(height: 2, color: Moat.amber)),
                                const IgnorePointer(child: CustomPaint(painter: _GlassPainter())),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final p in TerminalPage.values)
                        Expanded(
                          child: _Key(
                            label: _keyLabel(l, p),
                            lit: p == _page,
                            onPressed: () => _press(p),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      // the maker's badge
                      Container(
                        color: Moat.brass,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        child: Text('OMAHA 80', style: Moat.mono(11, bold: true)),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 110,
                        child: _Key(
                          label: l.terminalOff,
                          lit: false,
                          dark: true,
                          onPressed: () {
                            Sfx.play('key');
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _keyLabel(AppLocalizations l, TerminalPage p) => switch (p) {
  TerminalPage.sales => l.keySales,
  TerminalPage.profit => l.keyProfit,
  TerminalPage.margin => l.keyMargin,
  TerminalPage.debt => l.keyDebt,
  TerminalPage.returns => l.keyReturn,
};

(String, String) _pageText(AppLocalizations l, TerminalPage p) => switch (p) {
  TerminalPage.sales => (l.pageSales, l.pageSalesNote),
  TerminalPage.profit => (l.pageProfit, l.pageProfitNote),
  TerminalPage.margin => (l.pageMargin, l.pageMarginNote),
  TerminalPage.debt => (l.pageDebt, l.pageDebtNote),
  TerminalPage.returns => (l.pageReturn, l.pageReturnNote),
};

double? pageValue(AccountYear y, TerminalPage p) => switch (p) {
  TerminalPage.sales => y.sales,
  TerminalPage.profit => y.net,
  TerminalPage.margin => y.operating == null || y.sales == 0 ? null : y.operating! / y.sales,
  TerminalPage.debt => y.debt,
  TerminalPage.returns => y.roic,
};

class _Readout extends StatelessWidget {
  const _Readout({required this.history, required this.page, required this.t});

  final List<AccountYear> history;
  final TerminalPage page;
  final double t;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final (title, note) = _pageText(l, page);
    final values = [for (final y in history) pageValue(y, page)];
    // A floor on the scale, so a debt of 0.1 or a margin of 1% stays a short bar.
    final floor = switch (page) {
      TerminalPage.debt => 2.0,
      TerminalPage.margin || TerminalPage.returns => 0.2,
      TerminalPage.profit => 5.0,
      TerminalPage.sales => 0.0,
    };
    final top = values.nonNulls.fold<double>(floor, (m, v) => math.max(m, v.abs()));
    String show(double v) => switch (page) {
      TerminalPage.margin || TerminalPage.returns => f.percent(v),
      TerminalPage.debt => f.decimal(v),
      _ => f.decimal(v, decimals: page == TerminalPage.profit && top < 20 ? 1 : 0),
    };
    final shown = (t * (history.length + 1)).floor();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title.toUpperCase(), style: Moat.crtText(30)),
          const SizedBox(height: 14),
          for (final (i, y) in history.indexed)
            Expanded(
              child: Opacity(
                opacity: i < shown || t >= 1 ? 1 : 0,
                child: Row(
                  children: [
                    SizedBox(
                      width: 82,
                      child: Text(
                        y.year == 0 ? l.yearNow : l.yearAgo(-y.year),
                        style: Moat.crtText(22, color: Moat.amberDim),
                      ),
                    ),
                    Expanded(
                      child: values[i] == null
                          ? const SizedBox()
                          : CustomPaint(
                              size: const Size(double.infinity, 26),
                              painter: _BarPainter(top == 0 ? 0 : values[i]! / top),
                            ),
                    ),
                    SizedBox(
                      width: 66,
                      child: Text(
                        values[i] == null ? l.dashPlaceholder : show(values[i]!),
                        textAlign: TextAlign.right,
                        style: Moat.crtText(27),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(note, style: Moat.crtText(20, color: Moat.amberDim)),
        ],
      ),
    );
  }
}

/// A bar of phosphor cells. A loss is hollow and grows from the other side, so
/// it never reads as gain.
class _BarPainter extends CustomPainter {
  const _BarPainter(this.fraction);

  final double fraction;

  @override
  void paint(Canvas canvas, Size s) {
    const cell = 9.0;
    final length = math.max(3.0, s.width * fraction.abs());
    final paint = Paint()
      ..color = fraction < 0 ? Moat.amberDim : Moat.amber
      ..style = fraction < 0 ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = 1.4;
    for (var x = 0.0; x < length; x += cell) {
      // The last cell is cut, so 101 and 108 do not look the same.
      final w = math.min(cell - 3, math.max(1.0, length - x));
      final left = fraction < 0 ? s.width - x - 1 - w : x + 1;
      canvas.drawRect(Rect.fromLTWH(left, 3, w, s.height - 6), paint);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.fraction != fraction;
}

/// Scan lines and the darker edge of curved glass.
class _GlassPainter extends CustomPainter {
  const _GlassPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final line = Paint()..color = const Color(0x2E000000);
    for (var y = 0.0; y < s.height; y += 3) {
      canvas.drawRect(Rect.fromLTWH(0, y, s.width, 1.1), line);
    }
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.95,
          colors: [Color(0x14F2B04A), Color(0x00000000), Color(0x8C000000)],
          stops: [0, 0.55, 1],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => false;
}

class _Key extends StatefulWidget {
  const _Key({required this.label, required this.lit, required this.onPressed, this.dark = false});

  final String label;
  final bool lit;
  final bool dark;
  final VoidCallback onPressed;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final face = widget.dark ? const Color(0xFF6B6250) : const Color(0xFFE6DCC4);
    final low = _down || widget.lit;
    return Semantics(
      container: true,
      button: true,
      selected: widget.lit,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onPressed,
        child: Padding(
          padding: EdgeInsets.fromLTRB(2, low ? 4 : 0, 2, low ? 1 : 5),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(color: const Color(0xFF7E745D), offset: Offset(0, low ? 1 : 5)),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: Moat.mono(13, bold: true, color: widget.dark ? Moat.card : Moat.ink),
                  ),
                ),
                if (!widget.dark)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 16,
                    height: 3,
                    color: widget.lit ? const Color(0xFFD98A1F) : const Color(0xFFC4B897),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
