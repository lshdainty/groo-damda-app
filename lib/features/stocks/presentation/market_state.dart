/// 장 상태 줄의 글 — 서버 `GET /securities/market-status` · 시세의 `marketState` 를 사람 말로. 보이는 시각은 모두 한국 시각이다.
///
/// 장 상태는 앱이 계산하지 않는다 — 토스는 서버가 장 일정과 지금 시각으로 상태를 정하고, 나무는 시세에 딸려 온다.
/// 두 증권사가 같은 어휘(`SecuritiesMarketState`)를 쓰므로 글도 한 함수가 만든다.
library;

import 'package:flutter/foundation.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 장 상태가 읽는 시각 — 제품은 실제 시각 그대로, 시험 · 하네스만 고정한다(통계의 `statsNow` 와 같은 방식).
/// 고정했으면 시험이 끝날 때 되돌린다(벽시계와 섞이면 다음 날부터 조용히 깨진다).
@visibleForTesting
DateTime Function() stocksNow = DateTime.now;

/// 지금 시각 — 제품 코드는 [stocksNow] 를 직접 부르지 않고 이 함수로 읽는다(시험용 변수라 분석기가 막는다).
DateTime stocksClock() => stocksNow();

const _kst = Duration(hours: 9);

/// 보이는 시각은 모두 한국 시각.
DateTime stocksKstNow() => stocksNow().toUtc().add(_kst);

/// 장 상태 → 시장 띠 글. 모르는 값은 null(그 시장 항목을 그리지 않는다).
///
/// - `REGULAR` 는 "장중 · {지금}" — 열려 있는 것은 정규장뿐이다.
/// - `BEFORE_OPEN` 은 그날 정규장 시작([regularOpen], 오프셋 ISO)을 알면 "{시각} 개장", 모르면 "개장 전".
/// - `CLOSED` 는 상태를 정한 거래일([date])이 있는데 정규장이 없으면(그날 휴장) "휴장", 아니면 "장 마감".
///
/// 토스는 서버가 [date] · [regularOpen] 을 채우고, 나무는 상태만 준다(나무 줄에는 개장 시각 · 휴장이 없다).
({bool open, String text})? marketStateText(
  AppLocalizations l,
  String? state, {
  String? date,
  String? regularOpen,
}) {
  switch (state) {
    case 'REGULAR':
      return (
        open: true,
        text: l.stocksMarketTrading(timeOfDay12(stocksKstNow())),
      );
    case 'PRE':
      return (open: false, text: l.stocksMarketPre);
    case 'AFTER':
      return (open: false, text: l.stocksMarketAfter);
    case 'DAYTIME':
      return (open: false, text: l.stocksMarketDaytime);
    case 'SINGLE_PRICE':
      return (open: false, text: l.stocksMarketSinglePrice);
    case 'HALTED':
      return (open: false, text: l.stocksMarketHalted);
    case 'BEFORE_OPEN':
      final open = regularOpen == null ? null : DateTime.tryParse(regularOpen);
      return (
        open: false,
        text: open == null
            ? l.stocksMarketBeforeOpen
            : l.stocksMarketOpensAt(timeOfDay12(open.toUtc().add(_kst))),
      );
    case 'CLOSED':
      return (
        open: false,
        text: date != null && regularOpen == null
            ? l.stocksMarketHoliday
            : l.stocksMarketClosed,
      );
  }
  return null;
}
