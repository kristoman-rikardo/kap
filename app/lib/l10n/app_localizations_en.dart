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
  String get errorTitle => 'Something went wrong';

  @override
  String get errorRetryButton => 'Try again';

  @override
  String get errorNoDaily => 'There is no case today. Check back soon.';

  @override
  String get errorDailyAlreadyPlayed => 'You already played today\'s case.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorNetwork =>
      'Could not reach the server. Check your connection and try again.';

  @override
  String get choiceLong => 'Buy';

  @override
  String get choiceShort => 'Sell';

  @override
  String get choiceCash => 'Cash';

  @override
  String get homeStreakLabel => 'streak';

  @override
  String get homeTodayLabel => 'Today';

  @override
  String get homeDailyRoundTitle => 'Daily case';

  @override
  String homePlayedTodayMessage(String score) {
    return 'You scored $score today. New case tomorrow.';
  }

  @override
  String get homeNotPlayedMessage =>
      'Five real companies, names blacked out. Which ones beat the market?';

  @override
  String get homeSeeResultButton => 'See the verdict';

  @override
  String get homePlayButton => 'Open the case';

  @override
  String get homeRecentRoundsTitle => 'Logbook';

  @override
  String homeRoundNumber(int id) {
    return 'Case $id';
  }

  @override
  String homeScorePointsShort(String score) {
    return '$score pts';
  }

  @override
  String get dailyEmptyTitle => 'No case today';

  @override
  String get dailyAlreadyPlayedTitle => 'You\'ve played today\'s case';

  @override
  String get dailyAlreadyPlayedMessage =>
      'Your result is saved. New case tomorrow.';

  @override
  String get dailyCheckAgainButton => 'Check again';

  @override
  String revealLegendYouTotal(String pct) {
    return 'You $pct';
  }

  @override
  String revealLegendIndexTotal(String pct) {
    return 'Index $pct';
  }

  @override
  String revealPerfectRoundBonus(String bonus) {
    return 'perfect round +$bonus';
  }

  @override
  String get revealEventAcquired => 'Bought by another company along the way.';

  @override
  String get revealEventDelisted => 'Went off the exchange along the way.';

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
  String get capMega => 'Very large company';

  @override
  String get capLarge => 'Large company';

  @override
  String get capMid => 'Mid-size company';

  @override
  String get capSmall => 'Small company';

  @override
  String get metricPe => 'P/E';

  @override
  String get metricPs => 'P/S';

  @override
  String get metricDebtEquity => 'Debt / equity';

  @override
  String get metricGrossMargin => 'Gross margin';

  @override
  String get metricOperatingMargin => 'Oper. margin';

  @override
  String get metricNetMargin => 'Net margin';

  @override
  String get metricRoic => 'Return on capital';

  @override
  String get metricRevenueGrowth => 'Sales growth';

  @override
  String get metricEpsGrowth => 'Profit growth';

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

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count day streak',
      one: '1 day streak',
    );
    return '$_temp0';
  }

  @override
  String get soundOn => 'Turn sound on';

  @override
  String get soundOff => 'Turn sound off';

  @override
  String get waiting => 'One moment …';

  @override
  String get leaveDesk => 'Leave';

  @override
  String get undoButton => 'Take back the last stamp';

  @override
  String get memoTitle => 'The market right now';

  @override
  String memoHold(int years) {
    return 'You hold every choice for $years years. Buy the ones that will beat the market index. Sell the ones that will trail it.';
  }

  @override
  String get memoOpenButton => 'Open the files';

  @override
  String caseNumber(int current, int total) {
    return 'File $current of $total';
  }

  @override
  String get caseNameHidden => 'Name blacked out';

  @override
  String get groupPrice => 'Price and debt';

  @override
  String get groupProfit => 'Margins';

  @override
  String get groupGrowth => 'Returns and growth';

  @override
  String get meaningHint => 'Shows what the number means';

  @override
  String get meaningPe =>
      'What buyers pay for one dollar of yearly profit. Around 15 is ordinary. Over 30, people expect a lot. \"neg.\" means the company lost money.';

  @override
  String get meaningPs =>
      'What buyers pay for one dollar of yearly sales. Fair for a business with fat margins to cost more here.';

  @override
  String get meaningDebt =>
      'Debt for every dollar the owners have in the company. Above 2 is heavy, and hurts when rates rise. Below zero means more debt than assets.';

  @override
  String get meaningGross =>
      'What is left of each sale after making the product. High usually means customers have few alternatives.';

  @override
  String get meaningOperating =>
      'What is left of each sale after running the whole business, before interest and tax. Above 15% is strong.';

  @override
  String get meaningNet =>
      'What is left of each sale for the owners when everything is paid.';

  @override
  String get meaningRoic =>
      'Yearly profit on the money put into the business. Above 15% is what Buffett looks for. Below 7% barely pays for itself.';

  @override
  String get meaningRevenue =>
      'How fast sales grew per year over the last three years. Buying other companies counts too.';

  @override
  String get meaningEps =>
      'How fast profit per share grew per year over the last three years. A dash means there was a loss at one end.';

  @override
  String climateLine(
    String level,
    String direction,
    String inflation,
    String gdp,
    String mood,
  ) {
    return 'Rates $level and $direction. Inflation $inflation. Economy $gdp. Mood in the sector: $mood.';
  }

  @override
  String get revealSkip => 'Skip to the verdict';

  @override
  String get revealYearsTo => 'to';

  @override
  String get revealStockRow => 'The stock';

  @override
  String get revealIndexRow => 'The index';

  @override
  String get revealNextButton => 'Next file';

  @override
  String get revealVerdictButton => 'See the verdict';

  @override
  String get outcomeBuyRight => 'It beat the index. Good buy.';

  @override
  String get outcomeBuyWrong => 'It trailed the index. A bad buy.';

  @override
  String get outcomeSellRight => 'It lost to the index. Right to sell.';

  @override
  String get outcomeSellRightRose =>
      'It rose, but less than the index. Right to sell.';

  @override
  String get outcomeSellWrong => 'It beat the index. Sold too soon.';

  @override
  String get outcomeCashGood => 'Cash beat the index this time.';

  @override
  String get outcomeCashSaved =>
      'You dodged a loss, but the index did better than cash.';

  @override
  String get outcomeCashMissed => 'The index did better than cash.';

  @override
  String get verdictTitle => 'The verdict';

  @override
  String get standingsYou => 'You';

  @override
  String get moatAchieved => 'M.O.A.T. achieved';

  @override
  String starsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars',
      one: '1 star',
    );
    return '$_temp0';
  }

  @override
  String companyLine(String choice, String pct) {
    return '$choice. The stock went $pct.';
  }

  @override
  String get verdictDone => 'Back to the desk';

  @override
  String get disclaimer => 'Real history, play money. Not investment advice.';

  @override
  String get numberHint => 'Tap a number to see what it means.';

  @override
  String get shareButton => 'Share the result';

  @override
  String get shareCopied => 'Copied';

  @override
  String get letterTitle => 'Your first day';

  @override
  String get letterBody1 =>
      'Real companies land on this desk with their numbers, their story and one thing missing:';

  @override
  String get letterCompany => 'Name:';

  @override
  String get letterBody2 =>
      'Without the name there is no hype to follow. There is only the business. Decide, stamp the file, and see what really happened.';

  @override
  String get letterButton => 'Sit down';
}
