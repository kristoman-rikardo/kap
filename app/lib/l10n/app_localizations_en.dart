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
  String get revealLegendYouTotal => 'Your choices';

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
  String get sectorCoarseConsumerCyclical => 'Goods that can wait';

  @override
  String get sectorCoarseConsumerDefensive => 'Everyday goods';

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
    return 'You hold for $years years. For each file, choose one:';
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
      'What buyers pay for one dollar of yearly profit. Around 15 is ordinary. Under 8 is cheap, often because buyers expect trouble. Over 30, they expect a lot. \"neg.\" means a loss.';

  @override
  String get meaningPs =>
      'What buyers pay for one dollar of yearly sales. Around 1.5 is ordinary. Companies that keep more of each sale cost more.';

  @override
  String get meaningDebt =>
      'Debt for every dollar the owners have in the company. Above 2 is heavy and hurts when rates rise. Banks always have much. \"neg.\" means the company owes more than it owns.';

  @override
  String get meaningGross =>
      'What is left of each sale after making the product. A high number can mean the company can charge what it wants.';

  @override
  String get meaningOperating =>
      'What is left of each sale after running the whole business, before interest and tax. Above 15% is strong.';

  @override
  String get meaningNet =>
      'What is left of each sale for the owners when everything is paid.';

  @override
  String get meaningRoic =>
      'Yearly profit on the money put into the business. Above 15% year after year is what Buffett looks for. Below 7% is weak. Banks are always low here.';

  @override
  String get meaningRevenue =>
      'How fast sales grew per year over the last three years. Buying other companies counts too.';

  @override
  String get meaningEps =>
      'How fast profit per share grew per year over the last three years. A dash means there was a loss at one end.';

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
  String get outcomeBuyRight => 'It beat the index. Right to buy.';

  @override
  String get outcomeBuyWrong =>
      'It did worse than the index. Buying was wrong.';

  @override
  String get outcomeSellRight => 'It did worse than the index. Right to sell.';

  @override
  String get outcomeSellRightRose =>
      'It rose, but less than the index. Right to sell.';

  @override
  String get outcomeSellWrong => 'It beat the index. Selling was wrong.';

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

  @override
  String get room1 => 'The basement';

  @override
  String get room2 => 'The back room';

  @override
  String get room3 => 'The street office';

  @override
  String get room4 => 'The corner office';

  @override
  String get room5 => 'Omaha';

  @override
  String levelTab(int level) {
    return 'Level $level';
  }

  @override
  String starsProgress(int have, int need) {
    return '$have of $need stars';
  }

  @override
  String starsToGo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more stars and you move up.',
      one: 'One more star and you move up.',
    );
    return '$_temp0';
  }

  @override
  String get topLevel => 'The hardest cases there are.';

  @override
  String get allCasesDone => 'You have closed every case here.';

  @override
  String get careerButton => 'Take a case';

  @override
  String get catalogueTitle => 'Catalogue';

  @override
  String get owned => 'Bought';

  @override
  String needsLevel(int level) {
    return 'Level $level';
  }

  @override
  String get buyFailed => 'That did not go through. Try again.';

  @override
  String get verdictPay => 'Your pay';

  @override
  String get movedUpTitle => 'You move up';

  @override
  String get movedUpButton => 'Move in';

  @override
  String get movedUp2 =>
      'Cases are harder here. The catalogue has a fax machine that knows what is normal in a sector.';

  @override
  String get movedUp3 =>
      'The easy ones are gone. A used terminal is for sale. It shows five years of accounts instead of one.';

  @override
  String get movedUp4 =>
      'From here, good numbers are not enough. Ask what everybody else already believes.';

  @override
  String get movedUp5 =>
      'Flat fields, a low sun, and the hardest cases in the building.';

  @override
  String get itemLamp => 'Desk lamp';

  @override
  String get itemLampText => 'For the late hours.';

  @override
  String get itemPlant => 'Pot plant';

  @override
  String get itemPlantText => 'Grows slowly. Good example.';

  @override
  String get itemTextbook => 'Accounting textbook';

  @override
  String get itemTextbookText =>
      'Rings the numbers that are high or low for the sector.';

  @override
  String get itemRug => 'Persian rug';

  @override
  String get itemRugText => 'Bought at half price.';

  @override
  String get itemClock => 'Wall clock';

  @override
  String get itemClockText => 'Time is on your side.';

  @override
  String get itemFax => 'Fax machine';

  @override
  String get itemFaxText => 'Sends you what is normal for the sector.';

  @override
  String get itemBookshelf => 'Bookshelf';

  @override
  String get itemBookshelfText => 'Annual reports, read twice.';

  @override
  String get itemArmchair => 'Leather armchair';

  @override
  String get itemArmchairText => 'For sitting on your hands.';

  @override
  String get itemTerminal => 'Used terminal';

  @override
  String get itemTerminalText => 'Five years of accounts for every file.';

  @override
  String get itemPainting => 'Oil painting';

  @override
  String get itemPaintingText => 'A castle. Note the moat.';

  @override
  String get itemGlobe => 'Globe';

  @override
  String get itemGlobeText => 'Most of it is not for sale.';

  @override
  String get itemTrain => 'Model railway';

  @override
  String get itemTrainText => 'The full-size one costs 44 billion.';

  @override
  String get markHigh => 'Higher than most in the sector.';

  @override
  String get markLow => 'Lower than most in the sector.';

  @override
  String get markLoss => 'Lost money while most in the sector did not.';

  @override
  String faxTitle(String sector) {
    return '$sector: what is normal';
  }

  @override
  String get faxThis => 'This one';

  @override
  String get faxTypical => 'Typical';

  @override
  String get toolFax => 'Fax';

  @override
  String get toolTerminal => 'Terminal';

  @override
  String get terminalOff => 'Off';

  @override
  String get keySales => 'Sales';

  @override
  String get keyProfit => 'Profit';

  @override
  String get keyMargin => 'Margin';

  @override
  String get keyDebt => 'Debt';

  @override
  String get keyReturn => 'Return';

  @override
  String get pageSales => 'Sales';

  @override
  String get pageSalesNote => 'The first year is set to 100.';

  @override
  String get pageProfit => 'Net profit';

  @override
  String get pageProfitNote =>
      'For every 100 of first-year sales. Hollow bars are losses.';

  @override
  String get pageMargin => 'Operating margin';

  @override
  String get pageMarginNote => 'Kept from each sale after running costs.';

  @override
  String get pageDebt => 'Debt / equity';

  @override
  String get pageDebtNote => 'Above 2 is heavy, except for banks.';

  @override
  String get pageReturn => 'Return on capital';

  @override
  String get pageReturnNote => 'Steady above 15% is rare.';

  @override
  String get yearNow => 'now';

  @override
  String yearAgo(int n) {
    return '$n yr ago';
  }

  @override
  String get ruleBuy =>
      'It will beat the index, the average of the big companies.';

  @override
  String get ruleSell => 'It will do worse than the index.';

  @override
  String get ruleCash =>
      'Take interest instead. Pays when the whole market falls, costs when it rises.';

  @override
  String get pointsNote =>
      'The stamp is your points: how clearly you did better or worse than the index, from −100 to +100.';

  @override
  String moodLine(String mood) {
    return 'Mood among investors in the sector: $mood.';
  }

  @override
  String get chartTitle => 'Where your round turned';

  @override
  String get seeFileAgain => 'See the file again';

  @override
  String get homeOldCase => 'A case';

  @override
  String get showChart => 'Show it as a chart';

  @override
  String get markLowShort => 'low';

  @override
  String get markHighShort => 'high';

  @override
  String get markLossShort => 'loss';

  @override
  String get closeLabel => 'Close';

  @override
  String get moatMeaning =>
      'You beat the Oracle without knowing a single name.';

  @override
  String othersLine(String pct, int players) {
    return 'You beat $pct of $players other players.';
  }

  @override
  String get dailyNoTools =>
      'Everyone gets the same five files today, so your tools stay in the drawer.';

  @override
  String recordBuy(int right, int total) {
    return 'Right on $right of $total buys.';
  }

  @override
  String recordSell(int right, int total) {
    return 'Right on $right of $total sells.';
  }
}
