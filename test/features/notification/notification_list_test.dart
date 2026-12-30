// 알림 목록(I-15 41 ~ 44) — 바닥 고정 띠가 없고, 상단 바 ⚙ "알림 설정" 으로 간다.
// 목록 머리 "읽지 않은 알림 N개" 의 N 은 서버가 센 수(쉼표 포함)이고, 날짜 묶음 머리가 선다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/query_failure/query_failure_observer.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/now_tick.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/features/notification/domain/notification.dart';
import 'package:groo_damda_app/features/notification/presentation/notification_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import '../../support/plain_text.dart';
import '../../support/semantics.dart';
import '../../support/pin_format_now.dart';

// 고정한 '지금' — 2026-10-23(금) 15:00. 알림 시각은 서버 UTC 꼴로 만든다(기기 시간대와 무관하게 같은 날).
final _now = DateTime(2026, 10, 23, 15);

class _FixedNow extends NowTick {
  @override
  DateTime build() => _now;
}

String _at(DateTime local) =>
    local.toUtc().toIso8601String().replaceAll('Z', '');

List<AppNotification> _items() => [
  AppNotification(
    rowId: 1,
    title: '오늘 알림',
    message: '내용 1',
    isRead: false,
    createAt: _at(DateTime(2026, 10, 23, 12)),
    notificationType: 'TODO_REMINDER',
  ),
  AppNotification(
    rowId: 2,
    title: '어제 알림',
    message: '내용 2',
    isRead: true,
    createAt: _at(DateTime(2026, 10, 22, 21)),
    notificationType: 'BUDGET_ALERT',
  ),
  AppNotification(
    rowId: 3,
    title: '지난 알림',
    message: '내용 3',
    isRead: true,
    createAt: _at(DateTime(2026, 10, 18, 14, 15)),
    notificationType: 'SYSTEM',
  ),
  AppNotification(
    rowId: 4,
    title: '지난해 알림',
    message: '내용 4',
    isRead: true,
    createAt: _at(DateTime(2025, 12, 3, 9)),
    notificationType: 'EVENT_REMINDER',
  ),
];

