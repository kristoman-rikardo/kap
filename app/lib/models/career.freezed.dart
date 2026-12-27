// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'career.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Career {

 int get level; int get money; List<LevelState> get levels; List<ShopItem> get shop; List<Certificate> get certificates; List<Calls> get calls;
/// Create a copy of Career
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CareerCopyWith<Career> get copyWith => _$CareerCopyWithImpl<Career>(this as Career, _$identity);

  /// Serializes this Career to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Career&&(identical(other.level, level) || other.level == level)&&(identical(other.money, money) || other.money == money)&&const DeepCollectionEquality().equals(other.levels, levels)&&const DeepCollectionEquality().equals(other.shop, shop)&&const DeepCollectionEquality().equals(other.certificates, certificates)&&const DeepCollectionEquality().equals(other.calls, calls));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,level,money,const DeepCollectionEquality().hash(levels),const DeepCollectionEquality().hash(shop),const DeepCollectionEquality().hash(certificates),const DeepCollectionEquality().hash(calls));

@override
String toString() {
  return 'Career(level: $level, money: $money, levels: $levels, shop: $shop, certificates: $certificates, calls: $calls)';
}


}

/// @nodoc
abstract mixin class $CareerCopyWith<$Res>  {
  factory $CareerCopyWith(Career value, $Res Function(Career) _then) = _$CareerCopyWithImpl;
@useResult
$Res call({
 int level, int money, List<LevelState> levels, List<ShopItem> shop, List<Certificate> certificates, List<Calls> calls
});




}
/// @nodoc
class _$CareerCopyWithImpl<$Res>
    implements $CareerCopyWith<$Res> {
  _$CareerCopyWithImpl(this._self, this._then);

  final Career _self;
  final $Res Function(Career) _then;

/// Create a copy of Career
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? level = null,Object? money = null,Object? levels = null,Object? shop = null,Object? certificates = null,Object? calls = null,}) {
  return _then(_self.copyWith(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,money: null == money ? _self.money : money // ignore: cast_nullable_to_non_nullable
as int,levels: null == levels ? _self.levels : levels // ignore: cast_nullable_to_non_nullable
as List<LevelState>,shop: null == shop ? _self.shop : shop // ignore: cast_nullable_to_non_nullable
as List<ShopItem>,certificates: null == certificates ? _self.certificates : certificates // ignore: cast_nullable_to_non_nullable
as List<Certificate>,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as List<Calls>,
  ));
}

}


/// Adds pattern-matching-related methods to [Career].
extension CareerPatterns on Career {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Career value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Career() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Career value)  $default,){
final _that = this;
switch (_that) {
case _Career():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Career value)?  $default,){
final _that = this;
switch (_that) {
case _Career() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int level,  int money,  List<LevelState> levels,  List<ShopItem> shop,  List<Certificate> certificates,  List<Calls> calls)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Career() when $default != null:
return $default(_that.level,_that.money,_that.levels,_that.shop,_that.certificates,_that.calls);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int level,  int money,  List<LevelState> levels,  List<ShopItem> shop,  List<Certificate> certificates,  List<Calls> calls)  $default,) {final _that = this;
switch (_that) {
case _Career():
return $default(_that.level,_that.money,_that.levels,_that.shop,_that.certificates,_that.calls);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int level,  int money,  List<LevelState> levels,  List<ShopItem> shop,  List<Certificate> certificates,  List<Calls> calls)?  $default,) {final _that = this;
switch (_that) {
case _Career() when $default != null:
return $default(_that.level,_that.money,_that.levels,_that.shop,_that.certificates,_that.calls);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Career extends Career {
  const _Career({required this.level, required this.money, required final  List<LevelState> levels, required final  List<ShopItem> shop, final  List<Certificate> certificates = const <Certificate>[], final  List<Calls> calls = const <Calls>[]}): _levels = levels,_shop = shop,_certificates = certificates,_calls = calls,super._();
  factory _Career.fromJson(Map<String, dynamic> json) => _$CareerFromJson(json);

@override final  int level;
@override final  int money;
 final  List<LevelState> _levels;
@override List<LevelState> get levels {
  if (_levels is EqualUnmodifiableListView) return _levels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_levels);
}

 final  List<ShopItem> _shop;
@override List<ShopItem> get shop {
  if (_shop is EqualUnmodifiableListView) return _shop;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_shop);
}

 final  List<Certificate> _certificates;
@override@JsonKey() List<Certificate> get certificates {
  if (_certificates is EqualUnmodifiableListView) return _certificates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_certificates);
}

 final  List<Calls> _calls;
@override@JsonKey() List<Calls> get calls {
  if (_calls is EqualUnmodifiableListView) return _calls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_calls);
}


