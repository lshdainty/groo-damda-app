import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:groo_damda_app/core/format/decimal_string.dart';

part 'asset_trade.freezed.dart';
part 'asset_trade.g.dart';

/// 투자 자산의 매수·매도 거래 — 백엔드 `AssetTradeApiDto.TradeResponse` 미러.
///
/// 예수금이 줄고 느는 진짜 사건이다. 이게 없으면 평가액 갱신을 보고 예수금을
/// 추측해야 하는데, 시세 변동·추가 매수·재등록이 전부 같은 갱신으로 들어와 구분되지 않는다.
///
/// `OPENING` 은 앱을 쓰기 전부터 갖고 있던 보유라 돈이 오가지 않는다.
@freezed
abstract class AssetTrade with _$AssetTrade {
  const factory AssetTrade({
    required int rowId,
    required int assetRowId,
    required String tradeType, // 'OPENING' | 'BUY' | 'SELL'
    String? holdingType, // 'STOCK' | 'GOLD' | 'CRYPTO'
    /// 종목 식별자 — 연동은 토스 종목코드, 미연동은 항목명.
    required String holdingKey,
    @Default(false) bool linked,

    /// 종목 마스터의 한글 · 영문 이름 — 서버가 코드가 있는 거래(연동 · 검색으로 고른 수동 줄)에 채운다(코드 없음 · 못 찾으면 null). 다 판 종목처럼 보유 목록에
    /// 없을 때 거래 기록 이름을 여기서 고른다(`tradeHoldingName`).
    String? nameKr,
    String? nameEn,

    /// 이 매매가 가리키는 보유의 시장코드 · 종목코드 — 연동이면 [tossSymbol] 이 [holdingKey] 와 같고, 수동 매매도 보유 줄이
    /// 코드를 가졌으면 실린다(다 팔아 지워진 줄 포함). 없으면 null.
    String? marketCode,

    /// 종목 마스터 거래소 — [marketCode] 와 나란히(보유의 `exchangeCode` 와 같은 뜻). 못 찾으면 null.
    String? exchangeCode,
    String? tossSymbol,

    /// 이 매매가 가리키는 보유의 사용자 별칭(지워진 보유 포함) — 없으면 null. 이름 고르기의 맨 앞이다.
    String? holdingAlias,

    /// 소수 허용이라 문자열로 주고받는다(AssetHolding.quantity 와 같은 이유).
    /// 서버 계약이 BigDecimal 이라 JSON 숫자로 온다 — 컨버터 없이 캐스트하면 터진다.
    @JsonKey(fromJson: decimalStringFromJson) String? quantity,

    /// 거래대금 — 수수료 제외.
    int? amount,
    int? fee,

    /// 실현손익 (매도 전용). 이익 양수 / 손실 음수.
    int? realizedPl,
    String? tradeDate,
    String? description,

    /// 결제 계좌 — 지정하면 증권계좌 예수금 대신 이 계좌에서 오간다.
    int? settlementAssetRowId,

    /// 외화 예수금 결제 통화(2-C) — 원화 결제면 null. 외화 결제면 [amount] · [fee] 는 서버가 환율로 정한 원화다.
    String? settlementCurrency,

    /// 외화 체결 금액(수수료 제외) · 외화 수수료 · 적용 환율 — 서버 BigDecimal 이라 문자열. 원화 결제면 null.
    @JsonKey(fromJson: decimalStringFromJson) String? fxAmount,
    @JsonKey(fromJson: decimalStringFromJson) String? fxFee,
    @JsonKey(fromJson: decimalStringFromJson) String? fxRate,
  }) = _AssetTrade;

  factory AssetTrade.fromJson(Map<String, dynamic> json) =>
      _$AssetTradeFromJson(json);
}

