// 차트 실패 — 제목 "차트를 불러오지 못했어요"(상태 한 줄이라 마침표 없음) + 설명 "잠시 뒤 다시 시도해주세요." + [다시 시도].
// 웹 ChartBlock(BandFailure · common:loadFailedDesc)과 같은 글이다(result-section.md "글"). 오프라인이면 다른 구역 실패처럼
// 제목은 그대로 두고 설명만 "인터넷 연결을 확인하고 다시 시도해주세요." 다(groo-design #340 — Result Section 이 가른다). 망 오류
// 글 두 갈래(networkErrOffline)는 스낵바 · Callout 몫이다. 오류 코드 · 서버 글 · 예외 글은 사용자에게 내지 않는다(디버그 로그로만).
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>` — 서버 실패 · 오프라인 두 장면.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/stocks/presentation/chart_web_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

/// 토큰 발급이 [respond] 대로 끝나는 Dio — 호출 횟수를 센다.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final ResponseBody Function(RequestOptions) respond;
  var calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

Future<_Adapter> _pump(
  WidgetTester tester,
  ResponseBody Function(RequestOptions) respond, {
  Locale locale = const Locale('ko'),
}) async {
  final adapter = _Adapter(respond);
  final dio = Dio()..httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [dioProvider.overrideWith((ref) async => dio)],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: Scaffold(
          body: RepaintBoundary(
            key: offlineShotKey,
            child: const ColoredBox(
              color: Color(0xFFFFFFFF),
              child: ChartWebView(
                symbol: '005930',
                isUs: false,
                range: '1D',
                height: kStockChartWebViewHeight,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return adapter;
}

ResponseBody _status(int code, String body) => ResponseBody.fromString(
  body,
  code,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// 망이 끊겨 응답이 없다(Dio connectionError).
ResponseBody _noConnection(RequestOptions o) => throw DioException(
  requestOptions: o,
  type: DioExceptionType.connectionError,
);

void main() {
  setUpAll(loadOfflineShotFonts);
  tearDown(() => DeviceConnectivity.debugOffline = false);

  testWidgets('토큰 발급이 500 으로 실패 — 제목(마침표 없음) + 설명 + [다시 시도], 서버 글 · 코드 없음', (
    tester,
  ) async {
    final a = await _pump(
      tester,
      (_) => _status(500, '{"message":"SERVER-LEAK-메시지"}'),
    );
    await offlineShot(tester, 'app_chart_fail_server');
    expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
    expect(
      findText('차트를 불러오지 못했어요.'),
      findsNothing,
      reason: '제목은 상태 한 줄 — 마침표 없음',
    );
    expect(findText('잠시 뒤 다시 시도해주세요.'), findsOneWidget);
    expect(findText('다시 시도'), findsOneWidget);
    expect(findTextContaining('SERVER-LEAK'), findsNothing);
    expect(findTextContaining('500'), findsNothing);
    expect(findTextContaining('토큰'), findsNothing);
    expect(a.calls, 1);

    await tester.tap(findText('다시 시도'));
    await tester.pumpAndSettle();
    expect(a.calls, 2, reason: '[다시 시도] 가 토큰부터 다시 받는다');
    expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
    expect(findText('잠시 뒤 다시 시도해주세요.'), findsOneWidget);
  });

  testWidgets(
    '오프라인 — 다른 구역 실패처럼 제목 그대로 · 설명만 연결 글 + [다시 시도](망 오류 글 두 갈래는 쓰지 않는다)',
    (tester) async {
      DeviceConnectivity.debugOffline = true;
      final a = await _pump(tester, _noConnection);
      await offlineShot(tester, 'app_chart_fail_offline');
      expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
      expect(findText('인터넷 연결을 확인하고 다시 시도해주세요.'), findsOneWidget);
      expect(findText('잠시 뒤 다시 시도해주세요.'), findsNothing);
      expect(findText('다시 시도'), findsOneWidget);
      expect(findTextContaining('인터넷에 연결돼 있지 않아요'), findsNothing);
      expect(findTextContaining('서버에 연결하지 못했어요'), findsNothing);

      await tester.tap(findText('다시 시도'));
      await tester.pumpAndSettle();
      expect(a.calls, 2);
      expect(findText('인터넷 연결을 확인하고 다시 시도해주세요.'), findsOneWidget);
    },
  );

  testWidgets('영어 — 웹과 같은 글(제목 마침표 없음 + "Please try again in a moment.")', (
    tester,
  ) async {
    await _pump(tester, (_) => _status(500, '{}'), locale: const Locale('en'));
    expect(findText("Couldn't load the chart"), findsOneWidget);
    expect(findText('Please try again in a moment.'), findsOneWidget);
    expect(findText('Retry'), findsOneWidget);
  });

  testWidgets('토큰이 비어 있어도 같은 글', (tester) async {
    await _pump(tester, (_) => _status(200, '{"data":{"token":""}}'));
    expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
    expect(findText('잠시 뒤 다시 시도해주세요.'), findsOneWidget);
    expect(findTextContaining('토큰 발급 실패'), findsNothing);
  });

  testWidgets('응답이 이상해도(예외) 개발 용어 없이 같은 글', (tester) async {
    await _pump(tester, (_) => throw StateError('boom-internal'));
    expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
    expect(findTextContaining('boom-internal'), findsNothing);
    expect(findTextContaining('초기화'), findsNothing);
  });

  testWidgets('글자 200% · 폭 360 — 실패 칸이 넘치지 않고 [다시 시도] 가 화면 안에서 눌린다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adapter = _Adapter((_) => _status(500, '{}'));
    final dio = Dio()..httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWith((ref) async => dio)],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ChartWebView(
                symbol: '005930',
                isUs: false,
                range: '1D',
                height: kStockChartWebViewHeight,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '212 고정 칸이면 46px 넘쳤다');
    expect(findText('차트를 불러오지 못했어요'), findsOneWidget);
    expect(findText('잠시 뒤 다시 시도해주세요.'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('chart-load-failed'))).height,
      greaterThan(0),
    );
    await tester.tap(findText('다시 시도'));
    await tester.pumpAndSettle();
    expect(adapter.calls, 2);
  });
}
