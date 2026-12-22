// 날짜 하나를 고르는 시트는 한 달(‹ › 로 넘긴다), 기간을 고르는 시트만 이어지는 달이다(date-picker.md 63 · 114 · 116).
//
// 하루 — 공용 [showDaySheet] 와 그것을 여는 자리(거래 추가 날짜 조각 · 일정 폼 날짜 · 반복 시작일).
// 기간 — 통계 기간 · 가계부 필터(검색과 같은 시트) 기간 시트는 그대로 이어지는 달.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/calendar/data/calendar_repository.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_clock.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/filter_bodies.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/data/recurring_repository.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_form.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_range_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';
import 'package:groo_damda_app/shared/forms/day_sheet.dart';
import 'package:groo_damda_app/shared/forms/step_probe.dart';

import 'calendar/support/event_form_support.dart';
import '../support/plain_text.dart';

late AppLocalizations l;

/// 달력이 쓰는 말(이전 달 · 다음 달 단추 이름).
PDatePickerLabels _labels(WidgetTester tester) =>
    tester.widget<PDatePicker>(find.byType(PDatePicker)).labels;

/// 그려진 달 격자의 키(`date-grid-2026-10`).
List<String> _grids() => [
  for (final e
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('date-grid-'),
          )
          .evaluate())
    (e.widget.key! as ValueKey<String>).value,
];

/// 한 달 달력 — 머리(달 이름 · ‹ ›)가 있고, 달은 하나만 그리고, 위아래로 굴리는 달 목록이 없다.
void _expectMonthView(WidgetTester tester, String where) {
  final picker = tester.widget<PDatePicker>(find.byType(PDatePicker));
  expect(picker.selection, PDateSelection.single, reason: '$where — 하루 고르기');
  expect(
    picker.visibleRange,
    PDateVisibleRange.month,
    reason: '$where — 하루는 한 달(date-picker.md 63 · 114)',
  );
  expect(
    find.byKey(const ValueKey('date-header')),
    findsOneWidget,
    reason: '$where — 달 이름 · ‹ › 머리',
  );
  expect(find.bySemanticsLabel(_labels(tester).previousMonth), findsOneWidget);
  expect(find.bySemanticsLabel(_labels(tester).nextMonth), findsOneWidget);
  expect(
    find.byKey(const ValueKey('date-scroll')),
    findsNothing,
    reason: '$where — 이어지는 달 목록이 없다',
  );
  expect(_grids(), hasLength(1), reason: '$where — 한 달만 그린다');
}

/// 이어지는 달 — 머리 없이 달이 위아래로 이어진다.
void _expectContinuous(WidgetTester tester, String where) {
  final picker = tester.widget<PDatePicker>(find.byType(PDatePicker));
  expect(picker.selection, PDateSelection.range, reason: '$where — 기간 고르기');
  expect(
    picker.visibleRange,
    PDateVisibleRange.continuous,
    reason: '$where — 시트의 기간은 이어지는 달(date-picker.md 116)',
  );
  expect(find.byKey(const ValueKey('date-scroll')), findsOneWidget);
  expect(find.byKey(const ValueKey('date-header')), findsNothing);
  expect(_grids().length, greaterThan(1), reason: '$where — 달이 여럿 이어진다');
}

