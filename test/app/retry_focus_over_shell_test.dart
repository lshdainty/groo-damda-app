// 탭 셸 위에 연 화면에서 [다시 시도] 가 성공하면 초점은 **그 화면의** 제목으로 간다 — 뒤에 가려진 화면으로 나가지 않는다
// (result-section.md Behavior).
//
// QA 2026-12-31(안드로이드 490dd5da): 전체 → 할 일이 500 → Tab 으로 [다시 시도] → Enter 로 성공. 테두리가 어디에도 없고, 이어서
// Tab + Enter 가 뒤의 탭 막대를 눌러 홈으로 바뀌거나 "거래 추가" 가 열렸다. 갈 곳을 찾으며 라우트 밖(Overlay)까지 거슬러 올라, 앞
// 형제인 "전체" 화면의 묶음 제목 "계정 · 시스템" 을 집었다. 화면만 띄운 시험은 뒤에 화면이 없어 잡지 못했다.
//
// 그래서 진짜 `GrooDamdaApp` 에서 "전체" 를 연 뒤 그 위에 화면을 연다. 가짜 서버가 모두 500 을 주다가 [다시 시도] 앞에서 살아난다.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/app.dart';
import 'package:groo_damda_app/app/router.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_sheet.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_view.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_month_row.dart';
import 'package:groo_damda_app/features/expense/presentation/transfer_detail_sheet.dart';
import 'package:groo_damda_app/features/more/presentation/more_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';

import '../support/plain_text.dart';
import '../support/tab_to.dart';
import '../support/text_ring.dart';

const _me = User(
  rowId: 1,
  userId: 'me',
  userName: '나',
  userEmail: 'me@example.com',
);

/// [broken] 으로 시작하는 주소는 500, 나머지는 빈 값으로 답한다. 응답은 0.3초 걸린다.
class _Server implements HttpClientAdapter {
  String? broken = '/';

