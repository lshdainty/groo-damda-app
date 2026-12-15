// 기간 · 달 이름표는 빌드할 때의 화면 로케일로 짓는다(전역 Intl.defaultLocale 이 아니라).
//
// 결함 — 앱 언어가 en 인데 통계 기간 버튼이 "2026년 12월" 이었다. 이름표가 전역 로케일(`localeIsEn()` = Intl.defaultLocale)을
// 읽어서, 위젯 트리의 로케일과 전역이 어긋나면(로케일만 바꾼 트리 · 전역을 아직 맞추기 전) 영어 화면에 한국어 날짜가 나왔다.
// (앱은 `MaterialApp.builder` 가 전역을 화면 로케일에 맞춰 대개 같았다 — 어긋난 건 그 builder 가 없는 트리였다.)
// 이제 `localeIsEnOf(context)` 로 그 빌드의 로케일을 읽는다 — en "Dec 2026"(웹 가계부 달력 `formatYearMonth` "MMM yyyy" 와 같다),
// ko "2026년 12월" 그대로, 같은 트리에서 언어를 바꾸면 바로 따라 바뀐다.
//
// 시험마다 전역을 일부러 화면과 반대로 둔다 — 전역을 읽던 옛 코드는 여기서 실패한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_format.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations_en.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations_ko.dart';
import 'package:groo_damda_app/shared/forms/month_row.dart';

import '../../support/plain_text.dart';

const _en = Locale('en');
const _ko = Locale('ko');

/// 화면 로케일과 반대인 전역 로케일 — 옛 코드(전역을 읽음)는 이 값으로 지었다.
String _opposite(Locale l) => l.languageCode == 'en' ? 'ko' : 'en';

Widget _app(Locale locale, Widget child) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

Widget _button(StatsPeriod p) => StatsPeriodButton(period: p, onPressed: () {});

final _dec = StatsPeriod(
  seg: StatsSeg.month,
  from: DateTime(2026, 12, 1),
  to: DateTime(2026, 12, 31),
);

/// 버튼의 읽기 이름(기간 이름이 든 aria 문구).
String _buttonAria(WidgetTester tester) => tester
    .getSemantics(find.byType(StatsPeriodButton))
    .getSemanticsData()
    .label;

void main() {
  tearDown(() => Intl.defaultLocale = null);

  group('통계 기간 버튼 — 화면 로케일로 짓는다', () {
    for (final (locale, text) in [(_en, 'Dec 2026'), (_ko, '2026년 12월')]) {
      testWidgets('${locale.languageCode} → "$text"(전역은 반대)', (tester) async {
        Intl.defaultLocale = _opposite(locale);
        await tester.pumpWidget(_app(locale, _button(_dec)));
        expect(findPlain(text), findsOneWidget);
        expect(_buttonAria(tester), contains(text));
      });
    }

    testWidgets('같은 위젯 트리에서 언어를 바꾸면 바로 따라 바뀐다(en → ko → en)', (tester) async {
      // 전역은 처음 값(ko)에 머문다 — 화면 로케일만 바뀌어도 버튼이 따라간다
      Intl.defaultLocale = 'ko';
      await tester.pumpWidget(_app(_en, _button(_dec)));
      expect(findPlain('Dec 2026'), findsOneWidget);

      await tester.pumpWidget(_app(_ko, _button(_dec)));
      await tester.pump();
      expect(findPlain('2026년 12월'), findsOneWidget);
      expect(findPlain('Dec 2026'), findsNothing);

      await tester.pumpWidget(_app(_en, _button(_dec)));
      await tester.pump();
      expect(findPlain('Dec 2026'), findsOneWidget);
      expect(findPlain('2026년 12월'), findsNothing);
    });

    testWidgets('분기 · 해 · 다른 해 직접 기간도 화면 로케일(웹 periodLabel 과 같은 꼴)', (
      tester,
    ) async {
      final cases = [
        (
          StatsPeriod(
            seg: StatsSeg.quarter,
            from: DateTime(2026, 10, 1),
            to: DateTime(2026, 12, 31),
          ),
          'Q4 2026',
          '2026년 4분기',
        ),
        (
          StatsPeriod(
            seg: StatsSeg.year,
            from: DateTime(2026, 1, 1),
            to: DateTime(2026, 12, 31),
          ),
          '2026',
          '2026년',
        ),
        (
          StatsPeriod(
            seg: StatsSeg.custom,
            from: DateTime(2025, 11, 10),
            to: DateTime(2026, 11, 10),
          ),
          "Nov 10, '25–Nov 10, '26",
          '25. 11. 10.~26. 11. 10.',
        ),
      ];
      for (final (p, en, ko) in cases) {
        Intl.defaultLocale = 'ko';
        await tester.pumpWidget(_app(_en, _button(p)));
        expect(findPlain(en), findsOneWidget, reason: 'en ${p.seg}');
        Intl.defaultLocale = 'en';
        await tester.pumpWidget(_app(_ko, _button(p)));
        await tester.pump();
        expect(findPlain(ko), findsOneWidget, reason: 'ko ${p.seg}');
      }
    });

    test('지난 기간 이름(비교 문장) — 문구 묶음의 로케일로', () {
      final nov = StatsPeriod(
        seg: StatsSeg.month,
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );
      final today = DateTime(2026, 12, 15);
      Intl.defaultLocale = 'ko';
      expect(nov.now(AppLocalizationsEn(), today), 'Nov 2026');
      expect(nov.previous(AppLocalizationsEn(), today), 'Oct 2026');
      Intl.defaultLocale = 'en';
      expect(nov.now(AppLocalizationsKo(), today), '2026년 11월');
      expect(nov.previous(AppLocalizationsKo(), today), '2026년 10월');
    });
  });

  group('다른 화면의 달 이름표도 화면 로케일로', () {
    Widget monthRow() => MonthRow(
      month: DateTime(2026, 12),
      onPick: () {},
      trailing: const SizedBox.shrink(),
      padding: EdgeInsets.zero,
      labelStyle: PTypography.t5,
    );

    testWidgets(
      '예산 · 캘린더 달 줄(MonthRow) — en "Dec 2026" · ko "2026년 12월", 바꾸면 바로',
      (tester) async {
        Intl.defaultLocale = 'ko';
        await tester.pumpWidget(_app(_en, monthRow()));
        expect(findPlain('Dec 2026'), findsOneWidget);
        Intl.defaultLocale = 'en';
        await tester.pumpWidget(_app(_ko, monthRow()));
        await tester.pump();
        expect(findPlain('2026년 12월'), findsOneWidget);
        expect(findPlain('Dec 2026'), findsNothing);
      },
    );

    test('반복 거래 끝 달 — 문구 묶음의 로케일로("Until Dec 2027" · "2027년 12월까지")', () {
      const it = RecurringTransaction(
        rowId: 1,
        expenseType: 'EXPENSE',
        frequency: 'MONTHLY',
        endDate: '2027-12-31',
      );
      Intl.defaultLocale = 'ko';
      expect(recEndPiece(AppLocalizationsEn(), it), 'Until Dec 2027');
      Intl.defaultLocale = 'en';
      expect(recEndPiece(AppLocalizationsKo(), it), '2027년 12월까지');
    });
  });
}
