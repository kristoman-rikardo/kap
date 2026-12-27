// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'career.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Career _$CareerFromJson(Map<String, dynamic> json) => _Career(
  level: (json['level'] as num).toInt(),
  money: (json['money'] as num).toInt(),
  levels: (json['levels'] as List<dynamic>)
      .map((e) => LevelState.fromJson(e as Map<String, dynamic>))
      .toList(),
  shop: (json['shop'] as List<dynamic>)
      .map((e) => ShopItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  certificates:
      (json['certificates'] as List<dynamic>?)
          ?.map((e) => Certificate.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <Certificate>[],
  calls:
      (json['calls'] as List<dynamic>?)
          ?.map((e) => Calls.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <Calls>[],
);

Map<String, dynamic> _$CareerToJson(_Career instance) => <String, dynamic>{
  'level': instance.level,
  'money': instance.money,
  'levels': instance.levels.map((e) => e.toJson()).toList(),
  'shop': instance.shop.map((e) => e.toJson()).toList(),
  'certificates': instance.certificates.map((e) => e.toJson()).toList(),
  'calls': instance.calls.map((e) => e.toJson()).toList(),
};

_LevelState _$LevelStateFromJson(Map<String, dynamic> json) => _LevelState(
  level: (json['level'] as num).toInt(),
  open: json['open'] as bool,
  stars: (json['stars'] as num).toInt(),
  starsToNext: (json['stars_to_next'] as num?)?.toInt(),
  played: (json['played'] as num).toInt(),
  rounds: (json['rounds'] as num).toInt(),
);

Map<String, dynamic> _$LevelStateToJson(_LevelState instance) => <String, dynamic>{
  'level': instance.level,
  'open': instance.open,
  'stars': instance.stars,
  'stars_to_next': instance.starsToNext,
  'played': instance.played,
  'rounds': instance.rounds,
};

_ShopItem _$ShopItemFromJson(Map<String, dynamic> json) => _ShopItem(
  key: json['key'] as String,
  price: (json['price'] as num).toInt(),
  minLevel: (json['min_level'] as num).toInt(),
  tool: json['tool'] as bool,
  owned: json['owned'] as bool,
);

Map<String, dynamic> _$ShopItemToJson(_ShopItem instance) => <String, dynamic>{
  'key': instance.key,
  'price': instance.price,
  'min_level': instance.minLevel,
  'tool': instance.tool,
  'owned': instance.owned,
};

_Calls _$CallsFromJson(Map<String, dynamic> json) => _Calls(
  choice: $enumDecode(_$ChoiceEnumMap, json['choice']),
  right: (json['right'] as num).toInt(),
  total: (json['total'] as num).toInt(),
);

Map<String, dynamic> _$CallsToJson(_Calls instance) => <String, dynamic>{
  'choice': _$ChoiceEnumMap[instance.choice]!,
  'right': instance.right,
  'total': instance.total,
};

const _$ChoiceEnumMap = {Choice.long: 'long', Choice.short: 'short', Choice.cash: 'cash'};

_Certificate _$CertificateFromJson(Map<String, dynamic> json) =>
    _Certificate(name: json['name'] as String, ret: (json['ret'] as num).toDouble());

Map<String, dynamic> _$CertificateToJson(_Certificate instance) => <String, dynamic>{
  'name': instance.name,
  'ret': instance.ret,
};

_CardTools _$CardToolsFromJson(Map<String, dynamic> json) => _CardTools(
  cardNo: (json['card_no'] as num).toInt(),
  marks: (json['marks'] as List<dynamic>?)
      ?.map((e) => Mark.fromJson(e as Map<String, dynamic>))
      .toList(),
  sector: (json['sector'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(k, (e as num).toDouble()),
  ),
  history: (json['history'] as List<dynamic>?)
      ?.map((e) => AccountYear.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$CardToolsToJson(_CardTools instance) => <String, dynamic>{
  'card_no': instance.cardNo,
  'marks': instance.marks?.map((e) => e.toJson()).toList(),
  'sector': instance.sector,
  'history': instance.history?.map((e) => e.toJson()).toList(),
};

_Mark _$MarkFromJson(Map<String, dynamic> json) =>
    _Mark(metric: json['metric'] as String, level: json['level'] as String);

Map<String, dynamic> _$MarkToJson(_Mark instance) => <String, dynamic>{
  'metric': instance.metric,
  'level': instance.level,
};

_AccountYear _$AccountYearFromJson(Map<String, dynamic> json) => _AccountYear(
  year: (json['year'] as num).toInt(),
  sales: (json['sales'] as num).toDouble(),
  gross: (json['gross'] as num?)?.toDouble(),
  operating: (json['operating'] as num?)?.toDouble(),
  net: (json['net'] as num?)?.toDouble(),
  debt: (json['debt'] as num?)?.toDouble(),
  roic: (json['roic'] as num?)?.toDouble(),
);

Map<String, dynamic> _$AccountYearToJson(_AccountYear instance) => <String, dynamic>{
  'year': instance.year,
  'sales': instance.sales,
  'gross': instance.gross,
  'operating': instance.operating,
  'net': instance.net,
  'debt': instance.debt,
  'roic': instance.roic,
};
