import 'package:flutter/services.dart';

import 'package:groo_damda_app/core/format/amount_input_formatter.dart';
import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 보유 종목 유형·수량 표기 공용 헬퍼 — 편집(투자 다이얼로그)·읽기(자산 상세) 양쪽에서 쓴다.
/// front `HOLDING_UNIT_KEY` / `HOLDING_TYPES` / `sanitizeQty` / `qtyNumber` 미러.

/// 보유 종목의 이름 · 보조 줄 코드 — 자산 줄 · 상세 · 편집 · 매수 · 매도 · 거래 기록이 모두 이것으로 읽는다([pickStockName]).
extension AssetHoldingName on AssetHolding {
  /// 앱 언어 순서로 고른 이름(별칭 → 마스터 한글 · 영문 → 직접 적은 이름 → 종목 코드).
  String get displayName => pickStockName(
    alias: holdingAlias,
    nameKr: nameKr,
    nameEn: nameEn,
    holdingName: holdingName,
    symbol: tossSymbol,
  );

  /// 별칭을 뺀 이름 — 별칭을 지우면 보일 이름. 편집 폼이 이름 칸을 비웠을 때 자리 글로 쓴다.
  String get baseName => pickStockName(
    nameKr: nameKr,
    nameEn: nameEn,
    holdingName: holdingName,
    symbol: tossSymbol,
  );

  /// 종목 코드가 있나 — 연동이든 검색으로 고른 수동 줄이든. 이름 · 보조 줄 코드는 연동 여부가 아니라 이것으로 가른다.
  bool get hasStockCode => tossSymbol?.trim().isNotEmpty ?? false;

  /// 보조 줄의 종목 코드 — 코드가 있고(연동 · 수동 모두) 이름이 코드와 다를 때만.
  String? get codeSub => stockCodeSub(displayName, tossSymbol);
}

/// 보유 별칭 글자 수 상한 — 서버 `holdingAlias` 검사(100자 초과 400)와 같다.
const int kHoldingAliasMax = 100;

/// 유형 섹션 제목 — 주식 / 금 / 코인.
String holdingTypeLabel(AppLocalizations l, AssetHoldingType type) =>
    switch (type) {
      AssetHoldingType.stock => l.assetHoldingTypeStock,
      AssetHoldingType.gold => l.assetHoldingTypeGold,
      AssetHoldingType.crypto => l.assetHoldingTypeCrypto,
    };

/// 유형별 수량 단위 — 주식 주 / 금 g / 코인 개.
String holdingUnitLabel(AppLocalizations l, AssetHoldingType type) =>
    switch (type) {
      AssetHoldingType.stock => l.assetSharesUnit,
      AssetHoldingType.gold => l.assetHoldingUnitGram,
      AssetHoldingType.crypto => l.assetHoldingUnitCount,
    };

/// 수량 + 단위 — 주식 ko "20주" · en "20 shares"(1 이면 "1 share", ICU 복수형 `assetSharesCount`), 코인 ko "0.5개" · en
/// "0.5 units"(1 이면 "1 unit", `assetUnitsCount`), 금 ko "3.75g" · en "3.75 g"(`assetHoldingQtyUnit` — g 는 측정 단위 기호라 영어는
/// 숫자와 띄운다, 붙이는 것은 통화 · 퍼센트 기호뿐. 보유 줄과 같은 꼴). 영어 낱말 단위는 숫자와 띄우되 그 띄어쓰기는
/// U+00A0(끊기지 않는 띄어쓰기) — 값 하나가 두 줄로 갈리지 않는다(글 값에 들어 있다). 영어 "20sh" 같은 줄임말을 쓰지 않는다
/// (Writing — 줄임말 금지). 웹 `holdingQtyText`(holding-format.ts) 미러.
String holdingQtyWithUnit(
  AppLocalizations l,
  String? quantity, [
  AssetHoldingType type = AssetHoldingType.stock,
]) {
  final qty = formatHoldingQty(quantity, type);
  final count = double.tryParse(quantity ?? '') ?? 0;
  return switch (type) {
    AssetHoldingType.stock => l.assetSharesCount(qty, count),
    AssetHoldingType.crypto => l.assetUnitsCount(qty, count),
    AssetHoldingType.gold => l.assetHoldingQtyUnit(
      qty,
      holdingUnitLabel(l, type),
    ),
  };
}