/// 매매 미리보기 — 백엔드 `AssetTradeApiDto.TradePreviewResponse` 미러.
///
/// 실현손익·평균단가는 이동평균 원가 규칙을 타는데, 그 규칙을 앱에도 적어 두면
/// 서버와 갈라진다. Dart 의 `/` 는 double 나눗셈이라 끝자리도 어긋난다.
@freezed
abstract class AssetTradePreview with _$AssetTradePreview {
  const factory AssetTradePreview({
    /// 이번에 파는 만큼의 취득원가 (매도 전용).
    int? soldCost,

    /// 실현손익 — 이익 양수 / 손실 음수 (매도 전용).
    int? realizedPl,

    /// 이 거래로 예수금이 움직이는 양 — 매수 음수 / 매도 양수.
    @Default(0) int cashDelta,

    /// 거래 후 예수금.
    @Default(0) int cashAfter,

    /// 예수금이 모자라 결제 계좌에서 끌어올 금액(결제 계좌 통화) — 0 이면 이체가 생기지 않는다.
    @Default(0) int fundingAmount,

    /// [cashDelta] · [cashAfter] 의 통화(투자 계좌 통화). 옛 서버면 없다.
    String? cashCurrency,

    /// [fundingAmount] 의 통화(결제 계좌 통화). 결제 계좌가 없거나 옛 서버면 없다.
    String? fundingCurrency,

    /// 외화 결제 통화(2-C) — 원화 결제면 null(아래 외화 칸도 전부 null). 외화 결제면 [cashDelta] 는 0 이다.
    String? fxCurrency,

    /// 외화 예수금 줄의 거래 전 · 증감 · 거래 후 금액(통화 단위, 문자열). 줄이 없으면 전은 0.
    @JsonKey(fromJson: decimalStringFromJson) String? fxBefore,
    @JsonKey(fromJson: decimalStringFromJson) String? fxDelta,
    @JsonKey(fromJson: decimalStringFromJson) String? fxAfter,

    /// 서버가 정할 원화 거래대금(수수료 제외) · 수수료. 폼이 덜 찼거나 환율을 모르면 null.
    int? amountKrw,
    int? feeKrw,

    /// 저장하면 외화 예수금 줄이 새로 생긴다.
    @Default(false) bool fxLineCreated,

    /// 고를 수 있는 가장 이른 매매 시각 — 자산을 만든 시각(INIT). **사용자 시계** ISO(`2026-12-03T19:13:00`, 시간대 없음)라
    /// 문자열로 든다(자산 응답의 `createAt` 은 UTC 라 하한으로 쓰지 않는다). 이 시각 자체는 허용이다. 제한이 없으면(OPENING ·
    /// 옛 자산 · 옛 서버) 칸이 빠져 null 이다. 이보다 이른 매매는 서버가 400 `AST_046` 으로 거절한다.
    String? earliestTradeAt,
  }) = _AssetTradePreview;

  factory AssetTradePreview.fromJson(Map<String, dynamic> json) =>
      _$AssetTradePreviewFromJson(json);
}

/// 매매를 외화 예수금으로 결제한다(2-C) — 매수 · 매도 요청 본문의 외화 칸. 금액 · 환율은 **문자열**로 보낸다(서버 BigDecimal).
///
/// 이 값이 있으면 원화 `amount` · `fee` 는 싣지 않는다 — 서버가 [amount] · [fee] × [rate] 로 원화를 1회 반올림해 정한다.
/// 결제 계좌(`settlementAssetRowId`)와 함께 오면 서버가 400(AST_044)이다.
class TradeFxSettlement {
  const TradeFxSettlement({
    required this.currency,
    required this.amount,
    this.fee,
    this.rate,
  });

  /// 결제 통화 — 지금은 'USD' 만.
  final String currency;

  /// 외화 체결 금액(수수료 제외, 0 초과, 소수는 통화 자릿수까지).
  final String amount;

  /// 외화 수수료(0 이상). null 이면 키를 빼고 서버가 0 으로 본다.
  final String? fee;

  /// 적용 환율(통화 1단위당 원화). null 이면 키를 빼고 서버가 그 통화 줄의 환율을 쓴다 — 줄도 없으면 400.
  final String? rate;

  Map<String, Object> toBody() => {
    'settlementCurrency': currency,
    'fxAmount': amount,
    'fxFee': ?fee,
    'fxRate': ?rate,
  };
}
