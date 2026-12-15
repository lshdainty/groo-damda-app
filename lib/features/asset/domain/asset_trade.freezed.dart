// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'asset_trade.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AssetTrade {

 int get rowId; int get assetRowId; String get tradeType;// 'OPENING' | 'BUY' | 'SELL'
 String? get holdingType;// 'STOCK' | 'GOLD' | 'CRYPTO'
/// 종목 식별자 — 연동은 토스 종목코드, 미연동은 항목명.
 String get holdingKey; bool get linked;/// 종목 마스터의 한글 · 영문 이름 — 서버가 코드가 있는 거래(연동 · 검색으로 고른 수동 줄)에 채운다(코드 없음 · 못 찾으면 null). 다 판 종목처럼 보유 목록에
/// 없을 때 거래 기록 이름을 여기서 고른다(`tradeHoldingName`).
 String? get nameKr; String? get nameEn;/// 이 매매가 가리키는 보유의 시장코드 · 종목코드 — 연동이면 [tossSymbol] 이 [holdingKey] 와 같고, 수동 매매도 보유 줄이
/// 코드를 가졌으면 실린다(다 팔아 지워진 줄 포함). 없으면 null.
 String? get marketCode;/// 종목 마스터 거래소 — [marketCode] 와 나란히(보유의 `exchangeCode` 와 같은 뜻). 못 찾으면 null.
 String? get exchangeCode; String? get tossSymbol;/// 이 매매가 가리키는 보유의 사용자 별칭(지워진 보유 포함) — 없으면 null. 이름 고르기의 맨 앞이다.
 String? get holdingAlias;/// 소수 허용이라 문자열로 주고받는다(AssetHolding.quantity 와 같은 이유).
/// 서버 계약이 BigDecimal 이라 JSON 숫자로 온다 — 컨버터 없이 캐스트하면 터진다.
@JsonKey(fromJson: decimalStringFromJson) String? get quantity;/// 거래대금 — 수수료 제외.
 int? get amount; int? get fee;/// 실현손익 (매도 전용). 이익 양수 / 손실 음수.
 int? get realizedPl; String? get tradeDate; String? get description;/// 결제 계좌 — 지정하면 증권계좌 예수금 대신 이 계좌에서 오간다.
 int? get settlementAssetRowId;/// 외화 예수금 결제 통화(2-C) — 원화 결제면 null. 외화 결제면 [amount] · [fee] 는 서버가 환율로 정한 원화다.
 String? get settlementCurrency;/// 외화 체결 금액(수수료 제외) · 외화 수수료 · 적용 환율 — 서버 BigDecimal 이라 문자열. 원화 결제면 null.
@JsonKey(fromJson: decimalStringFromJson) String? get fxAmount;@JsonKey(fromJson: decimalStringFromJson) String? get fxFee;@JsonKey(fromJson: decimalStringFromJson) String? get fxRate;
/// Create a copy of AssetTrade
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AssetTradeCopyWith<AssetTrade> get copyWith => _$AssetTradeCopyWithImpl<AssetTrade>(this as AssetTrade, _$identity);

  /// Serializes this AssetTrade to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AssetTrade&&(identical(other.rowId, rowId) || other.rowId == rowId)&&(identical(other.assetRowId, assetRowId) || other.assetRowId == assetRowId)&&(identical(other.tradeType, tradeType) || other.tradeType == tradeType)&&(identical(other.holdingType, holdingType) || other.holdingType == holdingType)&&(identical(other.holdingKey, holdingKey) || other.holdingKey == holdingKey)&&(identical(other.linked, linked) || other.linked == linked)&&(identical(other.nameKr, nameKr) || other.nameKr == nameKr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.marketCode, marketCode) || other.marketCode == marketCode)&&(identical(other.exchangeCode, exchangeCode) || other.exchangeCode == exchangeCode)&&(identical(other.tossSymbol, tossSymbol) || other.tossSymbol == tossSymbol)&&(identical(other.holdingAlias, holdingAlias) || other.holdingAlias == holdingAlias)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.fee, fee) || other.fee == fee)&&(identical(other.realizedPl, realizedPl) || other.realizedPl == realizedPl)&&(identical(other.tradeDate, tradeDate) || other.tradeDate == tradeDate)&&(identical(other.description, description) || other.description == description)&&(identical(other.settlementAssetRowId, settlementAssetRowId) || other.settlementAssetRowId == settlementAssetRowId)&&(identical(other.settlementCurrency, settlementCurrency) || other.settlementCurrency == settlementCurrency)&&(identical(other.fxAmount, fxAmount) || other.fxAmount == fxAmount)&&(identical(other.fxFee, fxFee) || other.fxFee == fxFee)&&(identical(other.fxRate, fxRate) || other.fxRate == fxRate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,rowId,assetRowId,tradeType,holdingType,holdingKey,linked,nameKr,nameEn,marketCode,exchangeCode,tossSymbol,holdingAlias,quantity,amount,fee,realizedPl,tradeDate,description,settlementAssetRowId,settlementCurrency,fxAmount,fxFee,fxRate]);

@override
String toString() {
  return 'AssetTrade(rowId: $rowId, assetRowId: $assetRowId, tradeType: $tradeType, holdingType: $holdingType, holdingKey: $holdingKey, linked: $linked, nameKr: $nameKr, nameEn: $nameEn, marketCode: $marketCode, exchangeCode: $exchangeCode, tossSymbol: $tossSymbol, holdingAlias: $holdingAlias, quantity: $quantity, amount: $amount, fee: $fee, realizedPl: $realizedPl, tradeDate: $tradeDate, description: $description, settlementAssetRowId: $settlementAssetRowId, settlementCurrency: $settlementCurrency, fxAmount: $fxAmount, fxFee: $fxFee, fxRate: $fxRate)';
}


}

