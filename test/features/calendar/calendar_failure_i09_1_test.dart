// I-09 09-1 불러오기 · 실패 (12) — 일정 질의 실패는 빈 격자가 아니라 실패 상자 하나, "다시 시도" 는 그 질의만.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/domain/holiday.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_grid.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_month_row.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_navigation/p_bottom_navigation.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';
import '../../support/tab_to.dart';

void main() {
  setUpAll(loadOfflineShotFonts);
  const cal = UserCalendar(rowId: 1, calendarName: '개인', isDefault: true);

  Widget app(List<Override> overrides) => ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: const Scaffold(body: CalendarScreen()),
    ),
  );

  testWidgets('일정 질의 실패 — 달 줄은 그대로, 격자 자리에 실패 상자 하나, 원문 0', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var eventCalls = 0;
    var calendarCalls = 0;
    await tester.pumpWidget(
      app([
        userCalendarListProvider.overrideWith((ref) async {
          calendarCalls++;
          return const [cal];
        }),
        monthEventsProvider.overrideWith((ref, key) async {
          eventCalls++;
          throw StateError('서버가 낸 원문 오류');
        }),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CalendarMonthRow), findsOneWidget);
    expect(find.byType(CalendarWeekdayRow), findsOneWidget);
    expect(find.byType(PResultSection), findsOneWidget);
    expect(find.byType(CalendarMonthGrid), findsNothing);
    expect(findPlain('일정을 불러오지 못했어요'), findsOneWidget);
    expect(findTextContaining('서버가 낸 원문'), findsNothing);
    expect(findTextContaining('StateError'), findsNothing);

    // 다시 시도 — 일정 질의만 다시 받는다(캘린더 목록은 그대로)
    final before = (eventCalls, calendarCalls);
    await tester.tap(findText('다시 시도'));
    await tester.pumpAndSettle();
    expect(eventCalls, before.$1 + 1);
    expect(calendarCalls, before.$2);
  });

  testWidgets('다시 시도가 성공하면 격자가 돌아온다', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var fail = true;
    await tester.pumpWidget(
      app([
        userCalendarListProvider.overrideWith((ref) async => const [cal]),
        monthEventsProvider.overrideWith((ref, key) async {
          if (fail) throw StateError('x');
          return const <CalendarEvent>[];
        }),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PResultSection), findsOneWidget);
    fail = false;
    await tester.tap(findText('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.byType(PResultSection), findsNothing);
    expect(find.byType(CalendarMonthGrid), findsOneWidget);
  });

  testWidgets('공휴일 질의만 실패하면 상자 없이 공휴일 없는 격자를 그린다', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app([
        userCalendarListProvider.overrideWith((ref) async => const [cal]),
        monthEventsProvider.overrideWith(
          (ref, key) async => const <CalendarEvent>[],
        ),
        holidayListProvider.overrideWith(
          (ref, key) async => throw StateError('h'),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PResultSection), findsNothing);
    expect(find.byType(CalendarMonthGrid), findsOneWidget);
  });

  testWidgets('처음 불러오는 동안 — 달 줄 · 요일 줄은 그려져 있고 격자만 Skeleton', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final never = Future<List<CalendarEvent>>.delayed(
      const Duration(days: 1),
      () => const <CalendarEvent>[],
    );
    await tester.pumpWidget(
      app([
        userCalendarListProvider.overrideWith((ref) async => const [cal]),
        monthEventsProvider.overrideWith((ref, key) => never),
      ]),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CalendarMonthRow), findsOneWidget);
    expect(find.byType(CalendarWeekdayRow), findsOneWidget);
    expect(find.byType(PSkeleton), findsWidgets);
    expect(find.byType(CalendarMonthGrid), findsNothing);
    expect(find.byType(PResultSection), findsNothing);
    await tester.pump(const Duration(days: 2));
  });

  // 실패는 요일 줄 아래 남은 자리(떠 있는 탭 바가 덮는 아래는 뺀다)의 세로 가운데 — 위에 붙어 서지 않는다(result-section.md)
  testWidgets('일정 질의 실패 — 결과가 요일 줄 아래 남은 자리의 세로 가운데', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app([
        userCalendarListProvider.overrideWith((ref) async => const [cal]),
        monthEventsProvider.overrideWith(
          (ref, key) async => throw StateError('x'),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    final top = tester.getRect(find.byType(CalendarWeekdayRow)).bottom;
    final bottom =
        tester.getRect(find.byType(CustomScrollView)).bottom -
        bottomNavigationInset(tester.element(find.byType(CalendarScreen)));
    final r = tester.getRect(
      find.byKey(const ValueKey('result-section-content')),
    );
    final above = r.top - top;
    final below = bottom - r.bottom;
    expect(above, greaterThan(100), reason: '요일 줄 바로 아래에 붙지 않는다');
    expect(above, closeTo(below, 1));
  });

  // 실패하면 캘린더 고르기 칩을 걷는다 — 칩 안 토글(캘린더 표시 · 공휴일)은 받아 둔 일정을 화면에서 거르기만 해 실패한 일정 질의를
  // 피해 가지 못한다(content-placeholder.md "실패하면 그 내용에만 딸린 버튼은 함께 걷습니다"). 그림: `OFFLINE_SHOT_OUT` · `OFFLINE_SHOT_TAG`.
  group('캘린더 고르기 칩', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      Future<List<CalendarEvent>> Function() events,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app([
          userCalendarListProvider.overrideWith(
            (ref) async => const [
              cal,
              UserCalendar(rowId: 2, calendarName: '가족', color: '#ef4444'),
            ],
          ),
          monthEventsProvider.overrideWith((ref, key) => events()),
          holidayListProvider.overrideWith(
            (ref, key) async => const <Holiday>[],
          ),
        ]),
      );
    }

    testWidgets('일정 질의가 실패하면 칩이 없다 — 달 줄 · 요일 줄은 남는다', (tester) async {
      await pumpScreen(tester, () async => throw StateError('x'));
      await tester.pumpAndSettle();
      await offlineShotScreen(tester, 'app_calendar_failed');
      expect(find.byType(PResultSection), findsOneWidget);
      expect(find.byType(CalendarFilterChip), findsNothing);
      expect(find.byType(CalendarMonthRow), findsOneWidget);
      expect(find.byType(CalendarWeekdayRow), findsOneWidget);
    });

    testWidgets('일정을 받으면 칩이 있다', (tester) async {
      await pumpScreen(tester, () async => const <CalendarEvent>[]);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarMonthGrid), findsOneWidget);
      expect(find.byType(CalendarFilterChip), findsOneWidget);
    });

    testWidgets('받는 중(스켈레톤)에는 칩을 둔다', (tester) async {
      final never = Future<List<CalendarEvent>>.delayed(
        const Duration(days: 1),
        () => const <CalendarEvent>[],
      );
      await pumpScreen(tester, () => never);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(PSkeleton), findsWidgets);
      expect(find.byType(CalendarFilterChip), findsOneWidget);
      await tester.pump(const Duration(days: 2));
    });

    testWidgets('실패 뒤 다시 시도가 성공하면 칩이 돌아온다', (tester) async {
      var fail = true;
      await pumpScreen(tester, () async {
        if (fail) throw StateError('x');
        return const <CalendarEvent>[];
      });
      await tester.pumpAndSettle();
      expect(find.byType(CalendarFilterChip), findsNothing);
      fail = false;
      await tester.tap(findText('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarMonthGrid), findsOneWidget);
      expect(find.byType(CalendarFilterChip), findsOneWidget);
      await offlineShotScreen(tester, 'app_calendar_retry_ok');
    });
  });

  // QA 12-25 F11 — 캘린더 목록을 받는 중에 칩이 공휴일 하나만 센 "1개" 를 보였다. 받기 전에는 개수를 모른다 — 칩 자리에 칩
  // 모양 스켈레톤(0 ~ 1초 빈 자리), 받으면 칩(content-placeholder.md 114).
  group('캘린더 목록 받는 중 칩 개수', () {
    Future<void> pump(
      WidgetTester tester,
      Future<List<UserCalendar>> Function() calendars,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app([
          userCalendarListProvider.overrideWith((ref) => calendars()),
          monthEventsProvider.overrideWith(
            (ref, key) async => const <CalendarEvent>[],
          ),
          holidayListProvider.overrideWith(
            (ref, key) async => const <Holiday>[],
          ),
        ]),
      );
    }

    testWidgets('받는 중 — "1개" 0 · 1초 뒤 칩 모양 스켈레톤, 받으면 칩 "3개"', (tester) async {
      final c = Completer<List<UserCalendar>>();
      await pump(tester, () => c.future);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CalendarFilterChip), findsNothing);
      expect(findTextContaining('1개'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1100));
      final sk = find.byKey(const ValueKey('calendar-filter-skeleton'));
      expect(sk, findsOneWidget);
      final skSize = tester.getSize(sk);
      c.complete(const [
        cal,
        UserCalendar(rowId: 2, calendarName: '가족', color: '#ef4444'),
      ]);
      await tester.pumpAndSettle();
      expect(sk, findsNothing);
      expect(find.byType(CalendarFilterChip), findsOneWidget);
      expect(findPlain('3개'), findsOneWidget, reason: '캘린더 둘 + 공휴일');
      // 스켈레톤은 칩과 같은 높이 — 바뀔 때 달 줄이 출렁이지 않는다
      expect(
        tester.getSize(find.byType(CalendarFilterChip)).height,
        skSize.height,
      );
    });

    // 디자인시스템 판정(12-30 8번) — 칩이 여는 시트에는 공휴일 · 캘린더 관리도 있어 "그 내용에만 딸린 버튼" 이 아니다. 칩은
    // 개수 없이 남기고, 시트의 "내 캘린더" 자리에만 실패 안내 + [다시 시도]. 목록이 비었을 때의 "캘린더가 없어요." 와 가른다
    testWidgets('캘린더 목록을 값 없이 못 받으면 칩은 개수 없이 남는다 — 시트 "내 캘린더" 자리에 실패 · 다시 시도', (
      tester,
    ) async {
      var calls = 0;
      await pump(tester, () async {
        calls++;
        if (calls == 1) throw StateError('x');
        return const [cal];
      });
      await tester.pumpAndSettle();
      final chip = find.byType(CalendarFilterChip);
      expect(chip, findsOneWidget);
      expect(findTextContaining('개'), findsNothing, reason: '개수를 모른다');
      expect(findPlain('캘린더'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calendar-filter-skeleton')),
        findsNothing,
      );

      await tester.tap(chip);
      await tester.pumpAndSettle();
      final failure = find.byKey(
        const ValueKey('calendar-filter-mine-failure'),
      );
      expect(failure, findsOneWidget);
      expect(findPlain('캘린더를 불러오지 못했어요'), findsOneWidget);
      expect(findPlain('캘린더가 없어요.'), findsNothing, reason: '실패는 "없음" 이 아니다');
      // 시트의 다른 줄(공휴일 · 캘린더 관리)은 그대로
      expect(findPlain('공휴일'), findsOneWidget);
      expect(findPlain('캘린더 관리 · 공유 설정'), findsOneWidget);
      // 안내는 "내 캘린더" 머리 아래 · "기타 소스" 머리 위
      expect(
        tester.getTopLeft(failure).dy,
        greaterThan(tester.getTopLeft(findPlain('내 캘린더')).dy),
      );
      expect(
        tester.getTopLeft(failure).dy,
        lessThan(tester.getTopLeft(findPlain('기타 소스')).dy),
      );

      await tester.tap(
        find.descendant(of: failure, matching: findPlain('다시 시도')),
      );
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(failure, findsNothing);
      expect(findPlain('개인'), findsOneWidget, reason: '받은 캘린더가 시트에 선다');
      expect(
        findPlain('2개'),
        findsOneWidget,
        reason: '칩도 개수가 돌아온다(캘린더 하나 + 공휴일)',
      );
    });

    // [다시 시도] 를 키보드로 눌러 성공하면 초점은 그 영역의 제목 "내 캘린더" 로(result-section.md Behavior — 시트 표면이 아니라)
    testWidgets('시트 "내 캘린더" 실패의 [다시 시도] 성공 → 초점은 "내 캘린더" 머리', (tester) async {
      PFocusReturn.ensureInstalled();
      PFocusReturn.debugReset();
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      var calls = 0;
      await pump(tester, () async {
        calls++;
        if (calls == 1) throw StateError('x');
        return const [cal];
      });
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CalendarFilterChip));
      await tester.pumpAndSettle();
      final failure = find.byKey(
        const ValueKey('calendar-filter-mine-failure'),
      );
      // Tab 으로 시트의 [닫기] 를 지나온다 — 전에는 성공 뒤 초점이 [닫기] 로 돌아가 Enter 에 시트가 닫혔다(QA e7f063e5)
      final retry = Focus.of(
        tester.element(
          find.descendant(of: failure, matching: findPlain('다시 시도')),
        ),
      );
      final passed = await tabTo(tester, () => retry.hasPrimaryFocus);
      expect(passed, isNotEmpty, reason: '[닫기] 를 지나왔다');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(failure, findsNothing);
      final node = FocusManager.instance.primaryFocus!;
      expect(node.debugLabel, 'PFocusPlace');
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is Focus && identical(w.focusNode, node),
          ),
          matching: findPlain('내 캘린더'),
        ),
        findsOneWidget,
      );
    });

    // QA 12-30 15 — 시트에서 캘린더 목록만 다시 받는 동안 이미 떠 있던 일정 격자가 스켈레톤으로 바뀌었다. 격자는 그대로 둔다
    testWidgets('시트에서 캘린더 목록만 다시 받는 동안 뒤 격자는 그대로 — 스켈레톤으로 바뀌지 않는다', (
      tester,
    ) async {
      var calls = 0;
      final retry = Completer<List<UserCalendar>>();
      await pump(tester, () {
        calls++;
        if (calls == 1) return Future.error(StateError('x'));
        return retry.future;
      });
      await tester.pumpAndSettle();
      expect(find.byType(CalendarMonthGrid), findsOneWidget);
      await tester.tap(find.byType(CalendarFilterChip));
      await tester.pumpAndSettle();
      final failure = find.byKey(
        const ValueKey('calendar-filter-mine-failure'),
      );
      await tester.tap(
        find.descendant(of: failure, matching: findPlain('다시 시도')),
      );
      // 받는 동안(5초 글이 붙을 만큼 오래) — 격자 그대로, 격자 스켈레톤 0
      for (final wait in const [100, 1200, 5200]) {
        await tester.pump(Duration(milliseconds: wait));
        expect(calls, 2);
        expect(
          find.byType(CalendarMonthGrid, skipOffstage: false),
          findsOneWidget,
          reason: '$wait ms',
        );
        expect(
          find.descendant(
            of: find.byType(CalendarScreen),
            matching: find.byType(PSkeleton, skipOffstage: false),
          ),
          findsNothing,
          reason: '$wait ms',
        );
      }
      retry.complete(const [cal]);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarMonthGrid), findsOneWidget);
      expect(findPlain('2개'), findsOneWidget);
    });

    testWidgets('캘린더가 정말 없으면 "캘린더가 없어요." — 실패 안내는 없다', (tester) async {
      await pump(tester, () async => const <UserCalendar>[]);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CalendarFilterChip));
      await tester.pumpAndSettle();
      expect(findPlain('캘린더가 없어요.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calendar-filter-mine-failure')),
        findsNothing,
      );
    });

    testWidgets('일정까지 못 받아 실패 상자가 서면 칩을 걷는다', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app([
          userCalendarListProvider.overrideWith(
            (ref) async => throw StateError('x'),
          ),
          monthEventsProvider.overrideWith(
            (ref, key) async => throw StateError('x'),
          ),
          holidayListProvider.overrideWith(
            (ref, key) async => const <Holiday>[],
          ),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PResultSection), findsOneWidget);
      expect(find.byType(CalendarFilterChip), findsNothing);
    });
  });
}
