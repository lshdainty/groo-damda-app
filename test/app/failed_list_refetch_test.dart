// 값 없이 실패한 목록을 다시 받는 때 — 시트(폼)를 새로 열 때 · 망이 돌아왔을 때.
//
// QA(iOS, 실제 망 끊김): 앱을 켤 때 카테고리 목록을 못 받으면 인터넷이 돌아온 뒤에도 거래 수정 폼의 카테고리가 "…" 로 남았다.
// 1시간 뒤 폼을 네 번 새로 열어도 그대로였고, 줄을 눌러 연 고르기 시트의 [다시 시도] 로만 풀렸다. 앱 세션 캐시(FutureProvider)가
// 실패도 쥐고 있어, 탭을 옮기거나 앱을 접었다 펴기 전에는 아무도 다시 받지 않았다.
//
// 진짜 `GrooDamdaApp` 을 `SessionScope` 아래 띄우고 가짜 서버가 망을 끊는다. 읽기 다시 시도(1초 · 2초)는 앱과 같은 인터셉터라
// "받기 한 번" 이 실패하면 요청은 셋이다. 요청 수도 센다 — 여는 횟수보다 많이 받으면 안 된다.
import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/app.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import '../support/offline_shot.dart';
import '../support/plain_text.dart';

const _categories = '/expense/categories';
const _assets = '/assets';
const _presets = '/expense-templates';
const _calendars = '/calendar/calendars';

const _tx = Expense(
  rowId: 77,
  categoryRowId: 5,
  assetRowId: 10,
  expenseType: 'EXPENSE',
  amount: 7000,
  expenseDate: '2026-12-31T12:00:00',
  merchant: '분식집',
);

enum _Net { ok, offline, serverError }

class _Server implements HttpClientAdapter {
  _Net net = _Net.offline;
  final asked = <String>[];

  /// 저장한 새 일정의 본문.
  Map<String, dynamic>? savedEvent;

  /// 함께 쓰는 상대의 기본 캘린더도 온다 — 목록은 순서 값 · 번호 차례라 먼저 만든 사람의 것이 앞이다.
  bool sharedDefaultFirst = false;

  int count(String path) => asked.where((p) => p == path).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    asked.add(path);
    if (net == _Net.offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Failed host lookup: api.hangroo.io',
      );
    }
    if (path == '/calendar/event' && options.method == 'POST') {
      savedEvent = options.data as Map<String, dynamic>;
    }
    final ok = net == _Net.ok;
    final Object data = switch (path) {
      _categories => {
        'categories': [
          {'rowId': 5, 'categoryName': '식비', 'expenseType': 'EXPENSE'},
        ],
      },
      _assets => {
        'assets': [
          {
            'rowId': 10,
            'assetName': '주거래 통장',
            'assetType': 'BANK_ACCOUNT',
            'balance': 1000000,
          },
        ],
      },
      _presets => {'templates': <Object>[]},
      _calendars => {
        'calendars': [
          if (sharedDefaultFirst)
            {
              'rowId': 2,
              'calendarName': '함께 일정',
              'isDefault': true,
              'isShared': true,
              'isOwner': false,
              'myRole': 'EDIT',
            },
          {'rowId': 3, 'calendarName': '집안일', 'isDefault': true},
        ],
      },
      '/calendar/event' => {
        'rowId': 1,
        'userRowId': 1,
        'title': '모임',
        'eventType': 'PERSONAL',
        'startDate': '2026-12-31T00:00:00',
        'endDate': '2026-12-31T23:59:59',
      },
      '/calendar/events' => {'events': <Object>[]},
      '/expenses' => {'expenses': <Object>[]},
      '/expense/budgets' => {'budgets': <Object>[]},
      '/expenses/summary/range' => {
        'startDate': '2026-12-01',
        'endDate': '2026-12-31',
      },
      '/notifications' => {'notifications': <Object>[]},
      '/notifications/unread-count' => {'count': 0},
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode(
        ok
            ? {'success': true, 'data': data}
            : {'success': false, 'code': 'SYS_500', 'message': '서버 오류'},
      ),
      ok ? 200 : 400,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Radio implements Connectivity {
  final _changes = StreamController<List<ConnectivityResult>>.broadcast();
  void emit(ConnectivityResult r) => _changes.add([r]);

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.none,
  ];
}

