/// Maps the language-neutral codes the API sends (docs/i18n.md's label
/// table) to localized words. Every mapper falls back to the raw code when
/// it sees a value it doesn't recognise, so an API addition never crashes
/// the card — it just shows the code until the app catches up.
library;

import '../models/choice.dart';
import '../models/reveal.dart';
import 'app_localizations.dart';

String macroRateLevelLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'low' => l10n.macroRateLevelLow,
      'neutral' => l10n.macroRateLevelNeutral,
      'high' => l10n.macroRateLevelHigh,
      'unknown' => l10n.macroBandUnknown,
      _ => code,
    };

String macroRateDirectionLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'rising' => l10n.macroRateDirectionRising,
      'flat' => l10n.macroRateDirectionFlat,
      'falling' => l10n.macroRateDirectionFalling,
      'unknown' => l10n.macroBandUnknown,
      _ => code,
    };

String macroInflationBandLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'low' => l10n.macroInflationBandLow,
      'moderate' => l10n.macroInflationBandModerate,
      'elevated' => l10n.macroInflationBandElevated,
      'high' => l10n.macroInflationBandHigh,
      'unknown' => l10n.macroBandUnknown,
      _ => code,
    };

String macroGdpBandLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'contraction' => l10n.macroGdpBandContraction,
      'weak' => l10n.macroGdpBandWeak,
      'healthy' => l10n.macroGdpBandHealthy,
      'strong' => l10n.macroGdpBandStrong,
      'unknown' => l10n.macroBandUnknown,
      _ => code,
    };

String sectorSentimentLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'pessimistic' => l10n.sectorSentimentPessimistic,
      'cautious' => l10n.sectorSentimentCautious,
      'neutral' => l10n.sectorSentimentNeutral,
      'optimistic' => l10n.sectorSentimentOptimistic,
      'euphoric' => l10n.sectorSentimentEuphoric,
      _ => code,
    };

String sectorCoarseLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'materials' => l10n.sectorCoarseMaterials,
      'communication' => l10n.sectorCoarseCommunication,
      'consumer_cyclical' => l10n.sectorCoarseConsumerCyclical,
      'consumer_defensive' => l10n.sectorCoarseConsumerDefensive,
      'energy' => l10n.sectorCoarseEnergy,
      'financials' => l10n.sectorCoarseFinancials,
      'healthcare' => l10n.sectorCoarseHealthcare,
      'industrials' => l10n.sectorCoarseIndustrials,
      'real_estate' => l10n.sectorCoarseRealEstate,
      'technology' => l10n.sectorCoarseTechnology,
      'tech_semiconductors' => l10n.sectorCoarseTechSemiconductors,
      'tech_software' => l10n.sectorCoarseTechSoftware,
      'tech_services' => l10n.sectorCoarseTechServices,
      'tech_hardware' => l10n.sectorCoarseTechHardware,
      'utilities' => l10n.sectorCoarseUtilities,
      'tech_other' => l10n.sectorCoarseTechOther,
      // Legacy labels without a mapping (backend contract addition).
      'other' => l10n.sectorCoarseOther,
      _ => code,
    };

String capLabel(AppLocalizations l10n, String code) => switch (code) {
  'mega' => l10n.capMega,
  'large' => l10n.capLarge,
  'mid' => l10n.capMid,
  'small' => l10n.capSmall,
  _ => code,
};

String choiceLabel(AppLocalizations l10n, Choice choice) => switch (choice) {
  Choice.long => l10n.choiceLong,
  Choice.short => l10n.choiceShort,
  Choice.cash => l10n.choiceCash,
};

/// The rotating `lucky` persona (docs/reveal.md §2). An unrecognised key
/// (a persona added on the backend before the app catches up) falls back to
/// a generic label instead of showing the raw code.
String revealPersonaLabel(AppLocalizations l10n, String? persona) =>
    switch (persona) {
      'kid_prodigy' => l10n.revealPersonaKidProdigy,
      'monkey_terminal' => l10n.revealPersonaMonkeyTerminal,
      'day_trader' => l10n.revealPersonaDayTrader,
      'redditor' => l10n.revealPersonaRedditor,
      _ => l10n.revealPersonaGeneric,
    };

/// Display label for one of the three levels to beat: the index, the
/// Oracle, or the lucky persona (via [revealPersonaLabel]).
String revealTargetLabel(AppLocalizations l10n, RevealTarget target) =>
    switch (target.key) {
      'index' => l10n.revealTargetIndex,
      'oracle' => l10n.revealTargetOracle,
      'lucky' => revealPersonaLabel(l10n, target.persona),
      _ => target.key,
    };
