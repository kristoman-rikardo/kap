import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/moat.dart';

/// The player's office, drawn in code: one projection, one light (from the
/// upper left), so everything bought fits with everything else.
///
/// Room coordinates: x runs down to the right, y down to the left, z up. The
/// floor is 6 × 6. The far corner is (0, 0).
class OfficeView extends StatefulWidget {
  const OfficeView({
    super.key,
    required this.level,
    required this.owned,
    this.certificates = 0,
    this.arriving,
    this.semanticLabel,
  });

  final int level;
  final Set<String> owned;
  final int certificates;

  /// An item that was just bought: it drops in and bounces.
  final String? arriving;
  final String? semanticLabel;

  @override
  State<OfficeView> createState() => _OfficeViewState();
}

class _OfficeViewState extends State<OfficeView> with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.arriving != null) _start();
  }

  @override
  void didUpdateWidget(OfficeView old) {
    super.didUpdateWidget(old);
    if (widget.arriving != null && widget.arriving != old.arriving) _start();
  }

  void _start() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && !calmMotion(context)) _drop.forward(from: 0);
  });

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: widget.semanticLabel,
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _drop,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: OfficePainter(
            level: widget.level,
            owned: widget.owned,
            certificates: widget.certificates,
            arriving: widget.arriving,
            t: _drop.value,
          ),
        ),
      ),
    ),
  );
}

/// One item by itself, for the catalogue.
class ItemPicture extends StatelessWidget {
  const ItemPicture({super.key, required this.item, this.faded = false, this.size = 64});

  final double size;

  final String item;
  final bool faded;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: faded ? 0.45 : 1,
    child: CustomPaint(size: Size.square(size), painter: _ItemPainter(item)),
  );
}

/// One of the player's own tools, standing within reach beside the file.
class ToolButton extends StatelessWidget {
  const ToolButton({super.key, required this.item, required this.label, required this.onPressed});

  final String item;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
        decoration: const BoxDecoration(
          color: Moat.folder,
          boxShadow: [BoxShadow(color: Moat.shadow, offset: Offset(2, 4))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ItemPicture(item: item, size: 42),
            const SizedBox(width: 6),
            Text(label, style: Moat.mono(13, bold: true)),
          ],
        ),
      ),
    ),
  );
}

class _RoomStyle {
  const _RoomStyle(this.wall, this.wallLow, this.floor, this.floorLine, this.desk);

  final Color wall;
  final Color wallLow;
  final Color floor;
  final Color floorLine;
  final Color desk;
}

const _rooms = [
  _RoomStyle(
    Color(0xFF8D867A),
    Color(0xFF7B7468),
    Color(0xFF6E675C),
    Color(0xFF5F594F),
    Color(0xFFB08D5B),
  ),
  _RoomStyle(
    Color(0xFFC9B894),
    Color(0xFFB7A47E),
    Color(0xFF8A6A47),
    Color(0xFF75583A),
    Color(0xFF9A6B3E),
  ),
  _RoomStyle(
    Color(0xFFDCCFB0),
    Color(0xFF5E7A62),
    Color(0xFF94683F),
    Color(0xFF7D5634),
    Color(0xFF8A5A33),
  ),
  _RoomStyle(
    Color(0xFFE2D8BF),
    Color(0xFF3F6249),
    Color(0xFF7E5231),
    Color(0xFF6A4428),
    Color(0xFF6B3F22),
  ),
  _RoomStyle(
    Color(0xFF8E5E38),
    Color(0xFF6F4527),
    Color(0xFF5E3A20),
    Color(0xFF4D2F19),
    Color(0xFF5A2E1A),
  ),
];

/// Draws in room coordinates on a canvas.
class _Iso {
  _Iso(this.canvas, this.origin, this.unit);

  final Canvas canvas;
  final Offset origin;

  /// Half the width of one floor tile.
  final double unit;

  Offset at(double x, double y, [double z = 0]) =>
      origin + Offset((x - y) * unit, (x + y) * unit * 0.5 - z * unit);

