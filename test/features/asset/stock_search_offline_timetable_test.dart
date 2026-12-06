// 종목 추가 검색의 오프라인 시간표 — 연결 오류면 0 ~ 1초 이전 결과, 1초 스켈레톤, 1 · 2초 뒤 다시 시도한 끝(약 3초)에 실패 +
// 다시 시도. 오래 걸림 글(5초)은 없다(skeleton.md 시간표 "연결이 없다고 확실히 알면 약 3초", groo-design #292).
//
// QA 2026-12-06 D1: 'aapl' 결과를 띄운 뒤 비행기 모드로 'msft' 를 치면 요청이 15ms 만에 실패하고 다시 시도는 0회 — 이전 결과가
// 약 0.2초 만에 실패 + Retry 로 바뀌었다. 종목 마스터 검색(`/stocks`)이 증권사 조회처럼 "다시 보내지 않는 경로"
// (`kSecuritiesPathPrefixes`)에 들어 있었다. 서버는 자기 DB(stock_master)만 읽는다 — 증권사 유량과 상관없는 일반 읽기다.
//
// provider · 저장소를 덮지 않는다 — 진짜 저장소가 앱과 같은 읽기 다시 시도(경로 목록 포함)를 단 dio 를 탄다. 시간은 가짜 시계.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stocks_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

/// 종목 마스터 검색 서버 — 망이 끊기면 dio 가 내는 연결 오류(Failed host lookup)를 낸다.
class _Server implements HttpClientAdapter {
  bool offline = false;
  final asked = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked.add('${options.path}?${options.queryParameters['keyword']}');
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Failed host lookup: api.hangroo.io',
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'content': [
            {
              'countryCode': 'US',
              'marketCode': 'NASDAQ',
              'symbol': 'AAPL',
              'nameKr': '애플',
              'nameEn': 'Apple',
              'securityType': 'STOCK',
              'currency': 'USD',
            },
          ],
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<_Server> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _Server();
  final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
    ..httpClientAdapter = server;
  // 앱(dioProvider)과 같은 읽기 다시 시도 — 같은 경로 목록
  dio.interceptors.insert(
    0,
    ReadRetryInterceptor(dio, noRetryPathPrefixes: kSecuritiesPathPrefixes),
  );
  await tester.pumpWidget(
    ProviderScope(
      retry: appProviderRetry,
      overrides: [
        stocksRepositoryProvider.overrideWith(
          (ref) async => StocksRepository(dio),
        ),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () =>
                      showStockAddPicker(ctx, excludeSymbols: const {}),
                  child: const Text('열기'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findPlain('열기'));
  await tester.pumpAndSettle();
  return server;
}

final _skeleton = find.byKey(const ValueKey('searchable-list-skeleton'));

void main() {
  late AppLocalizations ko;
  setUpAll(() async {
    ko = await AppLocalizations.delegate.load(const Locale('ko'));
    await loadOfflineShotFonts();
  });

  testWidgets(
    'aapl 결과를 띄운 뒤 오프라인으로 msft — 1초까지 이전 결과, 1초 스켈레톤, 약 3초 실패 + 다시 시도, 5초 글 없음',
    (tester) async {
      final server = await _pump(tester);
      await tester.enterText(find.byType(TextField), 'aapl');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findPlain('애플'), findsOneWidget, reason: '전제 — 이전 결과');

      server.offline = true;
      server.asked.clear();
      await tester.enterText(find.byType(TextField), 'msft');
      // 마지막 입력 뒤 300ms 에 보낸다 — 여기부터 시계를 잰다
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(Duration.zero);
      await tester.pump(Duration.zero);
      expect(server.asked, ['/stocks?msft']);

      // 시점마다 본 것을 적어 두고 끝에 맞춘다 — 고치기 전 코드로 돌려도 그림이 시점마다 남는다
      bool failed() => findPlain(ko.assetSearchFailed).evaluate().isNotEmpty;
      bool previous() => findPlain('애플').evaluate().isNotEmpty;
      bool skeleton() => _skeleton.evaluate().isNotEmpty;

      // 0.5초 — 이전 결과를 그대로 둔다(실패로 바뀌지 않는다)
      await tester.pump(const Duration(milliseconds: 500));
      await offlineShot(tester, 'd1_0_5s');
      final at05 = (failed: failed(), previous: previous());

      // 1.3초 — 줄 스켈레톤
      await tester.pump(const Duration(milliseconds: 800));
      await offlineShot(tester, 'd1_1_3s');
      final at13 = (
        failed: failed(),
        previous: previous(),
        skeleton: skeleton(),
      );

      // 2.8초 — 아직 다시 시도 중(1초 · 2초 뒤 두 번)
      await tester.pump(const Duration(milliseconds: 1500));
      final at28 = failed();

      // 3.3초 — 다시 시도한 끝에 실패 + 다시 시도
      await tester.pump(const Duration(milliseconds: 500));
      final at33 = (
        failed: failed(),
        retry: findPlain(ko.actionRetry).evaluate().isNotEmpty,
      );
      final asked = [...server.asked];
      // 그림은 실패 안내가 다 나타난 뒤(바뀌는 움직임) — 3.6초
      await tester.pump(const Duration(milliseconds: 300));
      await offlineShot(tester, 'd1_3_6s');

      // 6초 — 오래 걸림 글은 없다(끊긴 것이지 느린 것이 아니다), 실패는 그대로
      await tester.pump(const Duration(milliseconds: 2400));
      final at6 = (
        slow: findPlain(ko.dsLoadingSlow).evaluate().isNotEmpty,
        failed: failed(),
      );

      expect(at05, (failed: false, previous: true), reason: '0.5초 — 이전 결과');
      expect(at13, (
        failed: false,
        previous: false,
        skeleton: true,
      ), reason: '1.3초 — 스켈레톤(이전 결과는 1초까지)');
      expect(at28, isFalse, reason: '2.8초 — 아직 다시 시도 중');
      expect(at33, (failed: true, retry: true), reason: '3.3초 — 실패 + 다시 시도');
      expect(asked, [
        '/stocks?msft',
        '/stocks?msft',
        '/stocks?msft',
      ], reason: '연결 오류 — 1초 · 2초 뒤 두 번 다시 보낸다');
      expect(at6, (slow: false, failed: true), reason: '6초 — 오래 걸림 글 없음');
      await tester.pump(const Duration(seconds: 10));
    },
  );
}
