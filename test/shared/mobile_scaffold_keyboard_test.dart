// 셸이 키보드를 피하는 자리 — 셸 안 입력칸의 키보드만 피한다. 셸 위에 뜬 시트의 키보드에 뒤 셸이 줄어들면 가로 폰에서
// 캘린더 달 줄 + 요일 줄이 남은 높이보다 길어 바닥이 넘쳤다(QA 12-25 A14 — 가로 + 키보드에서 일정 추가, 12px).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/holiday.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_grid.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_month_row.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_screen.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/widgets/mobile_scaffold.dart';

const _cal = UserCalendar(rowId: 1, calendarName: '개인', isDefault: true);

/// 셸 안에서 쓰는 입력칸 — 전체 탭의 이름 칸 자리.
class _MoreWithField extends StatelessWidget {
  const _MoreWithField();

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('more-body'),
    children: [
      PInput(semanticLabel: '셸 안 칸', placeholder: '셸 안 칸'),
      for (var i = 0; i < 30; i++) SizedBox(height: 48, child: Text('줄$i')),
    ],
  );
}

GoRouter _router() => GoRouter(
  initialLocation: '/calendar',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => MobileScaffold(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const SizedBox())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/expense', builder: (_, _) => const SizedBox()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/calendar',
              builder: (_, _) => const CalendarScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/more', builder: (_, _) => const _MoreWithField()),
          ],
        ),
      ],
    ),
  ],
);

/// 가로 폰(Pixel 8 · 2400×1080 · 2.625 → 914 × 411). 셸 안 칸 시험의 키보드는 270.
const _landscape = Size(914, 411);
const double _keyboard = 270;

void main() {
  Future<GoRouter> pump(WidgetTester tester) async {
    tester.view.physicalSize = _landscape * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          unreadCountProvider.overrideWith((ref) async => 0),
          userCalendarListProvider.overrideWith((ref) async => const [_cal]),
          monthEventsProvider.overrideWith((ref, key) async => const []),
          holidayListProvider.overrideWith((ref, key) async => <Holiday>[]),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          builder: (c, child) {
            syncIntlLocale(Localizations.localeOf(c));
            return child!;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  void keyboard(WidgetTester tester, double height) {
    tester.view.viewInsets = FakeViewPadding(bottom: height * 2);
  }

  Finder band() => find.byKey(const ValueKey('calendar-band'));

  /// 일정 추가와 같은 꼴 — 루트 네비게이터의 입력 폼 시트, 첫 초점이 입력칸.
  Future<void> openFormSheet(WidgetTester tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    PBottomSheet.show<void>(
      tester.element(band()),
      form: true,
      initialFocus: focus,
      builder: (_) =>
          PInput(focusNode: focus, semanticLabel: '제목', placeholder: '제목'),
    );
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, focus);
  }

  testWidgets('가로 + 키보드 — 셸 위 입력 시트가 키보드를 올려도 뒤 캘린더는 줄지 않고 넘치지 않는다', (
    tester,
  ) async {
    await pump(tester);
    final full = tester.getSize(band()).height;
    // QA 가 본 넘침 12 를 그대로 만든다 — 줄어든 띠가 달 줄 + 요일 줄보다 12 낮아지는 키보드
    final rows =
        tester.getSize(find.byType(CalendarMonthRow)).height +
        tester.getSize(find.byType(CalendarWeekdayRow)).height;
    final kb = full - rows + 12;
    await openFormSheet(tester);
    keyboard(tester, kb);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(band()).height, full);

    // 시트를 닫으면 초점이 셸로 돌아오지만 입력칸이 아니다 — 내려가는 키보드를 따라 줄지 않는다
    Navigator.of(tester.element(band()), rootNavigator: true).pop();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(band()).height, full);
    keyboard(tester, 0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(band()).height, full);
  });

  testWidgets('셸 안 입력칸의 키보드는 그대로 피한다 — 본문이 키보드 높이만큼 줄어든다', (tester) async {
    final router = await pump(tester);
    router.go('/more');
    await tester.pumpAndSettle();
    final body = find.byKey(const ValueKey('more-body'));
    final full = tester.getSize(body).height;
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    keyboard(tester, _keyboard);
    await tester.pumpAndSettle();
    expect(tester.getSize(body).height, full - _keyboard);

    // 초점을 놓아 키보드가 내려가면 다시 편다
    FocusManager.instance.primaryFocus?.unfocus();
    keyboard(tester, 0);
    await tester.pumpAndSettle();
    expect(tester.getSize(body).height, full);
  });
}
