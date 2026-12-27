import 'package:flutter/material.dart';

/// The materials of the game. Every colour in the app comes from here: matte
/// paper, ink and wood, plus one amber for the terminal. No blurred shadows.
abstract final class Moat {
  static const desk = Color(0xFF4A3425);
  static const deskDark = Color(0xFF33231A);
  static const deskGrain = Color(0xFF3D2A1E);

  static const paper = Color(0xFFEDE3CD);
  static const paperEdge = Color(0xFFCFC2A3);
  static const folder = Color(0xFFD2B47C);
  static const folderDark = Color(0xFFB8975C);
  static const card = Color(0xFFF4EEDF);

  static const ink = Color(0xFF211C16);
  static const inkSoft = Color(0xFF5C5140);
  static const forest = Color(0xFF23492F);
  static const oxblood = Color(0xFF8A2A1E);
  static const pencil = Color(0xFF2F5D8A);
  static const sepia = Color(0xFF6E4218);
  static const graphite = Color(0xFF4B4A48);
  static const brass = Color(0xFFC79A3B);

  static const amber = Color(0xFFF2B04A);
  static const amberDim = Color(0xFFBC8733);
  static const crt = Color(0xFF17110A);
  static const plastic = Color(0xFFCBBFA5);
  static const plasticDark = Color(0xFF9C9079);

  static const shadow = Color(0x59000000);

  /// Outcome ink, only ever used after a round is submitted.
  static Color outcome(double v) => v == 0 ? inkSoft : (v > 0 ? forest : oxblood);

  static TextStyle serif(
    double size, {
    int weight = 400,
    Color color = ink,
    double height = 1.3,
    bool italic = false,
  }) => TextStyle(
    fontFamily: 'Newsreader',
    fontSize: size,
    height: height,
    color: color,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    fontVariations: [FontVariation('wght', weight.toDouble())],
  );

  static TextStyle mono(
    double size, {
    bool bold = false,
    Color color = ink,
    double height = 1.25,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: 'PlexMono',
    fontSize: size,
    height: height,
    color: color,
    letterSpacing: spacing,
    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
  );

  static TextStyle crtText(double size, {Color color = amber}) =>
      TextStyle(fontFamily: 'VT323', fontSize: size, height: 1.1, color: color);

  static ThemeData theme() => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: desk,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    fontFamily: 'Newsreader',
    // Only seen with a mouse: a slip of card, not a grey bubble.
    tooltipTheme: TooltipThemeData(
      textStyle: mono(12),
      decoration: const BoxDecoration(
        color: card,
        boxShadow: [BoxShadow(color: shadow, offset: Offset(2, 3))],
      ),
    ),
    colorScheme: const ColorScheme.light(
      primary: forest,
      onPrimary: card,
      surface: paper,
      onSurface: ink,
      error: oxblood,
    ),
  );
}

/// True when the player has asked the system for less motion.
bool calmMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