Future<void> _host(
  WidgetTester tester,
  void Function(BuildContext) open, {
  List overrides = const [],
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => open(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

Future<void> _tapLabel(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

class _ExpenseRepo extends ExpenseRepository {
  _ExpenseRepo() : super(Dio(BaseOptions(baseUrl: 'https://example.invalid')));
  @override
  Future<List<Expense>> list({
    String? startDate,
    String? endDate,
    int? categoryId,
    int? assetId,
    String? expenseType,
  }) async => const [];
}

const _food = ExpenseCategory(
  rowId: 2,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 0,
  icon: 'utensils',
  color: '#2c70bf',
);
const _bank = Asset(
  rowId: 7,
  assetName: '주거래',
  assetType: 'BANK_ACCOUNT',
  balance: 1000000,
  isIncludedInTotal: 'Y',
);

void main() {
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('하루 고르기 — 한 달', () {
    testWidgets('공용 날짜 시트는 한 달이고 › · ‹ 로 한 달씩 넘기며, min 앞 날은 막힌다', (
      tester,
    ) async {
      DateTime? picked;
      await _host(tester, (ctx) async {
        picked = await showDaySheet(
          ctx,
          title: l.expDate,
          value: DateTime(2026, 10, 20),
          today: DateTime(2026, 10, 29),
          min: DateTime(2026, 10, 5),
        );
      });
      _expectMonthView(tester, '공용 날짜 시트');
      expect(_grids(), ['date-grid-2026-10']);
      expect(
        tester.widget<PDatePicker>(find.byType(PDatePicker)).min,
        DateTime(2026, 10, 5),
      );

      await _tapLabel(tester, _labels(tester).nextMonth);
      expect(_grids(), ['date-grid-2026-11'], reason: '› — 다음 달 하나만');
      await _tapLabel(tester, _labels(tester).previousMonth);
      await _tapLabel(tester, _labels(tester).previousMonth);
      expect(_grids(), ['date-grid-2026-09'], reason: '‹ — 앞 달 하나만');

      // 9월은 모두 min(10-05) 앞 — 눌러도 고르지 않아 "완료" 는 처음 값(10-20)을 돌려준다
      await tester.tap(find.byKey(const ValueKey('date-2026-09-30')));
      await tester.pumpAndSettle();
      await tester.tap(findText(l.actionDone));
      await tester.pumpAndSettle();
      expect(picked, DateTime(2026, 10, 20));
      expect(find.byType(PDatePicker), findsNothing);
    });

    testWidgets('거래 추가 — 날짜 조각을 누르면 한 달 시트', (tester) async {
      final savedNow = calendarNow;
      calendarNow = () => DateTime(2026, 12, 22, 13, 35);
      addTearDown(() => calendarNow = savedNow);
      await _host(
        tester,
        (ctx) => showAddTxSheet(ctx),
        overrides: [
          categoriesProvider.overrideWith((ref) async => [_food]),
          assetsProvider.overrideWith((ref) async => [_bank]),
          presetListProvider.overrideWith((ref) async => []),
          expenseRepositoryProvider.overrideWith((ref) async => _ExpenseRepo()),
        ],
      );
      await tester.enterText(find.byType(EditableText).first, '12000');
      await tester.pump();
      await tester.tap(findText(l.actionNext));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final day = find.bySemanticsLabel(RegExp('^${l.expDate}, '));
      await tester.ensureVisible(day.first);
      await tester.pumpAndSettle();
      await tester.tap(day.first);
      await tester.pumpAndSettle();
      _expectMonthView(tester, '거래 추가 날짜');
      expect(_grids(), ['date-grid-2026-12']);
    });

    testWidgets('일정 폼 — 시작 날짜 · 종료 날짜 시트는 한 달', (tester) async {
      await openEventForm(tester, repo: CalendarRepository(Dio()));
      for (final i in [0, 1]) {
        await tester.tap(findText('10월 29일 (목)').at(i));
        await tester.pumpAndSettle();
        _expectMonthView(tester, '일정 폼 날짜 $i');
        expect(_grids(), ['date-grid-2026-10']);
        await tester.tap(
          find.byKey(const ValueKey('p-bottom-sheet-close')).last,
        );
        await tester.pumpAndSettle();
      }
    });

    testWidgets('반복 — 시작일 시트는 한 달', (tester) async {
      await _host(
        tester,
        (ctx) => PBottomSheet.show<void>(
          ctx,
          builder: (_) => RecurringFormFlow(
            expenseSeed: const Expense(
              rowId: 9,
              expenseType: 'EXPENSE',
              amount: 12000,
              expenseDate: '2026-10-23T12:00:00',
              categoryRowId: 2,
              assetRowId: 7,
            ),
            probe: StepProbe(),
            onBack: () {},
            onSaved: () {},
          ),
        ),
        overrides: [
          recurringRepositoryProvider.overrideWith(
            (ref) async => RecurringRepository(Dio()),
          ),
          recurringListProvider.overrideWith((ref) async => const []),
          categoriesProvider.overrideWith((ref) async => const [_food]),
          assetsProvider.overrideWith((ref) async => [_bank]),
        ],
      );
      final row = findText(l.recStartDay);
      await tester.ensureVisible(row.first);
      await tester.pumpAndSettle();
      await tester.tap(row.first);
      await tester.pumpAndSettle();
      _expectMonthView(tester, '반복 시작일');
      expect(_grids(), ['date-grid-2026-10']);
    });
  });

  group('기간 고르기 — 이어지는 달 그대로', () {
    testWidgets('통계 기간 시트', (tester) async {
      await _host(
        tester,
        (ctx) => showStatsRangeSheet(
          ctx,
          StatsPeriod.thisMonth(DateTime(2026, 10, 29)),
          today: DateTime(2026, 10, 29),
        ),
      );
      _expectContinuous(tester, '통계 기간');
    });

    testWidgets('가계부 필터 · 검색 기간 시트', (tester) async {
      await _host(tester, (ctx) => showFilterPeriodSheet(ctx, current: null));
      _expectContinuous(tester, '필터 기간');
    });
  });
}
