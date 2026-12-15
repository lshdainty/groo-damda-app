/// 종목 마스터 · 토스 종목 정보의 시장 · 거래소 코드 → 사용자 말("NASDAQ" 이 아니라 "나스닥"). 모르는 코드만 원문.
///
/// 종목 마스터는 미국을 시장 `US` 하나로 묶고 실제 거래소를 `exchangeCode`(NASDAQ · NYSE · NYSE_AMERICAN · CBOE ·
/// OTC · TXSE)에 따로 든다 — 미국 밖은 두 값이 같다. 화면은 [stockExchangeLabel] 로 거래소를 먼저 보고, 아직 못 채운
/// 행(null)이면 시장코드로 내려간다. 토스 종목 정보의 시장 글(`NASDAQ` · `NYSE` · `AMEX` · `KR_ETC` · `US_ETC`)도
/// 같은 사용자 말로 모은다 — `AMEX` 는 지금 이름(NYSE American)으로 읽는다.
library;

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

String stockMarketLabel(AppLocalizations l, String code) => switch (code) {
  'KOSPI' => l.stockMarketKospi,
  'KOSDAQ' => l.stockMarketKosdaq,
  'KONEX' => l.stockMarketKonex,
  'KRX_IDX' => l.stockMarketKrxIdx,
  'KR_ETC' => l.stockMarketKrEtc,
  'US' => l.stockMarketUs,
  'US_ETC' => l.stockMarketUsEtc,
  'NASDAQ' => l.stockMarketNasdaq,
  'NYSE' => l.stockMarketNyse,
  'NYSE_AMERICAN' || 'AMEX' => l.stockMarketNyseAmerican,
  'CBOE' => l.stockMarketCboe,
  'OTC' => l.stockMarketOtc,
  'TXSE' => l.stockMarketTxse,
  'SHS' => l.stockMarketShs,
  'SHI' => l.stockMarketShi,
  'SZS' => l.stockMarketSzs,
  'SZI' => l.stockMarketSzi,
  'TSE' => l.stockMarketTse,
  'HKS' => l.stockMarketHks,
  'HNX' => l.stockMarketHnx,
  'HSX' => l.stockMarketHsx,
  _ => code,
};

/// 종목 마스터 기반 종목의 시장 라벨 — 거래소([exchangeCode])가 있으면 거래소, 없으면 시장코드([marketCode]).
String stockExchangeLabel(
  AppLocalizations l, {
  String? exchangeCode,
  required String marketCode,
}) => stockMarketLabel(
  l,
  exchangeCode?.isNotEmpty == true ? exchangeCode! : marketCode,
);

/// 종목 유형 → 로케일 라벨 (웹 `securityType.*` 미러). ETF 는 그대로 노출한다.
String stockSecurityTypeLabel(AppLocalizations l, String securityType) =>
    switch (securityType) {
      'ETF' => 'ETF',
      'INDEX' => l.stockSecurityTypeIndex,
      'WARRANT' => l.stockSecurityTypeWarrant,
      _ => l.stocksInstrumentStock,
    };
