import 'package:intl/intl.dart';

/// Locale-aware number formatting (docs/i18n.md: nb renders a percent as
/// "12 %" with a comma decimal separator, en as "12%" with a period). Wraps
/// [NumberFormat] so every screen formats the same way instead of hand
/// rolling `toStringAsFixed` + a hardcoded '%'/'.'.
class AppNumberFormat {
  AppNumberFormat(this.localeTag);

  final String localeTag;

  /// [value] is a fraction (0.12), not already multiplied by 100.
  String percent(double value, {int decimals = 0}) {
    final format = NumberFormat.percentPattern(localeTag)
      ..minimumFractionDigits = decimals
      ..maximumFractionDigits = decimals;
    return format.format(value);
  }

  String decimal(double value, {int decimals = 1}) {
    final pattern = decimals == 0 ? '0' : '0.${'0' * decimals}';
    return NumberFormat(pattern, localeTag).format(value);
  }

  /// Sign-prefixed percent, e.g. 0.13 -> '+13.0%' (en) / '+13,0 %' (nb);
  /// -0.08 -> '−8.0%'. Uses U+2212 (minus sign), not a hyphen, for the
  /// negative case — this is a numeric glyph, not a dash in prose.
  String signedPercent(double value, {int decimals = 1}) =>
      _sign(value) + percent(value.abs(), decimals: decimals);

  String signedDecimal(double value, {int decimals = 0}) {
    final text = decimal(value.abs(), decimals: decimals);
    // Zero has no sign, and neither has a number that rounds to it.
    return num.tryParse(text.replaceAll(',', '.')) == 0 ? text : _sign(value) + text;
  }

  static String _sign(double value) => value >= 0 ? '+' : '−';
}