  static const _headers = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final down = broken;
    if (down != null && path.startsWith(down)) {
      return ResponseBody.fromString(
        jsonEncode({'success': false, 'code': 'X', 'message': 'x'}),
        500,
        headers: _headers,
      );
    }
    final Object data = switch (path) {
      '/expenses/summary/range' => {
        'startDate': '2026-12-01',
        'endDate': '2026-12-31',
      },
      '/calendar/calendars' => {
        'calendars': [
          {'rowId': 1, 'calendarName': '우리집', 'isDefault': true},
        ],
      },
      '/subscriptions/me' => {
        'planCode': 'PRO',
        'planName': '담다 Pro',
        'status': 'ACTIVE',
      },
      '/users/me/assistant' => {
        'available': true,
        'enabled': true,
        'consentRequired': false,
        'keyRegistered': true,
      },
      '/subscriptions/plans' ||
      '/users/me/sessions' ||
      '/oauth/providers' => <Object>[],
      '/users/me/features' => {
        'features': ['SECURITIES'],
        'connectedBrokers': ['TOSS', 'NAMU'],
        'primaryBroker': 'TOSS',
      },
      '/users/me/securities-credentials' => [
        for (final broker in ['TOSS', 'NAMU'])
          {'broker': broker, 'displayName': broker, 'connected': true},
      ],
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: _headers,
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SignedIn extends AuthNotifier {
  @override
  Future<User?> build() async => _me;
}

/// 스켈레톤 · 진행 원은 끝나지 않는 그림이라 settle 하지 않고 시간을 흘린다.
Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// "전체" 를 연 뒤 그 위에 [path] 를 연다.
Future<_Server> _open(
  WidgetTester tester,
  String path, {
  String broken = '/',
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({PrefsKeys.locale: 'ko'});
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );
  final server = _Server()..broken = broken;
  await tester.pumpWidget(
    SessionScope(
      overrides: [
        authProvider.overrideWith(_SignedIn.new),
        oauthLinkListenerProvider.overrideWithValue(null),
        dioProvider.overrideWith(
          (ref) async =>
              Dio(BaseOptions(baseUrl: 'https://api.invalid/api/v1'))
                ..httpClientAdapter = server,
        ),
      ],
      child: const GrooDamdaApp(),
    ),
  );
  await _wait(tester, 1000);
  final router = ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  ).read(routerProvider);
  router.go('/more');
  await _wait(tester, 1000);
  router.push(path);
  await _wait(tester, 1500);
  return server;
}

/// 초점이 가려진 화면에 있는가 — 품은 라우트가 하나라도 맨 위가 아니면 가려졌다.
bool _covered() {
  final at = FocusManager.instance.primaryFocus?.context;
  if (at == null) return true;
  for (var route = ModalRoute.of(at); route != null;) {
    if (!route.isCurrent) return true;
    route = ModalRoute.of(route.navigator!.context);
  }
  return false;
}

/// [다시 시도] 에 Tab 으로 가서 Enter — 서버는 그 앞에서 살아난다. 다시 받는 동안에도 초점은 가려진 화면에 가지 않는다.
Future<void> _retry(WidgetTester tester, _Server server) async {
  await tabTo(tester, () => focusedText() == '다시 시도');
  server.broken = null;
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  for (var t = 0; t < 2000; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
    expect(_covered(), isFalse, reason: '${t}ms — ${focusedText()}');
  }
}

/// 떠 있는 띠 · 남은 타이머를 흘려보낸다.
Future<void> _drain(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 15));

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final (what, broken) in [('목록', '/todos'), ('밤하늘', '/constellations')]) {
    testWidgets('전체 → 할 일($what 500) → [다시 시도] 성공 → "할 일" 에 테두리, 다음 Tab 은 연월', (
      tester,
    ) async {
      final server = await _open(tester, '/todos', broken: broken);
      if (broken == '/constellations') {
        await tabTo(tester, () => focusedText() == '밤하늘');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await _wait(tester, 1000);
      }
      await _retry(tester, server);
      expect(focusedText(), '할 일');
      expectTextRing(tester, FocusManager.instance.primaryFocus!.context!);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      // 달 글은 낱말마다 따로 그린다 — 첫 낱말이 해다
      expect(focusedText(), '${DateTime.now().year}년');
      await _drain(tester);
    });
  }

  // 시트를 닫고 곧바로 새 화면 · 창을 연다 — 시트를 연 자리는 그때 이미 가려져 있다. 닫힌 시트가 초점을 그리로 돌려주면 새 화면에서
  // Tab 이 끝까지 보이지 않고 Enter 가 뒤 화면을 누른다(QA 2026-12-31 — 관리 화면 위로 뒤 캘린더의 날짜 시트가 열렸다).
  for (final keyed in [true, false]) {
    final hand = keyed ? '키보드' : '손가락';

    Future<void> openCalendar(WidgetTester tester, {String? broken}) async {
      await _open(tester, '/settings', broken: broken ?? '/none');
      ProviderScope.containerOf(
        tester.element(find.byType(GrooDamdaApp)),
        listen: false,
      ).read(routerProvider).go('/calendar');
      await _wait(tester, 1500);
    }

    Future<void> press(WidgetTester tester, Finder at) async {
      if (keyed) {
        final node = Focus.of(tester.element(at));
        await tabTo(tester, () => node.hasPrimaryFocus, limit: 60);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } else {
        await tester.tap(at);
      }
    }

    // 닫히고 열리는 동안 · 그 뒤 Tab 여덟 번 내내 초점은 맨 위 라우트에 있다
    Future<void> expectOnTop(WidgetTester tester) async {
      await _wait(tester, 1500);
      expect(_covered(), isFalse, reason: focusedText());
      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_covered(), isFalse, reason: 'Tab ${i + 1} — ${focusedText()}');
      }
    }

    for (final broken in [null, '/calendar/calendars']) {
      testWidgets(
        '캘린더 시트 → [캘린더 관리 · 공유 설정]($hand · ${broken == null ? '정상' : '500'}) — 초점은 관리 화면 안',
        (tester) async {
          await openCalendar(tester, broken: broken);
          final chip = find
              .descendant(
                of: find.byType(CalendarFilterChip),
                matching: find.byType(Text),
              )
              .first;
          await press(tester, chip);
          await _wait(tester, 1000);
          await press(tester, findText('캘린더 관리 · 공유 설정'));
          await expectOnTop(tester);
          await tabTo(
            tester,
            () => focusedText() == (broken == null ? '우리집' : '다시 시도'),
            limit: 8,
          );
          await _drain(tester);
        },
      );
    }

    testWidgets('날짜 시트 → [일정 추가]($hand) — 초점은 일정 추가 시트 안', (tester) async {
      await openCalendar(tester);
      await press(tester, findText('15').first);
      await _wait(tester, 1000);
      await press(tester, findText('일정 추가').last);
      await expectOnTop(tester);
      await _drain(tester);
    });

    // 거래 · 챗봇 응답을 다 흉내 내는 대신 시트를 바로 띄운다 — 연 자리는 셸의 "전체" 칸이다
    Future<BuildContext> onMore(WidgetTester tester) async {
      await _open(tester, '/settings', broken: '/none');
      ProviderScope.containerOf(
        tester.element(find.byType(GrooDamdaApp)),
        listen: false,
      ).read(routerProvider).pop();
      await _wait(tester, 1000);
      if (keyed) await tabTo(tester, () => focusedText() == '전체');
      return tester.element(find.byType(MoreScreen));
    }

    testWidgets('이체 상세 시트 → [반복 설정]($hand) — 초점은 반복 설정 창 안', (tester) async {
      final context = await onMore(tester);
      unawaited(
        showTransferDetailSheet(
          context,
          const AssetTransfer(
            rowId: 1,
            fromAssetRowId: 1,
            fromAssetName: '월급 통장',
            toAssetRowId: 2,
            toAssetName: '비상금',
            amount: 1000,
            transferDate: '2026-12-01T10:00:00',
          ),
        ),
      );
      await _wait(tester, 1000);
      final row = findText(
        AppLocalizations.of(context).expConvertRecurring,
      ).first;
      await tester.ensureVisible(row);
      await _wait(tester, 300);
      await press(tester, row);
      await expectOnTop(tester);
      await _drain(tester);
    });

    testWidgets('챗봇 시트 → [설정]($hand) — 초점은 설정 화면 안', (tester) async {
      final context = await onMore(tester);
      unawaited(showAssistantChatSheet(context));
      await _wait(tester, 1500);
      // [설정] 단추는 하루 상한을 다 썼을 때만 선다 — 단추가 부르는 함수를 부른다
      tester
          .widget<AssistantChatView>(find.byType(AssistantChatView))
          .onSettings();
      await expectOnTop(tester);
      await _drain(tester);
    });
  }

  // 주소 → 성공한 뒤 초점이 갈 자리(그 구역의 제목, 없으면 화면 제목)
  const places = {
    '/night-sky': '밤하늘',
    '/forest-report': '관측 리포트',
    '/asset/1': '자산 상세',
    '/account-card-manage': '계좌 · 카드 관리',
    '/recurring': '반복 거래 관리',
    '/categories': '카테고리 관리',
    '/presets': '프리셋 관리',
    '/budget/settings': '예산 설정',
    '/memos': '메모',
    '/settings': '담다 챗봇',
    '/account': '연결',
    '/settings/calendar-share': '내 캘린더 · 1',
    '/settings/calendar-share/1': '우리집',
    '/settings/calendar-labels': '캘린더 라벨',
    '/settings/todo-tags': '할 일 태그 · 0',
    '/settings/memo-tags': '메모 태그 · 0',
    '/settings/securities': '증권사 연동',
    '/settings/securities/TOSS': 'TOSS',
    '/settings/securities/NAMU': 'NAMU',
    '/settings/subscription': '구독 관리',
    '/settings/devices': '로그인된 기기',
    '/settings/export-data': '데이터 종류 — 3개 선택됨',
    '/settings/notifications': '알림 설정',
    '/dutch-pay': '더치페이',
    '/notifications': '알림',
    '/saving-goals': '저축 목표',
    '/card-benefits': '총 0장',
    '/stocks': '증권',
    '/stocks/toss/portfolio': '포트폴리오 구성',
    '/stocks/toss/005930': '종목 상세',
    '/stocks/namu/portfolio': '포트폴리오 구성',
    '/stocks/namu/005930': '종목 상세',
  };
  for (final MapEntry(key: path, value: place) in places.entries) {
    testWidgets('전체 위의 $path — [다시 시도] 성공 → "$place", Tab 도 그 화면 안', (
      tester,
    ) async {
      final server = await _open(tester, path);
      await _retry(tester, server);
      expect(focusedText(), place);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_covered(), isFalse, reason: 'Tab — ${focusedText()}');
      await _drain(tester);
    });
  }
}