  void face(List<Offset> pts, Color color) {
    final path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = color);
    // Same colour hairline closes the seams between faces.
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );
  }

  static Color shade(Color c, double f) =>
      f >= 1 ? Color.lerp(c, Colors.white, f - 1)! : Color.lerp(Colors.black, c, f)!;

  /// A box with its far corner at (x, y, z).
  void box(double x, double y, double z, double w, double d, double h, Color c, {Color? top}) {
    face([
      at(x, y + d, z),
      at(x + w, y + d, z),
      at(x + w, y + d, z + h),
      at(x, y + d, z + h),
    ], shade(c, 0.86));
    face([
      at(x + w, y, z),
      at(x + w, y + d, z),
      at(x + w, y + d, z + h),
      at(x + w, y, z + h),
    ], shade(c, 0.68));
    face([
      at(x, y, z + h),
      at(x + w, y, z + h),
      at(x + w, y + d, z + h),
      at(x, y + d, z + h),
    ], top ?? shade(c, 1.12));
  }

  /// A rectangle on the right-hand wall (y = 0).
  void onRight(double x, double z, double w, double h, Color c, {double out = 0}) =>
      face([at(x, out, z), at(x + w, out, z), at(x + w, out, z + h), at(x, out, z + h)], c);

  /// A rectangle on the left-hand wall (x = 0).
  void onLeft(double y, double z, double w, double h, Color c, {double out = 0}) =>
      face([at(out, y, z), at(out, y + w, z), at(out, y + w, z + h), at(out, y, z + h)], c);

  void flat(double x, double y, double w, double d, Color c, [double z = 0.01]) =>
      face([at(x, y, z), at(x + w, y, z), at(x + w, y + d, z), at(x, y + d, z)], c);

  void shadow(double x, double y, double w, double d) =>
      flat(x + 0.14, y + 0.14, w, d, const Color(0x38000000));

  void disc(double x, double y, double z, double r, Color c) => canvas.drawOval(
    Rect.fromCenter(center: at(x, y, z), width: r * 2 * unit * 1.3, height: r * unit * 1.3),
    Paint()..color = c,
  );
}

class OfficePainter extends CustomPainter {
  const OfficePainter({
    required this.level,
    required this.owned,
    this.certificates = 0,
    this.arriving,
    this.t = 1,
  });

  final int level;
  final Set<String> owned;
  final int certificates;
  final String? arriving;
  final double t;

  static const double wallHeight = 4.1;

  /// Back to front, so nearer things cover farther ones.
  static const order = [
    'clock', 'painting', 'bookshelf', 'rug', 'fax', 'desk', 'terminal', 'textbook', 'lamp', //
    'plant', 'globe', 'armchair', 'train',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // The room spans 12 units across and 6 + 4.1 + a little down.
    final unit = math.min(size.width / 12.4, size.height / 10.6);
    final iso = _Iso(
      canvas,
      Offset(size.width / 2, size.height / 2 - (6 - wallHeight) / 2 * unit),
      unit,
    );
    final style = _rooms[(level - 1).clamp(0, 4)];
    _room(iso, style);
    _window(iso);
    _certificates(iso);
    for (final item in order) {
      if (item != 'desk' && !owned.contains(item)) continue;
      final arrivingNow = item == arriving && t < 1;
      canvas.save();
      if (arrivingNow) {
        final fall = Curves.bounceOut.transform(t);
        final light = const {'lamp', 'textbook', 'terminal', 'clock', 'painting'}.contains(item);
        canvas.translate(0, -(1 - fall) * unit * (light ? 1.3 : 2.8));
      }
      _drawItem(iso, item, style.desk, level);
      canvas.restore();
      if (arrivingNow && t > 0.36) _dust(iso, item);
    }
  }

