// 시트에서 고르는 값은 회전 · 테마 전환으로 시트가 다시 그려져도 남는다(QA 12-25 안드 A2) — 고르는 동안 칸 값은 그대로이고
// "완료" 에 들어가는 시트 모두(날짜 · 시각 · 달 · 가계부 필터 기간 · 통계 기간 · 내보내기 기간 · 일정 알림 여럿 고르기 ·
// 카탈로그 견본 셋). 예전에는 고르는 값이 시트 builder 안의 지역 변수라, builder 가 다시 불리면 처음 값으로 돌아가
// "완료" 가 옛 값을 넣었다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_pickers.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/filter_bodies.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_range_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/date_picker/date_picker_demo.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';
import 'package:groo_damda_app/shared/ds/month_picker/p_month_picker.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';
import 'package:groo_damda_app/shared/ds/time_picker/time_picker_demo.dart';
import 'package:groo_damda_app/shared/forms/day_sheet.dart';
import 'package:groo_damda_app/shared/forms/time_sheet.dart';

import '../../support/plain_text.dart';

final _today = DateTime(2026, 12, 20);
const _portrait = Size(411 * 2, 900 * 2);

/// 시트 하나 — 여는 법, 고르는 법(사용자가 바꾼 것과 같은 콜백), "완료" 가 돌려줄 값.
class _Case {
  const _Case(this.name, this.open, this.pick, this.want);
  final String name;
  final Future<Object?> Function(BuildContext context) open;
  final Future<void> Function(WidgetTester tester) pick;
  final Object want;
}

PDatePicker _picker(WidgetTester tester) =>
    tester.widget<PDatePicker>(find.byType(PDatePicker));

Future<void> _pickRange(WidgetTester tester) async {
  _picker(tester).onRange!(
    PDateRange(start: DateTime(2026, 12, 3), end: DateTime(2026, 12, 9)),
  );
  await tester.pump();
}

final _range = PDateRange(
  start: DateTime(2026, 12, 3),
  end: DateTime(2026, 12, 9),
);

final _cases = <_Case>[
  _Case(
    '날짜 시트',
    (c) => showDaySheet(c, title: '날짜', value: DateTime(2026, 12, 25)),
    (tester) async {
      _picker(tester).onSingle!(DateTime(2026, 12, 27));
      await tester.pump();
    },
    DateTime(2026, 12, 27),
  ),
  _Case(
    '시각 시트',
    (c) => showTimeSheet(c, title: '시각', value: const PTimeValue(9, 0)),
    (tester) async {
      tester.widget<PTimePicker>(find.byType(PTimePicker)).onChanged!(
        const PTimeValue(21, 41),
      );
      await tester.pump();
    },
    const PTimeValue(21, 41),
  ),
  _Case('달 고르기', (c) => showPMonthPicker(c, initial: DateTime(2026, 12)), (
    tester,
  ) async {
    tester.widget<PMonthWheel>(find.byType(PMonthWheel)).onChanged(2027, 3);
    await tester.pump();
  }, DateTime(2027, 3)),
  _Case(
    '가계부 필터 기간',
    (c) => showFilterPeriodSheet(c, current: null),
    _pickRange,
    _range,
  ),
  _Case(
    '통계 기간',
    (c) => showStatsRangeSheet(c, StatsPeriod.thisMonth(_today), today: _today),
    _pickRange,
    'from 2026-12-03 to 2026-12-09',
  ),
  _Case(
    '내보내기 기간',
    (c) => showExportRangeSheet(c, current: const PDateRange(), today: _today),
    _pickRange,
    _range,
  ),
  _Case(
    '일정 알림(여럿 고르기)',
    (c) => showCalendarMultiChoiceSheet(
      c,
      title: '알림',
      items: const [
        CalendarChoice(value: 0, label: '정각'),
        CalendarChoice(value: 1440, label: '1일 전'),
      ],
      selected: const [],
    ),
    (tester) async {
      await tester.tap(findText('1일 전'));
      await tester.pump();
    },
    const [1440],
  ),
  _Case(
    '견본 날짜 시트',
    (c) =>
        showDatePickerSheet(c, current: DateTime(2026, 12, 25), today: _today),
    (tester) async {
      _picker(tester).onSingle!(DateTime(2026, 12, 27));
      await tester.pump();
    },
    DateTime(2026, 12, 27),
  ),
  _Case(
    '견본 기간 시트',
    (c) => showRangePickerSheet(c, today: _today),
    _pickRange,
    _range,
  ),
  _Case(
    '견본 시각 시트',
    (c) => showTimePickerSheet(c, current: const PTimeValue(9, 0)),
    (tester) async {
      tester.widget<PTimePicker>(find.byType(PTimePicker)).onChanged!(
        const PTimeValue(21, 41),
      );
      await tester.pump();
    },
    const PTimeValue(21, 41),
  ),
];

/// 결과를 비교할 모양 — 통계 기간은 시작 · 끝만 본다.
Object? _comparable(Object? v) => switch (v) {
  StatsPeriod p =>
    'from ${p.from.toIso8601String().substring(0, 10)} to ${p.to.toIso8601String().substring(0, 10)}',
  _ => v,
};

void main() {
  for (final c in _cases) {
    for (final how in const ['회전', '테마 전환']) {
      testWidgets('${c.name} — $how 뒤에도 고른 값이 남아 "완료" 에 들어간다', (tester) async {
        tester.view.physicalSize = _portrait;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final dark = ValueNotifier(false);
        Object? result;
        var closed = false;
        await tester.pumpWidget(
          ValueListenableBuilder<bool>(
            valueListenable: dark,
            builder: (_, isDark, _) => MaterialApp(
              theme: GrooTheme.light(),
              darkTheme: GrooTheme.dark(),
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('ko'),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => TextButton(
                    onPressed: () async {
                      result = await c.open(ctx);
                      closed = true;
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await c.pick(tester);
        if (how == '회전') {
          tester.view.physicalSize = _portrait.flipped;
          await tester.pumpAndSettle();
          tester.view.physicalSize = _portrait;
        } else {
          dark.value = true;
        }
        await tester.pumpAndSettle();

        await tester.tap(findWidgetWithText(PButton, '완료'));
        await tester.pumpAndSettle();
        expect(closed, isTrue);
        expect(_comparable(result), c.want);
      });
    }
  }
}
