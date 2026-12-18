// 한 번만 읽기 — QA 앱 238 의 이중 낭독 두 갈래.
// (1) 목록 제목(머리말)이 있는 묶음의 이름을 묶음 노드가 한 번 더 읽었다("Change by category" 머리말 → 묶음 "Change by category").
//     ds List 의 묶음 노드가 이름을 가지면 iOS · 안드 모두 그 노드가 따로 멈추는 자리가 된다 — 웹 `aria-labelledby` 처럼 들어갈 때
//     한 번 알리는 것이 아니라, 머리말과 같은 글을 한 번 더 읽는다.
// (2) 카드 한도 막대(이름 "{카드} limit: {사용} of {한도}")를 읽은 뒤 막대 아래 글 "{사용} / {한도}" 를 또 읽었다.
// #712 의 keepAll 원문 라벨(Text.semanticsLabel)은 보이는 글을 갈음할 뿐 노드를 더하지 않는다 — 원인이 아니다(아래 마지막 시험).
// (3) 판정 (나) — 목록의 이름은 웹 스펙과 같은 짜임이다. 머리말(PListHeader)이 있으면 그 머리말이 이름이고, 없으면 PList.semanticLabel
//     이다. 머리말 바로 아래 PList 에 semanticLabel 을 주면 (1) 의 두 번 읽힘이 돌아온다 — 소스에서 막는다.
// (4) QA 앱 254 — 시트 · 화면 제목도 제목이다. 목록 이름이 그 목록을 담은 시트 · 화면 제목(머리말 · 카드 머리 포함)과 같은 글이면
//     제목을 읽고 목록 이름으로 한 번 더 읽는다("Expense details" · "Recurring detail" · "Event details"). 그런 PList 에는 이름을
//     달지 않는다 — 목록 이름의 글(ko · en)이 lib 어딘가의 시트 · 화면 · 머리말 · 카드 머리 제목 글과 같으면 잡는다. 같은 글이지만
//     다른 시트 · 화면의 제목인 자리만 [_titleTwinAllowed] 에 까닭과 함께 둔다.
// (5) QA 앱 4b 5 — 고르기 묶음(PListRadioGroup · PListCheckGroup)이 (4) 밖이었다(언어 시트 "언어" · 금액 가리기 "Transaction type").
//     묶음은 이름이 필수라, 제목과 같은 글이면 labelledByTitle 로 제목이 이름임을 밝히고 노드에는 달지 않는다(웹 #762 aria-labelledby).
//     화면 결과(한 번만 읽힘)는 `list_group_read_once_test.dart` 가 본다.
import 'dart:convert';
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