/// @nodoc
abstract mixin class $AssetTradeCopyWith<$Res>  {
  factory $AssetTradeCopyWith(AssetTrade value, $Res Function(AssetTrade) _then) = _$AssetTradeCopyWithImpl;
@useResult
$Res call({
 int rowId, int assetRowId, String tradeType, String? holdingType, String holdingKey, bool linked, String? nameKr, String? nameEn, String? marketCode, String? exchangeCode, String? tossSymbol, String? holdingAlias,@JsonKey(fromJson: decimalStringFromJson) String? quantity, int? amount, int? fee, int? realizedPl, String? tradeDate, String? description, int? settlementAssetRowId, String? settlementCurrency,@JsonKey(fromJson: decimalStringFromJson) String? fxAmount,@JsonKey(fromJson: decimalStringFromJson) String? fxFee,@JsonKey(fromJson: decimalStringFromJson) String? fxRate
});




}
/// @nodoc
class _$AssetTradeCopyWithImpl<$Res>
    implements $AssetTradeCopyWith<$Res> {
  _$AssetTradeCopyWithImpl(this._self, this._then);

  final AssetTrade _self;
  final $Res Function(AssetTrade) _then;

/// Create a copy of AssetTrade
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rowId = null,Object? assetRowId = null,Object? tradeType = null,Object? holdingType = freezed,Object? holdingKey = null,Object? linked = null,Object? nameKr = freezed,Object? nameEn = freezed,Object? marketCode = freezed,Object? exchangeCode = freezed,Object? tossSymbol = freezed,Object? holdingAlias = freezed,Object? quantity = freezed,Object? amount = freezed,Object? fee = freezed,Object? realizedPl = freezed,Object? tradeDate = freezed,Object? description = freezed,Object? settlementAssetRowId = freezed,Object? settlementCurrency = freezed,Object? fxAmount = freezed,Object? fxFee = freezed,Object? fxRate = freezed,}) {
  return _then(_self.copyWith(
rowId: null == rowId ? _self.rowId : rowId // ignore: cast_nullable_to_non_nullable
as int,assetRowId: null == assetRowId ? _self.assetRowId : assetRowId // ignore: cast_nullable_to_non_nullable
as int,tradeType: null == tradeType ? _self.tradeType : tradeType // ignore: cast_nullable_to_non_nullable
as String,holdingType: freezed == holdingType ? _self.holdingType : holdingType // ignore: cast_nullable_to_non_nullable
as String?,holdingKey: null == holdingKey ? _self.holdingKey : holdingKey // ignore: cast_nullable_to_non_nullable
as String,linked: null == linked ? _self.linked : linked // ignore: cast_nullable_to_non_nullable
as bool,nameKr: freezed == nameKr ? _self.nameKr : nameKr // ignore: cast_nullable_to_non_nullable
as String?,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,marketCode: freezed == marketCode ? _self.marketCode : marketCode // ignore: cast_nullable_to_non_nullable
as String?,exchangeCode: freezed == exchangeCode ? _self.exchangeCode : exchangeCode // ignore: cast_nullable_to_non_nullable
as String?,tossSymbol: freezed == tossSymbol ? _self.tossSymbol : tossSymbol // ignore: cast_nullable_to_non_nullable
as String?,holdingAlias: freezed == holdingAlias ? _self.holdingAlias : holdingAlias // ignore: cast_nullable_to_non_nullable
as String?,quantity: freezed == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as String?,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int?,fee: freezed == fee ? _self.fee : fee // ignore: cast_nullable_to_non_nullable
as int?,realizedPl: freezed == realizedPl ? _self.realizedPl : realizedPl // ignore: cast_nullable_to_non_nullable
as int?,tradeDate: freezed == tradeDate ? _self.tradeDate : tradeDate // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,settlementAssetRowId: freezed == settlementAssetRowId ? _self.settlementAssetRowId : settlementAssetRowId // ignore: cast_nullable_to_non_nullable
as int?,settlementCurrency: freezed == settlementCurrency ? _self.settlementCurrency : settlementCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxAmount: freezed == fxAmount ? _self.fxAmount : fxAmount // ignore: cast_nullable_to_non_nullable
as String?,fxFee: freezed == fxFee ? _self.fxFee : fxFee // ignore: cast_nullable_to_non_nullable
as String?,fxRate: freezed == fxRate ? _self.fxRate : fxRate // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AssetTrade].
extension AssetTradePatterns on AssetTrade {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AssetTrade value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AssetTrade() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AssetTrade value)  $default,){
final _that = this;
switch (_that) {
case _AssetTrade():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AssetTrade value)?  $default,){
final _that = this;
switch (_that) {
case _AssetTrade() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int rowId,  int assetRowId,  String tradeType,  String? holdingType,  String holdingKey,  bool linked,  String? nameKr,  String? nameEn,  String? marketCode,  String? exchangeCode,  String? tossSymbol,  String? holdingAlias, @JsonKey(fromJson: decimalStringFromJson)  String? quantity,  int? amount,  int? fee,  int? realizedPl,  String? tradeDate,  String? description,  int? settlementAssetRowId,  String? settlementCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxAmount, @JsonKey(fromJson: decimalStringFromJson)  String? fxFee, @JsonKey(fromJson: decimalStringFromJson)  String? fxRate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AssetTrade() when $default != null:
return $default(_that.rowId,_that.assetRowId,_that.tradeType,_that.holdingType,_that.holdingKey,_that.linked,_that.nameKr,_that.nameEn,_that.marketCode,_that.exchangeCode,_that.tossSymbol,_that.holdingAlias,_that.quantity,_that.amount,_that.fee,_that.realizedPl,_that.tradeDate,_that.description,_that.settlementAssetRowId,_that.settlementCurrency,_that.fxAmount,_that.fxFee,_that.fxRate);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int rowId,  int assetRowId,  String tradeType,  String? holdingType,  String holdingKey,  bool linked,  String? nameKr,  String? nameEn,  String? marketCode,  String? exchangeCode,  String? tossSymbol,  String? holdingAlias, @JsonKey(fromJson: decimalStringFromJson)  String? quantity,  int? amount,  int? fee,  int? realizedPl,  String? tradeDate,  String? description,  int? settlementAssetRowId,  String? settlementCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxAmount, @JsonKey(fromJson: decimalStringFromJson)  String? fxFee, @JsonKey(fromJson: decimalStringFromJson)  String? fxRate)  $default,) {final _that = this;
switch (_that) {
case _AssetTrade():
return $default(_that.rowId,_that.assetRowId,_that.tradeType,_that.holdingType,_that.holdingKey,_that.linked,_that.nameKr,_that.nameEn,_that.marketCode,_that.exchangeCode,_that.tossSymbol,_that.holdingAlias,_that.quantity,_that.amount,_that.fee,_that.realizedPl,_that.tradeDate,_that.description,_that.settlementAssetRowId,_that.settlementCurrency,_that.fxAmount,_that.fxFee,_that.fxRate);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int rowId,  int assetRowId,  String tradeType,  String? holdingType,  String holdingKey,  bool linked,  String? nameKr,  String? nameEn,  String? marketCode,  String? exchangeCode,  String? tossSymbol,  String? holdingAlias, @JsonKey(fromJson: decimalStringFromJson)  String? quantity,  int? amount,  int? fee,  int? realizedPl,  String? tradeDate,  String? description,  int? settlementAssetRowId,  String? settlementCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxAmount, @JsonKey(fromJson: decimalStringFromJson)  String? fxFee, @JsonKey(fromJson: decimalStringFromJson)  String? fxRate)?  $default,) {final _that = this;
switch (_that) {
case _AssetTrade() when $default != null:
return $default(_that.rowId,_that.assetRowId,_that.tradeType,_that.holdingType,_that.holdingKey,_that.linked,_that.nameKr,_that.nameEn,_that.marketCode,_that.exchangeCode,_that.tossSymbol,_that.holdingAlias,_that.quantity,_that.amount,_that.fee,_that.realizedPl,_that.tradeDate,_that.description,_that.settlementAssetRowId,_that.settlementCurrency,_that.fxAmount,_that.fxFee,_that.fxRate);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AssetTrade implements AssetTrade {
  const _AssetTrade({required this.rowId, required this.assetRowId, required this.tradeType, this.holdingType, required this.holdingKey, this.linked = false, this.nameKr, this.nameEn, this.marketCode, this.exchangeCode, this.tossSymbol, this.holdingAlias, @JsonKey(fromJson: decimalStringFromJson) this.quantity, this.amount, this.fee, this.realizedPl, this.tradeDate, this.description, this.settlementAssetRowId, this.settlementCurrency, @JsonKey(fromJson: decimalStringFromJson) this.fxAmount, @JsonKey(fromJson: decimalStringFromJson) this.fxFee, @JsonKey(fromJson: decimalStringFromJson) this.fxRate});
  factory _AssetTrade.fromJson(Map<String, dynamic> json) => _$AssetTradeFromJson(json);

@override final  int rowId;
@override final  int assetRowId;
@override final  String tradeType;
// 'OPENING' | 'BUY' | 'SELL'
@override final  String? holdingType;
// 'STOCK' | 'GOLD' | 'CRYPTO'
/// 종목 식별자 — 연동은 토스 종목코드, 미연동은 항목명.
@override final  String holdingKey;
@override@JsonKey() final  bool linked;
/// 종목 마스터의 한글 · 영문 이름 — 서버가 코드가 있는 거래(연동 · 검색으로 고른 수동 줄)에 채운다(코드 없음 · 못 찾으면 null). 다 판 종목처럼 보유 목록에
/// 없을 때 거래 기록 이름을 여기서 고른다(`tradeHoldingName`).
@override final  String? nameKr;
@override final  String? nameEn;
/// 이 매매가 가리키는 보유의 시장코드 · 종목코드 — 연동이면 [tossSymbol] 이 [holdingKey] 와 같고, 수동 매매도 보유 줄이
/// 코드를 가졌으면 실린다(다 팔아 지워진 줄 포함). 없으면 null.
@override final  String? marketCode;
/// 종목 마스터 거래소 — [marketCode] 와 나란히(보유의 `exchangeCode` 와 같은 뜻). 못 찾으면 null.
@override final  String? exchangeCode;
@override final  String? tossSymbol;
/// 이 매매가 가리키는 보유의 사용자 별칭(지워진 보유 포함) — 없으면 null. 이름 고르기의 맨 앞이다.
@override final  String? holdingAlias;
/// 소수 허용이라 문자열로 주고받는다(AssetHolding.quantity 와 같은 이유).
/// 서버 계약이 BigDecimal 이라 JSON 숫자로 온다 — 컨버터 없이 캐스트하면 터진다.
@override@JsonKey(fromJson: decimalStringFromJson) final  String? quantity;
/// 거래대금 — 수수료 제외.
@override final  int? amount;
@override final  int? fee;
/// 실현손익 (매도 전용). 이익 양수 / 손실 음수.
@override final  int? realizedPl;
@override final  String? tradeDate;
@override final  String? description;
/// 결제 계좌 — 지정하면 증권계좌 예수금 대신 이 계좌에서 오간다.
@override final  int? settlementAssetRowId;
/// 외화 예수금 결제 통화(2-C) — 원화 결제면 null. 외화 결제면 [amount] · [fee] 는 서버가 환율로 정한 원화다.
@override final  String? settlementCurrency;
/// 외화 체결 금액(수수료 제외) · 외화 수수료 · 적용 환율 — 서버 BigDecimal 이라 문자열. 원화 결제면 null.
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxAmount;
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxFee;
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxRate;

/// Create a copy of AssetTrade
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AssetTradeCopyWith<_AssetTrade> get copyWith => __$AssetTradeCopyWithImpl<_AssetTrade>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AssetTradeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AssetTrade&&(identical(other.rowId, rowId) || other.rowId == rowId)&&(identical(other.assetRowId, assetRowId) || other.assetRowId == assetRowId)&&(identical(other.tradeType, tradeType) || other.tradeType == tradeType)&&(identical(other.holdingType, holdingType) || other.holdingType == holdingType)&&(identical(other.holdingKey, holdingKey) || other.holdingKey == holdingKey)&&(identical(other.linked, linked) || other.linked == linked)&&(identical(other.nameKr, nameKr) || other.nameKr == nameKr)&&(identical(other.nameEn, nameEn) || other.nameEn == nameEn)&&(identical(other.marketCode, marketCode) || other.marketCode == marketCode)&&(identical(other.exchangeCode, exchangeCode) || other.exchangeCode == exchangeCode)&&(identical(other.tossSymbol, tossSymbol) || other.tossSymbol == tossSymbol)&&(identical(other.holdingAlias, holdingAlias) || other.holdingAlias == holdingAlias)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.fee, fee) || other.fee == fee)&&(identical(other.realizedPl, realizedPl) || other.realizedPl == realizedPl)&&(identical(other.tradeDate, tradeDate) || other.tradeDate == tradeDate)&&(identical(other.description, description) || other.description == description)&&(identical(other.settlementAssetRowId, settlementAssetRowId) || other.settlementAssetRowId == settlementAssetRowId)&&(identical(other.settlementCurrency, settlementCurrency) || other.settlementCurrency == settlementCurrency)&&(identical(other.fxAmount, fxAmount) || other.fxAmount == fxAmount)&&(identical(other.fxFee, fxFee) || other.fxFee == fxFee)&&(identical(other.fxRate, fxRate) || other.fxRate == fxRate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,rowId,assetRowId,tradeType,holdingType,holdingKey,linked,nameKr,nameEn,marketCode,exchangeCode,tossSymbol,holdingAlias,quantity,amount,fee,realizedPl,tradeDate,description,settlementAssetRowId,settlementCurrency,fxAmount,fxFee,fxRate]);

@override
String toString() {
  return 'AssetTrade(rowId: $rowId, assetRowId: $assetRowId, tradeType: $tradeType, holdingType: $holdingType, holdingKey: $holdingKey, linked: $linked, nameKr: $nameKr, nameEn: $nameEn, marketCode: $marketCode, exchangeCode: $exchangeCode, tossSymbol: $tossSymbol, holdingAlias: $holdingAlias, quantity: $quantity, amount: $amount, fee: $fee, realizedPl: $realizedPl, tradeDate: $tradeDate, description: $description, settlementAssetRowId: $settlementAssetRowId, settlementCurrency: $settlementCurrency, fxAmount: $fxAmount, fxFee: $fxFee, fxRate: $fxRate)';
}


}

/// @nodoc
abstract mixin class _$AssetTradeCopyWith<$Res> implements $AssetTradeCopyWith<$Res> {
  factory _$AssetTradeCopyWith(_AssetTrade value, $Res Function(_AssetTrade) _then) = __$AssetTradeCopyWithImpl;
@override @useResult
$Res call({
 int rowId, int assetRowId, String tradeType, String? holdingType, String holdingKey, bool linked, String? nameKr, String? nameEn, String? marketCode, String? exchangeCode, String? tossSymbol, String? holdingAlias,@JsonKey(fromJson: decimalStringFromJson) String? quantity, int? amount, int? fee, int? realizedPl, String? tradeDate, String? description, int? settlementAssetRowId, String? settlementCurrency,@JsonKey(fromJson: decimalStringFromJson) String? fxAmount,@JsonKey(fromJson: decimalStringFromJson) String? fxFee,@JsonKey(fromJson: decimalStringFromJson) String? fxRate
});




}
/// @nodoc
class __$AssetTradeCopyWithImpl<$Res>
    implements _$AssetTradeCopyWith<$Res> {
  __$AssetTradeCopyWithImpl(this._self, this._then);

  final _AssetTrade _self;
  final $Res Function(_AssetTrade) _then;

/// Create a copy of AssetTrade
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rowId = null,Object? assetRowId = null,Object? tradeType = null,Object? holdingType = freezed,Object? holdingKey = null,Object? linked = null,Object? nameKr = freezed,Object? nameEn = freezed,Object? marketCode = freezed,Object? exchangeCode = freezed,Object? tossSymbol = freezed,Object? holdingAlias = freezed,Object? quantity = freezed,Object? amount = freezed,Object? fee = freezed,Object? realizedPl = freezed,Object? tradeDate = freezed,Object? description = freezed,Object? settlementAssetRowId = freezed,Object? settlementCurrency = freezed,Object? fxAmount = freezed,Object? fxFee = freezed,Object? fxRate = freezed,}) {
  return _then(_AssetTrade(
rowId: null == rowId ? _self.rowId : rowId // ignore: cast_nullable_to_non_nullable
as int,assetRowId: null == assetRowId ? _self.assetRowId : assetRowId // ignore: cast_nullable_to_non_nullable
as int,tradeType: null == tradeType ? _self.tradeType : tradeType // ignore: cast_nullable_to_non_nullable
as String,holdingType: freezed == holdingType ? _self.holdingType : holdingType // ignore: cast_nullable_to_non_nullable
as String?,holdingKey: null == holdingKey ? _self.holdingKey : holdingKey // ignore: cast_nullable_to_non_nullable
as String,linked: null == linked ? _self.linked : linked // ignore: cast_nullable_to_non_nullable
as bool,nameKr: freezed == nameKr ? _self.nameKr : nameKr // ignore: cast_nullable_to_non_nullable
as String?,nameEn: freezed == nameEn ? _self.nameEn : nameEn // ignore: cast_nullable_to_non_nullable
as String?,marketCode: freezed == marketCode ? _self.marketCode : marketCode // ignore: cast_nullable_to_non_nullable
as String?,exchangeCode: freezed == exchangeCode ? _self.exchangeCode : exchangeCode // ignore: cast_nullable_to_non_nullable
as String?,tossSymbol: freezed == tossSymbol ? _self.tossSymbol : tossSymbol // ignore: cast_nullable_to_non_nullable
as String?,holdingAlias: freezed == holdingAlias ? _self.holdingAlias : holdingAlias // ignore: cast_nullable_to_non_nullable
as String?,quantity: freezed == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as String?,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int?,fee: freezed == fee ? _self.fee : fee // ignore: cast_nullable_to_non_nullable
as int?,realizedPl: freezed == realizedPl ? _self.realizedPl : realizedPl // ignore: cast_nullable_to_non_nullable
as int?,tradeDate: freezed == tradeDate ? _self.tradeDate : tradeDate // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,settlementAssetRowId: freezed == settlementAssetRowId ? _self.settlementAssetRowId : settlementAssetRowId // ignore: cast_nullable_to_non_nullable
as int?,settlementCurrency: freezed == settlementCurrency ? _self.settlementCurrency : settlementCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxAmount: freezed == fxAmount ? _self.fxAmount : fxAmount // ignore: cast_nullable_to_non_nullable
as String?,fxFee: freezed == fxFee ? _self.fxFee : fxFee // ignore: cast_nullable_to_non_nullable
as String?,fxRate: freezed == fxRate ? _self.fxRate : fxRate // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$AssetTradePreview {

/// 이번에 파는 만큼의 취득원가 (매도 전용).
 int? get soldCost;/// 실현손익 — 이익 양수 / 손실 음수 (매도 전용).
 int? get realizedPl;/// 이 거래로 예수금이 움직이는 양 — 매수 음수 / 매도 양수.
 int get cashDelta;/// 거래 후 예수금.
 int get cashAfter;/// 예수금이 모자라 결제 계좌에서 끌어올 금액(결제 계좌 통화) — 0 이면 이체가 생기지 않는다.
 int get fundingAmount;/// [cashDelta] · [cashAfter] 의 통화(투자 계좌 통화). 옛 서버면 없다.
 String? get cashCurrency;/// [fundingAmount] 의 통화(결제 계좌 통화). 결제 계좌가 없거나 옛 서버면 없다.
 String? get fundingCurrency;/// 외화 결제 통화(2-C) — 원화 결제면 null(아래 외화 칸도 전부 null). 외화 결제면 [cashDelta] 는 0 이다.
 String? get fxCurrency;/// 외화 예수금 줄의 거래 전 · 증감 · 거래 후 금액(통화 단위, 문자열). 줄이 없으면 전은 0.
@JsonKey(fromJson: decimalStringFromJson) String? get fxBefore;@JsonKey(fromJson: decimalStringFromJson) String? get fxDelta;@JsonKey(fromJson: decimalStringFromJson) String? get fxAfter;/// 서버가 정할 원화 거래대금(수수료 제외) · 수수료. 폼이 덜 찼거나 환율을 모르면 null.
 int? get amountKrw; int? get feeKrw;/// 저장하면 외화 예수금 줄이 새로 생긴다.
 bool get fxLineCreated;/// 고를 수 있는 가장 이른 매매 시각 — 자산을 만든 시각(INIT). **사용자 시계** ISO(`2026-12-03T19:13:00`, 시간대 없음)라
/// 문자열로 든다(자산 응답의 `createAt` 은 UTC 라 하한으로 쓰지 않는다). 이 시각 자체는 허용이다. 제한이 없으면(OPENING ·
/// 옛 자산 · 옛 서버) 칸이 빠져 null 이다. 이보다 이른 매매는 서버가 400 `AST_046` 으로 거절한다.
 String? get earliestTradeAt;
/// Create a copy of AssetTradePreview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AssetTradePreviewCopyWith<AssetTradePreview> get copyWith => _$AssetTradePreviewCopyWithImpl<AssetTradePreview>(this as AssetTradePreview, _$identity);

  /// Serializes this AssetTradePreview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AssetTradePreview&&(identical(other.soldCost, soldCost) || other.soldCost == soldCost)&&(identical(other.realizedPl, realizedPl) || other.realizedPl == realizedPl)&&(identical(other.cashDelta, cashDelta) || other.cashDelta == cashDelta)&&(identical(other.cashAfter, cashAfter) || other.cashAfter == cashAfter)&&(identical(other.fundingAmount, fundingAmount) || other.fundingAmount == fundingAmount)&&(identical(other.cashCurrency, cashCurrency) || other.cashCurrency == cashCurrency)&&(identical(other.fundingCurrency, fundingCurrency) || other.fundingCurrency == fundingCurrency)&&(identical(other.fxCurrency, fxCurrency) || other.fxCurrency == fxCurrency)&&(identical(other.fxBefore, fxBefore) || other.fxBefore == fxBefore)&&(identical(other.fxDelta, fxDelta) || other.fxDelta == fxDelta)&&(identical(other.fxAfter, fxAfter) || other.fxAfter == fxAfter)&&(identical(other.amountKrw, amountKrw) || other.amountKrw == amountKrw)&&(identical(other.feeKrw, feeKrw) || other.feeKrw == feeKrw)&&(identical(other.fxLineCreated, fxLineCreated) || other.fxLineCreated == fxLineCreated)&&(identical(other.earliestTradeAt, earliestTradeAt) || other.earliestTradeAt == earliestTradeAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,soldCost,realizedPl,cashDelta,cashAfter,fundingAmount,cashCurrency,fundingCurrency,fxCurrency,fxBefore,fxDelta,fxAfter,amountKrw,feeKrw,fxLineCreated,earliestTradeAt);

@override
String toString() {
  return 'AssetTradePreview(soldCost: $soldCost, realizedPl: $realizedPl, cashDelta: $cashDelta, cashAfter: $cashAfter, fundingAmount: $fundingAmount, cashCurrency: $cashCurrency, fundingCurrency: $fundingCurrency, fxCurrency: $fxCurrency, fxBefore: $fxBefore, fxDelta: $fxDelta, fxAfter: $fxAfter, amountKrw: $amountKrw, feeKrw: $feeKrw, fxLineCreated: $fxLineCreated, earliestTradeAt: $earliestTradeAt)';
}


}

/// @nodoc
abstract mixin class $AssetTradePreviewCopyWith<$Res>  {
  factory $AssetTradePreviewCopyWith(AssetTradePreview value, $Res Function(AssetTradePreview) _then) = _$AssetTradePreviewCopyWithImpl;
@useResult
$Res call({
 int? soldCost, int? realizedPl, int cashDelta, int cashAfter, int fundingAmount, String? cashCurrency, String? fundingCurrency, String? fxCurrency,@JsonKey(fromJson: decimalStringFromJson) String? fxBefore,@JsonKey(fromJson: decimalStringFromJson) String? fxDelta,@JsonKey(fromJson: decimalStringFromJson) String? fxAfter, int? amountKrw, int? feeKrw, bool fxLineCreated, String? earliestTradeAt
});




}
/// @nodoc
class _$AssetTradePreviewCopyWithImpl<$Res>
    implements $AssetTradePreviewCopyWith<$Res> {
  _$AssetTradePreviewCopyWithImpl(this._self, this._then);

  final AssetTradePreview _self;
  final $Res Function(AssetTradePreview) _then;

/// Create a copy of AssetTradePreview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? soldCost = freezed,Object? realizedPl = freezed,Object? cashDelta = null,Object? cashAfter = null,Object? fundingAmount = null,Object? cashCurrency = freezed,Object? fundingCurrency = freezed,Object? fxCurrency = freezed,Object? fxBefore = freezed,Object? fxDelta = freezed,Object? fxAfter = freezed,Object? amountKrw = freezed,Object? feeKrw = freezed,Object? fxLineCreated = null,Object? earliestTradeAt = freezed,}) {
  return _then(_self.copyWith(
soldCost: freezed == soldCost ? _self.soldCost : soldCost // ignore: cast_nullable_to_non_nullable
as int?,realizedPl: freezed == realizedPl ? _self.realizedPl : realizedPl // ignore: cast_nullable_to_non_nullable
as int?,cashDelta: null == cashDelta ? _self.cashDelta : cashDelta // ignore: cast_nullable_to_non_nullable
as int,cashAfter: null == cashAfter ? _self.cashAfter : cashAfter // ignore: cast_nullable_to_non_nullable
as int,fundingAmount: null == fundingAmount ? _self.fundingAmount : fundingAmount // ignore: cast_nullable_to_non_nullable
as int,cashCurrency: freezed == cashCurrency ? _self.cashCurrency : cashCurrency // ignore: cast_nullable_to_non_nullable
as String?,fundingCurrency: freezed == fundingCurrency ? _self.fundingCurrency : fundingCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxCurrency: freezed == fxCurrency ? _self.fxCurrency : fxCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxBefore: freezed == fxBefore ? _self.fxBefore : fxBefore // ignore: cast_nullable_to_non_nullable
as String?,fxDelta: freezed == fxDelta ? _self.fxDelta : fxDelta // ignore: cast_nullable_to_non_nullable
as String?,fxAfter: freezed == fxAfter ? _self.fxAfter : fxAfter // ignore: cast_nullable_to_non_nullable
as String?,amountKrw: freezed == amountKrw ? _self.amountKrw : amountKrw // ignore: cast_nullable_to_non_nullable
as int?,feeKrw: freezed == feeKrw ? _self.feeKrw : feeKrw // ignore: cast_nullable_to_non_nullable
as int?,fxLineCreated: null == fxLineCreated ? _self.fxLineCreated : fxLineCreated // ignore: cast_nullable_to_non_nullable
as bool,earliestTradeAt: freezed == earliestTradeAt ? _self.earliestTradeAt : earliestTradeAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AssetTradePreview].
extension AssetTradePreviewPatterns on AssetTradePreview {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AssetTradePreview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AssetTradePreview() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AssetTradePreview value)  $default,){
final _that = this;
switch (_that) {
case _AssetTradePreview():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AssetTradePreview value)?  $default,){
final _that = this;
switch (_that) {
case _AssetTradePreview() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? soldCost,  int? realizedPl,  int cashDelta,  int cashAfter,  int fundingAmount,  String? cashCurrency,  String? fundingCurrency,  String? fxCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxBefore, @JsonKey(fromJson: decimalStringFromJson)  String? fxDelta, @JsonKey(fromJson: decimalStringFromJson)  String? fxAfter,  int? amountKrw,  int? feeKrw,  bool fxLineCreated,  String? earliestTradeAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AssetTradePreview() when $default != null:
return $default(_that.soldCost,_that.realizedPl,_that.cashDelta,_that.cashAfter,_that.fundingAmount,_that.cashCurrency,_that.fundingCurrency,_that.fxCurrency,_that.fxBefore,_that.fxDelta,_that.fxAfter,_that.amountKrw,_that.feeKrw,_that.fxLineCreated,_that.earliestTradeAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? soldCost,  int? realizedPl,  int cashDelta,  int cashAfter,  int fundingAmount,  String? cashCurrency,  String? fundingCurrency,  String? fxCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxBefore, @JsonKey(fromJson: decimalStringFromJson)  String? fxDelta, @JsonKey(fromJson: decimalStringFromJson)  String? fxAfter,  int? amountKrw,  int? feeKrw,  bool fxLineCreated,  String? earliestTradeAt)  $default,) {final _that = this;
switch (_that) {
case _AssetTradePreview():
return $default(_that.soldCost,_that.realizedPl,_that.cashDelta,_that.cashAfter,_that.fundingAmount,_that.cashCurrency,_that.fundingCurrency,_that.fxCurrency,_that.fxBefore,_that.fxDelta,_that.fxAfter,_that.amountKrw,_that.feeKrw,_that.fxLineCreated,_that.earliestTradeAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? soldCost,  int? realizedPl,  int cashDelta,  int cashAfter,  int fundingAmount,  String? cashCurrency,  String? fundingCurrency,  String? fxCurrency, @JsonKey(fromJson: decimalStringFromJson)  String? fxBefore, @JsonKey(fromJson: decimalStringFromJson)  String? fxDelta, @JsonKey(fromJson: decimalStringFromJson)  String? fxAfter,  int? amountKrw,  int? feeKrw,  bool fxLineCreated,  String? earliestTradeAt)?  $default,) {final _that = this;
switch (_that) {
case _AssetTradePreview() when $default != null:
return $default(_that.soldCost,_that.realizedPl,_that.cashDelta,_that.cashAfter,_that.fundingAmount,_that.cashCurrency,_that.fundingCurrency,_that.fxCurrency,_that.fxBefore,_that.fxDelta,_that.fxAfter,_that.amountKrw,_that.feeKrw,_that.fxLineCreated,_that.earliestTradeAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AssetTradePreview implements AssetTradePreview {
  const _AssetTradePreview({this.soldCost, this.realizedPl, this.cashDelta = 0, this.cashAfter = 0, this.fundingAmount = 0, this.cashCurrency, this.fundingCurrency, this.fxCurrency, @JsonKey(fromJson: decimalStringFromJson) this.fxBefore, @JsonKey(fromJson: decimalStringFromJson) this.fxDelta, @JsonKey(fromJson: decimalStringFromJson) this.fxAfter, this.amountKrw, this.feeKrw, this.fxLineCreated = false, this.earliestTradeAt});
  factory _AssetTradePreview.fromJson(Map<String, dynamic> json) => _$AssetTradePreviewFromJson(json);

/// 이번에 파는 만큼의 취득원가 (매도 전용).
@override final  int? soldCost;
/// 실현손익 — 이익 양수 / 손실 음수 (매도 전용).
@override final  int? realizedPl;
/// 이 거래로 예수금이 움직이는 양 — 매수 음수 / 매도 양수.
@override@JsonKey() final  int cashDelta;
/// 거래 후 예수금.
@override@JsonKey() final  int cashAfter;
/// 예수금이 모자라 결제 계좌에서 끌어올 금액(결제 계좌 통화) — 0 이면 이체가 생기지 않는다.
@override@JsonKey() final  int fundingAmount;
/// [cashDelta] · [cashAfter] 의 통화(투자 계좌 통화). 옛 서버면 없다.
@override final  String? cashCurrency;
/// [fundingAmount] 의 통화(결제 계좌 통화). 결제 계좌가 없거나 옛 서버면 없다.
@override final  String? fundingCurrency;
/// 외화 결제 통화(2-C) — 원화 결제면 null(아래 외화 칸도 전부 null). 외화 결제면 [cashDelta] 는 0 이다.
@override final  String? fxCurrency;
/// 외화 예수금 줄의 거래 전 · 증감 · 거래 후 금액(통화 단위, 문자열). 줄이 없으면 전은 0.
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxBefore;
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxDelta;
@override@JsonKey(fromJson: decimalStringFromJson) final  String? fxAfter;
/// 서버가 정할 원화 거래대금(수수료 제외) · 수수료. 폼이 덜 찼거나 환율을 모르면 null.
@override final  int? amountKrw;
@override final  int? feeKrw;
/// 저장하면 외화 예수금 줄이 새로 생긴다.
@override@JsonKey() final  bool fxLineCreated;
/// 고를 수 있는 가장 이른 매매 시각 — 자산을 만든 시각(INIT). **사용자 시계** ISO(`2026-12-03T19:13:00`, 시간대 없음)라
/// 문자열로 든다(자산 응답의 `createAt` 은 UTC 라 하한으로 쓰지 않는다). 이 시각 자체는 허용이다. 제한이 없으면(OPENING ·
/// 옛 자산 · 옛 서버) 칸이 빠져 null 이다. 이보다 이른 매매는 서버가 400 `AST_046` 으로 거절한다.
@override final  String? earliestTradeAt;

/// Create a copy of AssetTradePreview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AssetTradePreviewCopyWith<_AssetTradePreview> get copyWith => __$AssetTradePreviewCopyWithImpl<_AssetTradePreview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AssetTradePreviewToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AssetTradePreview&&(identical(other.soldCost, soldCost) || other.soldCost == soldCost)&&(identical(other.realizedPl, realizedPl) || other.realizedPl == realizedPl)&&(identical(other.cashDelta, cashDelta) || other.cashDelta == cashDelta)&&(identical(other.cashAfter, cashAfter) || other.cashAfter == cashAfter)&&(identical(other.fundingAmount, fundingAmount) || other.fundingAmount == fundingAmount)&&(identical(other.cashCurrency, cashCurrency) || other.cashCurrency == cashCurrency)&&(identical(other.fundingCurrency, fundingCurrency) || other.fundingCurrency == fundingCurrency)&&(identical(other.fxCurrency, fxCurrency) || other.fxCurrency == fxCurrency)&&(identical(other.fxBefore, fxBefore) || other.fxBefore == fxBefore)&&(identical(other.fxDelta, fxDelta) || other.fxDelta == fxDelta)&&(identical(other.fxAfter, fxAfter) || other.fxAfter == fxAfter)&&(identical(other.amountKrw, amountKrw) || other.amountKrw == amountKrw)&&(identical(other.feeKrw, feeKrw) || other.feeKrw == feeKrw)&&(identical(other.fxLineCreated, fxLineCreated) || other.fxLineCreated == fxLineCreated)&&(identical(other.earliestTradeAt, earliestTradeAt) || other.earliestTradeAt == earliestTradeAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,soldCost,realizedPl,cashDelta,cashAfter,fundingAmount,cashCurrency,fundingCurrency,fxCurrency,fxBefore,fxDelta,fxAfter,amountKrw,feeKrw,fxLineCreated,earliestTradeAt);

@override
String toString() {
  return 'AssetTradePreview(soldCost: $soldCost, realizedPl: $realizedPl, cashDelta: $cashDelta, cashAfter: $cashAfter, fundingAmount: $fundingAmount, cashCurrency: $cashCurrency, fundingCurrency: $fundingCurrency, fxCurrency: $fxCurrency, fxBefore: $fxBefore, fxDelta: $fxDelta, fxAfter: $fxAfter, amountKrw: $amountKrw, feeKrw: $feeKrw, fxLineCreated: $fxLineCreated, earliestTradeAt: $earliestTradeAt)';
}


}

/// @nodoc
abstract mixin class _$AssetTradePreviewCopyWith<$Res> implements $AssetTradePreviewCopyWith<$Res> {
  factory _$AssetTradePreviewCopyWith(_AssetTradePreview value, $Res Function(_AssetTradePreview) _then) = __$AssetTradePreviewCopyWithImpl;
@override @useResult
$Res call({
 int? soldCost, int? realizedPl, int cashDelta, int cashAfter, int fundingAmount, String? cashCurrency, String? fundingCurrency, String? fxCurrency,@JsonKey(fromJson: decimalStringFromJson) String? fxBefore,@JsonKey(fromJson: decimalStringFromJson) String? fxDelta,@JsonKey(fromJson: decimalStringFromJson) String? fxAfter, int? amountKrw, int? feeKrw, bool fxLineCreated, String? earliestTradeAt
});




}
/// @nodoc
class __$AssetTradePreviewCopyWithImpl<$Res>
    implements _$AssetTradePreviewCopyWith<$Res> {
  __$AssetTradePreviewCopyWithImpl(this._self, this._then);

  final _AssetTradePreview _self;
  final $Res Function(_AssetTradePreview) _then;

/// Create a copy of AssetTradePreview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? soldCost = freezed,Object? realizedPl = freezed,Object? cashDelta = null,Object? cashAfter = null,Object? fundingAmount = null,Object? cashCurrency = freezed,Object? fundingCurrency = freezed,Object? fxCurrency = freezed,Object? fxBefore = freezed,Object? fxDelta = freezed,Object? fxAfter = freezed,Object? amountKrw = freezed,Object? feeKrw = freezed,Object? fxLineCreated = null,Object? earliestTradeAt = freezed,}) {
  return _then(_AssetTradePreview(
soldCost: freezed == soldCost ? _self.soldCost : soldCost // ignore: cast_nullable_to_non_nullable
as int?,realizedPl: freezed == realizedPl ? _self.realizedPl : realizedPl // ignore: cast_nullable_to_non_nullable
as int?,cashDelta: null == cashDelta ? _self.cashDelta : cashDelta // ignore: cast_nullable_to_non_nullable
as int,cashAfter: null == cashAfter ? _self.cashAfter : cashAfter // ignore: cast_nullable_to_non_nullable
as int,fundingAmount: null == fundingAmount ? _self.fundingAmount : fundingAmount // ignore: cast_nullable_to_non_nullable
as int,cashCurrency: freezed == cashCurrency ? _self.cashCurrency : cashCurrency // ignore: cast_nullable_to_non_nullable
as String?,fundingCurrency: freezed == fundingCurrency ? _self.fundingCurrency : fundingCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxCurrency: freezed == fxCurrency ? _self.fxCurrency : fxCurrency // ignore: cast_nullable_to_non_nullable
as String?,fxBefore: freezed == fxBefore ? _self.fxBefore : fxBefore // ignore: cast_nullable_to_non_nullable
as String?,fxDelta: freezed == fxDelta ? _self.fxDelta : fxDelta // ignore: cast_nullable_to_non_nullable
as String?,fxAfter: freezed == fxAfter ? _self.fxAfter : fxAfter // ignore: cast_nullable_to_non_nullable
as String?,amountKrw: freezed == amountKrw ? _self.amountKrw : amountKrw // ignore: cast_nullable_to_non_nullable
as int?,feeKrw: freezed == feeKrw ? _self.feeKrw : feeKrw // ignore: cast_nullable_to_non_nullable
as int?,fxLineCreated: null == fxLineCreated ? _self.fxLineCreated : fxLineCreated // ignore: cast_nullable_to_non_nullable
as bool,earliestTradeAt: freezed == earliestTradeAt ? _self.earliestTradeAt : earliestTradeAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
