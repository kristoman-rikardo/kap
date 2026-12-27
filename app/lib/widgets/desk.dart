import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/moat.dart';

/// The wooden desk every screen lies on. The content keeps phone width on
/// wide windows, so a paper never becomes a poster.
class Desk extends StatelessWidget {
  const Desk({super.key, required this.child, this.ring = false});

  final Widget child;

  /// A coffee ring in the corner, for screens with little else on them.
  final bool ring;

  static const double maxWidth = 460;

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final large = window.width >= 900 && window.height >= 860;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(painter: _WoodPainter(ring: ring)),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: large ? maxWidth * 1.15 : maxWidth),
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: large ? 1.15 : 0,
                  child: _SlideIn(child: child),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The desk stands still between screens; what lies on it slides into place.
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route?.animation == null || (route?.isFirst ?? true) || calmMotion(context)) return child;
    return SlideTransition(
      position: Tween(begin: const Offset(0, 0.9), end: Offset.zero).animate(
        CurvedAnimation(
          parent: route!.animation!,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
      ),
      child: child,
    );
  }
}

class _WoodPainter extends CustomPainter {
  const _WoodPainter({required this.ring});

  final bool ring;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Moat.desk);
    final rnd = math.Random(11);
    const plank = 118.0;
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var y = 0.0, row = 0; y < size.height; y += plank, row++) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, plank),
        Paint()..color = Moat.deskDark.withValues(alpha: 0.10 + 0.14 * rnd.nextDouble()),
      );
      for (var i = 0; i < 9; i++) {
        final base = y + 6 + rnd.nextDouble() * (plank - 12);
        final amp = 1 + rnd.nextDouble() * 4;
        final phase = rnd.nextDouble() * 6;
        final path = Path()..moveTo(0, base);
        for (var x = 0.0; x <= size.width + 24; x += 24) {
          path.lineTo(x, base + amp * math.sin(x / 130 + phase));
        }
        grain.color = Moat.deskDark.withValues(alpha: 0.14 + 0.2 * rnd.nextDouble());
        canvas.drawPath(path, grain);
      }
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 2),
        Paint()..color = Moat.deskDark.withValues(alpha: 0.75),
      );
    }
    _props(canvas, size);
  }

  /// Traces of whoever sat here before. The larger things only where there is
  /// room beside the papers.
  void _props(Canvas canvas, Size size) {
    final stain = Paint()
      ..style = PaintingStyle.stroke
      ..color = Moat.deskDark.withValues(alpha: 0.55);
    final at = Offset(size.width * 0.86, size.height * 0.9);
    if (ring) {
      canvas.drawArc(
        Rect.fromCircle(center: at, radius: 38),
        0.4,
        5.1,
        false,
        stain..strokeWidth = 4,
      );
      canvas.drawArc(
        Rect.fromCircle(center: at, radius: 34),
        2.2,
        2.4,
        false,
        stain..strokeWidth = 2,
      );
    }
    final side = (size.width - Desk.maxWidth) / 2;
    if (side < 190) return;
    final shadow = Paint()..color = Moat.shadow;
    // a mug of black coffee, seen from above
    final mug = Offset(size.width - side / 2, size.height * 0.24);
    canvas.drawCircle(mug + const Offset(7, 11), 56, shadow);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: mug + const Offset(64, 12), width: 46, height: 26),
        const Radius.circular(12),
      ),
      Paint()
        ..color = const Color(0xFFBDB297)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11,
    );
    canvas.drawCircle(mug, 56, Paint()..color = const Color(0xFFBDB297));
    canvas.drawCircle(mug, 47, Paint()..color = const Color(0xFF2A1810));
    canvas.drawArc(
      Rect.fromCircle(center: mug, radius: 38),
      3.5,
      1.1,
      false,
      Paint()
        ..color = const Color(0xFF5A3A28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    // folders waiting their turn
    for (final (i, angle) in const [-0.10, 0.05, -0.02].indexed) {
      canvas.save();
      canvas.translate(side / 2, size.height * 0.62 - i * 5);
      canvas.rotate(angle);
      final r = Rect.fromCenter(center: Offset.zero, width: 150, height: 200);
      canvas.drawRect(r.shift(const Offset(4, 7)), shadow);
      canvas.drawRect(
        Rect.fromLTWH(r.left + 14, r.top - 13, 56, 14),
        Paint()..color = Moat.folderDark,
      );
      canvas.drawRect(r, Paint()..color = i.isEven ? Moat.folder : Moat.folderDark);
      canvas.restore();
    }
    // a pencil
    canvas.save();
    canvas.translate(size.width - side / 2, size.height * 0.62);
    canvas.rotate(-0.9);
    canvas.drawRect(const Rect.fromLTWH(-74, 4, 150, 9), shadow);
    canvas.drawRect(const Rect.fromLTWH(-80, -5, 140, 10), Paint()..color = Moat.brass);
    canvas.drawRect(const Rect.fromLTWH(-94, -5, 14, 10), Paint()..color = Moat.oxblood);
    canvas.drawPath(
      Path()..addPolygon(const [Offset(60, -5), Offset(82, 0), Offset(60, 5)], true),
      Paint()..color = Moat.paper,
    );
    canvas.drawCircle(const Offset(80, 0), 2.2, Paint()..color = Moat.graphite);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WoodPainter old) => old.ring != ring;
}

