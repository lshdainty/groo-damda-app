// 홈 카테고리 카드 합계 줄 · 이번 달 하루 평균 — 큰 글자에서 금액이 숫자 중간(쉼표 뒤)에서 끊기지 않는다(QA 2026-11-20).
//
// Typography v114 "띄어쓰기에서 먼저 넘긴다"(DESIGN.md 금액 줄바꿈) — 라벨 옆에 금액이 한 줄로 들지 않으면 금액 낱말을 통째로
// 아래 줄로 넘기고, 쉼표 뒤 꺾기는 금액 하나가 줄보다 길 때만 쓴다. 실제 글꼴(Pretendard)로 QA 조건(iOS AX5 402 · 안드로이드
// 200% 411)을 그대로 재현해 줄 수를 잰다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/hide_cards_repository.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/ds/header_row/p_header_row.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';

import '../../support/android_font_scale.dart';
import '../../support/hide_cards_fake.dart';
import '../../support/real_fonts.dart';

/// QA 데이터 — 교통 10,030 · 문화여가 7,000 · 쇼핑 5,800 · 생활 4,600 · 카페간식 2,000 = 29,430
const _qa = [10030, 7000, 5800, 4600, 2000];

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required TextScaler scaler,
  required String locale,
  List<int> amounts = _qa,
  int? budget,
  bool budgetLoading = false,
  int? today,
}) async {
  // 돈 · 날짜 포맷터의 전역 로케일 — 설정(pd-locale)이 정한다
  addTearDown(() => Intl.defaultLocale = null);
  tester.view.physicalSize = Size(width * 3, 6000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'pd-locale': locale});
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        hideCardsRepositoryProvider.overrideWith(
          (ref) async => OkHideCardsRepository(),
        ),
        assetSummaryProvider.overrideWith(
          (ref, key) async => const AssetSummary(
            netWorth: 476000,
            totalAssets: 488000,
            totalDebt: 12000,
          ),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, r) async => RangeSummary(
            startDate: r.startDate,
            endDate: r.endDate,
            totalExpense: amounts.fold(0, (a, b) => a + b),
            categoryBreakdown: [
              for (var i = 0; i < amounts.length; i++)
                CategoryBreakdown(
                  categoryRowId: i + 1,
                  categoryName: '분류 $i',
                  expenseType: 'EXPENSE',
                  totalAmount: amounts[i],
                ),
            ],
          ),
        ),
        monthExpensesProvider.overrideWith(
          (ref, key) async => [
            if (today != null)
              Expense(
                rowId: 1,
                categoryRowId: 1,
                expenseType: 'EXPENSE',
                amount: today,
                merchant: '동네 마트',
                expenseDate:
                    '${dashboardNow().toIso8601String().substring(0, 10)}T10:00:00',
              ),
          ],
        ),
        categoriesProvider.overrideWith(
          (ref) async => [
            for (var i = 0; i < amounts.length; i++)
              ExpenseCategory(
                rowId: i + 1,
                categoryName: '분류 $i',
                expenseType: 'EXPENSE',
              ),
          ],
        ),
        monthBudgetsProvider.overrideWith(
          (ref, key) => budgetLoading
              ? Completer<List<Budget>>().future
              : Future.value([
                  if (budget != null)
                    for (var i = 0; i < 3; i++)
                      Budget(
                        rowId: i + 1,
                        categoryRowId: null,
                        budgetAmount: budget,
                        budgetYear: 2026,
                        budgetMonth: 12,
                      ),
                ]),
        ),
        dashboardSummaryProvider.overrideWith(
          (ref) async => DashboardSummary.fromJson(const {
            'todoSummary': {'overDueCount': 0},
            'upcomingEvents': <Object>[],
            'recentTodos': <Object>[],
          }),
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child!,
        ),
        home: const Scaffold(body: DashboardScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  expect(tester.takeException(), isNull);
}

/// 합계 금액 글 — 읽는 이름(또는 글)이 [total] 인 Text 하나
Finder _amountText(String total) => find.byWidgetPredicate(
  (w) => w is Text && (w.semanticsLabel == total || w.data == total),
);

Finder _labelText(String label) => find.byWidgetPredicate(
  (w) => w is Text && (w.semanticsLabel == label || w.data == label),
);

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)).first,
    );

/// 그린 글의 줄 수 — 글자 상자의 서로 다른 위쪽 자리 수
int _lines(RenderParagraph p) {
  final n = p.text.toPlainText().length;
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: n),
  );
  final tops = <int>{for (final b in boxes) b.top.round()};
  return tops.length;
}

/// [from] ~ [to] 안에서 줄이 바뀐 자리 바로 앞의 보이는 글자 — 보이는 글자(이음 문자 · 너비 0 공백 빼고)마다 그려진 상자의 줄을 본다
List<String> _breakBefore(RenderParagraph p, {int from = 0, int? to}) {
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final out = <String>[];
  String? last;
  double? lastBottom;
  for (var i = from; i < (to ?? text.length); i++) {
    if ('\u2060\u200b '.contains(text[i])) continue;
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    final box = boxes.first;
    if (lastBottom != null && box.top > lastBottom - 1) out.add(last!);
    last = text[i];
    lastBottom = box.bottom;
  }
  return out;
}

