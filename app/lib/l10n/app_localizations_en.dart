// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'M.O.A.T.';

  @override
  String get languageMenuTooltip => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageNorwegian => 'Norsk (bokmål)';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorRetryButton => 'Try again';

  @override
  String get errorNoDaily => 'No round is live right now. Check back soon.';

  @override
  String get errorDailyAlreadyPlayed => 'You already played today\'s round.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorNetwork =>
      'Could not reach the server. Check your connection and try again.';

  @override
  String get choiceLong => 'Long';

  @override
  String get choiceShort => 'Underweight';

  @override
  String get choiceCash => 'Cash';

  @override
  String get homeStreakLabel => 'streak';

  @override
  String get homeRoundsPlayedLabel => 'rounds played';

  @override
  String get homeTodayLabel => 'today';

  @override
  String get homeDailyRoundTitle => 'Daily round';

  @override
  String homePlayedTodayMessage(String score) {
    return 'Played today: $score points. New round tomorrow.';
  }

  @override
  String get homeNotPlayedMessage =>
      'Five anonymized companies. Go long if you think one beats the index, underweight if you think it lags, or hold cash.';

  @override
  String get homeSeeResultButton => 'See the result';

  @override
  String get homePlayButton => 'Play today\'s round';

  @override
  String get homeRecentRoundsTitle => 'Recent rounds';

  @override
  String homeRoundNumber(int id) {
    return 'round #$id';
  }

  @override
  String homeHitRate(String pct) {
    return 'hit rate $pct';
  }

  @override
  String homeScorePointsShort(String score) {
    return '$score pts';
  }

  @override
  String dailyCardCounter(int current, int total) {
    return 'Card $current of $total';
  }

  @override
  String get dailyIntroMarketLabel => 'Market';

  @override
  String get dailyShortButton => 'Underweight';

  @override
  String get dailyCashButton => 'Cash';

  @override
  String get dailyLongButton => 'Long';

  @override
  String get dailyEmptyTitle => 'No round today';

  @override
  String get dailyAlreadyPlayedTitle => 'You\'ve played today\'s round';

  @override
  String get dailyAlreadyPlayedMessage =>
      'Your result is saved. New round tomorrow.';

  @override
  String get dailyCheckAgainButton => 'Check again';

  @override
  String get revealChartTitle => 'You vs. the index';

  @override
  String get revealAlphaCaption => 'average alpha across your picks';

  @override
  String revealChartYearLabel(int year) {
    return 'yr $year';
  }

  @override
  String revealLegendYouTotal(String pct) {
    return 'You $pct total';
  }

  @override
  String revealLegendIndexTotal(String pct) {
    return 'Index $pct total';
  }

  @override
  String revealScorePoints(String score) {
    return '$score points';
  }

  @override
  String revealPerfectRoundBonus(String bonus) {
    return 'perfect round +$bonus';
  }

  @override
  String revealCardLabel(int number) {
    return 'Card $number';
  }

  @override
  String revealItWas(String name, String ticker) {
    return 'It was $name ($ticker)';
  }

  @override
  String revealYouPicked(String choice) {
    return 'You picked $choice';
  }

  @override
  String revealBestCall(String choice) {
    return 'Best call: $choice';
  }

  @override
  String get revealCashAlsoFine => 'cash was fine here too';

  @override
  String get revealEventAcquired => 'Acquired';

  @override
  String get revealEventDelisted => 'Delisted';

  @override
  String revealPerYear(String pct) {
    return '$pct/yr';
  }

  @override
  String revealStockLine(String returnPct, String alphaPct) {
    return 'Stock: $returnPct/yr · alpha $alphaPct/yr';
  }

  @override
  String get revealCashAvoidedLoss => '✓ Avoided a loss';

  @override
  String get revealCashMissedGain => 'Missed a gain';

  @override
  String get revealLevelsTitle => 'Levels to beat';

  @override
  String get revealStarsCaption =>
      'Beat the index for one star, the Oracle for two, and the lucky one for three.';

  @override
  String get revealTargetIndex => 'The index';

  @override
  String get revealTargetOracle => 'The Oracle';

  @override
  String get revealPersonaKidProdigy => 'A 12-year-old prodigy';

  @override
  String get revealPersonaMonkeyTerminal => 'A monkey with a trading terminal';

  @override
  String get revealPersonaDayTrader => 'A day trader on a hot streak';

  @override
  String get revealPersonaRedditor => 'A redditor who went all in';

  @override
  String get revealPersonaGeneric => 'Someone who got lucky';

  @override
  String get revealPlayAgainButton => 'Play again';

  @override
  String get revealBackButton => 'Back';

  @override
  String revealFooterNote(String score) {
    return 'Getting every card right would have earned $score points. The ideal portfolio is hindsight: cash can be a good call before the answer is known, even when it costs you against the index later.';
  }

  @override
  String get cardSectionFundamentals => 'Fundamentals';

  @override
  String get cardSectionSituation => 'Situation';

  @override
  String get capMega => 'Mega cap';

  @override
  String get capLarge => 'Large cap';

  @override
  String get capMid => 'Mid cap';

  @override
  String get capSmall => 'Small cap';

  @override
  String get macroCellRatesLabel => 'Rates';

  @override
  String get macroCellInflationLabel => 'Inflation';

  @override
  String get macroCellGdpLabel => 'GDP';

  @override
  String get macroCellSectorLabel => 'Sector';

  @override
  String macroRateCellValue(String level, String direction) {
    return '$level, $direction';
  }

  @override
  String macroChipRate(String level) {
    return '$level rate';
  }

  @override
  String get metricPe => 'P/E';

  @override
  String get metricPs => 'P/S';

  @override
  String get metricDebtEquity => 'Debt/equity';

  @override
  String get metricGrossMargin => 'Gross margin';

  @override
  String get metricOperatingMargin => 'Operating margin';

  @override
  String get metricNetMargin => 'Net margin';

  @override
  String get metricRoic => 'ROIC';

  @override
  String get metricRevenueGrowth => 'Revenue growth';

  @override
  String get metricEpsGrowth => 'EPS growth';

  @override
  String get metricPeNegative => 'neg.';

  @override
  String get dashPlaceholder => '–';

  @override
  String get macroRateLevelLow => 'low';

  @override
  String get macroRateLevelNeutral => 'neutral';

  @override
  String get macroRateLevelHigh => 'high';

  @override
  String get macroRateDirectionRising => 'rising';

  @override
  String get macroRateDirectionFlat => 'flat';

  @override
  String get macroRateDirectionFalling => 'falling';

  @override
  String get macroInflationBandLow => 'low';

  @override
  String get macroInflationBandModerate => 'moderate';

  @override
  String get macroInflationBandElevated => 'elevated';

  @override
  String get macroInflationBandHigh => 'high';

  @override
  String get macroGdpBandContraction => 'contraction';

  @override
  String get macroGdpBandWeak => 'weak';

  @override
  String get macroGdpBandHealthy => 'healthy';

  @override
  String get macroGdpBandStrong => 'strong';

  @override
  String get macroBandUnknown => 'unknown';

  @override
  String get sectorSentimentPessimistic => 'pessimistic';

  @override
  String get sectorSentimentCautious => 'cautious';

  @override
  String get sectorSentimentNeutral => 'neutral';

  @override
  String get sectorSentimentOptimistic => 'optimistic';

  @override
  String get sectorSentimentEuphoric => 'euphoric';

  @override
  String get sectorCoarseMaterials => 'Materials';

  @override
  String get sectorCoarseCommunication => 'Communication';

  @override
  String get sectorCoarseConsumerCyclical => 'Consumer cyclical';

  @override
  String get sectorCoarseConsumerDefensive => 'Consumer defensive';

  @override
  String get sectorCoarseEnergy => 'Energy';

  @override
  String get sectorCoarseFinancials => 'Financials';

  @override
  String get sectorCoarseHealthcare => 'Healthcare';

  @override
  String get sectorCoarseIndustrials => 'Industrials';

  @override
  String get sectorCoarseRealEstate => 'Real estate';

  @override
  String get sectorCoarseTechnology => 'Technology';

  @override
  String get sectorCoarseTechSemiconductors => 'Semiconductors';

  @override
  String get sectorCoarseTechSoftware => 'Software';

  @override
  String get sectorCoarseTechServices => 'Tech services';

  @override
  String get sectorCoarseTechHardware => 'Tech hardware';

  @override
  String get sectorCoarseUtilities => 'Utilities';

  @override
  String get sectorCoarseTechOther => 'Technology – other';

  @override
  String get sectorCoarseOther => 'Other';
}