/// A sheet lying on the desk: hard offset shadow, faint fibres, slightly
/// crooked. [seed] fixes the fibres and the angle, so a sheet stays the same
/// sheet between rebuilds.
class PaperSheet extends StatelessWidget {
  const PaperSheet({
    super.key,
    required this.child,
    this.seed = 1,
    this.color = Moat.paper,
    this.padding = const EdgeInsets.all(18),
    this.tilt = true,
    this.ruled = false,
  });

  final Widget child;
  final int seed;
  final Color color;
  final EdgeInsets padding;
  final bool tilt;
  final bool ruled;

  static double angleFor(int seed) =>
      (math.Random(seed * 7919).nextDouble() * 2 - 1) * 0.9 * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: tilt ? angleFor(seed) : 0,
      child: CustomPaint(
        painter: PaperPainter(color: color, seed: seed, ruled: ruled),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PaperPainter extends CustomPainter {
  const PaperPainter({required this.color, required this.seed, this.ruled = false});

  final Color color;
  final int seed;
  final bool ruled;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect.shift(const Offset(3, 5)), Paint()..color = Moat.shadow);
    canvas.drawRect(rect, Paint()..color = color);
    final rnd = math.Random(seed);
    final fibre = Paint()..strokeWidth = 0.7;
    final count = (size.width * size.height / 1500).round().clamp(0, 260);
    for (var i = 0; i < count; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final a = rnd.nextDouble() * math.pi;
      fibre.color = (rnd.nextBool() ? Moat.inkSoft : Colors.white).withValues(
        alpha: 0.05 + 0.09 * rnd.nextDouble(),
      );
      canvas.drawLine(p, p + Offset(math.cos(a), math.sin(a)) * (2 + rnd.nextDouble() * 5), fibre);
    }
    if (ruled) {
      final line = Paint()..color = Moat.pencil.withValues(alpha: 0.16);
      for (var y = 34.0; y < size.height - 8; y += 24) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
      }
    }
    canvas.drawRect(
      rect.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Moat.paperEdge,
    );
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.color != color || old.seed != seed || old.ruled != ruled;
}

/// A button made of thick card: goes down when pressed, comes back up.
class CardButton extends StatefulWidget {
  const CardButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool compact;

  @override
  State<CardButton> createState() => _CardButtonState();
}

class _CardButtonState extends State<CardButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final face = widget.primary ? Moat.forest : Moat.card;
    final text = widget.primary ? Moat.card : Moat.ink;
    final depth = _down ? 1.0 : 4.0;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onPressed,
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          child: Padding(
            padding: EdgeInsets.only(top: 4 - depth, bottom: depth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: face,
                border: Border.all(
                  color: widget.primary ? const Color(0xFF16301F) : Moat.paperEdge,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.primary ? const Color(0xFF122719) : const Color(0xFF8E8062),
                    offset: Offset(0, depth),
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 14 : 22,
                  vertical: widget.compact ? 10 : 14,
                ),
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: Moat.mono(widget.compact ? 13 : 15, bold: true, color: text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The quiet way out: a scrap of paper on the wood, or an underlined note on a sheet.
class QuietLink extends StatelessWidget {
  const QuietLink({super.key, required this.label, required this.onTap, this.onDesk = true});

  final String label;
  final VoidCallback onTap;
  final bool onDesk;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: onDesk
            ? DecoratedBox(
                decoration: const BoxDecoration(
                  color: Moat.paperEdge,
                  boxShadow: [BoxShadow(color: Moat.shadow, offset: Offset(1, 2))],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  child: Text(label, style: Moat.mono(12)),
                ),
              )
            : Text(
                label,
                style: Moat.mono(13, color: Moat.inkSoft).copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: Moat.inkSoft.withValues(alpha: 0.5),
                ),
              ),
      ),
    ),
  );
}
