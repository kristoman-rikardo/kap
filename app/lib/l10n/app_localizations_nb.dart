// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Norwegian Bokmål (`nb`).
class AppLocalizationsNb extends AppLocalizations {
  AppLocalizationsNb([String locale = 'nb']) : super(locale);

  @override
  String get appTitle => 'M.O.A.T.';

  @override
  String get languageMenuTooltip => 'Språk';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageNorwegian => 'Norsk (bokmål)';

  @override
  String get errorTitle => 'Noe gikk galt';

  @override
  String get errorRetryButton => 'Prøv igjen';

  @override
  String get errorNoDaily =>
      'Ingen aktiv runde akkurat nå. Kom tilbake litt senere.';

  @override
  String get errorDailyAlreadyPlayed => 'Du har allerede spilt dagens runde.';

  @override
  String get errorGeneric => 'Noe gikk galt. Prøv igjen.';

  @override
  String get errorNetwork =>
      'Fikk ikke kontakt med serveren. Sjekk tilkoblingen og prøv igjen.';

  @override
  String get choiceLong => 'Long';

  @override
  String get choiceShort => 'Undervekt';

  @override
  String get choiceCash => 'Kontanter';

  @override
  String get homeStreakLabel => 'streak';

  @override
  String get homeRoundsPlayedLabel => 'runder spilt';

  @override
  String get homeTodayLabel => 'i dag';

  @override
  String get homeDailyRoundTitle => 'Dagens runde';

  @override
  String homePlayedTodayMessage(String score) {
    return 'Spilt i dag: $score poeng. Ny runde i morgen.';
  }

  @override
  String get homeNotPlayedMessage =>
      'Fem anonymiserte selskaper. Velg long hvis du tror selskapet slår indeksen, undervekt hvis det henger etter, eller kontanter.';

  @override
  String get homeSeeResultButton => 'Se resultatet';

  @override
  String get homePlayButton => 'Spill dagens runde';

  @override
  String get homeRecentRoundsTitle => 'Siste runder';

  @override
  String homeRoundNumber(int id) {
    return 'runde #$id';
  }

  @override
  String homeHitRate(String pct) {
    return 'treff $pct';
  }

  @override
  String homeScorePointsShort(String score) {
    return '$score p';
  }

  @override
  String dailyCardCounter(int current, int total) {
    return 'Kort $current av $total';
  }

  @override
  String get dailyIntroMarketLabel => 'Marked';

  @override
  String get dailyShortButton => 'Undervekt';

  @override
  String get dailyCashButton => 'Kontanter';

  @override
  String get dailyLongButton => 'Long';

  @override
  String get dailyEmptyTitle => 'Ingen runde i dag';

  @override
  String get dailyAlreadyPlayedTitle => 'Du har spilt dagens runde';

  @override
  String get dailyAlreadyPlayedMessage =>
      'Resultatet er lagret. Ny runde i morgen.';

  @override
  String get dailyCheckAgainButton => 'Sjekk igjen';

  @override
  String get revealChartTitle => 'Deg mot indeksen';

  @override
  String get revealAlphaCaption => 'gjennomsnittlig alpha på valgene dine';

  @override
  String revealChartYearLabel(int year) {
    return 'år $year';
  }

  @override
  String revealLegendYouTotal(String pct) {
    return 'Du $pct totalt';
  }

  @override
  String revealLegendIndexTotal(String pct) {
    return 'Indeks $pct totalt';
  }

  @override
  String revealScorePoints(String score) {
    return '$score poeng';
  }

  @override
  String revealPerfectRoundBonus(String bonus) {
    return 'perfekt runde +$bonus';
  }

  @override
  String revealCardLabel(int number) {
    return 'Kort $number';
  }

  @override
  String revealItWas(String name, String ticker) {
    return 'Det var $name ($ticker)';
  }

  @override
  String revealYouPicked(String choice) {
    return 'Du valgte $choice';
  }

  @override
  String revealBestCall(String choice) {
    return 'Fasit: $choice';
  }

  @override
  String get revealCashAlsoFine => 'kontanter var også et greit valg her';

  @override
  String get revealEventAcquired => 'Oppkjøpt';

  @override
  String get revealEventDelisted => 'Avnotert';

  @override
  String revealPerYear(String pct) {
    return '$pct/år';
  }

  @override
  String revealStockLine(String returnPct, String alphaPct) {
    return 'Aksjen: $returnPct/år · alpha $alphaPct/år';
  }

  @override
  String get revealCashAvoidedLoss => '✓ Unngikk et tap';

  @override
  String get revealCashMissedGain => 'Gikk glipp av en oppgang';

  @override
  String get revealLevelsTitle => 'Nivåer å slå';

  @override
  String get revealStarsCaption =>
      'Slå indeksen for én stjerne, Orakelet for to, og den heldige for tre.';

  @override
  String get revealTargetIndex => 'Indeksen';

