// 낭독 라벨에 keepAll 의 잇기 글자가 새지 않는지(QA 앱 3225 #8) — keepAll 은 보이는 글의 글자 사이에 U+2060 을, keepAllAmount 는
// 쉼표 뒤에 U+200B 를 넣는다. 그 글을 그대로 Text 에 주면 읽는 이름도 "Y⁠o⁠u s⁠p⁠e⁠n⁠t ₩⁠7⁠,​4⁠6⁠3 …" 이 된다(iOS semantics ·
// 안드 접근성 노드 둘 다). 읽는 이름은 원래 글이어야 한다.
//
// 부호 잇기(#710 — 포매터가 부호 바로 뒤에 둔 U+2060, `−⁠₩1,000`)는 원래 글의 일부라 읽는 이름에 남아도 된다. 그래서 "부호(− +)
// 바로 뒤가 아닌 U+2060" 과 U+200B 를 새어 든 글자로 본다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_view.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_detail_body.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/expense_screen.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_compare_parts.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/message_spans.dart';

final _wj = String.fromCharCode(0x2060);
final _zw = String.fromCharCode(0x200B);

/// 새어 든 잇기 글자 — U+200B, 또는 부호(− +) 바로 뒤가 아닌 U+2060
final _leak = RegExp('$_zw|(?<![−+])$_wj');

/// 화면 전체 의미 노드의 이름 · 값 · 힌트 · 풍선말
List<String> _allLabels(WidgetTester tester) {
  var node = tester.getSemantics(find.byType(Scaffold).first);
  while (node.parent != null) {
    node = node.parent!;
  }
  final out = <String>[];
  void visit(SemanticsNode n) {
    for (final s in [n.label, n.value, n.hint, n.tooltip]) {
      if (s.isNotEmpty) out.add(s);
    }
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  visit(node);
  return out;
}

List<String> _leaked(WidgetTester tester) =>
    _allLabels(tester).where(_leak.hasMatch).toList();

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

Widget _app(String locale, Widget home, {List overrides = const []}) =>
    ProviderScope(
      overrides: [...overrides],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        home: Scaffold(body: home),
      ),
    );

