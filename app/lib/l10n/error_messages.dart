import '../services/api_client.dart';
import 'app_localizations.dart';

/// Turns a caught error into copy the player can read, keyed off the 05 §6
/// error envelope's `code` (docs/i18n.md: "the app shows its own localized
/// message per code and uses `message` only as a fallback").
///
/// `network` isn't a code the API sends — it's what a [KapApiException]
/// with no status code means (the request never reached the server).
String localizedErrorMessage(AppLocalizations l10n, Object error) {
  if (error is KapApiException) {
    switch (error.code) {
      case 'NO_DAILY':
      case 'NO_DAILY_ROUND':
        return l10n.errorNoDaily;
      case 'LEVEL_EMPTY':
        return l10n.allCasesDone;
      case 'DAILY_ALREADY_PLAYED':
        return l10n.errorDailyAlreadyPlayed;
    }
    if (error.statusCode == null) return l10n.errorNetwork;
    return l10n.errorGeneric;
  }
  return l10n.errorGeneric;
}