/// Create a copy of Career
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CareerCopyWith<_Career> get copyWith => __$CareerCopyWithImpl<_Career>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CareerToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Career&&(identical(other.level, level) || other.level == level)&&(identical(other.money, money) || other.money == money)&&const DeepCollectionEquality().equals(other._levels, _levels)&&const DeepCollectionEquality().equals(other._shop, _shop)&&const DeepCollectionEquality().equals(other._certificates, _certificates)&&const DeepCollectionEquality().equals(other._calls, _calls));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,level,money,const DeepCollectionEquality().hash(_levels),const DeepCollectionEquality().hash(_shop),const DeepCollectionEquality().hash(_certificates),const DeepCollectionEquality().hash(_calls));

@override
String toString() {
  return 'Career(level: $level, money: $money, levels: $levels, shop: $shop, certificates: $certificates, calls: $calls)';
}


}

/// @nodoc
abstract mixin class _$CareerCopyWith<$Res> implements $CareerCopyWith<$Res> {
  factory _$CareerCopyWith(_Career value, $Res Function(_Career) _then) = __$CareerCopyWithImpl;
@override @useResult
$Res call({
 int level, int money, List<LevelState> levels, List<ShopItem> shop, List<Certificate> certificates, List<Calls> calls
});




}
/// @nodoc
class __$CareerCopyWithImpl<$Res>
    implements _$CareerCopyWith<$Res> {
  __$CareerCopyWithImpl(this._self, this._then);

  final _Career _self;
  final $Res Function(_Career) _then;

/// Create a copy of Career
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? level = null,Object? money = null,Object? levels = null,Object? shop = null,Object? certificates = null,Object? calls = null,}) {
  return _then(_Career(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,money: null == money ? _self.money : money // ignore: cast_nullable_to_non_nullable
as int,levels: null == levels ? _self._levels : levels // ignore: cast_nullable_to_non_nullable
as List<LevelState>,shop: null == shop ? _self._shop : shop // ignore: cast_nullable_to_non_nullable
as List<ShopItem>,certificates: null == certificates ? _self._certificates : certificates // ignore: cast_nullable_to_non_nullable
as List<Certificate>,calls: null == calls ? _self._calls : calls // ignore: cast_nullable_to_non_nullable
as List<Calls>,
  ));
}


}


/// @nodoc
mixin _$LevelState {

 int get level; bool get open; int get stars; int? get starsToNext;// null on the last level
 int get played; int get rounds;
/// Create a copy of LevelState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LevelStateCopyWith<LevelState> get copyWith => _$LevelStateCopyWithImpl<LevelState>(this as LevelState, _$identity);

  /// Serializes this LevelState to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LevelState&&(identical(other.level, level) || other.level == level)&&(identical(other.open, open) || other.open == open)&&(identical(other.stars, stars) || other.stars == stars)&&(identical(other.starsToNext, starsToNext) || other.starsToNext == starsToNext)&&(identical(other.played, played) || other.played == played)&&(identical(other.rounds, rounds) || other.rounds == rounds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,level,open,stars,starsToNext,played,rounds);

@override
String toString() {
  return 'LevelState(level: $level, open: $open, stars: $stars, starsToNext: $starsToNext, played: $played, rounds: $rounds)';
}


}

