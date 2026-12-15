// 통계 비교 문장 속 기간 이름 — 영어는 상대 이름의 첫 글자만 소문자, 실제 기간 이름은 원래 표기 그대로.
//
// 결함 — en 비교 문장이 기간 이름을 통째로 소문자로 내려 "than nov 2026" · "than q3 2026" 이 됐다(`name.toLowerCase()`).
// 스펙 영어 규칙 "고유명사는 원래 표기" — 문장 안에서 내리는 건 상대 이름의 첫 글자뿐("Last month" → "last month",
// 웹 `relativeNames` 의 `lowerFirst` 와 같다). 실제 기간 이름("Nov 2026" · "Q3 2026" · "2025")은 그대로. ko 는 대소문자가
// 없어 그대로.
//
// 앱처럼 전역 로케일(Intl.defaultLocale)을 화면 로케일에 맞춰 둔다 — 실제 앱은 `MaterialApp.builder` 가 그렇게 맞춘다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_compare_parts.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/plain_text.dart';

/// 오늘 — 2027-01-15. 2027년 1월 · 1분기 · 2027년은 오늘을 품고(상대 이름), 2026년 12월 · 4분기 · 2026년은 지난 기간(실제 이름).
final _today = DateTime(2027, 1, 15, 13);

StatsPeriod _p(StatsSeg seg, DateTime from, DateTime to) =>
    StatsPeriod(seg: seg, from: from, to: to);

final _cases = <({String name, StatsPeriod period, String en, String ko})>[
  // 상대 이름 — 오늘을 품은 기간 · 직접
  (
    name: '이번 달',
    period: _p(StatsSeg.month, DateTime(2027, 1), DateTime(2027, 1, 31)),
    en: 'last month',
    ko: '지난 달',
  ),
  (
    name: '이번 분기',
    period: _p(StatsSeg.quarter, DateTime(2027, 1), DateTime(2027, 3, 31)),
    en: 'last quarter',
    ko: '지난 분기',
  ),
  (
    name: '올해',
    period: _p(StatsSeg.year, DateTime(2027, 1), DateTime(2027, 12, 31)),
    en: 'last year',
    ko: '작년',
  ),
  (
    name: '직접(해를 건넌 범위)',
    period: _p(StatsSeg.custom, DateTime(2025, 11, 10), DateTime(2026, 11, 10)),
    en: 'previous period',
    ko: '이전 기간',
  ),
  // 실제 이름 — 지난 달 · 분기 · 해
  (
    name: '지난 달(2026년 12월)',
    period: _p(StatsSeg.month, DateTime(2026, 12), DateTime(2026, 12, 31)),
    en: 'Nov 2026',
    ko: '2026년 11월',
  ),
  (
    name: '지난 분기(2026년 4분기)',
    period: _p(StatsSeg.quarter, DateTime(2026, 10), DateTime(2026, 12, 31)),
    en: 'Q3 2026',
    ko: '2026년 3분기',
  ),
  (
    name: '지난 해(2026년)',
    period: _p(StatsSeg.year, DateTime(2026), DateTime(2026, 12, 31)),
    en: '2025',
    ko: '2025년',
  ),
];

Future<void> _pump(WidgetTester tester, Locale locale, Widget child) async {
  Intl.defaultLocale = locale.languageCode;
  tester.view.physicalSize = const Size(720, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

RangeSummary _summary(StatsPeriod p, int expense) => RangeSummary(
  startDate: ymd(p.from),
  endDate: ymd(p.to),
  totalExpense: expense,
);

Widget _summarySection(StatsPeriod p, {required int prev}) =>
    StatsCompareSummarySection(
      period: p,
      now: _summary(p, 100000),
      prev: _summary(p, prev),
      masked: false,
    );

void main() {
  setUp(() => statsNow = () => _today);
  tearDown(() {
    statsNow = DateTime.now;
    Intl.defaultLocale = null;
  });

  for (final c in _cases) {
    group(c.name, () {
      testWidgets('en 비교 문장 — "than ${c.en}"', (tester) async {
        await _pump(
          tester,
          const Locale('en'),
          _summarySection(c.period, prev: 300000),
        );
        expect(findRichPlain('less than ${c.en}'), findsOneWidget);
      });

      testWidgets('en 지난 기간 데이터 없음 — "No data for ${c.en}"', (tester) async {
        await _pump(
          tester,
          const Locale('en'),
          _summarySection(c.period, prev: 0),
        );
        expect(findPlainContaining('No data for ${c.en}'), findsOneWidget);
      });

      testWidgets('en 요일 비교 — "Similar to ${c.en}."', (tester) async {
        await _pump(
          tester,
          const Locale('en'),
          StatsCompareWeekdaySection(
            period: c.period,
            nowExpenses: const <Expense>[],
            prevExpenses: const <Expense>[],
            masked: false,
          ),
        );
        expect(findRichPlain('Similar to ${c.en}.'), findsOneWidget);
      });

      testWidgets('ko 비교 문장은 그대로 — "${c.ko}보다"', (tester) async {
        await _pump(
          tester,
          const Locale('ko'),
          _summarySection(c.period, prev: 300000),
        );
        expect(findRichPlain('${c.ko}보다'), findsOneWidget);
      });

      testWidgets('ko 지난 기간 데이터 없음은 그대로 — "${c.ko} 데이터 없음"', (tester) async {
        await _pump(
          tester,
          const Locale('ko'),
          _summarySection(c.period, prev: 0),
        );
        expect(findPlainContaining('${c.ko} 데이터 없음'), findsOneWidget);
      });
    });
  }
}
