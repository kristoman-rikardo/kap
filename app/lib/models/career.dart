import 'package:freezed_annotation/freezed_annotation.dart';

import 'choice.dart';

part 'career.freezed.dart';
part 'career.g.dart';

/// Everything the desk needs to know about the player's career
/// (`GET /v1/career`). Money and level come from the server, always.
@freezed
abstract class Career with _$Career {
  const Career._();

  const factory Career({
    required int level,
    required int money,
    required List<LevelState> levels,
    required List<ShopItem> shop,
    @Default(<Certificate>[]) List<Certificate> certificates,
    @Default(<Calls>[]) List<Calls> calls,
  }) = _Career;

  factory Career.fromJson(Map<String, dynamic> json) => _$CareerFromJson(json);

  Set<String> get owned => {
    for (final i in shop)
      if (i.owned) i.key,
  };

  LevelState get current => levels.firstWhere((l) => l.level == level);
}

@freezed
abstract class LevelState with _$LevelState {
  const factory LevelState({
    required int level,
    required bool open,
    required int stars,
    int? starsToNext, // null on the last level
    required int played,
    required int rounds,
  }) = _LevelState;

  factory LevelState.fromJson(Map<String, dynamic> json) => _$LevelStateFromJson(json);
}

@freezed
abstract class ShopItem with _$ShopItem {
  const factory ShopItem({
    required String key,
    required int price,
    required int minLevel,
    required bool tool,
    required bool owned,
  }) = _ShopItem;

  factory ShopItem.fromJson(Map<String, dynamic> json) => _$ShopItemFromJson(json);
}

/// How often one kind of call was right.
@freezed
abstract class Calls with _$Calls {
  const factory Calls({required Choice choice, required int right, required int total}) = _Calls;

  factory Calls.fromJson(Map<String, dynamic> json) => _$CallsFromJson(json);
}

/// A framed share certificate from one of the player's best buys.
@freezed
abstract class Certificate with _$Certificate {
  const factory Certificate({required String name, required double ret}) = _Certificate;

  factory Certificate.fromJson(Map<String, dynamic> json) => _$CertificateFromJson(json);
}

/// What the player's tools show for one file. Null without the tool.
@freezed
abstract class CardTools with _$CardTools {
  const factory CardTools({
    required int cardNo,
    List<Mark>? marks,
    Map<String, double>? sector,
    List<AccountYear>? history,
  }) = _CardTools;

  factory CardTools.fromJson(Map<String, dynamic> json) => _$CardToolsFromJson(json);
}

@freezed
abstract class Mark with _$Mark {
  /// [level] is `high`, `low` or `loss`.
  const factory Mark({required String metric, required String level}) = _Mark;

  factory Mark.fromJson(Map<String, dynamic> json) => _$MarkFromJson(json);
}

/// One year on the terminal. The first year's sales are 100 and the profits
/// are on the same scale, so the size of the company never shows.
@freezed
abstract class AccountYear with _$AccountYear {
  const factory AccountYear({
    required int year, // 0 = latest
    required double sales,
    double? gross,
    double? operating,
    double? net,
    double? debt,
    double? roic,
  }) = _AccountYear;

  factory AccountYear.fromJson(Map<String, dynamic> json) => _$AccountYearFromJson(json);
}
