import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_nb.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('nb'),
  ];

  /// Brand name, shown as-is in every locale.
  ///
  /// In en, this message translates to:
  /// **'M.O.A.T.'**
  String get appTitle;

  /// No description provided for @languageMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageMenuTooltip;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageNorwegian.
  ///
  /// In en, this message translates to:
  /// **'Norsk (bokmål)'**
  String get languageNorwegian;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @errorRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get errorRetryButton;

  /// No description provided for @errorNoDaily.
  ///
  /// In en, this message translates to:
  /// **'No round is live right now. Check back soon.'**
  String get errorNoDaily;

  /// No description provided for @errorDailyAlreadyPlayed.
  ///
  /// In en, this message translates to:
  /// **'You already played today\'s round.'**
  String get errorDailyAlreadyPlayed;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @choiceLong.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get choiceLong;

  /// No description provided for @choiceShort.
  ///
  /// In en, this message translates to:
  /// **'Underweight'**
  String get choiceShort;

  /// No description provided for @choiceCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get choiceCash;

  /// No description provided for @homeStreakLabel.
  ///
  /// In en, this message translates to:
  /// **'streak'**
  String get homeStreakLabel;

  /// No description provided for @homeRoundsPlayedLabel.
  ///
  /// In en, this message translates to:
  /// **'rounds played'**
  String get homeRoundsPlayedLabel;

  /// No description provided for @homeTodayLabel.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get homeTodayLabel;

  /// No description provided for @homeDailyRoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily round'**
  String get homeDailyRoundTitle;

  /// No description provided for @homePlayedTodayMessage.
  ///
  /// In en, this message translates to:
  /// **'Played today: {score} points. New round tomorrow.'**
  String homePlayedTodayMessage(String score);

  /// No description provided for @homeNotPlayedMessage.
  ///
  /// In en, this message translates to:
  /// **'Five anonymized companies. Go long if you think one beats the index, underweight if you think it lags, or hold cash.'**
  String get homeNotPlayedMessage;

  /// No description provided for @homeSeeResultButton.
  ///
  /// In en, this message translates to:
  /// **'See the result'**
  String get homeSeeResultButton;

  /// No description provided for @homePlayButton.
  ///
  /// In en, this message translates to:
  /// **'Play today\'s round'**
  String get homePlayButton;

  /// No description provided for @homeRecentRoundsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent rounds'**
  String get homeRecentRoundsTitle;

  /// No description provided for @homeRoundNumber.
  ///
  /// In en, this message translates to:
  /// **'round #{id}'**
  String homeRoundNumber(int id);

  /// No description provided for @homeHitRate.
  ///
  /// In en, this message translates to:
  /// **'hit rate {pct}'**
  String homeHitRate(String pct);

  /// No description provided for @homeScorePointsShort.
  ///
  /// In en, this message translates to:
  /// **'{score} pts'**
  String homeScorePointsShort(String score);

  /// No description provided for @dailyCardCounter.
  ///
  /// In en, this message translates to:
  /// **'Card {current} of {total}'**
  String dailyCardCounter(int current, int total);

  /// No description provided for @dailyIntroMarketLabel.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get dailyIntroMarketLabel;

  /// No description provided for @dailyShortButton.
  ///
  /// In en, this message translates to:
  /// **'Underweight'**
  String get dailyShortButton;

  /// No description provided for @dailyCashButton.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get dailyCashButton;

  /// No description provided for @dailyLongButton.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get dailyLongButton;

  /// No description provided for @dailyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No round today'**
  String get dailyEmptyTitle;

  /// No description provided for @dailyAlreadyPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'ve played today\'s round'**
  String get dailyAlreadyPlayedTitle;

  /// No description provided for @dailyAlreadyPlayedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your result is saved. New round tomorrow.'**
  String get dailyAlreadyPlayedMessage;

  /// No description provided for @dailyCheckAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get dailyCheckAgainButton;

  /// No description provided for @revealChartTitle.
  ///
  /// In en, this message translates to:
  /// **'You vs. the index'**
  String get revealChartTitle;

  /// No description provided for @revealAlphaCaption.
  ///
  /// In en, this message translates to:
  /// **'average alpha across your picks'**
  String get revealAlphaCaption;

  /// No description provided for @revealChartYearLabel.
  ///
  /// In en, this message translates to:
  /// **'yr {year}'**
  String revealChartYearLabel(int year);

  /// No description provided for @revealLegendYouTotal.
  ///
  /// In en, this message translates to:
  /// **'You {pct} total'**
  String revealLegendYouTotal(String pct);

  /// No description provided for @revealLegendIndexTotal.
  ///
  /// In en, this message translates to:
  /// **'Index {pct} total'**
  String revealLegendIndexTotal(String pct);

  /// No description provided for @revealScorePoints.
  ///
  /// In en, this message translates to:
  /// **'{score} points'**
  String revealScorePoints(String score);

  /// No description provided for @revealPerfectRoundBonus.
  ///
  /// In en, this message translates to:
  /// **'perfect round +{bonus}'**
  String revealPerfectRoundBonus(String bonus);

  /// No description provided for @revealCardLabel.
  ///
  /// In en, this message translates to:
  /// **'Card {number}'**
  String revealCardLabel(int number);

  /// No description provided for @revealItWas.
  ///
  /// In en, this message translates to:
  /// **'It was {name} ({ticker})'**
  String revealItWas(String name, String ticker);

  /// No description provided for @revealYouPicked.
  ///
  /// In en, this message translates to:
  /// **'You picked {choice}'**
  String revealYouPicked(String choice);

  /// No description provided for @revealBestCall.
  ///
  /// In en, this message translates to:
  /// **'Best call: {choice}'**
  String revealBestCall(String choice);

  /// No description provided for @revealCashAlsoFine.
  ///
  /// In en, this message translates to:
  /// **'cash was fine here too'**
  String get revealCashAlsoFine;

  /// No description provided for @revealEventAcquired.
  ///
  /// In en, this message translates to:
  /// **'Acquired'**
  String get revealEventAcquired;

  /// No description provided for @revealEventDelisted.
  ///
  /// In en, this message translates to:
  /// **'Delisted'**
  String get revealEventDelisted;

  /// No description provided for @revealPerYear.
  ///
  /// In en, this message translates to:
  /// **'{pct}/yr'**
  String revealPerYear(String pct);

  /// No description provided for @revealStockLine.
  ///
  /// In en, this message translates to:
  /// **'Stock: {returnPct}/yr · alpha {alphaPct}/yr'**
  String revealStockLine(String returnPct, String alphaPct);

  /// No description provided for @revealCashAvoidedLoss.
  ///
  /// In en, this message translates to:
  /// **'✓ Avoided a loss'**
  String get revealCashAvoidedLoss;

  /// No description provided for @revealCashMissedGain.
  ///
  /// In en, this message translates to:
  /// **'Missed a gain'**
  String get revealCashMissedGain;

  /// No description provided for @revealLevelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Levels to beat'**
  String get revealLevelsTitle;

  /// No description provided for @revealStarsCaption.
  ///
  /// In en, this message translates to:
  /// **'Beat the index for one star, the Oracle for two, and the lucky one for three.'**
  String get revealStarsCaption;

  /// No description provided for @revealTargetIndex.
  ///
  /// In en, this message translates to:
  /// **'The index'**
  String get revealTargetIndex;

  /// No description provided for @revealTargetOracle.
  ///
  /// In en, this message translates to:
  /// **'The Oracle'**
  String get revealTargetOracle;

  /// No description provided for @revealPersonaKidProdigy.
  ///
  /// In en, this message translates to:
  /// **'A 12-year-old prodigy'**
  String get revealPersonaKidProdigy;

  /// No description provided for @revealPersonaMonkeyTerminal.
  ///
  /// In en, this message translates to:
  /// **'A monkey with a trading terminal'**
  String get revealPersonaMonkeyTerminal;

  /// No description provided for @revealPersonaDayTrader.
  ///
  /// In en, this message translates to:
  /// **'A day trader on a hot streak'**
  String get revealPersonaDayTrader;

  /// No description provided for @revealPersonaRedditor.
  ///
  /// In en, this message translates to:
  /// **'A redditor who went all in'**
  String get revealPersonaRedditor;

  /// No description provided for @revealPersonaGeneric.
  ///
  /// In en, this message translates to:
  /// **'Someone who got lucky'**
  String get revealPersonaGeneric;

  /// No description provided for @revealPlayAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get revealPlayAgainButton;

  /// No description provided for @revealBackButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get revealBackButton;

  /// No description provided for @revealFooterNote.
  ///
  /// In en, this message translates to:
  /// **'Getting every card right would have earned {score} points. The ideal portfolio is hindsight: cash can be a good call before the answer is known, even when it costs you against the index later.'**
  String revealFooterNote(String score);

  /// No description provided for @cardSectionFundamentals.
  ///
  /// In en, this message translates to:
  /// **'Fundamentals'**
  String get cardSectionFundamentals;

  /// No description provided for @cardSectionSituation.
  ///
  /// In en, this message translates to:
  /// **'Situation'**
  String get cardSectionSituation;

  /// No description provided for @capMega.
  ///
  /// In en, this message translates to:
  /// **'Mega cap'**
  String get capMega;

  /// No description provided for @capLarge.
  ///
  /// In en, this message translates to:
  /// **'Large cap'**
  String get capLarge;

  /// No description provided for @capMid.
  ///
  /// In en, this message translates to:
  /// **'Mid cap'**
  String get capMid;

  /// No description provided for @capSmall.
  ///
  /// In en, this message translates to:
  /// **'Small cap'**
  String get capSmall;

  /// No description provided for @macroCellRatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Rates'**
  String get macroCellRatesLabel;

  /// No description provided for @macroCellInflationLabel.
  ///
  /// In en, this message translates to:
  /// **'Inflation'**
  String get macroCellInflationLabel;

  /// No description provided for @macroCellGdpLabel.
  ///
  /// In en, this message translates to:
  /// **'GDP'**
  String get macroCellGdpLabel;

  /// No description provided for @macroCellSectorLabel.
  ///
  /// In en, this message translates to:
  /// **'Sector'**
  String get macroCellSectorLabel;

  /// No description provided for @macroRateCellValue.
  ///
  /// In en, this message translates to:
  /// **'{level}, {direction}'**
  String macroRateCellValue(String level, String direction);

  /// No description provided for @macroChipRate.
  ///
  /// In en, this message translates to:
  /// **'{level} rate'**
  String macroChipRate(String level);

  /// No description provided for @metricPe.
  ///
  /// In en, this message translates to:
  /// **'P/E'**
  String get metricPe;

  /// No description provided for @metricPs.
  ///
  /// In en, this message translates to:
  /// **'P/S'**
  String get metricPs;

  /// No description provided for @metricDebtEquity.
  ///
  /// In en, this message translates to:
  /// **'Debt/equity'**
  String get metricDebtEquity;

  /// No description provided for @metricGrossMargin.
  ///
  /// In en, this message translates to:
  /// **'Gross margin'**
  String get metricGrossMargin;

  /// No description provided for @metricOperatingMargin.
  ///
  /// In en, this message translates to:
  /// **'Operating margin'**
  String get metricOperatingMargin;

  /// No description provided for @metricNetMargin.
  ///
  /// In en, this message translates to:
  /// **'Net margin'**
  String get metricNetMargin;

  /// No description provided for @metricRoic.
  ///
  /// In en, this message translates to:
  /// **'ROIC'**
  String get metricRoic;

  /// No description provided for @metricRevenueGrowth.
  ///
  /// In en, this message translates to:
  /// **'Revenue growth'**
  String get metricRevenueGrowth;

  /// No description provided for @metricEpsGrowth.
  ///
  /// In en, this message translates to:
  /// **'EPS growth'**
  String get metricEpsGrowth;

  /// No description provided for @metricPeNegative.
  ///
  /// In en, this message translates to:
  /// **'neg.'**
  String get metricPeNegative;

  /// No description provided for @dashPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'–'**
  String get dashPlaceholder;

  /// No description provided for @macroRateLevelLow.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get macroRateLevelLow;

  /// No description provided for @macroRateLevelNeutral.
  ///
  /// In en, this message translates to:
  /// **'neutral'**
  String get macroRateLevelNeutral;

  /// No description provided for @macroRateLevelHigh.
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get macroRateLevelHigh;

  /// No description provided for @macroRateDirectionRising.
  ///
  /// In en, this message translates to:
  /// **'rising'**
  String get macroRateDirectionRising;

  /// No description provided for @macroRateDirectionFlat.
  ///
  /// In en, this message translates to:
  /// **'flat'**
  String get macroRateDirectionFlat;

  /// No description provided for @macroRateDirectionFalling.
  ///
  /// In en, this message translates to:
  /// **'falling'**
  String get macroRateDirectionFalling;

  /// No description provided for @macroInflationBandLow.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get macroInflationBandLow;

  /// No description provided for @macroInflationBandModerate.
  ///
  /// In en, this message translates to:
  /// **'moderate'**
  String get macroInflationBandModerate;

  /// No description provided for @macroInflationBandElevated.
  ///
  /// In en, this message translates to:
  /// **'elevated'**
  String get macroInflationBandElevated;

  /// No description provided for @macroInflationBandHigh.
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get macroInflationBandHigh;

  /// No description provided for @macroGdpBandContraction.
  ///
  /// In en, this message translates to:
  /// **'contraction'**
  String get macroGdpBandContraction;

  /// No description provided for @macroGdpBandWeak.
  ///
  /// In en, this message translates to:
  /// **'weak'**
  String get macroGdpBandWeak;

  /// No description provided for @macroGdpBandHealthy.
  ///
  /// In en, this message translates to:
  /// **'healthy'**
  String get macroGdpBandHealthy;

  /// No description provided for @macroGdpBandStrong.
  ///
  /// In en, this message translates to:
  /// **'strong'**
  String get macroGdpBandStrong;

  /// No description provided for @macroBandUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get macroBandUnknown;

  /// No description provided for @sectorSentimentPessimistic.
  ///
  /// In en, this message translates to:
  /// **'pessimistic'**
  String get sectorSentimentPessimistic;

  /// No description provided for @sectorSentimentCautious.
  ///
  /// In en, this message translates to:
  /// **'cautious'**
  String get sectorSentimentCautious;

  /// No description provided for @sectorSentimentNeutral.
  ///
  /// In en, this message translates to:
  /// **'neutral'**
  String get sectorSentimentNeutral;

  /// No description provided for @sectorSentimentOptimistic.
  ///
  /// In en, this message translates to:
  /// **'optimistic'**
  String get sectorSentimentOptimistic;

  /// No description provided for @sectorSentimentEuphoric.
  ///
  /// In en, this message translates to:
  /// **'euphoric'**
  String get sectorSentimentEuphoric;

  /// No description provided for @sectorCoarseMaterials.
  ///
  /// In en, this message translates to:
  /// **'Materials'**
  String get sectorCoarseMaterials;

  /// No description provided for @sectorCoarseCommunication.
  ///
  /// In en, this message translates to:
  /// **'Communication'**
  String get sectorCoarseCommunication;

  /// No description provided for @sectorCoarseConsumerCyclical.
  ///
  /// In en, this message translates to:
  /// **'Consumer cyclical'**
  String get sectorCoarseConsumerCyclical;

  /// No description provided for @sectorCoarseConsumerDefensive.
  ///
  /// In en, this message translates to:
  /// **'Consumer defensive'**
  String get sectorCoarseConsumerDefensive;

  /// No description provided for @sectorCoarseEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get sectorCoarseEnergy;

  /// No description provided for @sectorCoarseFinancials.
  ///
  /// In en, this message translates to:
  /// **'Financials'**
  String get sectorCoarseFinancials;

  /// No description provided for @sectorCoarseHealthcare.
  ///
  /// In en, this message translates to:
  /// **'Healthcare'**
  String get sectorCoarseHealthcare;

  /// No description provided for @sectorCoarseIndustrials.
  ///
  /// In en, this message translates to:
  /// **'Industrials'**
  String get sectorCoarseIndustrials;

  /// No description provided for @sectorCoarseRealEstate.
  ///
  /// In en, this message translates to:
  /// **'Real estate'**
  String get sectorCoarseRealEstate;

  /// No description provided for @sectorCoarseTechnology.
  ///
  /// In en, this message translates to:
  /// **'Technology'**
  String get sectorCoarseTechnology;

  /// No description provided for @sectorCoarseTechSemiconductors.
  ///
  /// In en, this message translates to:
  /// **'Semiconductors'**
  String get sectorCoarseTechSemiconductors;

  /// No description provided for @sectorCoarseTechSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get sectorCoarseTechSoftware;

  /// No description provided for @sectorCoarseTechServices.
  ///
  /// In en, this message translates to:
  /// **'Tech services'**
  String get sectorCoarseTechServices;

  /// No description provided for @sectorCoarseTechHardware.
  ///
  /// In en, this message translates to:
  /// **'Tech hardware'**
  String get sectorCoarseTechHardware;

  /// No description provided for @sectorCoarseUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get sectorCoarseUtilities;

  /// No description provided for @sectorCoarseTechOther.
  ///
  /// In en, this message translates to:
  /// **'Technology – other'**
  String get sectorCoarseTechOther;

  /// No description provided for @sectorCoarseOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get sectorCoarseOther;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'nb'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'nb':
      return AppLocalizationsNb();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