/// [open] 괄호 안의 맨 바깥 층 인자 [name] 의 식(공백 하나로 접은 글). 없으면 null.
String? _topArg(String src, int open, String name) {
  final end = _closeOf(src, open);
  if (end < 0) return null;
  final flat = StringBuffer();
  var depth = 0;
  for (var k = open + 1; k < end; k++) {
    final ch = src[k];
    if ('([{'.contains(ch)) depth++;
    if (')]}'.contains(ch)) depth--;
    flat.write(depth == 0 ? ch : ' ');
  }
  final m = RegExp('(^|[\\s,])$name\\s*:').firstMatch(flat.toString());
  if (m == null) return null;
  var k = open + 1 + m.end;
  final start = k;
  depth = 0;
  while (k < end) {
    final ch = src[k];
    if ('([{'.contains(ch)) depth++;
    if (')]}'.contains(ch)) depth--;
    if (ch == ',' && depth == 0) break;
    k++;
  }
  return src.substring(start, k).replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// 식 안의 인자 없는 l10n 키(`l.recDetailTitle` · `AppLocalizations.of(context).dutchTitle`).
Iterable<String> _l10nKeys(String expr) => RegExp(
  r'(?:\bl|AppLocalizations\.of\(context\))\.([a-zA-Z0-9]+)\b(?!\()',
).allMatches(expr).map((m) => m.group(1)!);

/// 같은 글이지만 다른 시트 · 화면의 제목인 자리 — "파일|식" : 까닭.
const _titleTwinAllowed = {
  'lib/features/expense/presentation/refund_step.dart|l.expRefundDate':
      '같은 글의 제목은 이 줄을 누르면 여는 날짜 고르기 시트다 — 목록을 담은 환불 단계의 제목이 아니다',
  'lib/features/calendar/presentation/calendar_event_form_rows.dart|l.calFormRows':
      'en "Event details" 제목은 하루 시트의 일정 상세다 — 이 목록을 담은 일정 폼 시트 제목은 "New event" · "Edit event"',
  'lib/features/stocks/presentation/namu_stocks_view.dart|l.stocksTabHoldings':
      'en "Holdings" 머리말은 자산 상세 화면의 것이다 — 증권 화면에는 그 제목이 없다',
  'lib/features/asset/presentation/asset_form_parts.dart|l.assetFormRulesGroup':
      '"표시 설정" 제목은 설정 > 표시 설정 화면(appearanceTitle)이다 — 자산 추가 · 수정 폼의 체크 줄 위에는 제목이 없다',
  'lib/features/stocks/presentation/toss_stocks_view.dart|l.stocksTabHoldings':
      'en "Holdings" 머리말은 자산 상세 화면의 것이다 — 증권 화면에는 그 제목이 없다',
};

/// [open] 괄호 안 맨 바깥 층의 [index] 번째(0 부터) 인자 식 — 위치 인자(이름 없는 인자)만. 없거나 이름 인자면 null.
String? _firstPositional(String src, int open, [int index = 0]) {
  final end = _closeOf(src, open);
  if (end < 0) return null;
  final args = <String>[];
  var k = open + 1;
  var depth = 0;
  var start = k;
  while (k <= end) {
    final ch = src[k];
    if (k == end || (ch == ',' && depth == 0)) {
      args.add(src.substring(start, k).replaceAll(RegExp(r'\s+'), ' ').trim());
      start = k + 1;
    } else if ('([{'.contains(ch)) {
      depth++;
    } else if (')]}'.contains(ch)) {
      depth--;
    }
    k++;
  }
  if (index >= args.length) return null;
  final expr = args[index];
  if (expr.isEmpty || RegExp(r'^[a-zA-Z_]+\s*:').hasMatch(expr)) return null;
  return expr;
}

/// 목록 이름(PList · TxKvList 의 semanticLabel)이 시트 · 화면 · 머리말 · 카드 머리 제목 글과 같은 자리 — "파일:줄 식 = 글".
///
/// [groups] 면 고르기 묶음(PListRadioGroup · PListCheckGroup)을 본다 — 이름이 필수라 빼지 못하므로, 제목과 같은 글이면
/// `labelledByTitle:` 을 밝혔는지 본다(QA 앱 4b 5). 화면 안 단계 제목 · 구획 머리(`_sectionTitle(글)` · `_section(글, …)` · `_Section(title: 글)`) · 시트(`_sheet(context, 글, …)`)도
/// 제목으로 센다.
List<String> _listNamesEqualToTitles({bool groups = false}) {
  final arb = {
    for (final lang in ['ko', 'en'])
      lang:
          (jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
                  as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, v is String ? v : null)),
  };
  final files = [
    for (final f in Directory('lib/features').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart'))
        (path: f.path, src: f.readAsStringSync()),
  ];
  final titles = <String>{};
  // 같은 파일의 제목 식 — l10n 키가 아닌 이름(별자리 이름 같은 값)도 같은 식이면 같은 글이다
  final titleExprs = <String, Set<String>>{};
  final titleCall = RegExp(
    r'\b(PBottomSheetContent|PTopNavigation|PListHeader|BudgetHead|PCardHeader)\(',
  );
  final sectionCall = RegExp(r'\b(_sectionTitle|_section)\(');
  final namedSection = RegExp(r'\b_Section\(');
  final sheetCall = RegExp(r'\b_sheet\(\s*context\s*,');
  for (final f in files) {
    final found = [
      for (final m in titleCall.allMatches(f.src))
        _topArg(f.src, m.end - 1, 'title'),
      if (groups) ...[
        for (final m in sectionCall.allMatches(f.src))
          _firstPositional(f.src, m.end - 1),
        for (final m in namedSection.allMatches(f.src))
          _topArg(f.src, m.end - 1, 'title'),
        // `_sheet(context, 제목, …)` — 시트 제목은 둘째 위치 인자
        for (final m in sheetCall.allMatches(f.src))
          _firstPositional(f.src, f.src.indexOf('(', m.start), 1),
      ],
    ];
    for (final expr in found) {
      if (expr == null) continue;
      (titleExprs[f.path] ??= {}).add(expr);
      for (final k in _l10nKeys(expr)) {
        for (final lang in arb.values) {
          final v = lang[k];
          if (v != null) titles.add(v);
        }
      }
    }
  }
  final hits = <String>[];
  final listCall = groups
      ? RegExp(r'\b(PListRadioGroup|PListCheckGroup)(?:<[^>()]*>)?\(')
      : RegExp(r'\b(PList|TxKvList)\(');
  for (final f in files) {
    for (final m in listCall.allMatches(f.src)) {
      final expr = _topArg(f.src, m.end - 1, 'semanticLabel');
      if (expr == null) continue;
      // 묶음이 제목을 이름으로 밝혔다(`labelledByTitle: true` 또는 조건 식) — 노드에 이름을 달지 않는다
      final titled = _topArg(f.src, m.end - 1, 'labelledByTitle');
      if (groups && titled != null && titled != 'false') continue;
      if (_titleTwinAllowed.containsKey('${f.path}|$expr')) continue;
      final line = '\n'.allMatches(f.src.substring(0, m.start)).length + 1;
      if (titleExprs[f.path]?.contains(expr) ?? false) {
        hits.add('${f.path}:$line $expr = 같은 파일의 제목 식');
      }
      for (final k in _l10nKeys(expr)) {
        for (final lang in arb.values) {
          final v = lang[k];
          if (v != null && titles.contains(v)) {
            hits.add('${f.path}:$line $expr = "$v"');
          }
        }
      }
    }
  }
  return hits.toSet().toList();
}

void main() {
  test('시트 · 화면 제목과 같은 글의 목록 이름이 없다(QA 앱 254 — 제목이 이름)', () {
    final hits = _listNamesEqualToTitles();
    expect(
      hits,
      isEmpty,
      reason:
          '시트 · 화면 제목이 이름이다 — 아래 PList 의 semanticLabel 을 빼라:\n${hits.join('\n')}',
    );
  });

  test('고르기 묶음 — 제목과 같은 글이면 labelledByTitle 로 제목을 이름으로 밝힌다(QA 앱 4b 5)', () {
    final hits = _listNamesEqualToTitles(groups: true);
    expect(
      hits,
      isEmpty,
      reason:
          '같은 글의 제목이 이름이다 — 아래 묶음에 labelledByTitle: true 를 줘라(묶음 노드에 이름을 다시 달지 않는다):\n${hits.join('\n')}',
    );
  });

  test('검사기 — 고르기 묶음의 첫 위치 인자 · 제네릭을 읽는다', () {
    const src = "_section(l.a, PListRadioGroup<int>(semanticLabel: l.a))";
    expect(_firstPositional(src, src.indexOf('(')), 'l.a');
    expect(_firstPositional('f(key: 1)', 1), isNull);
    const sheet = '_sheet(context, l.b, (ctx) => x(1, 2))';
    expect(_firstPositional(sheet, sheet.indexOf('('), 1), 'l.b');
  });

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