  void _dust(_Iso iso, String item) {
    final p = ((t - 0.36) / 0.64).clamp(0.0, 1.0);
    final (x, y, z, _) = _ItemPainter._view[item] ?? (3.0, 3.0, 0.2, 0.0);
    final c = iso.at(x, y, z > 1.2 && z < 1.7 ? 1.15 : (z > 2 ? z : 0.05));
    for (var i = 0; i < 5; i++) {
      final a = i / 5 * 2 * math.pi + 0.5;
      final at =
          c +
          Offset(
            math.cos(a) * iso.unit * (0.8 + p),
            math.sin(a) * iso.unit * 0.5 * (0.8 + p) - 5 * p,
          );
      iso.canvas.drawRect(
        Rect.fromCenter(center: at, width: 4, height: 3),
        Paint()..color = Moat.paperEdge.withValues(alpha: 1 - p),
      );
    }
  }

  void _room(_Iso iso, _RoomStyle s) {
    const h = wallHeight;
    // floor slab with a visible edge, then the boards
    iso.box(0, 0, -0.3, 6, 6, 0.3, s.floorLine, top: s.floor);
    for (var i = 1; i < 6; i++) {
      iso.canvas.drawLine(
        iso.at(i.toDouble(), 0),
        iso.at(i.toDouble(), 6),
        Paint()
          ..color = s.floorLine
          ..strokeWidth = 1.2,
      );
    }
    iso.onLeft(0, 0, 6, h, s.wall);
    iso.onRight(0, 0, 6, h, _Iso.shade(s.wall, 0.88));
    iso.onLeft(0, 0, 6, 1.35, s.wallLow);
    iso.onRight(0, 0, 6, 1.35, _Iso.shade(s.wallLow, 0.88));
    if (level == 1) {
      // concrete seams, a pipe and a bare bulb
      for (var i = 1; i < 4; i++) {
        iso.onLeft(i * 1.5, 0, 0.03, h, const Color(0x22000000));
        iso.onRight(i * 1.5, 0, 0.03, h, const Color(0x22000000));
      }
      iso.onRight(0, 3.55, 6, 0.2, const Color(0xFF6B4A36), out: 0.1);
      iso.onRight(0, 3.55, 6, 0.06, const Color(0xFF4F3526), out: 0.1);
    } else {
      iso.onLeft(0, 1.35, 6, 0.09, _Iso.shade(s.wallLow, 0.75));
      iso.onRight(0, 1.35, 6, 0.09, _Iso.shade(s.wallLow, 0.65));
    }
    if (level == 5) {
      for (var i = 0; i < 6; i++) {
        iso.onLeft(i + 0.14, 0.2, 0.72, 0.95, _Iso.shade(s.wallLow, 1.12));
        iso.onRight(i + 0.14, 0.2, 0.72, 0.95, _Iso.shade(s.wallLow, 1.0));
      }
    }
  }

  void _window(_Iso iso) {
    const frame = Color(0xFFEDE3CD);
    void pane(double y, double z, double w, double h, List<Color> sky) {
      iso.onLeft(y - 0.1, z - 0.1, w + 0.2, h + 0.2, frame);
      final step = h / sky.length;
      for (final (i, c) in sky.indexed) {
        iso.onLeft(y, z + h - step * (i + 1), w, step + 0.01, c);
      }
    }

    switch (level) {
      case 1: // a slot up at street level
        pane(2.2, 3.1, 1.7, 0.55, const [Color(0xFF9FB3B5), Color(0xFF7F9597)]);
        iso.onLeft(3.02, 3.1, 0.06, 0.55, frame);
      case 2: // a brick wall across the yard
        pane(2.1, 1.9, 1.8, 1.5, const [
          Color(0xFF9A6552),
          Color(0xFF8A5747),
          Color(0xFF9A6552),
          Color(0xFF8A5747),
        ]);
        iso.onLeft(2.97, 1.9, 0.06, 1.5, frame);
      case 3: // the street
        pane(1.7, 1.75, 2.6, 1.8, const [Color(0xFFB9CBC8), Color(0xFFC8D3C6), Color(0xFFD7D7C0)]);
        for (final (y, h) in const [(1.8, 0.7), (2.5, 1.0), (3.3, 0.55), (3.8, 0.85)]) {
          iso.onLeft(y, 1.75, 0.45, h, const Color(0xFF8C8471));
        }
        iso.onLeft(2.97, 1.75, 0.06, 1.8, frame);
      case 4: // the skyline
        pane(0.9, 1.6, 4.2, 2.1, const [Color(0xFFD8B98A), Color(0xFFE2C79A), Color(0xFFEAD5AE)]);
        for (final (y, h) in const [
          (1.0, 0.8),
          (1.5, 1.5),
          (2.0, 1.1),
          (2.7, 1.8),
          (3.2, 0.9),
          (3.7, 1.4),
          (4.4, 1.0),
        ]) {
          iso.onLeft(y, 1.6, 0.42, h, const Color(0xFF6E665A));
        }
        iso.onLeft(2.25, 1.6, 0.06, 2.1, frame);
        iso.onLeft(3.68, 1.6, 0.06, 2.1, frame);
      default: // Omaha: a low sun over flat fields
        pane(1.1, 1.65, 3.8, 1.95, const [
          Color(0xFFD9A05B),
          Color(0xFFE6B970),
          Color(0xFFF0D08C),
          Color(0xFF8C8A4E),
          Color(0xFF75773F), //
        ]);
        iso.canvas.drawCircle(
          iso.at(0, 2.7, 2.5),
          iso.unit * 0.3,
          Paint()..color = const Color(0xFFF9E6B4),
        );
        iso.onLeft(1.1, 1.65, 3.8, 0.78, const Color(0xFF75773F));
        iso.onLeft(2.97, 1.65, 0.06, 1.95, frame);
    }
  }

