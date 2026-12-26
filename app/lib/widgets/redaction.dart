import 'package:flutter/material.dart';

import '../theme/moat.dart';

/// Text under a black marker. [progress] 0 is covered, 1 is clean. The text
/// itself is only passed in after submit; before that the bar covers nothing,
/// because the app does not have the name (05 §5).
class Redacted extends StatelessWidget {
  const Redacted({
    super.key,
    this.child,
    this.progress = 0,
    this.width = 170,
    this.height = 24,
    this.semanticLabel,
  });

  final Widget? child;
  final double progress;
  final double width;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bar = CustomPaint(painter: _MarkerPainter(progress));
    if (child == null) {
      return Semantics(
        label: semanticLabel,
        child: SizedBox(width: width, height: height, child: bar),
      );
    }
    return Stack(
      children: [
        Opacity(opacity: progress > 0.02 ? 1 : 0, child: child),
        Positioned.fill(child: bar),
      ],
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size s) {
    if (progress >= 1) return;
    final left = s.width * progress;
    final path = Path()
      ..moveTo(left, 2)
      ..lineTo(s.width * 0.6 + left * 0.4, 0)
      ..lineTo(s.width + 3, 1.5)
      ..lineTo(s.width + 1, s.height - 2)
      ..lineTo(s.width * 0.45 + left * 0.55, s.height)
      ..lineTo(left - (progress > 0 ? 5 : 2), s.height - 1.5)
      ..close();
    canvas.drawPath(path, Paint()..color = Moat.ink);
    canvas.drawLine(
      Offset(left, s.height * 0.4),
      Offset(s.width, s.height * 0.36),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.progress != progress;
}

/// A year on number wheels. [t] 0..1 rolls from an arbitrary start to [year].
class RollingYear extends StatelessWidget {
  const RollingYear({super.key, required this.year, required this.t, this.size = 26});

  final int year;
  final double t;
  final double size;

  @override
  Widget build(BuildContext context) {
    final digits = '$year'.split('').map(int.parse).toList();
    return Semantics(
      label: t >= 1 ? '$year' : null,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, d) in digits.indexed)
            _Wheel(digit: d, turns: 1 + i, t: t, size: size),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({required this.digit, required this.turns, required this.t, required this.size});

  final int digit;
  final int turns;
  final double t;
  final double size;

  @override
  Widget build(BuildContext context) {
    final h = size * 1.35;
    final eased = Curves.easeOutCubic.transform(t.clamp(0, 1));
    // Starts on another digit than the answer, so the wheel gives nothing away.
    final pos = (digit + turns * 10) - (1 - eased) * (turns * 10 - 3 - turns);
    final base = pos.floor();
    final frac = pos - base;
    Widget cell(int n) => SizedBox(
      height: h,
      child: Center(
        child: Text('${n % 10}', style: Moat.mono(size, bold: true, color: Moat.card, height: 1)),
      ),
    );
    return Container(
      width: size * 0.8,
      height: h,
      margin: const EdgeInsets.only(right: 2),
      decoration: const BoxDecoration(color: Moat.ink),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(top: -frac * h, left: 0, right: 0, child: cell(base)),
            Positioned(top: (1 - frac) * h, left: 0, right: 0, child: cell(base + 1)),
          ],
        ),
      ),
    );
  }
}