  @override
  String get revealTargetOracle => 'Orakelet';

  @override
  String get revealPersonaKidProdigy => 'Et 12 år gammelt vidunderbarn';

  @override
  String get revealPersonaMonkeyTerminal => 'En ape med handelsterminal';

  @override
  String get revealPersonaDayTrader => 'En daytrader på en heldig dag';

  @override
  String get revealPersonaRedditor => 'En redditor som satset alt';

  @override
  String get revealPersonaGeneric => 'En som hadde flaks';

  @override
  String get revealPlayAgainButton => 'Spill igjen';

  @override
  String get revealBackButton => 'Tilbake';

  @override
  String revealFooterNote(String score) {
    return 'Fasit på alle kort hadde gitt $score poeng. Fasiten er etterpåklokskap: kontanter kan være et godt valg før svaret er kjent, selv når det koster mot indeksen i etterkant.';
  }

  @override
  String get cardSectionFundamentals => 'Nøkkeltall';

  @override
  String get cardSectionSituation => 'Situasjon';

  @override
  String get capMega => 'Mega cap';

  @override
  String get capLarge => 'Large cap';

  @override
  String get capMid => 'Mid cap';

  @override
  String get capSmall => 'Small cap';

  @override
  String get macroCellRatesLabel => 'Renter';

  @override
  String get macroCellInflationLabel => 'Inflasjon';

  @override
  String get macroCellGdpLabel => 'BNP';

  @override
  String get macroCellSectorLabel => 'Sektor';

  @override
  String macroRateCellValue(String level, String direction) {
    return '$level, $direction';
  }

  @override
  String macroChipRate(String level) {
    return '$level rente';
  }

  @override
  String get metricPe => 'P/E';

  @override
  String get metricPs => 'P/S';

  @override
  String get metricDebtEquity => 'Gjeld/EK';

  @override
  String get metricGrossMargin => 'Bruttomargin';

  @override
  String get metricOperatingMargin => 'Driftsmargin';

  @override
  String get metricNetMargin => 'Nettomargin';

  @override
  String get metricRoic => 'ROIC';

  @override
  String get metricRevenueGrowth => 'Omsetningsvekst';

  @override
  String get metricEpsGrowth => 'EPS-vekst';

  @override
  String get metricPeNegative => 'neg.';

  @override
  String get dashPlaceholder => '–';

  @override
  String get macroRateLevelLow => 'lav';

  @override
  String get macroRateLevelNeutral => 'nøytral';

  @override
  String get macroRateLevelHigh => 'høy';

  @override
  String get macroRateDirectionRising => 'stigende';

  @override
  String get macroRateDirectionFlat => 'flat';

  @override
  String get macroRateDirectionFalling => 'fallende';

  @override
  String get macroInflationBandLow => 'lav';

  @override
  String get macroInflationBandModerate => 'moderat';

  @override
  String get macroInflationBandElevated => 'forhøyet';

  @override
  String get macroInflationBandHigh => 'høy';

  @override
  String get macroGdpBandContraction => 'kontraksjon';

  @override
  String get macroGdpBandWeak => 'svak';

  @override
  String get macroGdpBandHealthy => 'sunn';

  @override
  String get macroGdpBandStrong => 'sterk';

  @override
  String get macroBandUnknown => 'ukjent';

  @override
  String get sectorSentimentPessimistic => 'pessimistisk';

  @override
  String get sectorSentimentCautious => 'avventende';

  @override
  String get sectorSentimentNeutral => 'nøytral';

  @override
  String get sectorSentimentOptimistic => 'optimistisk';

  @override
  String get sectorSentimentEuphoric => 'euforisk';

  @override
  String get sectorCoarseMaterials => 'Materialer';

  @override
  String get sectorCoarseCommunication => 'Kommunikasjon';

  @override
  String get sectorCoarseConsumerCyclical => 'Forbruk, syklisk';

  @override
  String get sectorCoarseConsumerDefensive => 'Forbruk, defensivt';

  @override
  String get sectorCoarseEnergy => 'Energi';

  @override
  String get sectorCoarseFinancials => 'Finans';

  @override
  String get sectorCoarseHealthcare => 'Helse';

  @override
  String get sectorCoarseIndustrials => 'Industri';

  @override
  String get sectorCoarseRealEstate => 'Eiendom';

  @override
  String get sectorCoarseTechnology => 'Teknologi';

  @override
  String get sectorCoarseTechSemiconductors => 'Teknologi, halvledere';

  @override
  String get sectorCoarseTechSoftware => 'Teknologi, programvare';

  @override
  String get sectorCoarseTechServices => 'Teknologi, tjenester';

  @override
  String get sectorCoarseTechHardware => 'Teknologi, maskinvare';

  @override
  String get sectorCoarseUtilities => 'Kraft og forsyning';

  @override
  String get sectorCoarseTechOther => 'Teknologi – annet';

  @override
  String get sectorCoarseOther => 'Annet';
}