  void _certificates(_Iso iso) {
    for (var i = 0; i < certificates.clamp(0, 3); i++) {
      final x = 0.25 + i * 0.95;
      iso.onRight(x, 2.75, 0.78, 0.62, const Color(0xFF6B4423), out: 0.03);
      iso.onRight(x + 0.07, 2.82, 0.64, 0.48, Moat.card, out: 0.04);
      iso.onRight(x + 0.17, 3.15, 0.44, 0.05, Moat.forest, out: 0.05);
      iso.onRight(x + 0.17, 3.03, 0.44, 0.03, Moat.inkSoft, out: 0.05);
      iso.onRight(x + 0.48, 2.87, 0.12, 0.09, Moat.oxblood, out: 0.05);
    }
  }

  @override
  bool shouldRepaint(OfficePainter old) =>
      old.level != level ||
      old.t != t ||
      old.certificates != certificates ||
      old.arriving != arriving ||
      old.owned.length != owned.length ||
      !old.owned.containsAll(owned);
}

/// Where an item stands and what it looks like.
void _drawItem(_Iso i, String item, Color desk, int level) {
  const deskTop = 1.12;
  switch (item) {
    case 'desk':
      i.shadow(1.7, 1.9, 2.6, 1.5);
      if (level == 1) {
        // a door on two crates
        i.box(1.9, 2.1, 0, 0.7, 1.1, 0.95, const Color(0xFFA07E4E));
        i.box(3.5, 2.1, 0, 0.7, 1.1, 0.95, const Color(0xFFA07E4E));
        i.box(1.7, 1.9, 0.95, 2.6, 1.5, 0.15, desk);
      } else {
        i.box(1.8, 2.0, 0, 0.18, 0.18, 1, desk);
        i.box(1.8, 3.1, 0, 0.18, 0.18, 1, desk);
        i.box(3.2, 2.0, 0, 0.95, 1.3, 0.97, _Iso.shade(desk, 0.92));
        if (level >= 4) i.box(1.8, 2.0, 0, 0.9, 1.3, 0.97, _Iso.shade(desk, 0.92));
        i.box(1.7, 1.9, 0.95, 2.6, 1.5, 0.17, desk);
        for (final z in const [0.15, 0.5]) {
          i.face([
            i.at(3.32, 3.31, z),
            i.at(4.03, 3.31, z),
            i.at(4.03, 3.31, z + 0.28),
            i.at(3.32, 3.31, z + 0.28), //
          ], _Iso.shade(desk, 0.74));
        }
        if (level >= 4) i.flat(2.35, 2.25, 1.2, 0.9, const Color(0xFF2C5038), deskTop + 0.01);
      }
      // the file being worked on
      i.flat(2.75, 2.5, 0.62, 0.72, Moat.paper, deskTop + 0.02);
      i.flat(2.84, 2.6, 0.3, 0.09, Moat.ink, deskTop + 0.03);
    case 'lamp':
      i.box(1.86, 2.0, deskTop, 0.34, 0.34, 0.06, const Color(0xFF7C5F24));
      i.box(1.99, 2.13, deskTop, 0.07, 0.07, 0.62, Moat.brass);
      i.canvas.drawPath(
        Path()
          ..moveTo(i.at(2.02, 2.17, deskTop + 0.55).dx, i.at(2.02, 2.17, deskTop + 0.55).dy)
          ..lineTo(i.at(1.75, 3.35, deskTop).dx, i.at(1.75, 3.35, deskTop).dy)
          ..lineTo(i.at(3.1, 2.3, deskTop).dx, i.at(3.1, 2.3, deskTop).dy)
          ..close(),
        Paint()..color = const Color(0x33FFE2A0),
      );
      i.box(1.78, 1.94, deskTop + 0.56, 0.5, 0.46, 0.2, const Color(0xFF2F6B47));
    case 'plant':
      i.shadow(4.75, 0.35, 0.6, 0.6);
      i.box(4.75, 0.35, 0, 0.6, 0.6, 0.52, const Color(0xFFA8552F));
      final stem = i.at(5.05, 0.65, 0.5);
      for (final (dx, dy, len) in const [
        (-1.0, -1.1, 1.0),
        (-0.55, -1.7, 1.15),
        (0.0, -1.9, 1.3),
        (0.5, -1.65, 1.15),
        (0.95, -1.0, 1.0), //
        (-0.3, -1.2, 0.9), (0.35, -1.15, 0.9),
      ]) {
        final tip = stem + Offset(dx, dy) * i.unit * len * 0.72;
        final side = Offset(-dy, dx) * i.unit * 0.17;
        final mid = Offset.lerp(stem, tip, 0.55)!;
        i.canvas.drawPath(
          Path()
            ..moveTo(stem.dx, stem.dy)
            ..quadraticBezierTo((mid + side).dx, (mid + side).dy, tip.dx, tip.dy)
            ..quadraticBezierTo((mid - side).dx, (mid - side).dy, stem.dx, stem.dy),
          Paint()..color = dx < 0 ? const Color(0xFF4F7D4A) : const Color(0xFF3A6339),
        );
      }
    case 'textbook':
      i.box(3.6, 2.55, deskTop, 0.5, 0.62, 0.1, Moat.oxblood);
      i.box(3.63, 2.58, deskTop + 0.1, 0.46, 0.58, 0.09, const Color(0xFF2E4F73));
      i.box(3.6, 2.53, deskTop + 0.19, 0.5, 0.62, 0.11, Moat.forest);
      i.flat(3.72, 2.68, 0.26, 0.1, Moat.brass, deskTop + 0.31);
    case 'rug':
      i.flat(1.0, 1.4, 4.1, 3.5, const Color(0xFF7A2E26));
      i.flat(1.2, 1.6, 3.7, 3.1, const Color(0xFFC79A5B));
      i.flat(1.32, 1.72, 3.46, 2.86, const Color(0xFF8C3A2E));
      i.flat(2.2, 2.4, 1.7, 1.5, const Color(0xFF6D261F));
    case 'clock':
      const c = Color(0xFF6B4423);
      i.onRight(4.90, 2.45, 0.8, 1.05, c, out: 0.08);
      i.onRight(4.98, 2.75, 0.64, 0.64, Moat.card, out: 0.1);
      final m = i.at(5.30, 0.1, 3.07);
      final pen = Paint()
        ..color = Moat.ink
        ..strokeWidth = math.max(1.2, i.unit * 0.05);
      i.canvas.drawLine(m, i.at(5.30, 0.1, 3.3), pen);
      i.canvas.drawLine(m, i.at(5.47, 0.1, 3.0), pen);
    case 'fax':
      i.shadow(0.25, 3.9, 0.95, 1.2);
      i.box(0.25, 3.9, 0, 0.95, 1.2, 0.8, const Color(0xFF7B5A38));
      i.box(0.35, 4.05, 0.8, 0.75, 0.9, 0.26, Moat.plastic);
      i.flat(0.42, 4.12, 0.22, 0.5, Moat.plasticDark, 1.07);
      i.flat(0.74, 4.5, 0.24, 0.34, const Color(0xFF55503F), 1.07);
      i.face([
        i.at(0.45, 4.1, 1.06),
        i.at(0.45, 4.65, 1.06),
        i.at(0.32, 4.65, 1.62),
        i.at(0.32, 4.1, 1.62),
      ], Moat.card);
    case 'bookshelf':
      const w = Color(0xFF6E4526);
      i.shadow(0.3, 0.05, 2.0, 0.6);
      i.box(0.3, 0.05, 0, 2.0, 0.6, 1.95, w);
      final rnd = math.Random(3);
      const covers = [
        Moat.oxblood,
        Moat.forest,
        Color(0xFF2E4F73),
        Moat.brass,
        Color(0xFF5C5140),
        Color(0xFFB08D5B), //
      ];
      for (final z in const [0.12, 0.72, 1.32]) {
        i.face([
          i.at(0.4, 0.66, z),
          i.at(2.2, 0.66, z),
          i.at(2.2, 0.66, z + 0.5),
          i.at(0.4, 0.66, z + 0.5),
        ], const Color(0xFF3B2414));
        var x = 0.45;
        while (x < 2.05) {
          final bw = 0.1 + rnd.nextDouble() * 0.09, bh = 0.32 + rnd.nextDouble() * 0.15;
          i.face([
            i.at(x, 0.67, z),
            i.at(x + bw, 0.67, z),
            i.at(x + bw, 0.67, z + bh),
            i.at(x, 0.67, z + bh), //
          ], covers[rnd.nextInt(covers.length)]);
          x += bw + 0.02;
        }
      }
    case 'armchair':
      const c = Color(0xFF7A3B26);
      i.shadow(4.4, 3.9, 1.25, 1.25);
      i.box(4.4, 3.9, 0.1, 1.2, 0.28, 1.35, c);
      i.box(4.4, 3.9, 0.1, 0.28, 1.2, 0.8, c);
      i.box(4.66, 4.16, 0.1, 0.94, 0.7, 0.45, _Iso.shade(c, 1.1));
      i.box(4.4, 4.84, 0.1, 1.2, 0.27, 0.8, c);
    case 'terminal':
      i.box(2.55, 1.95, deskTop, 0.95, 0.5, 0.1, Moat.plasticDark);
      i.box(2.6, 1.95, deskTop + 0.1, 0.85, 0.48, 0.72, Moat.plastic);
      i.face([
        i.at(2.68, 2.44, deskTop + 0.2), i.at(3.37, 2.44, deskTop + 0.2), //
        i.at(3.37, 2.44, deskTop + 0.72), i.at(2.68, 2.44, deskTop + 0.72),
      ], Moat.crt);
      for (final (n, w) in const [(0, 0.5), (1, 0.38), (2, 0.55), (3, 0.28)]) {
        final z = deskTop + 0.61 - n * 0.11;
        i.face([
          i.at(2.75, 2.45, z),
          i.at(2.75 + w, 2.45, z),
          i.at(2.75 + w, 2.45, z + 0.045),
          i.at(2.75, 2.45, z + 0.045), //
        ], Moat.amber);
      }
    case 'painting':
      i.onRight(3.12, 2.75, 1.5, 1.05, Moat.brass, out: 0.06);
      i.onRight(3.22, 2.85, 1.3, 0.85, const Color(0xFFB9CBB9), out: 0.07);
      i.onRight(3.22, 2.85, 1.3, 0.36, const Color(0xFF6E8A5C), out: 0.08);
      i.onRight(3.57, 3.0, 0.5, 0.36, const Color(0xFF8C8471), out: 0.09); // a castle
      i.onRight(3.52, 3.0, 0.14, 0.5, const Color(0xFF756E5E), out: 0.09);
      i.onRight(3.98, 3.0, 0.14, 0.5, const Color(0xFF756E5E), out: 0.09);
      i.onRight(3.32, 2.93, 1.1, 0.07, const Color(0xFF557F95), out: 0.1); // and its moat
    case 'globe':
      i.shadow(5.05, 1.85, 0.5, 0.5);
      i.box(5.10, 1.90, 0, 0.42, 0.42, 0.1, const Color(0xFF6E4526));
      i.box(5.27, 2.07, 0.1, 0.08, 0.08, 0.45, Moat.brass);
      final g = i.at(5.31, 2.11, 0.98);
      final r = i.unit * 0.5;
      i.canvas.drawCircle(g, r, Paint()..color = const Color(0xFF4C7A8C));
      final land = Paint()..color = const Color(0xFFA8A062);
      i.canvas.drawOval(
        Rect.fromCenter(center: g + Offset(-r * 0.3, -r * 0.2), width: r * 0.8, height: r * 0.65),
        land,
      );
      i.canvas.drawOval(
        Rect.fromCenter(center: g + Offset(r * 0.4, r * 0.3), width: r * 0.5, height: r * 0.7),
        land,
      );
      i.canvas.drawCircle(
        g,
        r * 1.1,
        Paint()
          ..color = Moat.brass
          ..style = PaintingStyle.stroke
          ..strokeWidth = i.unit * 0.07,
      );
    case 'train':
      final rail = Paint()
        ..color = const Color(0xFF3B3630)
        ..style = PaintingStyle.stroke
        ..strokeWidth = i.unit * 0.07;
      for (final k in const [1.0, 0.86]) {
        i.canvas.drawOval(
          Rect.fromCenter(
            center: i.at(1.9, 5.05),
            width: i.unit * 3.9 * k,
            height: i.unit * 1.25 * k,
          ),
          rail,
        );
      }
      i.box(1.15, 5.2, 0.08, 0.42, 0.28, 0.24, const Color(0xFF8A2A1E));
      i.box(1.62, 5.2, 0.08, 0.42, 0.28, 0.24, Moat.brass);
      i.box(2.09, 5.2, 0.08, 0.5, 0.28, 0.22, Moat.forest);
      i.box(2.09, 5.2, 0.3, 0.2, 0.28, 0.2, Moat.forest);
      i.box(2.42, 5.28, 0.3, 0.1, 0.1, 0.18, Moat.ink);
  }
}