void main() {
  setUpAll(loadRealFonts);

  final cases = [
    (
      name: 'iOS AX5 · 402 · 한국어',
      width: 402.0,
      scaler: const TextScaler.linear(53 / 17),
      locale: 'ko',
      label: '이번 달 지출',
      total: '29,430원',
      // 8rem(글자 배율 3.1 → 399) + 금액이 줄 폭을 넘는다 — 금액이 라벨 아래 줄로
      below: true,
    ),
    (
      name: '안드로이드 200% · 411 · 영어',
      width: 411.0,
      scaler: const AndroidNonlinearTextScaler() as TextScaler,
      locale: 'en',
      label: "This month's expense",
      total: '₩29,430',
      // 안드로이드 비선형 배율은 128 을 키우지 않는다(8rem 그대로) — 금액 + 12 + 128 이 줄에 들어 라벨 옆 한 줄로 남고 라벨이 줄을 바꾼다
      below: false,
    ),
  ];

  for (final c in cases) {
    testWidgets('${c.name} — 금액이 줄보다 짧으면 쉼표에서 꺾지 않는다(한 줄 · 오른쪽 끝)', (
      tester,
    ) async {
      await _pump(tester, width: c.width, scaler: c.scaler, locale: c.locale);
      final amount = _amountText(c.total);
      expect(amount, findsOneWidget);
      await tester.ensureVisible(amount);
      await tester.pump();
      expect(
        _lines(_paragraph(tester, amount)),
        1,
        reason:
            '"${c.total}" 은 줄 폭보다 짧다 — "${c.total.split(',').first}," / … 로 끊기면 안 된다',
      );
      final label = tester.getRect(_labelText(c.label).first);
      final value = tester.getRect(amount);
      if (c.below) {
        expect(
          value.top,
          greaterThanOrEqualTo(label.bottom - 0.5),
          reason: '라벨 옆에 들지 않으면 금액은 통째로 아래 줄로 넘어간다',
        );
      }
      expect(
        value.right,
        moreOrLessEquals(
          tester.getRect(find.byType(PChartDonutLegend)).right,
          epsilon: 0.5,
        ),
        reason: '금액은 줄 오른쪽 끝(범례와 같은 끝선)',
      );
    });
  }

  testWidgets('100% · 402 — 라벨 옆 같은 줄 그대로', (tester) async {
    await _pump(tester, width: 402, scaler: TextScaler.noScaling, locale: 'ko');
    final amount = _amountText('29,430원');
    expect(amount, findsOneWidget);
    final label = tester.getRect(_labelText('이번 달 지출').first);
    final value = tester.getRect(amount);
    expect(value.top, lessThan(label.bottom), reason: '한 줄에 들면 옆에 둔다');
    expect(_lines(_paragraph(tester, amount)), 1);
  });

  testWidgets('iOS AX5 · 402 — 금액 하나가 줄보다 길 때만 쉼표 뒤에서 꺾는다(세 자리 묶음을 가르지 않는다)', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 402,
      scaler: const TextScaler.linear(53 / 17),
      locale: 'ko',
      amounts: const [1234567000, 890],
    );
    final amount = _amountText('1,234,567,890원');
    expect(amount, findsOneWidget);
    await tester.ensureVisible(amount);
    await tester.pump();
    final p = _paragraph(tester, amount);
    expect(_lines(p), greaterThan(1), reason: '줄보다 긴 금액 — 쉼표 뒤 줄바꿈이 남는다');
    expect(_breakBefore(p), everyElement(','), reason: '줄은 쉼표 뒤에서만 바뀐다');
  });

  // 이번 달 가계부 안내의 "하루 평균" — 문장 속 금액도 낱말째 다음 줄로 간다("하루 평균 36,877, / 419원" 이 아니다)
  for (final (total, amount, width, scale, locale, breaksInside) in [
    (1143200000, '36,877,419원', 320.0, 2.0, 'ko', false),
    (1143200000, '36,877,419원', 375.0, 3.12, 'ko', false),
    (1143200000, '₩36,877,419', 320.0, 2.0, 'en', false),
    (1143200000, '36,877,419원', 375.0, 1.0, 'ko', false),
    // 금액 하나가 줄보다 길면 쉼표 뒤에서만
    (354392000000, '11,432,000,000원', 320.0, 3.12, 'ko', true),
  ]) {
    testWidgets(
      '하루 평균 $amount · ${width.round()} · ${(scale * 100).round()}% — '
      '${breaksInside ? '줄보다 길어 쉼표 뒤에서만 바뀐다' : '금액을 쉼표에서 끊지 않는다'}',
      (tester) async {
        dashboardNow = () => DateTime(2026, 12, 31, 10);
        addTearDown(() => dashboardNow = DateTime.now);
        await _pump(
          tester,
          width: width,
          scaler: TextScaler.linear(scale),
          locale: locale,
          amounts: [total],
        );
        final p = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .singleWhere(
              (p) =>
                  _plain(p).contains(amount) &&
                  _plain(p).length > amount.length,
            );
        final shown = p.text.toPlainText(includeSemanticsLabels: false);
        final start = shown.indexOf(amount[0]);
        final end = shown.indexOf(amount[amount.length - 1], start) + 1;
        final inside = _breakBefore(p, from: start, to: end);
        if (breaksInside) {
          expect(inside, isNotEmpty);
          expect(inside, everyElement(','));
        } else {
          expect(inside, isEmpty);
        }
      },
    );
  }

  // 예산 줄의 "쓴 돈 / 한도" — 띄어쓰기에서 먼저 넘긴다("1,143,200,000원 / 2, / 286,400,000원" 이 아니다)
  const line = '1,143,200,000원 / 2,286,400,000원';
  for (final (width, scale) in [(320.0, 2.0), (375.0, 2.0), (375.0, 1.0)]) {
    testWidgets(
      '예산 금액 줄 · ${width.round()} · ${(scale * 100).round()}% — 금액을 쉼표에서 끊지 않고, 읽는 글은 그대로다',
      (tester) async {
        await _pump(
          tester,
          width: width,
          scaler: TextScaler.linear(scale),
          locale: 'ko',
          amounts: const [1143200000],
          budget: 2286400000,
        );
        final text = _amountText(line);
        expect(text, findsNWidgets(3));
        final p = _paragraph(tester, text.first);
        expect(_breakBefore(p), scale == 1 ? isEmpty : ['/']);
        expect(tester.widget<Text>(text.first).semanticsLabel, line);
        // 막대가 이름 · 한도 · 쓴 돈을 읽고, 보이는 금액 줄은 따로 읽지 않는다
        expect(
          find.bySemanticsLabel(RegExp('2,286,400,000원 중 1,143,200,000원')),
          findsNWidgets(3),
        );
        expect(find.bySemanticsLabel(line), findsNothing);
      },
    );
  }

  // 보통 글자에서 불러오는 자리와 실제 줄의 높이가 같다 — 금액이 와도 아래 띠가 밀리지 않는다
  testWidgets('예산 띠 · 402 · 100% — 불러올 때와 금액이 온 뒤의 높이가 같다', (tester) async {
    Future<double> height({int? budget, bool loading = false}) async {
      await _pump(
        tester,
        width: 402,
        scaler: TextScaler.noScaling,
        locale: 'ko',
        budget: budget,
        budgetLoading: loading,
      );
      return tester.getTopLeft(_labelText('오늘 쓴 돈').first).dy -
          tester.getTopLeft(_labelText('예산').first).dy;
    }

    final waiting = await height(loading: true);
    expect(await height(budget: 500000), moreOrLessEquals(waiting));
    expect(await height(budget: 2286400000), moreOrLessEquals(waiting));
  });

  // 오늘 쓴 돈 머리 — 금액이 먼저다(card.md "금액 옆 동작은 금액이 먼저입니다"): 금액이 한 줄에 들고 남은 자리(사이 12)에 [전체 보기] 가
  // 들 때만 옆에, 아니면 금액 아래 줄 오른쪽 끝. 320 · 200% 의 열 자리 금액(285)은 줄(272)보다 길어 두 줄이다
  for (final (width, scale, beside, lines) in [
    (320.0, 2.0, false, 2),
    (375.0, 2.0, false, 1),
    (375.0, 3.12, false, 2),
    (320.0, 1.0, true, 1),
    (402.0, 1.0, true, 1),
  ]) {
    testWidgets('오늘 쓴 돈 머리 · ${width.round()} · ${(scale * 100).round()}% — '
        '[전체 보기] 는 금액 ${beside ? '옆' : '아래 줄 오른쪽 끝'}, 금액은 $lines줄', (
      tester,
    ) async {
      dashboardNow = () => DateTime(2026, 12, 31, 10);
      addTearDown(() => dashboardNow = DateTime.now);
      await _pump(
        tester,
        width: width,
        scaler: TextScaler.linear(scale),
        locale: 'ko',
        today: 1143200000,
      );
      final head = find.ancestor(
        of: _labelText('오늘 쓴 돈').first,
        matching: find.byType(PHeaderRow),
      );
      final amount = find.descendant(
        of: head,
        matching: _amountText('−1,143,200,000원'),
      );
      final p = _paragraph(tester, amount);
      final button = tester.getRect(
        find.descendant(of: head, matching: find.byType(PTextButton)),
      );
      final value = tester.getRect(amount);
      expect(_lines(p), lines);
      if (beside) {
        // 글 버튼은 오른쪽 여백 14 만큼 밖으로 밀어 그린다(놓인 자리 + 14 가 보이는 자리)
        expect(button.left + 14 - value.right, greaterThanOrEqualTo(12));
        expect(button.top, lessThan(value.bottom));
      } else {
        expect(button.top, greaterThanOrEqualTo(value.bottom));
      }
      expect(
        button.right,
        moreOrLessEquals(tester.getRect(head).right, epsilon: 0.5),
      );
    });
  }
}

String _plain(RenderParagraph p) => p.text
    .toPlainText(includeSemanticsLabels: false)
    .replaceAll(RegExp('[\u2060\u200b]'), '');