/// 유형별 수량 표시 소수 자릿수 — 코인은 잘게 쪼개 사니 8자리까지 보여준다(0.00012345 BTC).
int _qtyMaxDecimals(AssetHoldingType type) =>
    type == AssetHoldingType.crypto ? 8 : 3;

/// 수량 표기 — 천단위 콤마 + 유형별 소수 자릿수(뒤 0 은 생략). 없으면 '0'.
///
/// 수량은 정밀도 때문에 문자열로 들고 있으므로 문자열을 그대로 다듬는다 —
/// double 로 바꾸면 자릿수가 흔들려 8자리를 보여주는 의미가 없어진다.
/// front `formatQty` 미러.
String formatHoldingQty(
  String? q, [
  AssetHoldingType type = AssetHoldingType.stock,
]) {
  final s = (q ?? '').trim();
  if (s.isEmpty) return '0';
  final neg = s.startsWith('-');
  final body = neg ? s.substring(1) : s;
  final dot = body.indexOf('.');
  final intRaw = dot < 0 ? body : body.substring(0, dot);
  final fracRaw = dot < 0 ? '' : body.substring(dot + 1);

  var intPart = intRaw.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (intPart.isEmpty) intPart = '0';
  final max = _qtyMaxDecimals(type);
  var frac = fracRaw.length > max ? fracRaw.substring(0, max) : fracRaw;
  frac = frac.replaceFirst(RegExp(r'0+$'), '');

  final grouped = intPart.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${neg ? kMinus : ''}$grouped${frac.isEmpty ? '' : '.$frac'}';
}

/// 수량 입력 정규화 — 숫자와 소수점 1개만 남긴다.
/// 입력 중 '3.' 같은 중간 상태는 지우지 않는다(지우면 소수점을 못 찍는다).
String sanitizeHoldingQty(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[^\d.]'), '');
  final dot = cleaned.indexOf('.');
  if (dot < 0) return cleaned;
  return cleaned.substring(0, dot + 1) +
      cleaned.substring(dot + 1).replaceAll('.', '');
}

/// 입력 문자열 → 저장/전송용 수량 문자열. double 을 거치지 않는다 — 거치는 순간 정밀도가 깎인다.
/// 비었거나 숫자가 없으면 null. 서버(BigDecimal)가 그대로 파싱할 수 있는 표기로 다듬는다
/// ('3.' → '3', '.5' → '0.5').
String? holdingQtyText(String raw) {
  var s = sanitizeHoldingQty(raw);
  if (s.isEmpty || s == '.') return null;
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  if (s.startsWith('.')) s = '0$s';
  return s.isEmpty ? null : s;
}

/// 수량 입력 formatter — [sanitizeHoldingQty] 를 키 입력마다 적용하고 정수부에 천 단위 쉼표를 찍는다("1,234.5").
/// 저장 · 전송은 [holdingQtyText] 로 쉼표를 뗀 글이다.
class HoldingQtyInputFormatter extends TextInputFormatter {
  const HoldingQtyInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => groupedDecimalEdit(newValue, sanitizeHoldingQty);
}

// ── 외화 예수금(2-C) 금액 · 환율 ─────────────────────────────────────────
//
// 외화 금액 · 환율은 서버 BigDecimal 이라 **문자열 그대로** 다듬는다. double 을 거치면 1234.56 같은 값의 끝자리가
// 흔들린다 — 계산(원화 어림)도 정수(BigInt) 십진 셈으로 한다.

/// 외화 예수금 줄 이름 — 지금 연 통화는 USD 하나라 "달러 예수금". 다른 통화를 열 때 여기에 갈래를 더한다.
String fxCashLabel(AppLocalizations l, String currency) => switch (currency) {
  _ => l.assetFxCashUsd,
};