class _ItemPainter extends CustomPainter {
  const _ItemPainter(this.item);

  final String item;

  /// Centre of the item in room coordinates and how far to zoom.
  static const _view = {
    'lamp': (2.0, 2.2, 1.45, 34.0),
    'plant': (5.05, 0.65, 0.9, 21.0),
    'textbook': (3.85, 2.85, 1.25, 46.0),
    'rug': (3.05, 3.15, 0.0, 7.6),
    'clock': (5.30, 0.0, 2.97, 34.0),
    'fax': (0.72, 4.5, 0.75, 25.0),
    'bookshelf': (1.3, 0.35, 0.95, 19.0),
    'armchair': (5.0, 4.5, 0.6, 21.0),
    'terminal': (3.02, 2.25, 1.55, 38.0),
    'painting': (3.87, 0.0, 3.27, 30.0),
    'globe': (5.31, 2.11, 0.7, 27.0),
    'train': (1.9, 5.05, 0.15, 14.0),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final (x, y, z, unit) = _view[item] ?? (3.0, 3.0, 0.0, 10.0);
    final k = unit * size.width / 64;
    final centre = Offset((x - y) * k, (x + y) * k * 0.5 - z * k);
    _drawItem(_Iso(canvas, size.center(Offset.zero) - centre, k), item, _rooms[1].desk, 2);
  }

  @override
  bool shouldRepaint(_ItemPainter old) => old.item != item;
}