class _SignedIn extends AuthNotifier {
  @override
  Future<User?> build() async => const User(
    rowId: 1,
    userId: 'me',
    userName: '나',
    userEmail: 'me@example.com',
  );
}

class _H {
  _H(this.tester, this.server);
  final WidgetTester tester;
  final _Server server;

  ProviderContainer get container => ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  );

  NavigatorState get nav =>
      tester.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> wait(int ms) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openEdit({int ms = 1000}) async {
    showAddTxSheet(nav.context, edit: _tx);
    await wait(ms);
  }

  Future<void> closeSheet() async {
    nav.pop();
    await wait(600);
    expect(pBottomSheetOpenCount.value, 0, reason: '전제 — 시트가 닫혔다');
  }

  Future<void> end() async {
    server.net = _Net.ok;
    await tester.pump(const Duration(seconds: 15));
  }
}

/// 망이 끊긴 채 앱을 켠다 — 홈이 받는 카테고리가 실패해 있다.
Future<_H> _launchOffline(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({PrefsKeys.locale: 'ko'});
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );
  final h = _H(tester, _Server());
  await tester.pumpWidget(
    RepaintBoundary(
      key: offlineShotKey,
      child: SessionScope(
        overrides: [
          authProvider.overrideWith(_SignedIn.new),
          oauthLinkListenerProvider.overrideWithValue(null),
          dioProvider.overrideWith((ref) async {
            final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
              ..httpClientAdapter = h.server;
            dio.interceptors.insert(
              0,
              ReadRetryInterceptor(
                dio,
                noRetryPathPrefixes: kSecuritiesPathPrefixes,
              ),
            );
            return dio;
          }),
        ],
        child: const GrooDamdaApp(),
      ),
    ),
  );
  await h.wait(5000);
  final cats = h.container.read(categoriesProvider);
  expect(cats.hasError && !cats.hasValue, isTrue, reason: '전제 — 켤 때 못 받았다');
  h.server.asked.clear();
  return h;
}

