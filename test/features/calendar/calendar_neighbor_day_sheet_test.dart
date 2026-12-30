// 캘린더 월 격자 — 이웃 달 칸의 그날 시트 (QA 12-25 W1 F5).
//
// 12월 격자의 1월 1일 칸을 열면 그날 일정과 공휴일(신정)이 함께 나온다. 시트의 공휴일도 격자와 같은
// 범위(보이는 첫 칸 ~ 마지막 칸)로 묻는다 — 고른 달 1일 ~ 말일로 물으면 1월 1일 공휴일이 빠진다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_clock.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/domain/holiday.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import '../../support/plain_text.dart';
import '../../support/pin_format_now.dart';

const _cal = UserCalendar(rowId: 1, calendarName: '개인', isDefault: true);

const _holidays = [
  Holiday(rowId: 1, holidayDate: '2026-12-25', holidayName: '기독탄신일'),
  Holiday(rowId: 2, holidayDate: '2027-01-01', holidayName: '신정'),
];

void main() {
  pinFormatNow(DateTime(2026, 12, 15));
  setUp(() => calendarNow = () => DateTime(2026, 12, 25, 9));
  tearDown(() => calendarNow = DateTime.now);

  testWidgets('12월 격자의 1월 1일 칸 — 그날 시트에 일정과 공휴일(신정)이 함께 나온다', (tester) async {
    final asked = <String>[];
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userCalendarListProvider.overrideWith((ref) async => const [_cal]),
          monthEventsProvider.overrideWith(
            (ref, key) async => const [
              CalendarEvent(
                rowId: 1,
                title: '새해 첫 산책',
                calendarRowId: 1,
                startDate: '2027-01-01T09:00:00',
                endDate: '2027-01-01T10:00:00',
              ),
            ],
          ),
          // 묻는 범위 안의 공휴일만 돌려준다 — 실제 /holidays 와 같다
          holidayListProvider.overrideWith((ref, key) async {
            asked.add('${key.startDate}~${key.endDate}');
            return [
              for (final h in _holidays)
                if (h.holidayDate.compareTo(key.startDate) >= 0 &&
                    h.holidayDate.compareTo(key.endDate) <= 0)
                  h,
            ];
          }),
        ],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: const Scaffold(body: CalendarScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 격자의 마지막 줄 "1" 이 1월 1일 칸이다(첫 줄 "1" 은 12월 1일)
    await tester.tap(
      find
          .descendant(of: find.byType(CalendarScreen), matching: findText('1'))
          .last,
    );
    await tester.pumpAndSettle();

    expect(findPlain('2027년 1월 1일 (금)'), findsOneWidget);
    expect(findPlain('새해 첫 산책'), findsWidgets);
    expect(findPlain('신정'), findsWidgets);
    expect(findPlain('공휴일'), findsOneWidget, reason: '시트의 공휴일 줄 설명');
    // 격자와 시트가 같은 범위로 묻는다 — 고른 달 1일 ~ 말일로 따로 묻지 않는다
    expect(asked.toSet(), {'2026-11-29~2027-01-02'});
  });
}