/// 통화 기본 소수 자릿수 — USD 2(센트), 원 · 엔 · 동 0. 서버 `FxCashRules` 의 자릿수 검사(AST_041)와 같다.
int fxCurrencyDigits(String? code) => switch (code) {
  'KRW' || 'JPY' || 'VND' => 0,
  _ => 2,
};

/// 부호 허용 십진 입력 정규화 — 맨 앞 빼기 하나 · 숫자 · 소수점 하나만 남기고, 소수는 [maxDecimals] 자리에서 자른다.
/// 입력 중 '-' · '3.' 같은 중간 상태는 지우지 않는다(지우면 부호 · 소수점을 못 찍는다). [signed] 가 false 면 빼기를 버린다.
/// 쉼표는 버린다(붙여 넣은 "1,234.56").
String sanitizeSignedDecimal(
  String raw, {
  required int maxDecimals,
  bool signed = true,
}) {
  final t = raw.trim();
  final neg = signed && (t.startsWith('-') || t.startsWith(kMinus));
  var body = t.replaceAll(RegExp(r'[^\d.]'), '');
  final dot = body.indexOf('.');
  if (dot >= 0) {
    var frac = body.substring(dot + 1).replaceAll('.', '');
    if (frac.length > maxDecimals) frac = frac.substring(0, maxDecimals);
    body = maxDecimals == 0
        ? body.substring(0, dot)
        : '${body.substring(0, dot)}.$frac';
  }
  return '${neg ? '-' : ''}$body';
}

/// 입력 → 요청에 싣는 십진 문자열(서버 BigDecimal 이 그대로 읽는 표기). 비었거나 숫자가 없으면 null.
/// '3.' → '3', '.5' → '0.5', '-.5' → '-0.5', '-0' → '0'. double 을 거치지 않는다.
String? signedDecimalText(String raw, {int maxDecimals = 8}) {
  var s = sanitizeSignedDecimal(raw, maxDecimals: maxDecimals);
  final neg = s.startsWith('-');
  if (neg) s = s.substring(1);
  if (s.isEmpty || s == '.') return null;
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  if (s.startsWith('.')) s = '0$s';
  s = s.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (s.isEmpty) return null;
  final zero = !s.contains(RegExp(r'[1-9]'));
  return neg && !zero ? '-$s' : s;
}

/// 외화 금액 · 환율 입력 formatter — [sanitizeSignedDecimal] 을 키 입력마다 적용하고 정수부에 천 단위 쉼표를 찍는다
/// ("-1,234.56" · "1,385.5"). 저장 · 전송은 [signedDecimalText] 로 쉼표를 뗀 글이다.
class SignedDecimalInputFormatter extends TextInputFormatter {
  const SignedDecimalInputFormatter({
    required this.maxDecimals,
    this.signed = true,
  });

  /// 소수 자릿수 상한 — 외화 금액은 통화 자릿수([fxCurrencyDigits]), 환율은 6.
  final int maxDecimals;

  /// 빼기를 받나 — 외화 예수금 금액은 음수가 정상이고, 매매 금액 · 수수료 · 환율은 양수만이다.
  final bool signed;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => groupedDecimalEdit(
    newValue,
    (raw) =>
        sanitizeSignedDecimal(raw, maxDecimals: maxDecimals, signed: signed),
  );
}

/// 십진 문자열 → (정수 값, 소수 자릿수). 못 읽으면 null. 'U+2212' 빼기도 읽는다.
({BigInt units, int scale})? _parseDecimal(String? raw) {
  final s = (raw ?? '').trim().replaceAll(',', '').replaceAll(kMinus, '-');
  final m = RegExp(r'^(-?)(\d*)(?:\.(\d*))?$').firstMatch(s);
  if (m == null) return null;
  final intPart = m.group(2) ?? '';
  final frac = m.group(3) ?? '';
  if (intPart.isEmpty && frac.isEmpty) return null;
  final v = BigInt.parse('${intPart.isEmpty ? '0' : intPart}$frac');
  return (units: m.group(1) == '-' ? -v : v, scale: frac.length);
}

