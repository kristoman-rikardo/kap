import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/choice.dart';
import '../theme/moat.dart';

/// Ink for a choice. Deliberately not red and green: before the reveal a
/// colour must not say anything about the outcome, and a green Buy next to a
/// red loss would argue with itself.
Color choiceInk(Choice c) => switch (c) {
  Choice.long => Moat.sepia,
  Choice.short => Moat.pencil,
  Choice.cash => Moat.inkSoft,
};

/// A stamped word: framed, crooked, with ink missing in places.
class StampMark extends StatelessWidget {
  const StampMark({
    super.key,
    required this.text,
    required this.color,
    this.size = 30,
    this.seed = 3,
    this.angle = -0.14,
  });

  final String text;
  final Color color;
  final double size;
  final int seed;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final painter = _StampPainter(text.toUpperCase(), color, size, seed);
    return Semantics(
      container: true,
      label: text,
      child: Transform.rotate(
        angle: angle,
        child: CustomPaint(size: painter.measure(), painter: painter),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  _StampPainter(this.text, this.color, this.fontSize, this.seed);

  final String text;
  final Color color;
  final double fontSize;
  final int seed;

  late final TextPainter _tp = TextPainter(
    text: TextSpan(
      text: text,
      style: Moat.mono(fontSize, bold: true, color: color, height: 1.0, spacing: fontSize * 0.08),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();

  double get _pad => fontSize * 0.36;

  Size measure() => Size(_tp.width + _pad * 2.2, _tp.height + _pad * 1.5);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect.inflate(6), Paint());
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = fontSize * 0.11
      ..color = color;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(fontSize * 0.12)), frame);
    _tp.paint(canvas, Offset((size.width - _tp.width) / 2, (size.height - _tp.height) / 2));
    final rnd = math.Random(seed);
    final gone = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < (size.width * size.height / 42).round(); i++) {
      gone.color = Colors.black.withValues(alpha: 0.25 + 0.6 * rnd.nextDouble());
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        0.4 + rnd.nextDouble() * fontSize * 0.035,
        gone,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.text != text || old.color != color || old.fontSize != fontSize;
}

/// The rubber stamp standing in the tray: a turned handle on a block.
class StampTool extends StatefulWidget {
  const StampTool({
    super.key,
    required this.choice,
    required this.label,
    required this.onPressed,
    this.inUse = false,
  });

  final Choice choice;
  final String label;
  final VoidCallback? onPressed;

  /// Off the tray, on its way to the paper.
  final bool inUse;

  @override
  State<StampTool> createState() => _StampToolState();
}

class _StampToolState extends State<StampTool> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          transform: Matrix4.translationValues(0, _down ? 6 : 0, 0),
          child: SizedBox(
            height: 92,
            child: widget.inUse
                ? const SizedBox.expand()
                : CustomPaint(
                    painter: _ToolPainter(choiceInk(widget.choice), _down),
                    child: Align(
                      alignment: const Alignment(0, 0.46),
                      child: Text(
                        widget.label.toUpperCase(),
                        style: Moat.mono(15, bold: true, color: Moat.card, spacing: 1),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The same stamp without label or touch, for the moment it hits the paper.
class StampInHand extends StatelessWidget {
  const StampInHand({super.key, required this.choice, required this.label});

  final Choice choice;
  final String label;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 150,
      height: 92,
      child: CustomPaint(
        painter: _ToolPainter(choiceInk(choice), true),
        child: Align(
          alignment: const Alignment(0, 0.46),
          child: Text(
            label.toUpperCase(),
            style: Moat.mono(15, bold: true, color: Moat.card, spacing: 1),
          ),
        ),
      ),
    ),
  );
}

class _ToolPainter extends CustomPainter {
  const _ToolPainter(this.color, this.down);

  final Color color;
  final bool down;

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    const wood = Color(0xFF8A5A33);
    const woodLight = Color(0xFFA8733F);
    const woodDark = Color(0xFF5E3A20);
    final block = Rect.fromLTWH(4, 48, s.width - 8, 34);
    if (!down) {
      canvas.drawRect(block.shift(const Offset(3, 6)), Paint()..color = Moat.shadow);
    }
    // handle: neck and knob, lit from the left
    canvas.drawRect(Rect.fromLTWH(cx - 7, 26, 14, 24), Paint()..color = woodDark);
    canvas.drawRect(Rect.fromLTWH(cx - 7, 26, 5, 24), Paint()..color = wood);
    final knob = Rect.fromCenter(center: Offset(cx, 17), width: 38, height: 28);
    canvas.drawOval(knob, Paint()..color = wood);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 7, 11), width: 16, height: 8),
      Paint()..color = woodLight,
    );
    canvas.drawRect(block, Paint()..color = color);
    canvas.drawRect(
      Rect.fromLTWH(block.left, block.top, block.width, 4),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.drawRect(
      Rect.fromLTWH(block.left, block.bottom - 5, block.width, 5),
      Paint()..color = Moat.ink,
    );
  }

  @override
  bool shouldRepaint(_ToolPainter old) => old.color != color || old.down != down;
}
