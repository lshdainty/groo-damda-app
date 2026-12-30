// 통계 › 저축률 카드 — 수입이나 지출 중 하나라도 가리면(순저축과 같은 조건) 비율도 가린다(groo-design #352, DESIGN.desk.md
// "금액 가리기"): 고리 가운데 값 · 문장의 비율은 ••••, 고리 · 막대는 채움 없이 빈 바탕만, 줄 이름은 % 없이("지출" · "순저축").
// 금액은 지금대로 제 종류를 따른다. 낭독 글(의미 나무)에도 비율이 남지 않는다. 보이는 금액에 % 를 곱하면 가린 금액이 나와서다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_trend_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/plain_text.dart';

const _mask = '••••';

const _expenseOnly = MaskFlags(
  card: false,
  expense: true,
  income: false,
  transfer: false,
);
const _incomeOnly = MaskFlags(
  card: false,
  expense: false,
  income: true,
  transfer: false,
);

Future<AppLocalizations> _pump(
  WidgetTester tester,
  MaskFlags flags, {
  Locale locale = const Locale('ko'),
  int income = 2000000,
}) async {
  tester.view.physicalSize = const Size(360, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatsSavingsRateSection(
            period: StatsPeriod.thisMonth(DateTime(2026, 11, 17)),
            // 수입 2,000,000 · 지출 700,000 → 저축률 65% · 지출 35%(금액 글과 겹치지 않는 숫자)
            buckets: [
              RangeMonthlyBucket(
                year: 2026,
                month: 11,
                totalIncome: income,
                totalExpense: 700000,
              ),
            ],
            flags: flags,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.delegate.load(locale);
}

String _ringValue(WidgetTester tester) => plainOf(
  tester.widget<Text>(find.byKey(const ValueKey('savings-ring-value'))).data!,
);

String _insight(WidgetTester tester) => plainOf(
  tester.widget<Text>(find.byKey(const ValueKey('savings-insight'))).data!,
);

double _ringFill(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((p) => p.painter)
    .whereType<SavingsRingPainter>()
    .single
    .rate;

/// 막대의 채운 조각 — 빨강(지출) · 브랜드(저축) 색 상자.
int _barFills(WidgetTester tester) {
  final c = tester.element(find.byType(StatsSavingsRateSection)).colors;
  return tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).where((d) {
    final deco = d.decoration;
    return deco is BoxDecoration &&
        deco.shape == BoxShape.rectangle &&
        (deco.color == c.fgCritical || deco.color == c.fgBrand);
  }).length;
}

List<String> _semantics(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    out.addAll([d.label, d.value, d.hint]);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return [
    for (final t in out)
      if (t.isNotEmpty) plainOf(t),
  ];
}

List<String> _texts(WidgetTester tester) => [
  for (final e in find.byType(Text).evaluate())
    plainOf(
      (e.widget as Text).data ??
          (e.widget as Text).textSpan!.toPlainText(includePlaceholders: false),
    ),
];

void _expectRatesHidden(WidgetTester tester, AppLocalizations l) {
  expect(_ringValue(tester), _mask);
  expect(_ringFill(tester), 0, reason: '고리는 채움 없이 트랙만');
  expect(_insight(tester), plainOf(l.statsSavingsInsight(_mask)));
  expect(_barFills(tester), 0, reason: '막대는 나눔 없이');
  expect(
    find.byKey(const ValueKey('savings-bar-track')),
    findsOneWidget,
    reason: '빈 바탕 막대 하나',
  );
  final names = tester
      .widgetList<StatsSavingsLegendRow>(find.byType(StatsSavingsLegendRow))
      .map((r) => r.name)
      .toList();
  expect(names, [l.expTypeIncome, l.expTypeExpense, l.statsNetSavings]);
  for (final t in [..._texts(tester), ..._semantics(tester)]) {
    expect(t, isNot(contains('%')), reason: '"$t"');
    expect(t, isNot(contains('65')), reason: '"$t"');
    expect(t, isNot(contains('35')), reason: '"$t"');
  }
}

List<bool> _amountsMasked(WidgetTester tester) => tester
    .widgetList<StatsSavingsLegendRow>(find.byType(StatsSavingsLegendRow))
    .map((r) => r.amount == _mask)
    .toList();

void main() {
  for (final locale in const [Locale('ko'), Locale('en')]) {
    final lc = locale.languageCode;
    testWidgets('지출만 가림($lc) — 비율을 모두 가리고, 수입 금액은 그대로', (tester) async {
      final handle = tester.ensureSemantics();
      final l = await _pump(tester, _expenseOnly, locale: locale);
      _expectRatesHidden(tester, l);
      expect(_amountsMasked(tester), [false, true, true]);
      handle.dispose();
    });

    testWidgets('수입만 가림($lc) — 비율을 모두 가리고, 지출 금액은 그대로', (tester) async {
      final handle = tester.ensureSemantics();
      final l = await _pump(tester, _incomeOnly, locale: locale);
      _expectRatesHidden(tester, l);
      expect(_amountsMasked(tester), [true, false, true]);
      handle.dispose();
    });
  }

  // 수입 0 도 예외가 없다(디자인시스템 판정 2026-12-30) — "수입이 없어 …" · "—" 는 가린 수입이 0 임을 드러낸다
  for (final locale in const [Locale('ko'), Locale('en')]) {
    final lc = locale.languageCode;
    testWidgets('수입 0 · 수입 가림($lc) — 가린 문장 · 고리 가운데 점, 수입 없음을 말하지 않는다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final l = await _pump(tester, _incomeOnly, locale: locale, income: 0);
      _expectRatesHidden(tester, l);
      expect(_amountsMasked(tester), [true, false, true]);
      for (final t in [..._texts(tester), ..._semantics(tester)]) {
        expect(t, isNot(contains(plainOf(l.statsSavingsNoIncome))));
        expect(t, isNot(contains(kNoRate)));
      }
      handle.dispose();
    });

    testWidgets('수입 0 · 지출 가림($lc) — 비율은 가리고 수입 줄의 0 은 그대로', (tester) async {
      final handle = tester.ensureSemantics();
      final l = await _pump(tester, _expenseOnly, locale: locale, income: 0);
      _expectRatesHidden(tester, l);
      expect(_amountsMasked(tester), [false, true, true]);
      expect(
        tester
            .widget<StatsSavingsLegendRow>(
              find.byType(StatsSavingsLegendRow).first,
            )
            .amount,
        statsWon(0, false),
      );
      handle.dispose();
    });
  }

  testWidgets('화면 카드를 가려도 비율을 가린다', (tester) async {
    final handle = tester.ensureSemantics();
    final l = await _pump(tester, const MaskFlags.cardOnly(true));
    _expectRatesHidden(tester, l);
    expect(_amountsMasked(tester), [true, true, true]);
    handle.dispose();
  });

  testWidgets('안 가리면 비율 · 고리 · 막대 그대로', (tester) async {
    final l = await _pump(tester, const MaskFlags.cardOnly(false));
    expect(_ringValue(tester), '65%');
    expect(_ringFill(tester), 65);
    expect(_insight(tester), plainOf(l.statsSavingsInsight('65%')));
    expect(_barFills(tester), 2);
    expect(find.byKey(const ValueKey('savings-bar-track')), findsNothing);
    final names = tester
        .widgetList<StatsSavingsLegendRow>(find.byType(StatsSavingsLegendRow))
        .map((r) => r.name)
        .toList();
    expect(names, [
      l.expTypeIncome,
      '${l.expTypeExpense} 35%',
      '${l.statsNetSavings} 65%',
    ]);
  });
}
