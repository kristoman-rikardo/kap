import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../l10n/number_format.dart';
import '../models/choice.dart';
import '../models/reveal.dart';

/// The result as five squares. Says how it went, never which companies or
/// which years: the friend who reads it has not played yet.
String shareText(AppLocalizations l, Reveal r, String dailyDate) {
  final f = AppNumberFormat(l.localeName);
  final day = DateFormat.MMMMd(l.localeName).format(DateTime.parse(dailyDate));
  final squares = [
    for (final c in r.cards) c.choice == Choice.cash ? '⬜' : (c.points > 0 ? '🟩' : '🟥'),
  ].join();
  final stars = r.stars == 0 ? '' : ' ${'⭐' * r.stars}';
  return '${l.appTitle} · $day\n$squares ${f.signedDecimal(r.score)}$stars';
}

/// Opens the share sheet on a phone. In a browser it copies instead and
/// returns true, so the button can say so.
Future<bool> shareResult(String text) async {
  if (kIsWeb) {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }
  await SharePlus.instance.share(ShareParams(text: text));
  return false;
}