void main() {
  setUpAll(loadOfflineShotFonts);
  tearDown(DeviceConnectivity.debugReset);

  testWidgets('망이 돌아온 신호가 없어도 폼을 새로 열면 다시 받는다 — 카테고리 · 계좌 이름, 한 번씩', (
    tester,
  ) async {
    final h = await _launchOffline(tester);
    h.server.net = _Net.ok;
    await h.openEdit();
    await offlineShot(tester, 'failed_list_edit_form');
    expect(findText('식비'), findsWidgets);
    expect(findText('주거래 통장'), findsWidgets);
    expect(findText('…'), findsNothing);
    expect(h.server.count(_categories), 1);
    expect(h.server.count(_assets), 1);

    // 받았으면 다시 열어도 받지 않는다
    h.server.asked.clear();
    await h.closeSheet();
    await h.openEdit();
    expect(h.server.count(_categories), 0);
    expect(h.server.count(_assets), 0);
    await h.closeSheet();
    await h.end();
  });

  testWidgets('폼을 연 채 망이 돌아오면 저절로 채운다 — 한 번씩', (tester) async {
    final radio = _Radio();
    DeviceConnectivity.start(radio);
    final h = await _launchOffline(tester);
    await h.openEdit(ms: 5000);
    expect(findText('…'), findsWidgets, reason: '전제 — 아직 못 받았다');
    h.server
      ..asked.clear()
      ..net = _Net.ok;
    radio.emit(ConnectivityResult.wifi);
    await h.wait(1000);
    expect(findText('식비'), findsWidgets);
    expect(findText('주거래 통장'), findsWidgets);
    expect(findText('…'), findsNothing);
    expect(h.server.count(_categories), 1);
    expect(h.server.count(_assets), 1);

    // 신호가 거듭 와도 받은 목록은 다시 받지 않는다
    h.server.asked.clear();
    for (var i = 0; i < 3; i++) {
      radio.emit(ConnectivityResult.none);
      radio.emit(ConnectivityResult.wifi);
      await h.wait(500);
    }
    expect(h.server.count(_categories), 0);
    expect(h.server.count(_assets), 0);
    await h.closeSheet();
    await h.end();
  });

  testWidgets('계속 끊겨 있으면 여는 횟수만큼만 받는다 — 한 번에 요청 셋(처음 + 1초 · 2초 뒤)', (
    tester,
  ) async {
    final h = await _launchOffline(tester);
    for (var i = 1; i <= 4; i++) {
      await h.openEdit(ms: 6000);
      expect(h.server.count(_categories), 3 * i, reason: '$i번째 연 뒤');
      expect(h.server.count(_assets), 3 * i, reason: '$i번째 연 뒤');
      await h.closeSheet();
    }
    // 닫아 두면 더 받지 않는다
    h.server.asked.clear();
    await h.wait(10000);
    expect(h.server.count(_categories), 0);
    expect(h.server.count(_assets), 0);
    await h.end();
  });

  testWidgets('받는 중에 시트를 더 열어도 겹쳐 받지 않는다', (tester) async {
    final h = await _launchOffline(tester);
    await h.openEdit(ms: 300);
    await h.openEdit(ms: 300);
    await h.openEdit(ms: 6000);
    expect(h.server.count(_categories), 3);
    h.nav
      ..pop()
      ..pop();
    await h.wait(600);
    await h.closeSheet();
    await h.end();
  });

  testWidgets('서버가 답한 실패는 망이 돌아왔다고 다시 받지 않는다(웹과 같다) — 폼을 새로 열면 받는다', (
    tester,
  ) async {
    final radio = _Radio();
    DeviceConnectivity.start(radio);
    final h = await _launchOffline(tester);
    // 폼을 열어 다시 받았는데 서버가 거절했다
    h.server.net = _Net.serverError;
    await h.openEdit();
    h.server.asked.clear();
    radio.emit(ConnectivityResult.wifi);
    await h.wait(1000);
    expect(h.server.count(_categories), 0);
    await h.closeSheet();
    h.server.net = _Net.ok;
    await h.openEdit();
    expect(findText('식비'), findsWidgets);
    expect(h.server.count(_categories), 1);
    await h.closeSheet();
    await h.end();
  });

  testWidgets('새 일정 폼 — 못 받은 캘린더 목록을 다시 받아, 보이는 기본 캘린더로 저장한다', (tester) async {
    final h = await _launchOffline(tester);
    final sub = h.container.listen(userCalendarListProvider, (_, _) {});
    await h.wait(5000);
    expect(sub.read().hasError, isTrue, reason: '전제 — 못 받았다');
    h.server
      ..asked.clear()
      ..net = _Net.ok;
    showCalendarEventDialog(h.nav.context);
    await h.wait(1000);
    expect(findText('집안일'), findsWidgets);
    expect(h.server.count(_calendars), 1);
    await tester.enterText(find.byType(EditableText).first, '모임');
    await tester.tap(findText('저장').last);
    await h.wait(1500);
    expect(h.server.savedEvent?['title'], '모임', reason: '전제 — 저장했다');
    expect(h.server.savedEvent?['calendarRowId'], 3);
    expect(pBottomSheetOpenCount.value, 0);
    sub.close();
    await h.end();
  });

  // 상대의 기본 캘린더(2)가 앞이면 그것이 골라져 내 일정이 남의 캘린더에 들어갔다 — 내 기본 캘린더(3)를 고른다.
  testWidgets('새 일정 폼 — 공유받은 기본 캘린더가 앞이어도 내 기본 캘린더가 보이고 거기에 저장한다', (
    tester,
  ) async {
    final h = await _launchOffline(tester);
    final sub = h.container.listen(userCalendarListProvider, (_, _) {});
    await h.wait(5000);
    expect(sub.read().hasError, isTrue, reason: '전제 — 못 받았다');
    h.server
      ..sharedDefaultFirst = true
      ..net = _Net.ok;
    showCalendarEventDialog(h.nav.context);
    await h.wait(1000);
    expect(findText('집안일'), findsWidgets);
    expect(findText('함께 일정'), findsNothing);
    await tester.enterText(find.byType(EditableText).first, '모임');
    await tester.tap(findText('저장').last);
    await h.wait(1500);
    expect(h.server.savedEvent?['title'], '모임', reason: '전제 — 저장했다');
    expect(h.server.savedEvent?['calendarRowId'], 3);
    sub.close();
    await h.end();
  });
}
