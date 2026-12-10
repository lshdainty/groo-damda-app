// 토스 종목 상세 — 차트가 열리지 못하면 아래 기간 칩(1일 · 1주 · 1개월 · 3개월 · 1년)도 걷는다.
// 기간은 차트만 바꾼다 — 바꿀 차트가 없으면 누를 수 있는데 아무 일도 하지 않는 컨트롤이 된다. 실패 화면에는 [다시 시도] 하나만.
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>`.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/toss_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/toss_stocks_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/segmented_control/p_segmented_control.dart';
import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

/// 차트 토큰 — [fail] 이면 500, 아니면 답하지 않는다(여는 중에 머문다).
class _ChartAdapter implements HttpClientAdapter {
  _ChartAdapter({required this.fail});
  bool fail;
  var calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls++;
    if (!fail) return Completer<ResponseBody>().future;
    return Future.value(
      ResponseBody.fromString(
        '{}',
        500,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  }

  @override
  void close({bool force = false}) {}
}

final _periodChips = find.byWidgetPredicate(
  (w) => w is PSegmentedControl && w.semanticLabel == '종목 상세',
);

Future<_ChartAdapter> _pump(WidgetTester tester, {required bool fail}) async {
  tester.view.physicalSize = const Size(360 * 3, 1000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final adapter = _ChartAdapter(fail: fail);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        dioProvider.overrideWith(
          (ref) async => Dio()..httpClientAdapter = adapter,
        ),
        tossHoldingsProvider.overrideWith((ref) async => null),
        tossExchangeRateProvider.overrideWith((ref) async => null),
        watchGroupsProvider.overrideWith((ref) async => <StockWatchGroup>[]),
        tossPricesProvider.overrideWith((ref, k) async => <TossPrice>[]),
        prevCloseProvider.overrideWith((ref, s) async => null),
        tossStockInfoProvider.overrideWith((ref, s) async => null),
        tossWarningsProvider.overrideWith(
          (ref, s) async => <TossStockWarning>[],
        ),
        tossOrderbookProvider.overrideWith((ref, s) async => null),
        tossTradesProvider.overrideWith((ref, s) async => null),
        tossCandlesProvider.overrideWith((ref, a) async => null),
        tossPriceLimitsProvider.overrideWith((ref, s) async => null),
        tossTodayCandlesProvider.overrideWith((ref, s) async => null),
        tossInvestorProvider.overrideWith((ref, s) async => const []),
        stockSearchProvider.overrideWith((ref, q) async => const []),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RepaintBoundary(
          key: offlineShotKey,
          child: const TossStockDetailPage(symbol: 'A900001'),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  return adapter;
}

void main() {
  setUpAll(loadOfflineShotFonts);

  testWidgets('차트가 열리지 못하면 기간 칩을 걷는다 — 차트 실패 한 문장 + [다시 시도]', (tester) async {
    await _pump(tester, fail: true);
    await offlineShot(tester, 'app_toss_detail_chart_failed');
    expect(findText('차트를 불러오지 못했어요.'), findsOneWidget);
    expect(_periodChips, findsNothing, reason: '차트 실패 아래 기간 칩이 홀로 남았다');
    expect(findText('1주'), findsNothing);
  });

  testWidgets('차트를 여는 중이면 기간 칩이 있다', (tester) async {
    await _pump(tester, fail: false);
    expect(_periodChips, findsOneWidget);
  });

  testWidgets('[다시 시도] 로 다시 여는 동안은 칩이 돌아온다(차트 실패가 걷혔다)', (tester) async {
    final a = await _pump(tester, fail: true);
    expect(_periodChips, findsNothing);
    final before = a.calls;
    // 이번에는 토큰이 오는 중에 머문다 — 차트를 여는 중
    a.fail = false;
    await tester.tap(findText('다시 시도'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(a.calls, greaterThan(before));
    expect(findText('차트를 불러오지 못했어요.'), findsNothing);
    expect(_periodChips, findsOneWidget);
  });
}