void _view(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

/// 가계부 — 이번 달 [thisMonth] · 지난달 [lastMonth] 지출(요약 인사이트 문장이 나온다)
Future<void> _pumpLedger(
  WidgetTester tester,
  String locale, {
  required int thisMonth,
  required int lastMonth,
}) async {
  _view(tester);
  Intl.defaultLocale = locale;
  final now = DateTime.now();
  final thisKey = (year: now.year, month: now.month);
  final prev = DateTime(now.year, now.month - 1, 1);
  Expense tx(int id, DateTime d, int amount) => Expense(
    rowId: id,
    expenseType: 'EXPENSE',
    amount: amount,
    expenseDate: '${_ymd(d)}T00:00:00',
  );
  await tester.pumpWidget(
    _app(
      locale,
      const ExpenseScreen(),
      overrides: [
        categoriesProvider.overrideWith((ref) async => const []),
        assetsProvider.overrideWith((ref) async => const []),
        assetTransfersProvider.overrideWith((ref, key) async => const []),
        monthExpensesProvider.overrideWith(
          (ref, key) async => key == thisKey
              ? [tx(1, DateTime(now.year, now.month, 1), thisMonth)]
              : [tx(2, prev, lastMonth)],
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// 홈 — 이번 달 지출 [expense](하루 평균 문장이 나온다)
Future<void> _pumpHome(WidgetTester tester, String locale) async {
  _view(tester);
  Intl.defaultLocale = locale;
  final n = DateTime.now();
  final start =
      '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-01';
  await tester.pumpWidget(
    _app(
      locale,
      const DashboardScreen(),
      overrides: [
        assetSummaryProvider.overrideWith(
          (ref, key) async =>
              const AssetSummary(totalAssets: 1000000, totalDebt: 0),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, range) async => RangeSummary(
            startDate: range.startDate,
            endDate: range.endDate,
            totalExpense: range.startDate == start ? 1234567 : 1000000,
          ),
        ),
        monthExpensesProvider.overrideWith((ref, key) async => const []),
        categoriesProvider.overrideWith((ref) async => const []),
        monthBudgetsProvider.overrideWith((ref, key) async => const []),
        budgetAlertThresholdProvider.overrideWith((ref) async => 85),
        dashboardSummaryProvider.overrideWith(
          (ref) async => DashboardSummary.fromJson(const <String, dynamic>{}),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// 통계 비교 — 요약 문장 · 카테고리 변화("Largest change" 칩)
Future<void> _pumpCompare(WidgetTester tester, String locale) async {
  _view(tester);
  Intl.defaultLocale = locale;
  final saved = statsNow;
  statsNow = () => DateTime(2026, 10, 29, 13);
  addTearDown(() => statsNow = saved);
  const now = RangeSummary(
    startDate: '2026-09-01',
    endDate: '2026-09-30',
    totalExpense: 7463000,
  );
  const prev = RangeSummary(
    startDate: '2026-08-01',
    endDate: '2026-08-31',
    totalExpense: 1234500,
  );
  await tester.pumpWidget(
    _app(
      locale,
      SingleChildScrollView(
        child: Column(
          children: [
            StatsCompareSummarySection(
              period: StatsPeriod(
                seg: StatsSeg.month,
                from: DateTime(2026, 9),
                to: DateTime(2026, 9, 30),
              ),
              now: now,
              prev: prev,
              masked: false,
            ),
            const StatsCompareCategorySection(
              now: now,
              prev: prev,
              categories: [],
              masked: false,
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => Intl.defaultLocale = null);

  for (final locale in ['ko', 'en']) {
    testWidgets('$locale 가계부 요약 문장(더 씀) — 읽는 이름에 잇기 글자가 없다', (tester) async {
      final h = tester.ensureSemantics();
      await _pumpLedger(tester, locale, thisMonth: 204950, lastMonth: 100000);
      final labels = _allLabels(tester);
      // 시험이 문장을 보고 있다 — 금액이 든 이름이 있다
      expect(
        labels.where((s) => s.replaceAll(_wj, '').contains('104,950')),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    testWidgets('$locale 가계부 요약 문장(덜 씀) — 읽는 이름에 잇기 글자가 없다', (tester) async {
      final h = tester.ensureSemantics();
      await _pumpLedger(tester, locale, thisMonth: 100000, lastMonth: 111881);
      expect(
        _allLabels(
          tester,
        ).where((s) => s.replaceAll(_wj, '').contains('11,881')),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    testWidgets('$locale 홈 하루 평균 문장 — 읽는 이름에 잇기 글자가 없다', (tester) async {
      final h = tester.ensureSemantics();
      await _pumpHome(tester, locale);
      final l = await AppLocalizations.delegate.load(Locale(locale));
      final head = l.dashDailyAvg('').split(' ').first;
      expect(
        _allLabels(tester).where((s) => s.replaceAll(_wj, '').contains(head)),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    testWidgets('$locale 통계 비교 문장 · 카테고리 변화 칩 — 읽는 이름에 잇기 글자가 없다', (
      tester,
    ) async {
      final h = tester.ensureSemantics();
      await _pumpCompare(tester, locale);
      final l = await AppLocalizations.delegate.load(Locale(locale));
      expect(
        _allLabels(
          tester,
        ).where((s) => s.replaceAll(_wj, '').contains(l.statsSortByChange)),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });
  }

  // #739 — keepAll 이 하이픈 뒤(글자 · 숫자 + "-" + 글자)에 U+200B(끊는 자리)를 넣는다. PText 밖의 그냥 Text(keepAll(…)) ·
  // TextSpan · ds 부품도 읽는 이름은 원래 글이라(#712 — `semanticsLabel: 원래 글`, keep_all_semantics_guard_test 가 소스로 지킨다)
  // U+2060 과 같은 길로 U+200B 도 걸러진다. 각 자리에서 그린 글에 U+200B 가 실제로 든다는 전제를 먼저 본다.
  group('하이픈 뒤 끊는 자리(U+200B) — 읽는 이름에 섞이지 않는다', () {
    /// [of] 아래 그린 글 전부(읽는 이름 말고 보이는 글)
    String drawn(WidgetTester tester, Finder of) => tester
        .widgetList<RichText>(
          find.descendant(of: of, matching: find.byType(RichText)),
        )
        .map((t) => t.text.toPlainText(includeSemanticsLabels: false))
        .join('\n');

    testWidgets('en 일정 상세 — 하이픈 제목(Text(keepAll)) · D-DAY 배지', (tester) async {
      final h = tester.ensureSemantics();
      _view(tester);
      const title = 'Check-in at the hotel';
      await tester.pumpWidget(
        _app(
          'en',
          SingleChildScrollView(
            child: CalendarEventDetailBody(
              event: const CalendarEvent(
                rowId: 1,
                title: title,
                startDate: '2026-10-29T15:00:00',
                endDate: '2026-10-29T16:00:00',
                isAllDay: 'N',
                calendarRowId: 4,
              ),
              calendars: const [
                UserCalendar(
                  rowId: 4,
                  calendarName: 'Personal',
                  color: '#8b4dba',
                  myRole: 'OWNER',
                ),
              ],
              today: DateTime(2026, 10, 29, 13),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(drawn(tester, find.byType(Scaffold)), contains(_zw));
      final labels = _allLabels(tester);
      expect(labels.where((s) => s.contains(title)), isNotEmpty);
      expect(labels.where((s) => s.contains('D-DAY')), isNotEmpty);
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    testWidgets('en 키 칸 — 설명(sk-ant-) · 예시 · 오류(ASSIST_005) 의 이름 · 힌트는 원래 글', (
      tester,
    ) async {
      final h = tester.ensureSemantics();
      _view(tester);
      final l = await AppLocalizations.delegate.load(const Locale('en'));
      Future<void> pump({String? error}) async {
        await tester.pumpWidget(
          _app(
            'en',
            Padding(
              padding: const EdgeInsets.all(16),
              child: PField(
                label: l.assistantKeyFieldLabel,
                description: l.assistantKeyHelp,
                errorMessage: error,
                invalid: error != null,
                child: PInput(placeholder: l.assistantKeyPlaceholder),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump();
      expect(drawn(tester, find.byType(PField)), contains(_zw));
      var labels = _allLabels(tester);
      expect(labels.where((s) => s.contains(l.assistantKeyHelp)), isNotEmpty);
      expect(
        labels.where((s) => s.contains(l.assistantKeyPlaceholder)),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);

      await pump(error: l.assistantErrAssist005);
      expect(drawn(tester, find.byType(PField)), contains(_zw));
      labels = _allLabels(tester);
      expect(
        labels.where((s) => s.contains(l.assistantErrAssist005)),
        isNotEmpty,
      );
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    testWidgets('en 챗봇 답(TextSpan(keepAll)) — 하이픈 낱말', (tester) async {
      final h = tester.ensureSemantics();
      _view(tester);
      const answer = 'Re-enter your key on the to-do screen.';
      await tester.pumpWidget(_app('en', const AssistantAnswerText(answer)));
      await tester.pumpAndSettle();
      expect(drawn(tester, find.byType(AssistantAnswerText)), contains(_zw));
      expect(_allLabels(tester).where((s) => s.contains(answer)), isNotEmpty);
      expect(_leaked(tester), isEmpty);
      h.dispose();
    });

    test('withoutJoiners — 하이픈 뒤 U+200B 도 걷는다', () {
      const s = 'All already-recorded transactions · D-DAY · sk-ant-';
      expect(keepAll(s), contains(_zw));
      expect(withoutJoiners(keepAll(s)), s);
    });
  });

  group('공용 자리', () {
    test('withoutJoiners — U+2060 · U+200B 를 걷는다', () {
      expect(withoutJoiners(keepAllAmount('하루 평균 7,463원')), '하루 평균 7,463원');
    });

    test('messageSpans — 문장 조각의 읽는 이름은 원래 글', () {
      final spans = messageSpans('You spent ${messageMark(0)} a day.', [
        const TextSpan(text: 'X'),
      ]).cast<TextSpan>();
      expect(spans.first.text, keepAll('You spent '));
      expect(spans.first.semanticsLabel, 'You spent ');
      expect(spans.last.semanticsLabel, ' a day.');
    });

    test('PDelta 읽는 문장 — keepAllAmount 를 건 값을 받아도 잇기 글자가 없다', () {
      final s = deltaSentence(
        PDeltaDirection.up,
        keepAllAmount('1,234,567원'),
        keepAll('지난달보다'),
        basis: keepAll('지난달'),
      );
      expect(s, '지난달보다 1,234,567원 늘었어요');
    });
  });
}
