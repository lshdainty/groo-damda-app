// 한 번만 읽기 — QA 앱 238 의 이중 낭독 두 갈래.
// (1) 목록 제목(머리말)이 있는 묶음의 이름을 묶음 노드가 한 번 더 읽었다("Change by category" 머리말 → 묶음 "Change by category").
//     ds List 의 묶음 노드가 이름을 가지면 iOS · 안드 모두 그 노드가 따로 멈추는 자리가 된다 — 웹 `aria-labelledby` 처럼 들어갈 때
//     한 번 알리는 것이 아니라, 머리말과 같은 글을 한 번 더 읽는다.
// (2) 카드 한도 막대(이름 "{카드} limit: {사용} of {한도}")를 읽은 뒤 막대 아래 글 "{사용} / {한도}" 를 또 읽었다.
// #712 의 keepAll 원문 라벨(Text.semanticsLabel)은 보이는 글을 갈음할 뿐 노드를 더하지 않는다 — 원인이 아니다(아래 마지막 시험).
// (3) 판정 (나) — 목록의 이름은 웹 스펙과 같은 짜임이다. 머리말(PListHeader)이 있으면 그 머리말이 이름이고, 없으면 PList.semanticLabel
//     이다. 머리말 바로 아래 PList 에 semanticLabel 을 주면 (1) 의 두 번 읽힘이 돌아온다 — 소스에서 막는다.
import 'dart:io';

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
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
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

/// [open] 이 가리키는 여는 괄호의 짝 닫는 괄호 위치(글 · 주석 안 괄호는 넘긴다).
int _closeOf(String src, int open) {
  var depth = 0;
  for (var i = open; i < src.length; i++) {
    final ch = src[i];
    if (ch == "'" || ch == '"') {
      // 글 — 같은 따옴표까지 넘긴다(\ 이스케이프 · 세 겹 따옴표는 이 소스에 없다고 보지 않고 한 글자씩 본다)
      final triple = src.startsWith(ch * 3, i);
      final end = triple ? ch * 3 : ch;
      var j = i + end.length;
      while (j < src.length && !src.startsWith(end, j)) {
        if (src[j] == r'\') j++;
        j++;
      }
      i = j + end.length - 1;
      continue;
    }
    if (src.startsWith('//', i)) {
      final nl = src.indexOf('\n', i);
      i = nl < 0 ? src.length : nl;
      continue;
    }
    if (ch == '(') depth++;
    if (ch == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// 머리말 바로 뒤에 오는 PList 가 자기 인자(맨 바깥 층)로 semanticLabel 을 받는 자리 — "파일:줄".
List<String> _labelledListsUnderHeader(String path, String src) {
  final hits = <String>[];
  final header = RegExp(r'\bPListHeader\(');
  for (final m in header.allMatches(src)) {
    final close = _closeOf(src, m.end - 1);
    if (close < 0) continue;
    // 머리말 다음 형제 — 쉼표 · 빈칸 · 줄 주석 · `if (…)` 를 넘긴다
    var i = close + 1;
    while (true) {
      final rest = src.substring(i);
      final skip = RegExp(r'^(?:\s|,|//[^\n]*)+').firstMatch(rest);
      if (skip != null && skip.end > 0) {
        i += skip.end;
        continue;
      }
      if (rest.startsWith('if (') || rest.startsWith('if(')) {
        final c = _closeOf(src, src.indexOf('(', i));
        i = c + 1;
        continue;
      }
      break;
    }
    if (!src.startsWith('PList(', i)) continue;
    final open = i + 'PList'.length;
    final end = _closeOf(src, open);
    // 맨 바깥 층 인자만 — 줄(PListItem 등)의 semanticLabel 은 목록 이름이 아니다
    final args = StringBuffer();
    var depth = 0;
    for (var k = open + 1; k < end; k++) {
      final ch = src[k];
      if ('([{'.contains(ch)) depth++;
      if (')]}'.contains(ch)) depth--;
      if (depth == 0) args.write(ch);
    }
    if (RegExp(r'(^|[\s,])semanticLabel\s*:').hasMatch(args.toString())) {
      final line = '\n'.allMatches(src.substring(0, i)).length + 1;
      hits.add('$path:$line');
    }
  }
  return hits;
}

void main() {
  group('머리말 아래 목록에는 이름을 다시 달지 않는다(판정 나)', () {
    test(
      '검사기 — 머리말 바로 아래 PList 의 semanticLabel 을 잡고, 머리말 없는 목록 · 줄의 이름은 넘긴다',
      () {
        const bad = '''
        PListHeader(title: l.a, variant: PListHeaderVariant.boldSolid),
        // 목록
        PList(
          semanticLabel: l.a,
          children: [PListItem(title: 'x')],
        ),
      ''';
        const badIf = '''
        PListHeader(title: t(')')),
        if (items.isNotEmpty) PList(semanticLabel: t, children: const []),
      ''';
        const ok = '''
        PListHeader(title: l.a),
        PList(children: [PListButtonItem(title: 'x', semanticLabel: 'x')]),
        const SizedBox(height: 8),
        PList(semanticLabel: l.b, children: const []),
      ''';
        expect(_labelledListsUnderHeader('bad', bad), ['bad:3']);
        expect(_labelledListsUnderHeader('badIf', badIf), ['badIf:2']);
        expect(_labelledListsUnderHeader('ok', ok), isEmpty);
      },
    );

    test('lib 전체 — PListHeader 바로 아래 PList 에 semanticLabel 이 없다', () {
      final hits = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.contains('/l10n/generated/')) continue;
        hits.addAll(_labelledListsUnderHeader(f.path, f.readAsStringSync()));
      }
      expect(
        hits,
        isEmpty,
        reason:
            '머리말이 이름이다 — 아래 PList 의 semanticLabel 을 빼라:\n${hits.join('\n')}',
      );
    });

    testWidgets('머리말 없는 목록 — semanticLabel 이 묶음 이름으로 한 번 읽힌다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const PList(
          semanticLabel: 'Event details',
          children: [PListItem(title: 'Calendar')],
        ),
      );
      final read = _reading(tester);
      expect(
        read.where((l) => l == 'Event details'),
        hasLength(1),
        reason: '$read',
      );
      handle.dispose();
    });

    testWidgets('머리말 있는 목록 — 이름 없는 PList 면 제목은 머리말로 한 번', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const Column(
          children: [
            PListHeader(title: 'Calendar'),
            PList(children: [PListItem(title: 'Work')]),
          ],
        ),
      );
      final read = _reading(tester);
      expect(read.where((l) => l == 'Calendar'), hasLength(1), reason: '$read');
      handle.dispose();
    });
  });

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
