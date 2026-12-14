// 페이지 본문 실패는 남은 본문의 세로 가운데에 선다(result-section.md 33행 "놓인 자리의 가운데에 섭니다").
//
// 실패면 거르기 · 탭 · 검색칸을 걷어 실패 한 벌만 남는다. 그 한 벌이 목록 자리(ListView) 맨 위에 붙어 있으면 아래가 텅 빈
// 화면이 된다 — 메모 화면 실패처럼 위 고정 줄(안내 글 · 달 줄) 아래 남은 높이의 가운데에 둔다.
// 검색 시트 · 팝오버의 0건은 "검색칸 바로 아래" 그대로다(searchable-list.md) — 여기서 보지 않는다.
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/now_tick.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_parts.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_settings_screen.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_labels_screen.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_manage_screen.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_surface_parts.dart';
import 'package:groo_damda_app/features/category/presentation/category_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/settings/application/session_providers.dart';
import 'package:groo_damda_app/features/settings/presentation/devices_screen.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/presentation/fixed_bulk_page.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_band.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_content.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget screen,
  List<Override> overrides,
) async {
  tester.view.physicalSize = const Size(360 * 3, 780 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        hideCardProvider.overrideWith((ref, card) => false),
        ...overrides,
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 실패 한 벌의 그린 묶음(아이콘 위 ~ [다시 시도] 아래)의 세로 가운데.
double _resultCenter(WidgetTester tester) {
  final result = find.byType(PResultSection);
  expect(result, findsOneWidget);
  final top = tester
      .getRect(find.descendant(of: result, matching: find.byType(Icon)).first)
      .top;
  final bottom = tester
      .getRect(find.descendant(of: result, matching: find.byType(PButton)).last)
      .bottom;
  return (top + bottom) / 2;
}

/// 남은 본문 [top, bottom] 의 세로 가운데에 있다(1px 안).
void _expectCentered(WidgetTester tester, double top, double bottom) {
  final center = _resultCenter(tester);
  expect(
    center,
    moreOrLessEquals((top + bottom) / 2, epsilon: 1),
    reason: '실패 한 벌이 남은 본문($top ~ $bottom)의 가운데가 아니다 — 위에 붙었다',
  );
}

double _bottomOf(WidgetTester tester, Finder f) => tester.getRect(f).bottom;
double _topOf(WidgetTester tester, Finder f) => tester.getRect(f).top;

Never _boom() => throw Exception('server error 원문');

void main() {
  setUpAll(loadOfflineShotFonts);

  testWidgets('카테고리 관리 — 탭 · 검색칸을 걷은 본문 전체의 세로 가운데', (tester) async {
    await _pump(tester, const CategoryScreen(), [
      categoriesProvider.overrideWith((ref) async => _boom()),
    ]);
    await offlineShotScreen(tester, 'app_category_failed_center');
    final band = find.byType(PScreenBandBody);
    _expectCentered(tester, _topOf(tester, band), _bottomOf(tester, band));
  });

  testWidgets('캘린더 관리 — 본문 전체의 세로 가운데', (tester) async {
    await _pump(tester, const CalendarManageScreen(calendarId: 1), [
      userCalendarListProvider.overrideWith((ref) async => _boom()),
    ]);
    await offlineShotScreen(tester, 'app_calendar_manage_failed_center');
    final band = find.byType(PScreenBandBody);
    _expectCentered(tester, _topOf(tester, band), _bottomOf(tester, band));
  });

  testWidgets('라벨 관리 — 안내 글 아래 남은 본문의 세로 가운데', (tester) async {
    await _pump(tester, const CalendarLabelsScreen(), [
      eventLabelsProvider.overrideWith((ref) async => _boom()),
    ]);
    await offlineShotScreen(tester, 'app_calendar_labels_failed_center');
    _expectCentered(
      tester,
      _bottomOf(tester, find.byType(CalendarSurfaceCallout)),
      _bottomOf(tester, find.byType(PScreenBandBody)),
    );
  });

  testWidgets('로그인한 기기 — 안내 글 아래 남은 본문의 세로 가운데', (tester) async {
    await _pump(tester, const DevicesScreen(), [
      nowTickProvider.overrideWith(_FixedNow.new),
      deviceSessionListProvider.overrideWith((ref) async => _boom()),
    ]);
    await offlineShotScreen(tester, 'app_devices_failed_center');
    final intro = find.ancestor(
      of: find.byKey(const ValueKey('devices-intro')),
      matching: find.byType(Padding),
    );
    _expectCentered(
      tester,
      _bottomOf(tester, intro.first),
      _bottomOf(tester, find.byType(PScreenContent).first),
    );
  });

  testWidgets('예산 설정 — 달 줄은 남고(다른 달을 받는 길) 그 아래 남은 본문의 세로 가운데', (tester) async {
    await _pump(tester, const BudgetSettingsScreen(), [
      monthBudgetsProvider.overrideWith((ref, key) async => _boom()),
      rangeSummaryProvider.overrideWith((ref, r) async => _boom()),
      categoriesProvider.overrideWith((ref) async => const <ExpenseCategory>[]),
      budgetComplianceProvider.overrideWith((ref, months) async => const []),
    ]);
    await offlineShotScreen(tester, 'app_budget_settings_failed_center');
    expect(find.byType(BudgetMonthRow), findsOneWidget);
    _expectCentered(
      tester,
      _bottomOf(tester, find.byType(BudgetMonthRow)),
      _bottomOf(tester, find.byType(PScreenBandBody)),
    );
  });

  testWidgets('고정 정리 — 안내 글 아래 남은 본문의 세로 가운데', (tester) async {
    await _pump(
      tester,
      const FixedBulkPage(
        range: (startDate: '2026-10-01', endDate: '2026-10-31'),
      ),
      [rangeExpensesProvider.overrideWith((ref, k) async => _boom())],
    );
    await offlineShotScreen(tester, 'app_fixed_bulk_failed_center');
    // 안내 글 아래 16 을 띄운 자리부터 본문 끝까지
    final desc = findPlainContaining('기간의 거래예요');
    _expectCentered(
      tester,
      _bottomOf(tester, desc) + 16,
      _bottomOf(tester, find.byType(PScreenContent).first),
    );
  });
}

class _FixedNow extends NowTick {
  @override
  DateTime build() => DateTime(2026, 12, 14, 12);
}
