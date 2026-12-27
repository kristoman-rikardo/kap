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
  /// **'There is no case today. Check back soon.'**
  String get errorNoDaily;

  /// No description provided for @errorDailyAlreadyPlayed.
  ///
  /// In en, this message translates to:
  /// **'You already played today\'s case.'**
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
  /// **'Buy'**
  String get choiceLong;

  /// No description provided for @choiceShort.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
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

  /// No description provided for @homeTodayLabel.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeTodayLabel;

  /// No description provided for @homeDailyRoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily case'**
  String get homeDailyRoundTitle;

  /// No description provided for @homePlayedTodayMessage.
  ///
  /// In en, this message translates to:
  /// **'You scored {score} today. New case tomorrow.'**
  String homePlayedTodayMessage(String score);

  /// No description provided for @homeNotPlayedMessage.
  ///
  /// In en, this message translates to:
  /// **'Five real companies, names blacked out. Which ones beat the market?'**
  String get homeNotPlayedMessage;

  /// No description provided for @homeSeeResultButton.
  ///
  /// In en, this message translates to:
  /// **'See the verdict'**
  String get homeSeeResultButton;

  /// No description provided for @homePlayButton.
  ///
  /// In en, this message translates to:
  /// **'Open the case'**
  String get homePlayButton;

  /// No description provided for @homeRecentRoundsTitle.
  ///
  /// In en, this message translates to:
  /// **'Logbook'**
  String get homeRecentRoundsTitle;

  /// No description provided for @homeScorePointsShort.
  ///
  /// In en, this message translates to:
  /// **'{score} pts'**
  String homeScorePointsShort(String score);

  /// No description provided for @dailyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No case today'**
  String get dailyEmptyTitle;

  /// No description provided for @dailyAlreadyPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'ve played today\'s case'**
  String get dailyAlreadyPlayedTitle;

  /// No description provided for @dailyAlreadyPlayedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your result is saved. New case tomorrow.'**
  String get dailyAlreadyPlayedMessage;

  /// No description provided for @dailyCheckAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get dailyCheckAgainButton;

  /// No description provided for @revealLegendYouTotal.
  ///
  /// In en, this message translates to:
  /// **'Your choices'**
  String get revealLegendYouTotal;

  /// No description provided for @revealPerfectRoundBonus.
  ///
  /// In en, this message translates to:
  /// **'perfect round +{bonus}'**
  String revealPerfectRoundBonus(String bonus);

  /// No description provided for @revealEventAcquired.
  ///
  /// In en, this message translates to:
  /// **'Bought by another company along the way.'**
  String get revealEventAcquired;

  /// No description provided for @revealEventDelisted.
  ///
  /// In en, this message translates to:
  /// **'Went off the exchange along the way.'**
  String get revealEventDelisted;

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

  /// No description provided for @capMega.
  ///
  /// In en, this message translates to:
  /// **'Very large company'**
  String get capMega;

  /// No description provided for @capLarge.
  ///
  /// In en, this message translates to:
  /// **'Large company'**
  String get capLarge;

  /// No description provided for @capMid.
  ///
  /// In en, this message translates to:
  /// **'Mid-size company'**
  String get capMid;

  /// No description provided for @capSmall.
  ///
  /// In en, this message translates to:
  /// **'Small company'**
  String get capSmall;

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
  /// **'Debt / equity'**
  String get metricDebtEquity;

  /// No description provided for @metricGrossMargin.
  ///
  /// In en, this message translates to:
  /// **'Gross margin'**
  String get metricGrossMargin;

  /// No description provided for @metricOperatingMargin.
  ///
  /// In en, this message translates to:
  /// **'Oper. margin'**
  String get metricOperatingMargin;

  /// No description provided for @metricNetMargin.
  ///
  /// In en, this message translates to:
  /// **'Net margin'**
  String get metricNetMargin;

  /// No description provided for @metricRoic.
  ///
  /// In en, this message translates to:
  /// **'Return on capital'**
  String get metricRoic;

  /// No description provided for @metricRevenueGrowth.
  ///
  /// In en, this message translates to:
  /// **'Sales growth'**
  String get metricRevenueGrowth;

  /// No description provided for @metricEpsGrowth.
  ///
  /// In en, this message translates to:
  /// **'Profit growth'**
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
  /// **'Goods that can wait'**
  String get sectorCoarseConsumerCyclical;

  /// No description provided for @sectorCoarseConsumerDefensive.
  ///
  /// In en, this message translates to:
  /// **'Everyday goods'**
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

  /// No description provided for @streakDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day streak} other{{count} day streak}}'**
  String streakDays(int count);

  /// No description provided for @soundOn.
  ///
  /// In en, this message translates to:
  /// **'Turn sound on'**
  String get soundOn;

  /// No description provided for @soundOff.
  ///
  /// In en, this message translates to:
  /// **'Turn sound off'**
  String get soundOff;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'One moment …'**
  String get waiting;

  /// No description provided for @leaveDesk.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveDesk;

  /// No description provided for @undoButton.
  ///
  /// In en, this message translates to:
  /// **'Take back the last stamp'**
  String get undoButton;

  /// No description provided for @memoTitle.
  ///
  /// In en, this message translates to:
  /// **'The market right now'**
  String get memoTitle;

  /// No description provided for @memoHold.
  ///
  /// In en, this message translates to:
  /// **'You hold for {years} years. For each file, choose one:'**
  String memoHold(int years);

  /// No description provided for @memoOpenButton.
  ///
  /// In en, this message translates to:
  /// **'Open the files'**
  String get memoOpenButton;

  /// No description provided for @caseNumber.
  ///
  /// In en, this message translates to:
  /// **'File {current} of {total}'**
  String caseNumber(int current, int total);

  /// No description provided for @caseNameHidden.
  ///
  /// In en, this message translates to:
  /// **'Name blacked out'**
  String get caseNameHidden;

  /// No description provided for @groupPrice.
  ///
  /// In en, this message translates to:
  /// **'Price and debt'**
  String get groupPrice;

  /// No description provided for @groupProfit.
  ///
  /// In en, this message translates to:
  /// **'Margins'**
  String get groupProfit;

  /// No description provided for @groupGrowth.
  ///
  /// In en, this message translates to:
  /// **'Returns and growth'**
  String get groupGrowth;

  /// No description provided for @meaningHint.
  ///
  /// In en, this message translates to:
  /// **'Shows what the number means'**
  String get meaningHint;

  /// No description provided for @meaningPe.
  ///
  /// In en, this message translates to:
  /// **'What buyers pay for one dollar of yearly profit. Around 15 is ordinary. Under 8 is cheap, often because buyers expect trouble. Over 30, they expect a lot. \"neg.\" means a loss.'**
  String get meaningPe;

  /// No description provided for @meaningPs.
  ///
  /// In en, this message translates to:
  /// **'What buyers pay for one dollar of yearly sales. Around 1.5 is ordinary. Companies that keep more of each sale cost more.'**
  String get meaningPs;

  /// No description provided for @meaningDebt.
  ///
  /// In en, this message translates to:
  /// **'Debt for every dollar the owners have in the company. Above 2 is heavy and hurts when rates rise. Banks always have much. \"neg.\" means the company owes more than it owns.'**
  String get meaningDebt;

  /// No description provided for @meaningGross.
  ///
  /// In en, this message translates to:
  /// **'What is left of each sale after making the product. A high number can mean the company can charge what it wants.'**
  String get meaningGross;

  /// No description provided for @meaningOperating.
  ///
  /// In en, this message translates to:
  /// **'What is left of each sale after running the whole business, before interest and tax. Above 15% is strong.'**
  String get meaningOperating;

  /// No description provided for @meaningNet.
  ///
  /// In en, this message translates to:
  /// **'What is left of each sale for the owners when everything is paid.'**
  String get meaningNet;

  /// No description provided for @meaningRoic.
  ///
  /// In en, this message translates to:
  /// **'Yearly profit on the money put into the business. Above 15% year after year is what Buffett looks for. Below 7% is weak. Banks are always low here.'**
  String get meaningRoic;

  /// No description provided for @meaningRevenue.
  ///
  /// In en, this message translates to:
  /// **'How fast sales grew per year over the last three years. Buying other companies counts too.'**
  String get meaningRevenue;

  /// No description provided for @meaningEps.
  ///
  /// In en, this message translates to:
  /// **'How fast profit per share grew per year over the last three years. A dash means there was a loss at one end.'**
  String get meaningEps;

  /// No description provided for @revealSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip to the verdict'**
  String get revealSkip;

  /// No description provided for @revealYearsTo.
  ///
  /// In en, this message translates to:
  /// **'to'**
  String get revealYearsTo;

  /// No description provided for @revealStockRow.
  ///
  /// In en, this message translates to:
  /// **'The stock'**
  String get revealStockRow;

  /// No description provided for @revealIndexRow.
  ///
  /// In en, this message translates to:
  /// **'The index'**
  String get revealIndexRow;

  /// No description provided for @revealNextButton.
  ///
  /// In en, this message translates to:
  /// **'Next file'**
  String get revealNextButton;

  /// No description provided for @revealVerdictButton.
  ///
  /// In en, this message translates to:
  /// **'See the verdict'**
  String get revealVerdictButton;

  /// No description provided for @outcomeBuyRight.
  ///
  /// In en, this message translates to:
  /// **'It beat the index. Right to buy.'**
  String get outcomeBuyRight;

  /// No description provided for @outcomeBuyWrong.
  ///
  /// In en, this message translates to:
  /// **'It did worse than the index. Buying was wrong.'**
  String get outcomeBuyWrong;

  /// No description provided for @outcomeSellRight.
  ///
  /// In en, this message translates to:
  /// **'It did worse than the index. Right to sell.'**
  String get outcomeSellRight;

  /// No description provided for @outcomeSellRightRose.
  ///
  /// In en, this message translates to:
  /// **'It rose, but less than the index. Right to sell.'**
  String get outcomeSellRightRose;

  /// No description provided for @outcomeSellWrong.
  ///
  /// In en, this message translates to:
  /// **'It beat the index. Selling was wrong.'**
  String get outcomeSellWrong;

  /// No description provided for @outcomeCashGood.
  ///
  /// In en, this message translates to:
  /// **'Cash beat the index this time.'**
  String get outcomeCashGood;

  /// No description provided for @outcomeCashSaved.
  ///
  /// In en, this message translates to:
  /// **'You dodged a loss, but the index did better than cash.'**
  String get outcomeCashSaved;

  /// No description provided for @outcomeCashMissed.
  ///
  /// In en, this message translates to:
  /// **'The index did better than cash.'**
  String get outcomeCashMissed;

  /// No description provided for @verdictTitle.
  ///
  /// In en, this message translates to:
  /// **'The verdict'**
  String get verdictTitle;

  /// No description provided for @standingsYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get standingsYou;

  /// No description provided for @moatAchieved.
  ///
  /// In en, this message translates to:
  /// **'M.O.A.T. achieved'**
  String get moatAchieved;

  /// No description provided for @starsLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 star} other{{count} stars}}'**
  String starsLabel(int count);

  /// No description provided for @companyLine.
  ///
  /// In en, this message translates to:
  /// **'{choice}. The stock went {pct}.'**
  String companyLine(String choice, String pct);

  /// No description provided for @verdictDone.
  ///
  /// In en, this message translates to:
  /// **'Back to the desk'**
  String get verdictDone;

  /// No description provided for @disclaimer.
  ///
  /// In en, this message translates to:
  /// **'Real history, play money. Not investment advice.'**
  String get disclaimer;

  /// No description provided for @numberHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a number to see what it means.'**
  String get numberHint;

  /// No description provided for @shareButton.
  ///
  /// In en, this message translates to:
  /// **'Share the result'**
  String get shareButton;

  /// No description provided for @shareCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get shareCopied;

  /// No description provided for @letterTitle.
  ///
  /// In en, this message translates to:
  /// **'Your first day'**
  String get letterTitle;

  /// No description provided for @letterBody1.
  ///
  /// In en, this message translates to:
  /// **'Real companies land on this desk with their numbers, their story and one thing missing:'**
  String get letterBody1;

  /// No description provided for @letterCompany.
  ///
  /// In en, this message translates to:
  /// **'Name:'**
  String get letterCompany;

  /// No description provided for @letterBody2.
  ///
  /// In en, this message translates to:
  /// **'Without the name there is no hype to follow. There is only the business. Decide, stamp the file, and see what really happened.'**
  String get letterBody2;

  /// No description provided for @letterButton.
  ///
  /// In en, this message translates to:
  /// **'Sit down'**
  String get letterButton;

  /// No description provided for @room1.
  ///
  /// In en, this message translates to:
  /// **'The basement'**
  String get room1;

  /// No description provided for @room2.
  ///
  /// In en, this message translates to:
  /// **'The back room'**
  String get room2;

  /// No description provided for @room3.
  ///
  /// In en, this message translates to:
  /// **'The street office'**
  String get room3;

  /// No description provided for @room4.
  ///
  /// In en, this message translates to:
  /// **'The corner office'**
  String get room4;

  /// No description provided for @room5.
  ///
  /// In en, this message translates to:
  /// **'Omaha'**
  String get room5;

  /// No description provided for @levelTab.
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String levelTab(int level);

  /// No description provided for @starsProgress.
  ///
  /// In en, this message translates to:
  /// **'{have} of {need} stars'**
  String starsProgress(int have, int need);

  /// No description provided for @starsToGo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One more star and you move up.} other{{count} more stars and you move up.}}'**
  String starsToGo(int count);

  /// No description provided for @topLevel.
  ///
  /// In en, this message translates to:
  /// **'The hardest cases there are.'**
  String get topLevel;

  /// No description provided for @allCasesDone.
  ///
  /// In en, this message translates to:
  /// **'You have closed every case here.'**
  String get allCasesDone;

  /// No description provided for @careerButton.
  ///
  /// In en, this message translates to:
  /// **'Take a case'**
  String get careerButton;

  /// No description provided for @catalogueTitle.
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get catalogueTitle;

  /// No description provided for @owned.
  ///
  /// In en, this message translates to:
  /// **'Bought'**
  String get owned;

  /// No description provided for @needsLevel.
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String needsLevel(int level);

  /// No description provided for @buyFailed.
  ///
  /// In en, this message translates to:
  /// **'That did not go through. Try again.'**
  String get buyFailed;

  /// No description provided for @verdictPay.
  ///
  /// In en, this message translates to:
  /// **'Your pay'**
  String get verdictPay;

  /// No description provided for @movedUpTitle.
  ///
  /// In en, this message translates to:
  /// **'You move up'**
  String get movedUpTitle;

  /// No description provided for @movedUpButton.
  ///
  /// In en, this message translates to:
  /// **'Move in'**
  String get movedUpButton;

  /// No description provided for @movedUp2.
  ///
  /// In en, this message translates to:
  /// **'Cases are harder here. The catalogue has a fax machine that knows what is normal in a sector.'**
  String get movedUp2;

  /// No description provided for @movedUp3.
  ///
  /// In en, this message translates to:
  /// **'The easy ones are gone. A used terminal is for sale. It shows five years of accounts instead of one.'**
  String get movedUp3;

  /// No description provided for @movedUp4.
  ///
  /// In en, this message translates to:
  /// **'From here, good numbers are not enough. Ask what everybody else already believes.'**
  String get movedUp4;

  /// No description provided for @movedUp5.
  ///
  /// In en, this message translates to:
  /// **'Flat fields, a low sun, and the hardest cases in the building.'**
  String get movedUp5;

  /// No description provided for @itemLamp.
  ///
  /// In en, this message translates to:
  /// **'Desk lamp'**
  String get itemLamp;

  /// No description provided for @itemLampText.
  ///
  /// In en, this message translates to:
  /// **'For the late hours.'**
  String get itemLampText;

  /// No description provided for @itemPlant.
  ///
  /// In en, this message translates to:
  /// **'Pot plant'**
  String get itemPlant;

  /// No description provided for @itemPlantText.
  ///
  /// In en, this message translates to:
  /// **'Grows slowly. Good example.'**
  String get itemPlantText;

  /// No description provided for @itemTextbook.
  ///
  /// In en, this message translates to:
  /// **'Accounting textbook'**
  String get itemTextbook;

  /// No description provided for @itemTextbookText.
  ///
  /// In en, this message translates to:
  /// **'Rings the numbers that are high or low for the sector.'**
  String get itemTextbookText;

  /// No description provided for @itemRug.
  ///
  /// In en, this message translates to:
  /// **'Persian rug'**
  String get itemRug;

  /// No description provided for @itemRugText.
  ///
  /// In en, this message translates to:
  /// **'Bought at half price.'**
  String get itemRugText;

  /// No description provided for @itemClock.
  ///
  /// In en, this message translates to:
  /// **'Wall clock'**
  String get itemClock;

  /// No description provided for @itemClockText.
  ///
  /// In en, this message translates to:
  /// **'Time is on your side.'**
  String get itemClockText;

  /// No description provided for @itemFax.
  ///
  /// In en, this message translates to:
  /// **'Fax machine'**
  String get itemFax;

  /// No description provided for @itemFaxText.
  ///
  /// In en, this message translates to:
  /// **'Sends you what is normal for the sector.'**
  String get itemFaxText;

  /// No description provided for @itemBookshelf.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get itemBookshelf;

  /// No description provided for @itemBookshelfText.
  ///
  /// In en, this message translates to:
  /// **'Annual reports, read twice.'**
  String get itemBookshelfText;

  /// No description provided for @itemArmchair.
  ///
  /// In en, this message translates to:
  /// **'Leather armchair'**
  String get itemArmchair;

  /// No description provided for @itemArmchairText.
  ///
  /// In en, this message translates to:
  /// **'For sitting on your hands.'**
  String get itemArmchairText;

  /// No description provided for @itemTerminal.
  ///
  /// In en, this message translates to:
  /// **'Used terminal'**
  String get itemTerminal;

  /// No description provided for @itemTerminalText.
  ///
  /// In en, this message translates to:
  /// **'Five years of accounts for every file.'**
  String get itemTerminalText;

  /// No description provided for @itemPainting.
  ///
  /// In en, this message translates to:
  /// **'Oil painting'**
  String get itemPainting;

  /// No description provided for @itemPaintingText.
  ///
  /// In en, this message translates to:
  /// **'A castle. Note the moat.'**
  String get itemPaintingText;

  /// No description provided for @itemGlobe.
  ///
  /// In en, this message translates to:
  /// **'Globe'**
  String get itemGlobe;

  /// No description provided for @itemGlobeText.
  ///
  /// In en, this message translates to:
  /// **'Most of it is not for sale.'**
  String get itemGlobeText;

  /// No description provided for @itemTrain.
  ///
  /// In en, this message translates to:
  /// **'Model railway'**
  String get itemTrain;

  /// No description provided for @itemTrainText.
  ///
  /// In en, this message translates to:
  /// **'The full-size one costs 44 billion.'**
  String get itemTrainText;

  /// No description provided for @markHigh.
  ///
  /// In en, this message translates to:
  /// **'Higher than most in the sector.'**
  String get markHigh;

  /// No description provided for @markLow.
  ///
  /// In en, this message translates to:
  /// **'Lower than most in the sector.'**
  String get markLow;

  /// No description provided for @markLoss.
  ///
  /// In en, this message translates to:
  /// **'Lost money while most in the sector did not.'**
  String get markLoss;

  /// No description provided for @faxTitle.
  ///
  /// In en, this message translates to:
  /// **'{sector}: what is normal'**
  String faxTitle(String sector);

  /// No description provided for @faxThis.
  ///
  /// In en, this message translates to:
  /// **'This one'**
  String get faxThis;

  /// No description provided for @faxTypical.
  ///
  /// In en, this message translates to:
  /// **'Typical'**
  String get faxTypical;

  /// No description provided for @toolFax.
  ///
  /// In en, this message translates to:
  /// **'Fax'**
  String get toolFax;

  /// No description provided for @toolTerminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get toolTerminal;

  /// No description provided for @terminalOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get terminalOff;

  /// No description provided for @keySales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get keySales;

  /// No description provided for @keyProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get keyProfit;

  /// No description provided for @keyMargin.
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get keyMargin;

  /// No description provided for @keyDebt.
  ///
  /// In en, this message translates to:
  /// **'Debt'**
  String get keyDebt;

  /// No description provided for @keyReturn.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get keyReturn;

  /// No description provided for @pageSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get pageSales;

  /// No description provided for @pageSalesNote.
  ///
  /// In en, this message translates to:
  /// **'The first year is set to 100.'**
  String get pageSalesNote;

  /// No description provided for @pageProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get pageProfit;

  /// No description provided for @pageProfitNote.
  ///
  /// In en, this message translates to:
  /// **'For every 100 of first-year sales. Hollow bars are losses.'**
  String get pageProfitNote;

  /// No description provided for @pageMargin.
  ///
  /// In en, this message translates to:
  /// **'Operating margin'**
  String get pageMargin;

  /// No description provided for @pageMarginNote.
  ///
  /// In en, this message translates to:
  /// **'Kept from each sale after running costs.'**
  String get pageMarginNote;

  /// No description provided for @pageDebt.
  ///
  /// In en, this message translates to:
  /// **'Debt / equity'**
  String get pageDebt;

  /// No description provided for @pageDebtNote.
  ///
  /// In en, this message translates to:
  /// **'Above 2 is heavy, except for banks.'**
  String get pageDebtNote;

  /// No description provided for @pageReturn.
  ///
  /// In en, this message translates to:
  /// **'Return on capital'**
  String get pageReturn;

  /// No description provided for @pageReturnNote.
  ///
  /// In en, this message translates to:
  /// **'Steady above 15% is rare.'**
  String get pageReturnNote;

  /// No description provided for @yearNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get yearNow;

  /// No description provided for @yearAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} yr ago'**
  String yearAgo(int n);

  /// No description provided for @ruleBuy.
  ///
  /// In en, this message translates to:
  /// **'It will beat the index, the average of the big companies.'**
  String get ruleBuy;

  /// No description provided for @ruleSell.
  ///
  /// In en, this message translates to:
  /// **'It will do worse than the index.'**
  String get ruleSell;

  /// No description provided for @ruleCash.
  ///
  /// In en, this message translates to:
  /// **'Take interest instead. Pays when the whole market falls, costs when it rises.'**
  String get ruleCash;

  /// No description provided for @pointsNote.
  ///
  /// In en, this message translates to:
  /// **'The stamp is your points: how clearly you did better or worse than the index, from −100 to +100.'**
  String get pointsNote;

  /// No description provided for @moodLine.
  ///
  /// In en, this message translates to:
  /// **'Mood among investors in the sector: {mood}.'**
  String moodLine(String mood);

  /// No description provided for @chartTitle.
  ///
  /// In en, this message translates to:
  /// **'Where your round turned'**
  String get chartTitle;

  /// No description provided for @seeFileAgain.
  ///
  /// In en, this message translates to:
  /// **'See the file again'**
  String get seeFileAgain;

  /// No description provided for @homeOldCase.
  ///
  /// In en, this message translates to:
  /// **'A case'**
  String get homeOldCase;

  /// No description provided for @showChart.
  ///
  /// In en, this message translates to:
  /// **'Show it as a chart'**
  String get showChart;

  /// No description provided for @markLowShort.
  ///
  /// In en, this message translates to:
  /// **'low'**
  String get markLowShort;

  /// No description provided for @markHighShort.
  ///
  /// In en, this message translates to:
  /// **'high'**
  String get markHighShort;

  /// No description provided for @markLossShort.
  ///
  /// In en, this message translates to:
  /// **'loss'**
  String get markLossShort;

  /// No description provided for @closeLabel.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeLabel;

  /// No description provided for @moatMeaning.
  ///
  /// In en, this message translates to:
  /// **'You beat the Oracle without knowing a single name.'**
  String get moatMeaning;

  /// No description provided for @othersLine.
  ///
  /// In en, this message translates to:
  /// **'You beat {pct} of {players} other players.'**
  String othersLine(String pct, int players);

  /// No description provided for @dailyNoTools.
  ///
  /// In en, this message translates to:
  /// **'Everyone gets the same five files today, so your tools stay in the drawer.'**
  String get dailyNoTools;

  /// No description provided for @recordBuy.
  ///
  /// In en, this message translates to:
  /// **'Right on {right} of {total} buys.'**
  String recordBuy(int right, int total);

  /// No description provided for @recordSell.
  ///
  /// In en, this message translates to:
  /// **'Right on {right} of {total} sells.'**
  String recordSell(int right, int total);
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
