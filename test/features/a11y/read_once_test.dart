// 한 번만 읽기 — QA 앱 238 의 이중 낭독 두 갈래.
// (1) 목록 제목(머리말)이 있는 묶음의 이름을 묶음 노드가 한 번 더 읽었다("Change by category" 머리말 → 묶음 "Change by category").
//     ds List 의 묶음 노드가 이름을 가지면 iOS · 안드 모두 그 노드가 따로 멈추는 자리가 된다 — 웹 `aria-labelledby` 처럼 들어갈 때
//     한 번 알리는 것이 아니라, 머리말과 같은 글을 한 번 더 읽는다.
// (2) 카드 한도 막대(이름 "{카드} limit: {사용} of {한도}")를 읽은 뒤 막대 아래 글 "{사용} / {한도}" 를 또 읽었다.
// #712 의 keepAll 원문 라벨(Text.semanticsLabel)은 보이는 글을 갈음할 뿐 노드를 더하지 않는다 — 원인이 아니다(아래 마지막 시험).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_parts.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_compare_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  String lang = 'en',
}) async {
  Intl.defaultLocale = lang;
  addTearDown(() => Intl.defaultLocale = null);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
}

/// 읽는 차례대로 멈추는 노드의 이름(이름이 있는 노드만).
List<String> _reading(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .map((n) => n.label)
    .where((l) => l.isNotEmpty)
    .toList();

RangeSummary _sum(String start, String end, int food, int cafe) => RangeSummary(
  startDate: start,
  endDate: end,
  categoryBreakdown: [
    CategoryBreakdown(
      categoryRowId: 1,
      categoryName: 'Food',
      expenseType: 'EXPENSE',
      totalAmount: food,
    ),
    CategoryBreakdown(
      categoryRowId: 2,
      categoryName: 'Cafe',
      expenseType: 'EXPENSE',
      totalAmount: cafe,
    ),
  ],
);

void main() {
  testWidgets('목록 제목이 있는 묶음 — 제목은 머리말로 한 번만 읽는다(통계 카테고리별 증감)', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      StatsCompareCategorySection(
        now: _sum('2026-12-01', '2026-12-31', 52300, 9000),
        prev: _sum('2026-11-01', '2026-11-30', 10000, 12000),
        categories: const [],
        masked: false,
      ),
    );
    final read = _reading(tester);
    expect(
      read.where((l) => l == 'Change by category'),
      hasLength(1),
      reason: '$read',
    );
    // 줄은 그대로 읽힌다
    expect(read.where((l) => l.startsWith('Food\n')), hasLength(1));
    handle.dispose();
  });

  testWidgets('카드 한도 — 막대 이름 하나로 읽고 막대 아래 "사용 / 한도" 는 다시 읽지 않는다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      AssetRow(
        asset: const Asset(
          rowId: 7,
          assetName: 'Shinhan',
          assetType: 'CREDIT_CARD',
          balance: -61000,
          creditLimit: 1000000,
        ),
        cardMasked: false,
        onTap: () {},
      ),
    );
    final read = _reading(tester);
    // 한도 금액을 담은 노드는 막대 하나 — 줄 이름(잔액 −₩61,000)은 한도를 말하지 않는다
    final limitNodes = read.where((l) => l.contains('1,000,000')).toList();
    expect(limitNodes, [
      'Shinhan limit: ₩61,000 of ₩1,000,000',
    ], reason: '$read');
    handle.dispose();
  });

  testWidgets('keepAll 원문 라벨은 노드를 더하지 않는다 — 제목은 원래 글로 한 번', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      Column(
        children: [
          Text(keepAll('해외결제수수료포함 메모'), semanticsLabel: '해외결제수수료포함 메모'),
          const PList(children: [PListItem(title: '해외결제수수료포함 메모')]),
        ],
      ),
      lang: 'ko',
    );
    final read = _reading(tester);
    expect(read, ['해외결제수수료포함 메모', '해외결제수수료포함 메모'], reason: '$read');
    handle.dispose();
  });
}
