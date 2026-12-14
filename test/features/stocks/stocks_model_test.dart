// 증권 모델(I-13 A.3 · 22 · 11 · 9) — 화면이 아니라 셈만 잰다.
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/stocks/application/stocks_model.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations_ko.dart';

import '../../support/securities_fixtures.dart';

StockWatchGroup group(int id, List<String> symbols) => StockWatchGroup(
  rowId: id,
  groupName: 'g$id',
  sortOrder: id,
  items: [
    for (final s in symbols)
      WatchItem(
        rowId: id * 100 + s.hashCode % 100,
        stockMasterRowId: 1,
        countryCode: 'KR',
        marketCode: 'KOSPI',
        symbol: s,
        nameKr: s,
        securityType: 'STOCK',
        currency: 'KRW',
      ),
  ],
);

void main() {
  test('미국 종목 금액은 달러 그대로, 원화는 원 — 환율이 있으면 원화로 환산해 줄 세운다(Q5-A)', () {
    expect(fmtByCurrency(6185.55, 'USD'), r'$6,185.55');
    expect(fmtByCurrency(8760000, 'KRW'), '8,760,000원');
    final h = holdingsOf([
      holdingOf('KR1', eval: 1000000),
      holdingOf('US1', currency: 'USD', eval: 6185.55),
    ]);
    // 환율 1385.2 → 달러 종목 8,568,... 원 > 1,000,000 원
    expect(holdingsViewOf(h, 1385.2).rows.map((e) => e.symbol), ['US1', 'KR1']);
    // 환율이 없으면 원화 → 외화 묶음 안에서만 큰 순
    expect(holdingsViewOf(h, null).rows.map((e) => e.symbol), ['KR1', 'US1']);
  });

  test('환율이 없으면 원화 → 외화 묶음 안에서만 큰 순, 합계 · 비중은 내지 않는다', () {
    final h = holdingsOf([
      holdingOf('K1', eval: 1000000),
      holdingOf('K2', eval: 3000000),
      holdingOf('U1', currency: 'USD', eval: 5000, pnl: 500),
    ]);
    final v = holdingsViewOf(h, null);
    expect([for (final r in v.rows) r.symbol], ['K2', 'K1', 'U1']);
    expect(v.totalKrw, isNull);
    expect(v.fxMissing, isTrue);
    expect(compositionOf(v, null), isNull);
  });

  test('원화 합계는 서버가 센 값을 그대로 쓴다 — 외화가 없으면 원화 요약이 총액이다', () {
    final mixed = holdingsViewOf(
      holdingsOf([
        holdingOf('K1', eval: 1000000),
        holdingOf('U1', currency: 'USD', eval: 5000),
      ], fx: 1400),
      1400,
    );
    expect(mixed.totalKrw, 1000000 + 5000 * 1400);
    expect(mixed.appliedFxRate, 1400);
    expect(mixed.fxMissing, isFalse);
    expect(mixed.mixed, isTrue);

    final krwOnly = holdingsViewOf(
      holdingsOf([holdingOf('K1', eval: 4000000)]).withoutTotal(),
      null,
    );
    expect(krwOnly.totalKrw, 4000000);
    expect(krwOnly.fxMissing, isFalse);
    expect(krwOnly.mixed, isFalse);
  });

  test('내 투자 요약 — 서버 원화 합계 · 수익률(%) 그대로, 합계가 없으면 원화 요약', () {
    final h = holdingsOf(
      [holdingOf('K1', eval: 1100000, pnl: 100000)],
      totalKrw: const SecuritiesHoldingSummary(
        currency: 'KRW',
        count: 1,
        purchaseAmount: 1000000,
        evalAmount: 1100000,
        profitLoss: 100000,
        profitRate: 10.77,
        dailyProfitLoss: 10000,
        dailyProfitRate: 0.92,
      ),
    );
    final s = investSummaryOf(holdingsViewOf(h, null));
    expect(s.evalAmount, 1100000);
    expect(s.purchaseAmount, 1000000);
    expect(s.pnlPct, 10.77);
    expect(s.dailyPnl, 10000);
    expect(s.dailyPnlPct, 0.92);
    expect(s.count, 1);
  });

  test('구성 비중 — 원화 환산 합이 100, 환율 없이 달러 종목이 있으면 null', () {
    final v = holdingsViewOf(
      holdingsOf([
        holdingOf('KR1', eval: 1000000),
        holdingOf('US1', currency: 'USD', eval: 1000),
      ], fx: 1500),
      1500,
    );
    final comp = compositionOf(v, 1500)!;
    expect(comp.map((e) => e.name), ['US1', 'KR1']);
    expect(comp.first.krwValue, 1500000);
    expect(comp.fold<double>(0, (s, e) => s + e.weightPct), closeTo(100, 1e-9));
    expect(compositionOf(v, null), isNull);
    final krwOnly = holdingsViewOf(
      holdingsOf([holdingOf('KR1', eval: 5)]),
      null,
    );
    expect(compositionOf(krwOnly, null), isNotNull);
  });

  test('같은 코드가 두 통화에 있어도 줄 키가 겹치지 않는다', () {
    final v = holdingsViewOf(
      holdingsOf([
        holdingOf('X', eval: 10),
        holdingOf('X', currency: 'USD', eval: 10),
      ], fx: 1400),
      1400,
    );
    expect({for (final r in v.rows) r.key}.length, 2);
  });

  test('모르는 지수 심볼은 이름이 없다 — "코스닥" 으로 나오지 않는다', () {
    final l = AppLocalizationsKo();
    expect(indexNameOf(l, 'KOSPI'), '코스피');
    expect(indexNameOf(l, 'KOSDAQ'), '코스닥');
    expect(indexNameOf(l, 'KR3Y'), isNull);
  });

  test('환율은 소수 둘째 자리 + 원', () {
    expect(fmtFxRate(1385.2), '1,385.20원');
  });

  test('관심 시세 — 보이는 그룹의 심볼만 합쳐 겹침을 빼고 정렬, 50 넘으면 50 씩 나눈다(22)', () {
    final groups = [
      group(1, ['B', 'A']),
      group(2, ['C', 'A']),
      group(3, ['Z']),
    ];
    expect(visibleSymbols(groups, {1, 2}), ['A', 'B', 'C']);
    expect(visibleSymbols(groups, {}), isEmpty);
    final many = [
      for (var i = 0; i < 120; i++) 'S${i.toString().padLeft(3, '0')}',
    ];
    final chunks = chunkSymbols(many);
    expect(chunks.map((c) => c.length), [50, 50, 20]);
  });

  test('Delta 방향 — 소수 둘째 자리에서 0 이면 변화 없음', () {
    expect(directionOfPct(0.004), StockDirection.flat);
    expect(directionOfPct(0.006), StockDirection.up);
    expect(directionOfPct(-12.3), StockDirection.down);
  });
}

extension on SecuritiesHoldings {
  /// 서버가 원화 합계를 안 준 응답(외화가 없을 때 화면은 원화 요약을 총액으로 쓴다).
  SecuritiesHoldings withoutTotal() =>
      SecuritiesHoldings(items: items, byCurrency: byCurrency);
}
