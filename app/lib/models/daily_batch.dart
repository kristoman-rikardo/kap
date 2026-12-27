import 'package:freezed_annotation/freezed_annotation.dart';

import 'career.dart';
import 'game_card.dart';
import 'reveal.dart';

part 'daily_batch.freezed.dart';
part 'daily_batch.g.dart';

/// Period framing shown before card 1 (Instructions §3, batch-level).
@freezed
abstract class Intro with _$Intro {
  const factory Intro({
    required String marketSentiment,
    required String ratePicture,
    required String note,
  }) = _Intro;

  factory Intro.fromJson(Map<String, dynamic> json) => _$IntroFromJson(json);
}

/// The daily round (05 §4.1). Carries no name/ticker/decision_date (05 §5).
///
/// Two shapes share this model (06 §4): the playable round (cards, no reveal)
/// and the «already played» branch — 05 §4.1: «Hvis brukeren alt har
/// submittet i dag → returnér resultatet i stedet (felt `already_played: true`
/// + reveal)». In that branch `cards` may be absent, so it defaults to empty.
@freezed
abstract class DailyBatch with _$DailyBatch {
  const factory DailyBatch({
    required int batchId,
    required String mode,
    required bool isDaily,
    String? dailyDate, // null for practice batches (05 §4.2)
    required int horizonYears,
    required Intro intro,
    @Default(<GameCard>[]) List<GameCard> cards,
    @Default(false) bool alreadyPlayed,
    Reveal? reveal, // set when alreadyPlayed
    int? level, // career round
    @Default(<CardTools>[]) List<CardTools> tools, // empty in the daily case
  }) = _DailyBatch;

  factory DailyBatch.fromJson(Map<String, dynamic> json) => _$DailyBatchFromJson(json);
}
