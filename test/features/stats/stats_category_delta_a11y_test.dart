// 통계 비교 — 카테고리별 증감 줄의 증감률 낭독(QA254). 보이는 "▲ 404.29%" 를 기호째 읽었다. ds 증감 줄(PDelta)로 그려 읽기는 한
// 문장 — ko "404.29% 늘었어요" · en "Up 404.29%"(웹 Delta 와 같은 글, delta_sentence_cases.json stats.categoryDelta). 지난
// 기간이 0 이면 비율이 없다 — "—" 는 보이기만 한다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_compare_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import '../../support/plain_text.dart';

RangeSummary _sum(String start, String end, List<int> totals) => RangeSummary(
  startDate: start,
  endDate: end,
  categoryBreakdown: [
    for (final (i, name) in ['Food', 'Cafe', 'Phone', 'Hobby'].indexed)
      if (totals[i] > 0)
        CategoryBreakdown(
          categoryRowId: i + 1,
          categoryName: name,
          expenseType: 'EXPENSE',
          totalAmount: totals[i],
        ),
  ],
);

String _expected(String lang, String key) {
  final cases =
      (jsonDecode(
                File(
                  'test/fixtures/delta_sentence_cases.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>)['cases']
          as List<dynamic>;
  return (cases.firstWhere((c) => c['lang'] == lang && c['key'] == key)
          as Map<String, dynamic>)['expected']
      as String;
}

void main() {
  for (final lang in ['ko', 'en']) {
    testWidgets('$lang — 늘었어요 · 줄었어요 · 변화 없음 · 지난 기간 0', (tester) async {
      final handle = tester.ensureSemantics();
      Intl.defaultLocale = lang;
      addTearDown(() => Intl.defaultLocale = null);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: GrooTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(lang),
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatsCompareCategorySection(
                  now: _sum('2026-12-01', '2026-12-31', [
                    35300,
                    30000,
                    50000,
                    20000,
                  ]),
                  prev: _sum('2026-11-01', '2026-11-30', [
                    7000,
                    40000,
                    50000,
                    0,
                  ]),
                  categories: const [],
                  masked: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // 보이는 모습은 화살표 그대로
      expect(
        find
            .byType(RichText)
            .evaluate()
            .map((e) => plainOf((e.widget as RichText).text.toPlainText())),
        contains('▲ 404.29%'),
      );
      final read = tester.semantics
          .simulatedAccessibilityTraversal()
          // 엔진이 보조 기술에 넘기는 글 — 합친 줄은 아래 노드 글(증감 줄 문장)까지 담는다
          .map((n) => n.getSemanticsData().label)
          .where((l) => l.isNotEmpty)
          .join('\n');
      expect(read, isNot(matches(RegExp('[▲▼—]'))), reason: read);
      for (final key in [
        'stats.categoryDelta.up',
        'stats.categoryDelta.down',
        'stats.categoryDelta.flat',
      ]) {
        expect(read, contains(_expected(lang, key)), reason: read);
      }
      handle.dispose();
    });
  }
}
