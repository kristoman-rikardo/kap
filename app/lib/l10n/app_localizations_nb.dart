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
  String get errorTitle => 'Noe gikk galt';

  @override
  String get errorRetryButton => 'Prøv igjen';

  @override
  String get errorNoDaily =>
      'Det er ingen case i dag. Kom tilbake litt senere.';

  @override
  String get errorDailyAlreadyPlayed => 'Du har allerede spilt dagens case.';

  @override
  String get errorGeneric => 'Noe gikk galt. Prøv igjen.';

  @override
  String get errorNetwork =>
      'Fikk ikke kontakt med serveren. Sjekk tilkoblingen og prøv igjen.';

  @override
  String get choiceLong => 'Kjøp';

  @override
  String get choiceShort => 'Selg';

  @override
  String get choiceCash => 'Kontant';

  @override
  String get homeStreakLabel => 'på rad';

  @override
  String get homeTodayLabel => 'I dag';

  @override
  String get homeDailyRoundTitle => 'Dagens case';

  @override
  String homePlayedTodayMessage(String score) {
    return 'Du fikk $score poeng i dag. Ny case i morgen.';
  }

  @override
  String get homeNotPlayedMessage =>
      'Fem ekte selskaper med sladdet navn. Hvilke slår markedet?';

  @override
  String get homeSeeResultButton => 'Se dommen';

  @override
  String get homePlayButton => 'Åpne casen';

  @override
  String get homeRecentRoundsTitle => 'Loggbok';

  @override
  String homeScorePointsShort(String score) {
    return '$score p';
  }

  @override
  String get dailyEmptyTitle => 'Ingen case i dag';

  @override
  String get dailyAlreadyPlayedTitle => 'Du har spilt dagens case';

  @override
  String get dailyAlreadyPlayedMessage =>
      'Resultatet er lagret. Ny case i morgen.';

  @override
  String get dailyCheckAgainButton => 'Sjekk igjen';

  @override
  String get revealLegendYouTotal => 'Valgene dine';

  @override
  String revealPerfectRoundBonus(String bonus) {
    return 'perfekt runde +$bonus';
  }

  @override
  String get revealEventAcquired => 'Kjøpt opp av et annet selskap underveis.';

  @override
  String get revealEventDelisted => 'Forsvant fra børsen underveis.';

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
  String get capMega => 'Svært stort selskap';

  @override
  String get capLarge => 'Stort selskap';

  @override
  String get capMid => 'Mellomstort selskap';

  @override
  String get capSmall => 'Lite selskap';

  @override
  String get metricPe => 'P/E';

  @override
  String get metricPs => 'P/S';

  @override
  String get metricDebtEquity => 'Gjeld / EK';

  @override
  String get metricGrossMargin => 'Bruttomargin';

  @override
  String get metricOperatingMargin => 'Driftsmargin';

  @override
  String get metricNetMargin => 'Nettomargin';

  @override
  String get metricRoic => 'Kapitalavkastning';

  @override
  String get metricRevenueGrowth => 'Salgsvekst';

  @override
  String get metricEpsGrowth => 'Overskuddsvekst';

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
  String get sectorCoarseConsumerCyclical => 'Varer som kan vente';

  @override
  String get sectorCoarseConsumerDefensive => 'Dagligvarer';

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

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dager på rad',
      one: '1 dag på rad',
    );
    return '$_temp0';
  }

  @override
  String get soundOn => 'Slå på lyd';

  @override
  String get soundOff => 'Slå av lyd';

  @override
  String get waiting => 'Et øyeblikk …';

  @override
  String get leaveDesk => 'Gå ut';

  @override
  String get undoButton => 'Angre siste stempel';

  @override
  String get memoTitle => 'Markedet akkurat nå';

  @override
  String memoHold(int years) {
    return 'Du sitter med valgene i $years år. Velg ett for hver mappe:';
  }

  @override
  String get memoOpenButton => 'Åpne mappene';

  @override
  String caseNumber(int current, int total) {
    return 'Mappe $current av $total';
  }

  @override
  String get caseNameHidden => 'Navnet er sladdet';

  @override
  String get groupPrice => 'Pris og gjeld';

  @override
  String get groupProfit => 'Marginer';

  @override
  String get groupGrowth => 'Avkastning og vekst';

  @override
  String get meaningHint => 'Viser hva tallet betyr';

  @override
  String get meaningPe =>
      'Hva kjøperne betaler for én krone i årlig overskudd. Rundt 15 er vanlig. Under 8 er billig, ofte fordi kjøperne venter trøbbel. Over 30 venter de seg mye. «neg.» betyr tap.';

  @override
  String get meaningPs =>
      'Hva kjøperne betaler for én krone i årlig salg. Rundt 1,5 er vanlig. Selskaper som sitter igjen med mer av hvert salg, koster mer.';

  @override
  String get meaningDebt =>
      'Gjeld per krone eierne har i selskapet. Over 2 er mye og svir når renta stiger. Banker har alltid mye. «neg.» betyr at selskapet skylder mer enn det eier.';

  @override
  String get meaningGross =>
      'Det som er igjen av hvert salg når varen er laget. Et høyt tall kan bety at selskapet kan ta seg godt betalt.';

  @override
  String get meaningOperating =>
      'Det som er igjen av hvert salg når hele driften er betalt, før renter og skatt. Over 15 % er sterkt.';

  @override
  String get meaningNet =>
      'Det som er igjen av hvert salg til eierne når alt er betalt.';

  @override
  String get meaningRoic =>
      'Årlig overskudd på pengene som er satt inn i driften. Over 15 % år etter år er det Buffett ser etter. Under 7 % er svakt. Banker ligger alltid lavt her.';

  @override
  String get meaningRevenue =>
      'Hvor fort salget vokste per år de siste tre årene. Oppkjøp teller også med.';

  @override
  String get meaningEps =>
      'Hvor fort overskuddet per aksje vokste per år de siste tre årene. En strek betyr at det var tap i starten eller slutten.';

  @override
  String get revealSkip => 'Hopp til dommen';

  @override
  String get revealYearsTo => 'til';

  @override
  String get revealStockRow => 'Aksjen';

  @override
  String get revealIndexRow => 'Indeksen';

  @override
  String get revealNextButton => 'Neste mappe';

  @override
  String get revealVerdictButton => 'Se dommen';

  @override
  String get outcomeBuyRight => 'Den slo indeksen. Riktig å kjøpe.';

  @override
  String get outcomeBuyWrong =>
      'Den gjorde det dårligere enn indeksen. Feil å kjøpe.';

  @override
  String get outcomeSellRight =>
      'Den gjorde det dårligere enn indeksen. Riktig å selge.';

  @override
  String get outcomeSellRightRose =>
      'Den steg, men mindre enn indeksen. Riktig å selge.';

  @override
  String get outcomeSellWrong => 'Den slo indeksen. Feil å selge.';

  @override
  String get outcomeCashGood => 'Kontanter slo indeksen denne gangen.';

  @override
  String get outcomeCashSaved =>
      'Du slapp unna et tap, men indeksen gjorde det bedre enn kontanter.';

  @override
  String get outcomeCashMissed => 'Indeksen gjorde det bedre enn kontanter.';

  @override
  String get verdictTitle => 'Dommen';

  @override
  String get standingsYou => 'Du';

  @override
  String get moatAchieved => 'M.O.A.T. oppnådd';

  @override
  String starsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stjerner',
      one: '1 stjerne',
    );
    return '$_temp0';
  }

  @override
  String companyLine(String choice, String pct) {
    return '$choice. Aksjen gikk $pct.';
  }

  @override
  String get verdictDone => 'Tilbake til pulten';

  @override
  String get disclaimer => 'Ekte historie, lekepenger. Ikke investeringsråd.';

  @override
  String get numberHint => 'Trykk på et tall for å se hva det betyr.';

  @override
  String get shareButton => 'Del resultatet';

  @override
  String get shareCopied => 'Kopiert';

  @override
  String get letterTitle => 'Din første dag';

  @override
  String get letterBody1 =>
      'På denne pulten lander ekte selskaper med tall, historie og én ting som mangler:';

  @override
  String get letterCompany => 'Navn:';

  @override
  String get letterBody2 =>
      'Uten navnet er det ingen hype å følge. Bare selve selskapet. Bestem deg, stemple mappa, og se hva som faktisk skjedde.';

  @override
  String get letterButton => 'Sett deg';

  @override
  String get room1 => 'Kjelleren';

  @override
  String get room2 => 'Bakrommet';

  @override
  String get room3 => 'Kontoret mot gata';

  @override
  String get room4 => 'Hjørnekontoret';

  @override
  String get room5 => 'Omaha';

  @override
  String levelTab(int level) {
    return 'Nivå $level';
  }

  @override
  String starsProgress(int have, int need) {
    return '$have av $need stjerner';
  }

  @override
  String starsToGo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stjerner til, så rykker du opp.',
      one: 'Én stjerne til, så rykker du opp.',
    );
    return '$_temp0';
  }

  @override
  String get topLevel => 'De vanskeligste sakene som finnes.';

  @override
  String get allCasesDone => 'Du har løst alle sakene her.';

  @override
  String get careerButton => 'Ta en case';

  @override
  String get catalogueTitle => 'Katalog';

  @override
  String get owned => 'Kjøpt';

  @override
  String needsLevel(int level) {
    return 'Nivå $level';
  }

  @override
  String get buyFailed => 'Det gikk ikke. Prøv igjen.';

  @override
  String get verdictPay => 'Lønna di';

  @override
  String get movedUpTitle => 'Du rykker opp';

  @override
  String get movedUpButton => 'Flytt inn';

  @override
  String get movedUp2 =>
      'Sakene er vanskeligere her. I katalogen finnes en faks som vet hva som er vanlig i en sektor.';

  @override
  String get movedUp3 =>
      'De lette sakene er borte. En brukt terminal er til salgs. Den viser fem år med regnskap i stedet for ett.';

  @override
  String get movedUp4 =>
      'Herfra holder det ikke med gode tall. Spør hva alle andre allerede tror.';

  @override
  String get movedUp5 =>
      'Flate jorder, lav sol og de vanskeligste sakene i huset.';

  @override
  String get itemLamp => 'Skrivebordslampe';

  @override
  String get itemLampText => 'Til de sene timene.';

  @override
  String get itemPlant => 'Potteplante';

  @override
  String get itemPlantText => 'Vokser sakte. Et godt forbilde.';

  @override
  String get itemTextbook => 'Lærebok i regnskap';

  @override
  String get itemTextbookText =>
      'Ringer rundt tallene som er høye eller lave for sektoren.';

  @override
  String get itemRug => 'Persisk teppe';

  @override
  String get itemRugText => 'Kjøpt til halv pris.';

  @override
  String get itemClock => 'Veggklokke';

  @override
  String get itemClockText => 'Tiden er på din side.';

  @override
  String get itemFax => 'Faks';

  @override
  String get itemFaxText => 'Sender deg det som er vanlig i sektoren.';

  @override
  String get itemBookshelf => 'Bokhylle';

  @override
  String get itemBookshelfText => 'Årsrapporter, lest to ganger.';

  @override
  String get itemArmchair => 'Skinnstol';

  @override
  String get itemArmchairText => 'Til å sitte stille i.';

  @override
  String get itemTerminal => 'Brukt terminal';

  @override
  String get itemTerminalText => 'Fem år med regnskap til hver mappe.';

  @override
  String get itemPainting => 'Oljemaleri';

  @override
  String get itemPaintingText => 'Et slott. Legg merke til vollgraven.';

  @override
  String get itemGlobe => 'Globus';

  @override
  String get itemGlobeText => 'Det meste er ikke til salgs.';

  @override
  String get itemTrain => 'Modelljernbane';

  @override
  String get itemTrainText => 'Den i full størrelse koster 44 milliarder.';

  @override
  String get markHigh => 'Høyere enn de fleste i sektoren.';

  @override
  String get markLow => 'Lavere enn de fleste i sektoren.';

  @override
  String get markLoss =>
      'Gikk med tap da de fleste i sektoren ikke gjorde det.';

  @override
  String faxTitle(String sector) {
    return '$sector: det vanlige';
  }

  @override
  String get faxThis => 'Denne';

  @override
  String get faxTypical => 'Vanlig';

  @override
  String get toolFax => 'Faks';

  @override
  String get toolTerminal => 'Terminal';

  @override
  String get terminalOff => 'Av';

  @override
  String get keySales => 'Salg';

  @override
  String get keyProfit => 'Resultat';

  @override
  String get keyMargin => 'Margin';

  @override
  String get keyDebt => 'Gjeld';

  @override
  String get keyReturn => 'Avkast.';

  @override
  String get pageSales => 'Salg';

  @override
  String get pageSalesNote => 'Første år er satt til 100.';

  @override
  String get pageProfit => 'Overskudd';

  @override
  String get pageProfitNote =>
      'Per 100 i salg det første året. Hule søyler er tap.';

  @override
  String get pageMargin => 'Driftsmargin';

  @override
  String get pageMarginNote => 'Det som blir igjen av salget etter drift.';

  @override
  String get pageDebt => 'Gjeld / egenkapital';

  @override
  String get pageDebtNote => 'Over 2 er mye, unntatt for banker.';

  @override
  String get pageReturn => 'Kapitalavkastning';

  @override
  String get pageReturnNote => 'Stabilt over 15 % er sjeldent.';

  @override
  String get yearNow => 'nå';

  @override
  String yearAgo(int n) {
    return '$n år før';
  }

  @override
  String get ruleBuy => 'Den slår indeksen, snittet av de store selskapene.';

  @override
  String get ruleSell => 'Den gjør det dårligere enn indeksen.';

  @override
  String get ruleCash =>
      'Ta renter i stedet. Lønner seg når hele markedet faller, koster når det stiger.';

  @override
  String get pointsNote =>
      'Stempelet er poengene dine: hvor tydelig du gjorde det bedre eller dårligere enn indeksen, fra −100 til +100.';

  @override
  String moodLine(String mood) {
    return 'Stemningen blant investorene i sektoren: $mood.';
  }

  @override
  String get chartTitle => 'Der runden din snudde';

  @override
  String get seeFileAgain => 'Se mappa igjen';

  @override
  String get homeOldCase => 'En sak';

  @override
  String get showChart => 'Vis som graf';

  @override
  String get markLowShort => 'lavt';

  @override
  String get markHighShort => 'høyt';

  @override
  String get markLossShort => 'tap';

  @override
  String get closeLabel => 'Lukk';

  @override
  String get moatMeaning => 'Du slo Orakelet uten å kjenne et eneste navn.';

  @override
  String othersLine(String pct, int players) {
    return 'Du slo $pct av $players andre spillere.';
  }

  @override
  String get dailyNoTools =>
      'Alle får de samme fem mappene i dag, så verktøyene dine blir i skuffen.';

  @override
  String recordBuy(int right, int total) {
    return 'Riktig på $right av $total kjøp.';
  }

  @override
  String recordSell(int right, int total) {
    return 'Riktig på $right av $total salg.';
  }
}