/// [units] / 10^[drop] 을 HALF_UP(0.5 는 0 에서 먼 쪽 — 서버 BigDecimal HALF_UP)으로 반올림한다.
BigInt _roundHalfUp(BigInt units, int drop) {
  if (drop <= 0) return units * BigInt.from(10).pow(-drop);
  final div = BigInt.from(10).pow(drop);
  final q = units.abs() ~/ div;
  final r = units.abs() % div;
  final up = r * BigInt.two >= div ? q + BigInt.one : q;
  return units.isNegative ? -up : up;
}

/// 외화 금액 × 환율의 원화 어림 — 서버 `round(amount × exchangeRate)` HALF_UP 1회와 같은 값(정수 십진 셈).
/// 둘 중 하나라도 비었거나 못 읽으면 null. 편집 중 "약 …원" 에 쓴다 — 저장된 줄은 서버 `krwValue` 를 읽는다.
int? fxKrwEstimate(String? amount, String? rate) {
  final a = _parseDecimal(amount);
  final r = _parseDecimal(rate);
  if (a == null || r == null) return null;
  return _roundHalfUp(a.units * r.units, a.scale + r.scale).toInt();
}

/// 외화 금액 표기 — 통화 기호 + 천단위 쉼표 + **통화 자릿수만큼 늘** 소수(USD "$1,234.56" · "$10.00"), 음수는 기호 앞
/// U+2212("−$10.50"). [plus] 면 양수에 '+'(증감 표시 "+$12.00"). 자릿수를 넘는 값(서버 8자리 꼴)은 HALF_UP 으로 맞춘다.
/// 못 읽으면 '—'. 문자열을 그대로 다듬는다 — double 을 거치지 않는다.
String formatFxAmount(String? amount, String currency, {bool plus = false}) {
  final d = _parseDecimal(amount);
  if (d == null) return '—';
  final digits = fxCurrencyDigits(currency);
  final v = _roundHalfUp(d.units, d.scale - digits);
  final abs = v.abs().toString().padLeft(digits + 1, '0');
  final intPart = abs.substring(0, abs.length - digits);
  final frac = abs.substring(abs.length - digits);
  final grouped = intPart.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final body =
      '${currencySymbol(currency)}$grouped${digits > 0 ? '.$frac' : ''}';
  // 부호와 기호 사이는 끊을 자리가 아니다 — 부호 뒤에 U+2060([joinSign])
  if (v.isNegative) return '${joinSign(kMinus)}$body';
  return plus && v > BigInt.zero ? '${joinSign('+')}$body' : body;
}

/// 환율 표기 — 천단위 쉼표, 소수는 뒤 0 을 뗀 그대로(서버 6자리 꼴 "1385.500000" → "1,385.5"). 못 읽으면 '—'.
String formatFxRate(String? rate) {
  final s = decimalTrim(rate);
  if (s == null) return '—';
  final dot = s.indexOf('.');
  final intPart = dot < 0 ? s : s.substring(0, dot);
  final grouped = intPart.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return dot < 0 ? grouped : '$grouped${s.substring(dot)}';
}

/// 십진 문자열의 의미 없는 0 을 뗀다("1385.500000" → "1385.5", "10.00" → "10"). 편집 칸을 채울 때 쓴다. 못 읽으면 null.
String? decimalTrim(String? raw) {
  final d = _parseDecimal(raw);
  if (d == null) return null;
  var s = d.units.abs().toString().padLeft(d.scale + 1, '0');
  if (d.scale > 0) {
    s = '${s.substring(0, s.length - d.scale)}.${s.substring(s.length - d.scale)}'
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  return d.units.isNegative ? '-$s' : s;
}

/// 십진 문자열이 0 보다 큰가 — 매매 외화 금액 · 환율 검사(서버와 같은 규칙: 금액 0 초과 · 환율 0 초과).
bool decimalPositive(String? raw) {
  final d = _parseDecimal(raw);
  return d != null && d.units > BigInt.zero;
}