Future<void> _pump(
  WidgetTester tester,
  List<AppNotification> items, {
  Future<int> Function()? count,
  Future<List<AppNotification>> Function()? load,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/notifications',
    routes: [
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationScreen(),
      ),
      GoRoute(
        path: '/settings/notifications',
        builder: (_, _) => const SizedBox.shrink(),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        nowTickProvider.overrideWith(_FixedNow.new),
        notificationListProvider.overrideWith(
          (ref) => load != null ? load() : Future.value(items),
        ),
        unreadCountProvider.overrideWith(
          (ref) => (count ?? () async => 1234)(),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  pinFormatNow(DateTime(2026, 12, 15));
  testWidgets('바닥 고정 "알림 설정" 띠가 없고 상단 바에 ⚙ 이 있다', (tester) async {
    await _pump(tester, _items());
    expect(find.byIcon(LucideIcons.settings), findsOneWidget);
    expect(findText('알림 설정'), findsNothing);
  });

  testWidgets('머리 줄은 서버 수를 쉼표로 쓰고 "모두 읽음" 이 있다', (tester) async {
    await _pump(tester, _items());
    expect(findText('읽지 않은 알림 1,234개'), findsOneWidget);
    expect(findText('모두 읽음'), findsOneWidget);
  });

  testWidgets('수가 오기 전에는 머리 줄이 없다 — 받은 줄로 세지 않는다', (tester) async {
    final never = Completer<int>();
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nowTickProvider.overrideWith(_FixedNow.new),
          notificationListProvider.overrideWith((ref) async => _items()),
          unreadCountProvider.overrideWith((ref) => never.future),
        ],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: const NotificationScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(findTextContaining('읽지 않은 알림'), findsNothing);
  });

  testWidgets('목록이 있는 채 다시 받기에 실패하면 목록은 남고 스낵바 하나만 — 실패 화면으로 바뀌지 않는다(검수 M2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    var fail = false;
    final host = GlobalKey<PSnackbarHostState>();
    final observer = QueryFailureObserver(
      refresh: RefreshFailureNotice(host: host),
      reference: ReferenceFailureNotice(
        host: host,
        openSheets: ValueNotifier(0),
        shownFailures: ValueNotifier(0),
      ),
    );
    addTearDown(observer.dispose);
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        observers: [observer],
        overrides: [
          nowTickProvider.overrideWith(_FixedNow.new),
          notificationListProvider.overrideWith(
            (ref) async => fail ? throw StateError('x') : _items(),
          ),
          unreadCountProvider.overrideWith((ref) async => 1),
        ],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          builder: (c, child) =>
              PSnackbarHost(key: host, closeLabel: '닫기', child: child!),
          home: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const NotificationScreen();
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(findText('오늘 알림'), findsOneWidget);
    fail = true;
    container.invalidate(notificationListProvider);
    await tester.pump();
    await tester.pump(kQueryFailureGather);
    await tester.pump(const Duration(milliseconds: 400));
    expect(findText('오늘 알림'), findsOneWidget, reason: '보던 목록은 그대로');
    expect(
      find.byType(PResultSection),
      findsNothing,
      reason: '실패 화면으로 바뀌지 않는다',
    );
    expect(findText('새로 고치지 못했어요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('수가 0 이면 머리 줄이 없다', (tester) async {
    await _pump(tester, _items(), count: () async => 0);
    expect(findTextContaining('읽지 않은 알림'), findsNothing);
  });

  testWidgets('날짜 묶음 머리 — 오늘 · 어제 · 요일 · 다른 해', (tester) async {
    await _pump(tester, _items());
    expect(findText('10월 23일 (금) · 오늘'), findsOneWidget);
    expect(findText('10월 22일 (목) · 어제'), findsOneWidget);
    expect(findText('10월 18일 (일)'), findsOneWidget);
    expect(findText('2025년 12월 3일 (수)'), findsOneWidget);
  });

  testWidgets('줄 끝 시각 — 오늘 묶음은 지난 시간, 다른 날은 시각', (tester) async {
    await _pump(tester, _items());
    expect(findText('3시간 전'), findsOneWidget);
    expect(findText('오후 9:00'), findsOneWidget);
    expect(findText('오후 2:15'), findsOneWidget);
    expect(findText('오전 9:00'), findsOneWidget);
  });

  testWidgets('줄은 ds List 줄 — 타일 40 · 안 읽은 줄에 읽는 글 "안 읽음"', (tester) async {
    await _pump(tester, _items());
    expect(
      tester.getSize(find.byKey(const ValueKey('plist-tile')).first),
      const Size(40, 40),
    );
    expect(findSemanticsContaining('안 읽음'), findsOneWidget);
    expect(find.byKey(const ValueKey('noti-unread-dot')), findsOneWidget);
  });

  testWidgets('알림이 없으면 "아직 알림이 없어요"', (tester) async {
    await _pump(tester, const []);
    expect(findText('아직 알림이 없어요'), findsOneWidget);
  });

  // 결과 구역은 상단 바 아래 남은 높이의 세로 가운데에 선다 — 위에 붙어 서지 않는다(result-section.md · 프리셋 관리와 같다)
  void expectCentered(WidgetTester tester) {
    final bar = tester.getRect(find.byType(PTopNavigation)).bottom;
    final area = tester.getRect(find.byType(CustomScrollView));
    expect(area.top, closeTo(bar, 1), reason: '본문은 상단 바 아래에서 시작한다');
    final r = tester.getRect(
      find.byKey(const ValueKey('result-section-content')),
    );
    final above = r.top - area.top;
    final below = area.bottom - r.bottom;
    expect(above, greaterThan(100), reason: '상단 바 바로 아래에 붙지 않는다');
    expect(above, closeTo(below, 1));
  }

  testWidgets('알림 0개 — 결과 구역이 남은 자리의 세로 가운데', (tester) async {
    await _pump(tester, const []);
    expectCentered(tester);
  });

  testWidgets('불러오기 실패 — 결과 구역이 남은 자리의 세로 가운데', (tester) async {
    await _pump(
      tester,
      const [],
      load: () async => throw Exception('RAW_SERVER_TEXT'),
    );
    expect(find.byType(PResultSection), findsOneWidget);
    expect(findTextContaining('RAW_SERVER_TEXT'), findsNothing);
    expectCentered(tester);
  });

  testWidgets('알림 0개 — 가운데 결과 구역에서도 당겨서 새로 고침이 된다', (tester) async {
    var calls = 0;
    await _pump(
      tester,
      const [],
      load: () async {
        calls++;
        return const <AppNotification>[];
      },
    );
    expect(calls, 1);
    await tester.fling(
      find.byKey(const ValueKey('result-section-content')),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(calls, 2);
  });
}