/// @nodoc
abstract mixin class $LevelStateCopyWith<$Res>  {
  factory $LevelStateCopyWith(LevelState value, $Res Function(LevelState) _then) = _$LevelStateCopyWithImpl;
@useResult
$Res call({
 int level, bool open, int stars, int? starsToNext, int played, int rounds
});




}
/// @nodoc
class _$LevelStateCopyWithImpl<$Res>
    implements $LevelStateCopyWith<$Res> {
  _$LevelStateCopyWithImpl(this._self, this._then);

  final LevelState _self;
  final $Res Function(LevelState) _then;

/// Create a copy of LevelState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? level = null,Object? open = null,Object? stars = null,Object? starsToNext = freezed,Object? played = null,Object? rounds = null,}) {
  return _then(_self.copyWith(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,open: null == open ? _self.open : open // ignore: cast_nullable_to_non_nullable
as bool,stars: null == stars ? _self.stars : stars // ignore: cast_nullable_to_non_nullable
as int,starsToNext: freezed == starsToNext ? _self.starsToNext : starsToNext // ignore: cast_nullable_to_non_nullable
as int?,played: null == played ? _self.played : played // ignore: cast_nullable_to_non_nullable
as int,rounds: null == rounds ? _self.rounds : rounds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LevelState].
extension LevelStatePatterns on LevelState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LevelState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LevelState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LevelState value)  $default,){
final _that = this;
switch (_that) {
case _LevelState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LevelState value)?  $default,){
final _that = this;
switch (_that) {
case _LevelState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int level,  bool open,  int stars,  int? starsToNext,  int played,  int rounds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LevelState() when $default != null:
return $default(_that.level,_that.open,_that.stars,_that.starsToNext,_that.played,_that.rounds);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int level,  bool open,  int stars,  int? starsToNext,  int played,  int rounds)  $default,) {final _that = this;
switch (_that) {
case _LevelState():
return $default(_that.level,_that.open,_that.stars,_that.starsToNext,_that.played,_that.rounds);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int level,  bool open,  int stars,  int? starsToNext,  int played,  int rounds)?  $default,) {final _that = this;
switch (_that) {
case _LevelState() when $default != null:
return $default(_that.level,_that.open,_that.stars,_that.starsToNext,_that.played,_that.rounds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LevelState implements LevelState {
  const _LevelState({required this.level, required this.open, required this.stars, this.starsToNext, required this.played, required this.rounds});
  factory _LevelState.fromJson(Map<String, dynamic> json) => _$LevelStateFromJson(json);

@override final  int level;
@override final  bool open;
@override final  int stars;
@override final  int? starsToNext;
// null on the last level
@override final  int played;
@override final  int rounds;

/// Create a copy of LevelState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LevelStateCopyWith<_LevelState> get copyWith => __$LevelStateCopyWithImpl<_LevelState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LevelStateToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LevelState&&(identical(other.level, level) || other.level == level)&&(identical(other.open, open) || other.open == open)&&(identical(other.stars, stars) || other.stars == stars)&&(identical(other.starsToNext, starsToNext) || other.starsToNext == starsToNext)&&(identical(other.played, played) || other.played == played)&&(identical(other.rounds, rounds) || other.rounds == rounds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,level,open,stars,starsToNext,played,rounds);

@override
String toString() {
  return 'LevelState(level: $level, open: $open, stars: $stars, starsToNext: $starsToNext, played: $played, rounds: $rounds)';
}


}

/// @nodoc
abstract mixin class _$LevelStateCopyWith<$Res> implements $LevelStateCopyWith<$Res> {
  factory _$LevelStateCopyWith(_LevelState value, $Res Function(_LevelState) _then) = __$LevelStateCopyWithImpl;
@override @useResult
$Res call({
 int level, bool open, int stars, int? starsToNext, int played, int rounds
});




}
/// @nodoc
class __$LevelStateCopyWithImpl<$Res>
    implements _$LevelStateCopyWith<$Res> {
  __$LevelStateCopyWithImpl(this._self, this._then);

  final _LevelState _self;
  final $Res Function(_LevelState) _then;

/// Create a copy of LevelState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? level = null,Object? open = null,Object? stars = null,Object? starsToNext = freezed,Object? played = null,Object? rounds = null,}) {
  return _then(_LevelState(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,open: null == open ? _self.open : open // ignore: cast_nullable_to_non_nullable
as bool,stars: null == stars ? _self.stars : stars // ignore: cast_nullable_to_non_nullable
as int,starsToNext: freezed == starsToNext ? _self.starsToNext : starsToNext // ignore: cast_nullable_to_non_nullable
as int?,played: null == played ? _self.played : played // ignore: cast_nullable_to_non_nullable
as int,rounds: null == rounds ? _self.rounds : rounds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$ShopItem {

 String get key; int get price; int get minLevel; bool get tool; bool get owned;
/// Create a copy of ShopItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShopItemCopyWith<ShopItem> get copyWith => _$ShopItemCopyWithImpl<ShopItem>(this as ShopItem, _$identity);

  /// Serializes this ShopItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShopItem&&(identical(other.key, key) || other.key == key)&&(identical(other.price, price) || other.price == price)&&(identical(other.minLevel, minLevel) || other.minLevel == minLevel)&&(identical(other.tool, tool) || other.tool == tool)&&(identical(other.owned, owned) || other.owned == owned));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,price,minLevel,tool,owned);

@override
String toString() {
  return 'ShopItem(key: $key, price: $price, minLevel: $minLevel, tool: $tool, owned: $owned)';
}


}

/// @nodoc
abstract mixin class $ShopItemCopyWith<$Res>  {
  factory $ShopItemCopyWith(ShopItem value, $Res Function(ShopItem) _then) = _$ShopItemCopyWithImpl;
@useResult
$Res call({
 String key, int price, int minLevel, bool tool, bool owned
});




}
/// @nodoc
class _$ShopItemCopyWithImpl<$Res>
    implements $ShopItemCopyWith<$Res> {
  _$ShopItemCopyWithImpl(this._self, this._then);

  final ShopItem _self;
  final $Res Function(ShopItem) _then;

/// Create a copy of ShopItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? price = null,Object? minLevel = null,Object? tool = null,Object? owned = null,}) {
  return _then(_self.copyWith(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as int,minLevel: null == minLevel ? _self.minLevel : minLevel // ignore: cast_nullable_to_non_nullable
as int,tool: null == tool ? _self.tool : tool // ignore: cast_nullable_to_non_nullable
as bool,owned: null == owned ? _self.owned : owned // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ShopItem].
extension ShopItemPatterns on ShopItem {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShopItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShopItem() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShopItem value)  $default,){
final _that = this;
switch (_that) {
case _ShopItem():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShopItem value)?  $default,){
final _that = this;
switch (_that) {
case _ShopItem() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  int price,  int minLevel,  bool tool,  bool owned)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShopItem() when $default != null:
return $default(_that.key,_that.price,_that.minLevel,_that.tool,_that.owned);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  int price,  int minLevel,  bool tool,  bool owned)  $default,) {final _that = this;
switch (_that) {
case _ShopItem():
return $default(_that.key,_that.price,_that.minLevel,_that.tool,_that.owned);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  int price,  int minLevel,  bool tool,  bool owned)?  $default,) {final _that = this;
switch (_that) {
case _ShopItem() when $default != null:
return $default(_that.key,_that.price,_that.minLevel,_that.tool,_that.owned);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ShopItem implements ShopItem {
  const _ShopItem({required this.key, required this.price, required this.minLevel, required this.tool, required this.owned});
  factory _ShopItem.fromJson(Map<String, dynamic> json) => _$ShopItemFromJson(json);

@override final  String key;
@override final  int price;
@override final  int minLevel;
@override final  bool tool;
@override final  bool owned;

/// Create a copy of ShopItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShopItemCopyWith<_ShopItem> get copyWith => __$ShopItemCopyWithImpl<_ShopItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ShopItemToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShopItem&&(identical(other.key, key) || other.key == key)&&(identical(other.price, price) || other.price == price)&&(identical(other.minLevel, minLevel) || other.minLevel == minLevel)&&(identical(other.tool, tool) || other.tool == tool)&&(identical(other.owned, owned) || other.owned == owned));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,price,minLevel,tool,owned);

@override
String toString() {
  return 'ShopItem(key: $key, price: $price, minLevel: $minLevel, tool: $tool, owned: $owned)';
}


}

/// @nodoc
abstract mixin class _$ShopItemCopyWith<$Res> implements $ShopItemCopyWith<$Res> {
  factory _$ShopItemCopyWith(_ShopItem value, $Res Function(_ShopItem) _then) = __$ShopItemCopyWithImpl;
@override @useResult
$Res call({
 String key, int price, int minLevel, bool tool, bool owned
});




}
/// @nodoc
class __$ShopItemCopyWithImpl<$Res>
    implements _$ShopItemCopyWith<$Res> {
  __$ShopItemCopyWithImpl(this._self, this._then);

  final _ShopItem _self;
  final $Res Function(_ShopItem) _then;

/// Create a copy of ShopItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? price = null,Object? minLevel = null,Object? tool = null,Object? owned = null,}) {
  return _then(_ShopItem(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as int,minLevel: null == minLevel ? _self.minLevel : minLevel // ignore: cast_nullable_to_non_nullable
as int,tool: null == tool ? _self.tool : tool // ignore: cast_nullable_to_non_nullable
as bool,owned: null == owned ? _self.owned : owned // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$Calls {

 Choice get choice; int get right; int get total;
/// Create a copy of Calls
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallsCopyWith<Calls> get copyWith => _$CallsCopyWithImpl<Calls>(this as Calls, _$identity);

  /// Serializes this Calls to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Calls&&(identical(other.choice, choice) || other.choice == choice)&&(identical(other.right, right) || other.right == right)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,choice,right,total);

@override
String toString() {
  return 'Calls(choice: $choice, right: $right, total: $total)';
}


}

/// @nodoc
abstract mixin class $CallsCopyWith<$Res>  {
  factory $CallsCopyWith(Calls value, $Res Function(Calls) _then) = _$CallsCopyWithImpl;
@useResult
$Res call({
 Choice choice, int right, int total
});




}
/// @nodoc
class _$CallsCopyWithImpl<$Res>
    implements $CallsCopyWith<$Res> {
  _$CallsCopyWithImpl(this._self, this._then);

  final Calls _self;
  final $Res Function(Calls) _then;

/// Create a copy of Calls
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? choice = null,Object? right = null,Object? total = null,}) {
  return _then(_self.copyWith(
choice: null == choice ? _self.choice : choice // ignore: cast_nullable_to_non_nullable
as Choice,right: null == right ? _self.right : right // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [Calls].
extension CallsPatterns on Calls {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Calls value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Calls() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Calls value)  $default,){
final _that = this;
switch (_that) {
case _Calls():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Calls value)?  $default,){
final _that = this;
switch (_that) {
case _Calls() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Choice choice,  int right,  int total)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Calls() when $default != null:
return $default(_that.choice,_that.right,_that.total);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Choice choice,  int right,  int total)  $default,) {final _that = this;
switch (_that) {
case _Calls():
return $default(_that.choice,_that.right,_that.total);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Choice choice,  int right,  int total)?  $default,) {final _that = this;
switch (_that) {
case _Calls() when $default != null:
return $default(_that.choice,_that.right,_that.total);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Calls implements Calls {
  const _Calls({required this.choice, required this.right, required this.total});
  factory _Calls.fromJson(Map<String, dynamic> json) => _$CallsFromJson(json);

@override final  Choice choice;
@override final  int right;
@override final  int total;

/// Create a copy of Calls
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallsCopyWith<_Calls> get copyWith => __$CallsCopyWithImpl<_Calls>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CallsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Calls&&(identical(other.choice, choice) || other.choice == choice)&&(identical(other.right, right) || other.right == right)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,choice,right,total);

@override
String toString() {
  return 'Calls(choice: $choice, right: $right, total: $total)';
}


}

/// @nodoc
abstract mixin class _$CallsCopyWith<$Res> implements $CallsCopyWith<$Res> {
  factory _$CallsCopyWith(_Calls value, $Res Function(_Calls) _then) = __$CallsCopyWithImpl;
@override @useResult
$Res call({
 Choice choice, int right, int total
});




}
/// @nodoc
class __$CallsCopyWithImpl<$Res>
    implements _$CallsCopyWith<$Res> {
  __$CallsCopyWithImpl(this._self, this._then);

  final _Calls _self;
  final $Res Function(_Calls) _then;

/// Create a copy of Calls
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? choice = null,Object? right = null,Object? total = null,}) {
  return _then(_Calls(
choice: null == choice ? _self.choice : choice // ignore: cast_nullable_to_non_nullable
as Choice,right: null == right ? _self.right : right // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$Certificate {

 String get name; double get ret;
/// Create a copy of Certificate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CertificateCopyWith<Certificate> get copyWith => _$CertificateCopyWithImpl<Certificate>(this as Certificate, _$identity);

  /// Serializes this Certificate to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Certificate&&(identical(other.name, name) || other.name == name)&&(identical(other.ret, ret) || other.ret == ret));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,ret);

@override
String toString() {
  return 'Certificate(name: $name, ret: $ret)';
}


}

/// @nodoc
abstract mixin class $CertificateCopyWith<$Res>  {
  factory $CertificateCopyWith(Certificate value, $Res Function(Certificate) _then) = _$CertificateCopyWithImpl;
@useResult
$Res call({
 String name, double ret
});




}
/// @nodoc
class _$CertificateCopyWithImpl<$Res>
    implements $CertificateCopyWith<$Res> {
  _$CertificateCopyWithImpl(this._self, this._then);

  final Certificate _self;
  final $Res Function(Certificate) _then;

/// Create a copy of Certificate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? ret = null,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ret: null == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [Certificate].
extension CertificatePatterns on Certificate {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Certificate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Certificate() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Certificate value)  $default,){
final _that = this;
switch (_that) {
case _Certificate():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Certificate value)?  $default,){
final _that = this;
switch (_that) {
case _Certificate() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  double ret)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Certificate() when $default != null:
return $default(_that.name,_that.ret);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  double ret)  $default,) {final _that = this;
switch (_that) {
case _Certificate():
return $default(_that.name,_that.ret);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  double ret)?  $default,) {final _that = this;
switch (_that) {
case _Certificate() when $default != null:
return $default(_that.name,_that.ret);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Certificate implements Certificate {
  const _Certificate({required this.name, required this.ret});
  factory _Certificate.fromJson(Map<String, dynamic> json) => _$CertificateFromJson(json);

@override final  String name;
@override final  double ret;

/// Create a copy of Certificate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CertificateCopyWith<_Certificate> get copyWith => __$CertificateCopyWithImpl<_Certificate>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CertificateToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Certificate&&(identical(other.name, name) || other.name == name)&&(identical(other.ret, ret) || other.ret == ret));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,ret);

@override
String toString() {
  return 'Certificate(name: $name, ret: $ret)';
}


}

/// @nodoc
abstract mixin class _$CertificateCopyWith<$Res> implements $CertificateCopyWith<$Res> {
  factory _$CertificateCopyWith(_Certificate value, $Res Function(_Certificate) _then) = __$CertificateCopyWithImpl;
@override @useResult
$Res call({
 String name, double ret
});




}
/// @nodoc
class __$CertificateCopyWithImpl<$Res>
    implements _$CertificateCopyWith<$Res> {
  __$CertificateCopyWithImpl(this._self, this._then);

  final _Certificate _self;
  final $Res Function(_Certificate) _then;

/// Create a copy of Certificate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? ret = null,}) {
  return _then(_Certificate(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ret: null == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$CardTools {

 int get cardNo; List<Mark>? get marks; Map<String, double>? get sector; List<AccountYear>? get history;
/// Create a copy of CardTools
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CardToolsCopyWith<CardTools> get copyWith => _$CardToolsCopyWithImpl<CardTools>(this as CardTools, _$identity);

  /// Serializes this CardTools to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CardTools&&(identical(other.cardNo, cardNo) || other.cardNo == cardNo)&&const DeepCollectionEquality().equals(other.marks, marks)&&const DeepCollectionEquality().equals(other.sector, sector)&&const DeepCollectionEquality().equals(other.history, history));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,cardNo,const DeepCollectionEquality().hash(marks),const DeepCollectionEquality().hash(sector),const DeepCollectionEquality().hash(history));

@override
String toString() {
  return 'CardTools(cardNo: $cardNo, marks: $marks, sector: $sector, history: $history)';
}


}

/// @nodoc
abstract mixin class $CardToolsCopyWith<$Res>  {
  factory $CardToolsCopyWith(CardTools value, $Res Function(CardTools) _then) = _$CardToolsCopyWithImpl;
@useResult
$Res call({
 int cardNo, List<Mark>? marks, Map<String, double>? sector, List<AccountYear>? history
});




}
/// @nodoc
class _$CardToolsCopyWithImpl<$Res>
    implements $CardToolsCopyWith<$Res> {
  _$CardToolsCopyWithImpl(this._self, this._then);

  final CardTools _self;
  final $Res Function(CardTools) _then;

/// Create a copy of CardTools
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? cardNo = null,Object? marks = freezed,Object? sector = freezed,Object? history = freezed,}) {
  return _then(_self.copyWith(
cardNo: null == cardNo ? _self.cardNo : cardNo // ignore: cast_nullable_to_non_nullable
as int,marks: freezed == marks ? _self.marks : marks // ignore: cast_nullable_to_non_nullable
as List<Mark>?,sector: freezed == sector ? _self.sector : sector // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,history: freezed == history ? _self.history : history // ignore: cast_nullable_to_non_nullable
as List<AccountYear>?,
  ));
}

}


/// Adds pattern-matching-related methods to [CardTools].
extension CardToolsPatterns on CardTools {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CardTools value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CardTools() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CardTools value)  $default,){
final _that = this;
switch (_that) {
case _CardTools():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CardTools value)?  $default,){
final _that = this;
switch (_that) {
case _CardTools() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int cardNo,  List<Mark>? marks,  Map<String, double>? sector,  List<AccountYear>? history)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CardTools() when $default != null:
return $default(_that.cardNo,_that.marks,_that.sector,_that.history);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int cardNo,  List<Mark>? marks,  Map<String, double>? sector,  List<AccountYear>? history)  $default,) {final _that = this;
switch (_that) {
case _CardTools():
return $default(_that.cardNo,_that.marks,_that.sector,_that.history);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int cardNo,  List<Mark>? marks,  Map<String, double>? sector,  List<AccountYear>? history)?  $default,) {final _that = this;
switch (_that) {
case _CardTools() when $default != null:
return $default(_that.cardNo,_that.marks,_that.sector,_that.history);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CardTools implements CardTools {
  const _CardTools({required this.cardNo, final  List<Mark>? marks, final  Map<String, double>? sector, final  List<AccountYear>? history}): _marks = marks,_sector = sector,_history = history;
  factory _CardTools.fromJson(Map<String, dynamic> json) => _$CardToolsFromJson(json);

@override final  int cardNo;
 final  List<Mark>? _marks;
@override List<Mark>? get marks {
  final value = _marks;
  if (value == null) return null;
  if (_marks is EqualUnmodifiableListView) return _marks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  Map<String, double>? _sector;
@override Map<String, double>? get sector {
  final value = _sector;
  if (value == null) return null;
  if (_sector is EqualUnmodifiableMapView) return _sector;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  List<AccountYear>? _history;
@override List<AccountYear>? get history {
  final value = _history;
  if (value == null) return null;
  if (_history is EqualUnmodifiableListView) return _history;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}


/// Create a copy of CardTools
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CardToolsCopyWith<_CardTools> get copyWith => __$CardToolsCopyWithImpl<_CardTools>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CardToolsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CardTools&&(identical(other.cardNo, cardNo) || other.cardNo == cardNo)&&const DeepCollectionEquality().equals(other._marks, _marks)&&const DeepCollectionEquality().equals(other._sector, _sector)&&const DeepCollectionEquality().equals(other._history, _history));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,cardNo,const DeepCollectionEquality().hash(_marks),const DeepCollectionEquality().hash(_sector),const DeepCollectionEquality().hash(_history));

@override
String toString() {
  return 'CardTools(cardNo: $cardNo, marks: $marks, sector: $sector, history: $history)';
}


}

/// @nodoc
abstract mixin class _$CardToolsCopyWith<$Res> implements $CardToolsCopyWith<$Res> {
  factory _$CardToolsCopyWith(_CardTools value, $Res Function(_CardTools) _then) = __$CardToolsCopyWithImpl;
@override @useResult
$Res call({
 int cardNo, List<Mark>? marks, Map<String, double>? sector, List<AccountYear>? history
});




}
/// @nodoc
class __$CardToolsCopyWithImpl<$Res>
    implements _$CardToolsCopyWith<$Res> {
  __$CardToolsCopyWithImpl(this._self, this._then);

  final _CardTools _self;
  final $Res Function(_CardTools) _then;

/// Create a copy of CardTools
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? cardNo = null,Object? marks = freezed,Object? sector = freezed,Object? history = freezed,}) {
  return _then(_CardTools(
cardNo: null == cardNo ? _self.cardNo : cardNo // ignore: cast_nullable_to_non_nullable
as int,marks: freezed == marks ? _self._marks : marks // ignore: cast_nullable_to_non_nullable
as List<Mark>?,sector: freezed == sector ? _self._sector : sector // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,history: freezed == history ? _self._history : history // ignore: cast_nullable_to_non_nullable
as List<AccountYear>?,
  ));
}


}


/// @nodoc
mixin _$Mark {

 String get metric; String get level;
/// Create a copy of Mark
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MarkCopyWith<Mark> get copyWith => _$MarkCopyWithImpl<Mark>(this as Mark, _$identity);

  /// Serializes this Mark to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Mark&&(identical(other.metric, metric) || other.metric == metric)&&(identical(other.level, level) || other.level == level));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,metric,level);

@override
String toString() {
  return 'Mark(metric: $metric, level: $level)';
}


}

/// @nodoc
abstract mixin class $MarkCopyWith<$Res>  {
  factory $MarkCopyWith(Mark value, $Res Function(Mark) _then) = _$MarkCopyWithImpl;
@useResult
$Res call({
 String metric, String level
});




}
/// @nodoc
class _$MarkCopyWithImpl<$Res>
    implements $MarkCopyWith<$Res> {
  _$MarkCopyWithImpl(this._self, this._then);

  final Mark _self;
  final $Res Function(Mark) _then;

/// Create a copy of Mark
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? metric = null,Object? level = null,}) {
  return _then(_self.copyWith(
metric: null == metric ? _self.metric : metric // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [Mark].
extension MarkPatterns on Mark {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Mark value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Mark() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Mark value)  $default,){
final _that = this;
switch (_that) {
case _Mark():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Mark value)?  $default,){
final _that = this;
switch (_that) {
case _Mark() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String metric,  String level)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Mark() when $default != null:
return $default(_that.metric,_that.level);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String metric,  String level)  $default,) {final _that = this;
switch (_that) {
case _Mark():
return $default(_that.metric,_that.level);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String metric,  String level)?  $default,) {final _that = this;
switch (_that) {
case _Mark() when $default != null:
return $default(_that.metric,_that.level);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Mark implements Mark {
  const _Mark({required this.metric, required this.level});
  factory _Mark.fromJson(Map<String, dynamic> json) => _$MarkFromJson(json);

@override final  String metric;
@override final  String level;

/// Create a copy of Mark
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MarkCopyWith<_Mark> get copyWith => __$MarkCopyWithImpl<_Mark>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MarkToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Mark&&(identical(other.metric, metric) || other.metric == metric)&&(identical(other.level, level) || other.level == level));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,metric,level);

@override
String toString() {
  return 'Mark(metric: $metric, level: $level)';
}


}

/// @nodoc
abstract mixin class _$MarkCopyWith<$Res> implements $MarkCopyWith<$Res> {
  factory _$MarkCopyWith(_Mark value, $Res Function(_Mark) _then) = __$MarkCopyWithImpl;
@override @useResult
$Res call({
 String metric, String level
});




}
/// @nodoc
class __$MarkCopyWithImpl<$Res>
    implements _$MarkCopyWith<$Res> {
  __$MarkCopyWithImpl(this._self, this._then);

  final _Mark _self;
  final $Res Function(_Mark) _then;

/// Create a copy of Mark
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? metric = null,Object? level = null,}) {
  return _then(_Mark(
metric: null == metric ? _self.metric : metric // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$AccountYear {

 int get year;// 0 = latest
 double get sales; double? get gross; double? get operating; double? get net; double? get debt; double? get roic;
/// Create a copy of AccountYear
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccountYearCopyWith<AccountYear> get copyWith => _$AccountYearCopyWithImpl<AccountYear>(this as AccountYear, _$identity);

  /// Serializes this AccountYear to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AccountYear&&(identical(other.year, year) || other.year == year)&&(identical(other.sales, sales) || other.sales == sales)&&(identical(other.gross, gross) || other.gross == gross)&&(identical(other.operating, operating) || other.operating == operating)&&(identical(other.net, net) || other.net == net)&&(identical(other.debt, debt) || other.debt == debt)&&(identical(other.roic, roic) || other.roic == roic));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,year,sales,gross,operating,net,debt,roic);

@override
String toString() {
  return 'AccountYear(year: $year, sales: $sales, gross: $gross, operating: $operating, net: $net, debt: $debt, roic: $roic)';
}


}

/// @nodoc
abstract mixin class $AccountYearCopyWith<$Res>  {
  factory $AccountYearCopyWith(AccountYear value, $Res Function(AccountYear) _then) = _$AccountYearCopyWithImpl;
@useResult
$Res call({
 int year, double sales, double? gross, double? operating, double? net, double? debt, double? roic
});




}
/// @nodoc
class _$AccountYearCopyWithImpl<$Res>
    implements $AccountYearCopyWith<$Res> {
  _$AccountYearCopyWithImpl(this._self, this._then);

  final AccountYear _self;
  final $Res Function(AccountYear) _then;

/// Create a copy of AccountYear
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? year = null,Object? sales = null,Object? gross = freezed,Object? operating = freezed,Object? net = freezed,Object? debt = freezed,Object? roic = freezed,}) {
  return _then(_self.copyWith(
year: null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,sales: null == sales ? _self.sales : sales // ignore: cast_nullable_to_non_nullable
as double,gross: freezed == gross ? _self.gross : gross // ignore: cast_nullable_to_non_nullable
as double?,operating: freezed == operating ? _self.operating : operating // ignore: cast_nullable_to_non_nullable
as double?,net: freezed == net ? _self.net : net // ignore: cast_nullable_to_non_nullable
as double?,debt: freezed == debt ? _self.debt : debt // ignore: cast_nullable_to_non_nullable
as double?,roic: freezed == roic ? _self.roic : roic // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [AccountYear].
extension AccountYearPatterns on AccountYear {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AccountYear value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AccountYear() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AccountYear value)  $default,){
final _that = this;
switch (_that) {
case _AccountYear():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AccountYear value)?  $default,){
final _that = this;
switch (_that) {
case _AccountYear() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int year,  double sales,  double? gross,  double? operating,  double? net,  double? debt,  double? roic)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AccountYear() when $default != null:
return $default(_that.year,_that.sales,_that.gross,_that.operating,_that.net,_that.debt,_that.roic);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int year,  double sales,  double? gross,  double? operating,  double? net,  double? debt,  double? roic)  $default,) {final _that = this;
switch (_that) {
case _AccountYear():
return $default(_that.year,_that.sales,_that.gross,_that.operating,_that.net,_that.debt,_that.roic);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int year,  double sales,  double? gross,  double? operating,  double? net,  double? debt,  double? roic)?  $default,) {final _that = this;
switch (_that) {
case _AccountYear() when $default != null:
return $default(_that.year,_that.sales,_that.gross,_that.operating,_that.net,_that.debt,_that.roic);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AccountYear implements AccountYear {
  const _AccountYear({required this.year, required this.sales, this.gross, this.operating, this.net, this.debt, this.roic});
  factory _AccountYear.fromJson(Map<String, dynamic> json) => _$AccountYearFromJson(json);

@override final  int year;
// 0 = latest
@override final  double sales;
@override final  double? gross;
@override final  double? operating;
@override final  double? net;
@override final  double? debt;
@override final  double? roic;

/// Create a copy of AccountYear
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccountYearCopyWith<_AccountYear> get copyWith => __$AccountYearCopyWithImpl<_AccountYear>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AccountYearToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AccountYear&&(identical(other.year, year) || other.year == year)&&(identical(other.sales, sales) || other.sales == sales)&&(identical(other.gross, gross) || other.gross == gross)&&(identical(other.operating, operating) || other.operating == operating)&&(identical(other.net, net) || other.net == net)&&(identical(other.debt, debt) || other.debt == debt)&&(identical(other.roic, roic) || other.roic == roic));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,year,sales,gross,operating,net,debt,roic);

@override
String toString() {
  return 'AccountYear(year: $year, sales: $sales, gross: $gross, operating: $operating, net: $net, debt: $debt, roic: $roic)';
}


}

/// @nodoc
abstract mixin class _$AccountYearCopyWith<$Res> implements $AccountYearCopyWith<$Res> {
  factory _$AccountYearCopyWith(_AccountYear value, $Res Function(_AccountYear) _then) = __$AccountYearCopyWithImpl;
@override @useResult
$Res call({
 int year, double sales, double? gross, double? operating, double? net, double? debt, double? roic
});




}
/// @nodoc
class __$AccountYearCopyWithImpl<$Res>
    implements _$AccountYearCopyWith<$Res> {
  __$AccountYearCopyWithImpl(this._self, this._then);

  final _AccountYear _self;
  final $Res Function(_AccountYear) _then;

/// Create a copy of AccountYear
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? year = null,Object? sales = null,Object? gross = freezed,Object? operating = freezed,Object? net = freezed,Object? debt = freezed,Object? roic = freezed,}) {
  return _then(_AccountYear(
year: null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,sales: null == sales ? _self.sales : sales // ignore: cast_nullable_to_non_nullable
as double,gross: freezed == gross ? _self.gross : gross // ignore: cast_nullable_to_non_nullable
as double?,operating: freezed == operating ? _self.operating : operating // ignore: cast_nullable_to_non_nullable
as double?,net: freezed == net ? _self.net : net // ignore: cast_nullable_to_non_nullable
as double?,debt: freezed == debt ? _self.debt : debt // ignore: cast_nullable_to_non_nullable
as double?,roic: freezed == roic ? _self.roic : roic // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}

// dart format on
