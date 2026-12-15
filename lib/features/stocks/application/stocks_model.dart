/// 증권 화면의 값 묶음 — 폰 화면과 상세 · 포트폴리오 페이지가 같은 셈을 쓴다(I-13 A.3).
///
/// 화면이 build 안에서 직접 셈하던 것을 꺼냈다. 금액은 숫자로 들고, 글로 만드는 일(원 · 달러 · 가리기)은
/// 화면이 한다. 토스 · 나무 탭이 같은 모양(`securities_dto.dart`)을 받으므로 셈도 하나다 — 통화별 합 · 원화 합계는 서버가 센다.
library;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 증감 방향 — 좋고 나쁨이 아니라 오르내림이다(ds Delta 의 방향).
enum StockDirection { up, down, flat }

StockDirection directionOf(double n) => n > 0
    ? StockDirection.up
    : (n < 0 ? StockDirection.down : StockDirection.flat);

/// 소수 둘째 자리에서 0 으로 반올림되면 변화 없음으로 본다(0.004% 에 화살표를 달지 않는다).
StockDirection directionOfPct(double pct) =>
    directionOf((pct * 100).round() / 100);

// ---- 내 투자 요약 -----------------------------------------------------------

class InvestSummary {
  const InvestSummary({
    required this.evalAmount,
    required this.purchaseAmount,
    required this.pnl,
    required this.pnlPct,
    required this.dailyPnl,
    required this.dailyPnlPct,
    required this.count,
  });

  final int evalAmount;
  final int purchaseAmount;
  final int pnl;
  final double pnlPct;
  final int dailyPnl;
  final double dailyPnlPct;
  final int count;
}

/// 내 투자 요약 — 서버가 센 원화 환산 합계([SecuritiesHoldings.totalKrw])를 그대로 쓴다. 수익률은 서버가 준 % 그대로다.
///
/// 원화 합계는 환율을 하나라도 못 구하면 서버가 null 로 준다 — 그때는 원화 종목 합계로 보인다(외화 종목이 빠진다는 것은
/// 화면의 "지금 시세가 아니다" 띠가 아니라 비중 · 정렬의 환율 안내가 말한다).
InvestSummary investSummaryOf(HoldingsView view) {
  final s = view.totalSummary ?? view.krw;
  return InvestSummary(
    evalAmount: (s?.evalAmount ?? 0).round(),
    purchaseAmount: (s?.purchaseAmount ?? 0).round(),
    pnl: (s?.profitLoss ?? 0).round(),
    pnlPct: s?.profitRate ?? 0,
    dailyPnl: (s?.dailyProfitLoss ?? 0).round(),
    dailyPnlPct: s?.dailyProfitRate ?? 0,
    count: view.count,
  );
}

// ---- 보유 줄 · 구성 -------------------------------------------------------------

/// 보유 한 줄의 원화 환산 평가금액 — 원화는 그대로, 달러는 환율을 곱한다. 환율이 없거나 그 밖의 통화면 null.
double? holdingKrwValue(SecuritiesHolding h, double? fxRate) {
  final v = h.evalAmount ?? 0;
  if (h.currency == 'KRW' || h.currency.isEmpty) return v;
  if (h.currency == 'USD') {
    return (fxRate != null && fxRate > 0) ? v * fxRate : null;
  }
  return null;
}

/// 보유 화면 모델 — 토스 · 나무 탭과 상세 · 포트폴리오가 같은 셈을 쓴다. 합산(통화별 요약 · 원화 합계)은 서버가 했다.
class HoldingsView {
  const HoldingsView({
    required this.rows,
    required this.krw,
    required this.usd,
    required this.totalSummary,
    required this.appliedFxRate,
  });

  static const empty = HoldingsView(
    rows: [],
    krw: null,
    usd: null,
    totalSummary: null,
    appliedFxRate: null,
  );

  /// 보유 행 — 환율이 있으면 원화 환산 큰 순, 없으면 원화 → 외화 묶음 안에서만 큰 순.
  final List<SecuritiesHolding> rows;
  final SecuritiesHoldingSummary? krw;
  final SecuritiesHoldingSummary? usd;

  /// 서버가 센 원화 환산 합계 — 외화가 있는데 환율을 못 구했으면 null.
  final SecuritiesHoldingSummary? totalSummary;

  /// 외화 행을 원화로 셀 때 쓴 환율(달러) — 외화가 없거나 환율이 없으면 null.
  final double? appliedFxRate;

  int get count => rows.length;
  bool get mixed => krw != null && usd != null;
  bool get _hasForeign => rows.any((r) => r.currency != 'KRW');

  /// 원화 환산 총액 — 외화가 없으면 원화 합계, 외화가 있는데 서버가 합계를 못 냈으면 null.
  double? get totalKrw =>
      totalSummary?.evalAmount ?? (_hasForeign ? null : krw?.evalAmount);

  /// 외화 보유가 있는데 환율이 없어 총액 · 비중을 못 낸 상태.
  bool get fxMissing =>
      _hasForeign && (totalKrw == null || appliedFxRate == null);
}

/// 보유 응답과 환율을 화면 모델로. 응답이 없으면(받는 중 · 실패) 빈 모델.
HoldingsView holdingsViewOf(SecuritiesHoldings? holdings, double? fxRate) {
  if (holdings == null) return HoldingsView.empty;
  final fx = (fxRate != null && fxRate.isFinite && fxRate > 0) ? fxRate : null;
  final items = holdings.items;
  int byEvalDesc(SecuritiesHolding a, SecuritiesHolding b) =>
      (b.evalAmount ?? 0).compareTo(a.evalAmount ?? 0);
  final List<SecuritiesHolding> rows;
  if (fx != null) {
    final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
    indexed.sort((a, b) {
      final va = holdingKrwValue(a.$2, fx);
      final vb = holdingKrwValue(b.$2, fx);
      if (va == null && vb == null) return a.$1.compareTo(b.$1);
      if (va == null) return 1;
      if (vb == null) return -1;
      final c = vb.compareTo(va);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    rows = [for (final e in indexed) e.$2];
  } else {
    rows = [
      ...(items.where((r) => r.currency == 'KRW').toList()..sort(byEvalDesc)),
      ...(items.where((r) => r.currency != 'KRW').toList()..sort(byEvalDesc)),
    ];
  }
  final hasUsd = items.any((r) => r.currency == 'USD');
  return HoldingsView(
    rows: rows,
    krw: holdings.summaryOf('KRW'),
    usd: holdings.summaryOf('USD'),
    totalSummary: holdings.totalKrw,
    appliedFxRate: hasUsd ? fx : null,
  );
}

class CompositionSlice {
  const CompositionSlice({
    required this.symbol,
    required this.name,
    required this.krwValue,
    required this.weightPct,
  });

  final String symbol;
  final String name;
  final double krwValue;
  final double weightPct;
}

/// 구성 비중 — 원화 환산으로 센다. 원화로 셀 수 없는 종목이 있으면(환율 없음) null(도넛 대신 안내).
List<CompositionSlice>? compositionOf(HoldingsView view, double? fxRate) {
  final values = <(SecuritiesHolding, double)>[];
  for (final h in view.rows) {
    final v = holdingKrwValue(h, fxRate);
    if (v == null) return null;
    if (v > 0) values.add((h, v));
  }
  final total = values.fold<double>(0, (s, e) => s + e.$2);
  if (total <= 0) return const [];
  values.sort((a, b) => b.$2.compareTo(a.$2));
  return [
    for (final e in values)
      CompositionSlice(
        symbol: e.$1.key,
        name: e.$1.displayName,
        krwValue: e.$2,
        weightPct: e.$2 / total * 100,
      ),
  ];
}

/// 시장 띠의 장 상태를 읽을 대표 종목 — 시장마다 하나(보유 첫 종목, 없으면 관심 첫 종목).
/// 대표가 없는 시장은 null(그 시장 항목을 그리지 않는다). 같은 종목이 관심 시세에 있으면 서버 캐시에 맞는다.
///
/// **한번 정한 대표는 그 종목이 후보에 남아 있는 동안 바꾸지 않는다**([prevKr] · [prevUs]) — 환율이 도착하거나 평가금액이 움직여
/// 보유 정렬이 바뀌어도 키가 바뀌어 장 상태 줄이 Skeleton 으로 깜빡이고 새 키를 또 부르지 않게 한다(M14).
({String? kr, String? us}) marketRepresentatives(
  HoldingsView view,
  List<StockWatchGroup> groups, {
  String? prevKr,
  String? prevUs,
}) {
  final krCands = <String>[
    for (final r in view.rows)
      if (r.currency == 'KRW') r.symbol,
    for (final g in groups)
      for (final i in g.items)
        if (i.countryCode == 'KR') i.symbol,
  ];
  final usCands = <String>[
    for (final r in view.rows)
      if (r.currency == 'USD') r.symbol,
    for (final g in groups)
      for (final i in g.items)
        if (i.countryCode == 'US') i.symbol,
  ];
  String? pick(List<String> cands, String? prev) =>
      (prev != null && cands.contains(prev)) ? prev : cands.firstOrNull;
  return (kr: pick(krCands, prevKr), us: pick(usCands, prevUs));
}

// ---- 표기 --------------------------------------------------------------------

/// 통화별 가격 표기 — KRW=원화, USD=$ 소수 2자리, 그 외(CNY·JPY 등)=값+통화코드.
String fmtByCurrency(double price, String currency) {
  // 통화를 아직 모르면(응답 전) 숫자만 — "190원" 처럼 틀린 단위를 붙이지 않는다(M10)
  if (currency.isEmpty) {
    final cents = (price * 100).round();
    final frac = (cents % 100).abs();
    return frac == 0
        ? krw(cents ~/ 100)
        : '${krw(cents ~/ 100)}.${frac.toString().padLeft(2, '0')}';
  }
  if (currency == 'USD') {
    final fixed = price.abs().toStringAsFixed(2);
    final dot = fixed.indexOf('.');
    final body =
        '${krw(int.parse(fixed.substring(0, dot)))}${fixed.substring(dot)}';
    return price < 0 ? '${joinSign(kMinus)}\$$body' : '\$$body';
  }
  if (currency == 'KRW') return krwSigned(price.round(), false, unit: true);
  final cents = (price * 100).round();
  final whole = cents ~/ 100;
  final frac = (cents % 100).abs();
  final fracStr = frac == 0
      ? ''
      : (frac % 10 == 0
            ? '.${frac ~/ 10}'
            : '.${frac.toString().padLeft(2, '0')}');
  return '${krw(whole)}$fracStr $currency';
}

/// 지수 포인트 표기 — 천단위 구분 + 소수 2자리(뒤 0 은 생략). 통화 기호가 없다.
String fmtIndexPoint(double v) {
  final cents = (v * 100).round();
  final whole = cents ~/ 100;
  final frac = (cents % 100).abs();
  if (frac == 0) return krw(whole);
  return frac % 10 == 0
      ? '${krw(whole)}.${frac ~/ 10}'
      : '${krw(whole)}.${frac.toString().padLeft(2, '0')}';
}

/// 환율 표기 — "1,385.20원"(소수 둘째 자리 고정).
String fmtFxRate(double v) {
  final fixed = v.toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  final whole = int.parse(fixed.substring(0, dot));
  final body = '${krw(whole)}${fixed.substring(dot)}';
  return localeIsEn() ? '₩$body' : '$body원';
}

/// 지수 이름 — 심볼로 찾고, 모르는 심볼이면 null(그리지 않는다. 다른 지표가 와도 "코스닥" 이 되지 않는다).
String? indexNameOf(AppLocalizations l, String symbol) => switch (symbol) {
  'KOSPI' => l.stockMarketKospi,
  'KOSDAQ' => l.stockMarketKosdaq,
  _ => null,
};

// ---- 관심 그룹 시세 호출 (I-13 22) --------------------------------------------

/// 서버 다건 시세 상한 — 토스는 코드에 상한이 없어 같은 값을 쓴다.
const int kPriceBatchMax = 50;

/// 보이는 그룹들의 심볼 — 겹침을 빼고 정렬한다.
List<String> visibleSymbols(List<StockWatchGroup> groups, Set<int> visibleIds) {
  final set = <String>{};
  for (final g in groups) {
    if (visibleIds.contains(g.rowId)) {
      for (final i in g.items) {
        set.add(i.symbol);
      }
    }
  }
  return set.toList()..sort();
}

/// 50 씩 나눈다.
List<List<String>> chunkSymbols(List<String> symbols, [int size = 50]) => [
  for (var i = 0; i < symbols.length; i += size)
    symbols.sublist(i, i + size > symbols.length ? symbols.length : i + size),
];

/// 체결 시각 — 서버 글을 오전 · 오후 12시간으로("오후 1:00"). **초는 쓰지 않는다**(DESIGN.md:3676).
/// 오프셋이 붙어 오면(`+09:00` · `-04:00` · `Z`) 순간으로 읽어 **한국 시각**으로, 없으면("10:11:12") 쓰인 벽시계 그대로.
/// 읽을 수 없으면 받은 글 그대로. 웹 `tradeClock` 과 같은 규칙.
String clock12Minutes(String raw) {
  String fmt(int h, int min) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = min.toString().padLeft(2, '0');
    return localeIsEn()
        ? '$h12:$mm$kDayPeriodSpace${h < 12 ? 'AM' : 'PM'}'
        : '${h < 12 ? '오전' : '오후'} $h12:$mm';
  }

  if (RegExp(r'(?:Z|[+-]\d{2}:?\d{2})$').hasMatch(raw)) {
    final inst = DateTime.tryParse(raw);
    if (inst != null) {
      final kst = inst.toUtc().add(const Duration(hours: 9));
      return fmt(kst.hour, kst.minute);
    }
  }
  final m = RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?').firstMatch(raw);
  if (m == null) return raw;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return raw;
  return fmt(h, min);
}

/// 오늘 시세의 오늘 봉 — **그 시장의 오늘**([marketToday])인 가장 최근 봉, 없으면 null(M11).
/// 기기 날짜가 아니라 시장 날짜로 견준다 — 미국 종목은 한국 0~5시(미국 장중)에 일봉 날짜가 현지 날짜라 기기 날짜와 어긋나
/// 시가 · 고가 · 저가 · 거래량 줄이 사라지던 것을 막는다. 봉 순서는 믿지 않는다(최신순으로 온다).
SecuritiesCandle? todayBarOf(
  List<SecuritiesCandle> candles,
  String symbol,
  DateTime nowUtc,
) {
  final today = marketToday(symbol, nowUtc);
  SecuritiesCandle? best;
  var bestKey = '';
  for (final c in candles) {
    final key = candleDay(c.timestamp, symbol);
    if (key == today && c.timestamp.compareTo(bestKey) >= 0) {
      best = c;
      bestKey = c.timestamp;
    }
  }
  return best;
}

/// 봉 하나의 시장 날짜 `YYYY-MM-DD` — 오프셋이 붙은 시각은 순간 → 시장 시간대 날짜, 아니면 앞 10자리.
String candleDay(String ts, String symbol) {
  if (RegExp(r'T.*(?:Z|[+-]\d{2}:?\d{2})$').hasMatch(ts)) {
    final inst = DateTime.tryParse(ts);
    if (inst != null) return _dateIn(symbol, inst.toUtc());
  }
  return ts.length >= 10 ? ts.substring(0, 10) : ts;
}

/// 미국 동부가 서머타임(EDT, UTC−4)인가 — **3월 둘째 일요일 02:00(표준시, 07:00 UTC) ~ 11월 첫째 일요일 02:00(EDT, 06:00 UTC)**.
/// 4~10월로 어림하면 3월 둘째 일요일 ~ 말일 · 11월 첫째 일요일 전에 현지 자정 봉(`T00:00:00-04:00`)이 전날로 밀린다(N2).
@visibleForTesting
bool isUsEasternDst(DateTime utc) {
  final u = utc.toUtc();
  DateTime nthSunday(int month, int n) {
    var d = DateTime.utc(u.year, month, 1);
    var count = 0;
    while (true) {
      if (d.weekday == DateTime.sunday && ++count == n) return d;
      d = d.add(const Duration(days: 1));
    }
  }

  final start = nthSunday(3, 2).add(const Duration(hours: 7));
  final end = nthSunday(11, 1).add(const Duration(hours: 6));
  return !u.isBefore(start) && u.isBefore(end);
}

String _dateIn(String symbol, DateTime utc) {
  final us = RegExp(r'^[A-Za-z]').hasMatch(symbol);
  final shift = us
      ? Duration(hours: isUsEasternDst(utc) ? -4 : -5)
      : const Duration(hours: 9);
  final d = utc.add(shift);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// 그 시장의 오늘(`YYYY-MM-DD`) — 국내는 한국 날짜, 미국 심볼(영문으로 시작)은 동부 날짜(서머타임은 3월 둘째 일요일 ~ 11월 첫째 일요일 규칙으로
/// 계산한다). 한국 0~5시(미국 장중)에 오늘 봉을 전일로 읽지 않게 한다(H6).
String marketToday(String symbol, DateTime nowUtc) =>
    _dateIn(symbol, nowUtc.toUtc());
