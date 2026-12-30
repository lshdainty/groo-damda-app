// 카테고리 고르기(DESIGN.desk.md "펼치고 접기 · 나누기 — Desk" 의 "카테고리 고르기", groo-design #350) — 최상위마다 그 이름의
// 목록 제목 한 묶음을 사용자가 정한 차례 그대로 둔다. 하위가 있으면 제목 아래 하위 줄들, 없으면 제목 아래 같은 이름의 고르는 줄
// 하나(제목 "여행" + 줄 "여행"). 하위 없는 것끼리 모으지 않는다. 둘째 묶음부터 제목 위 8 + 16, 선 없음. 제목은 머리말(3)로 한 번
// 읽는다. 거래 추가 · 수정 · 반복 · 프리셋 · 거래 나누기가 모두 이 본문(CategoryPickBody)을 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/category_pick_groups.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/category_pick.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';

import '../../support/plain_text.dart';

ExpenseCategory _cat(int id, String name, int sort, {int? parent}) =>
    ExpenseCategory(
      rowId: id,
      categoryName: name,
      expenseType: 'EXPENSE',
      sortOrder: sort,
      parentRowId: parent,
    );

/// 하위 없는 최상위(카페 · 선물 · 여행 · 반려)가 하위 있는 최상위(식비 · 차량) 사이에 섞였다.
final _mixed = [
  _cat(1, '카페 · 간식', 1),
  _cat(2, '식비', 2),
  _cat(21, '점심', 1, parent: 2),
  _cat(22, '배달', 2, parent: 2),
  _cat(3, '선물', 3),
  _cat(4, '차량', 4),
  _cat(41, '주유', 1, parent: 4),
  _cat(5, '여행', 5),
  _cat(6, '반려', 6),
  // 다른 종류는 빠진다
  const ExpenseCategory(
    rowId: 9,
    categoryName: '월급',
    expenseType: 'INCOME',
    sortOrder: 0,
  ),
];

const _mixedDrawn = [
  ['카페 · 간식', '카페 · 간식'],
  ['식비', '점심', '배달'],
  ['선물', '선물'],
  ['차량', '주유'],
  ['여행', '여행'],
  ['반려', '반려'],
];

Widget _host(List<ExpenseCategory> cats, Widget home) => ProviderScope(
  overrides: [categoriesProvider.overrideWith((ref) async => cats)],
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: home,
  ),
);

Widget _app(List<ExpenseCategory> cats) => _host(
  cats,
  const Scaffold(
    body: SingleChildScrollView(
      child: CategoryPickBody(kind: 'EXPENSE', selectedRowId: null),
    ),
  ),
);

List<PListHeader> _heads(WidgetTester tester) =>
    tester.widgetList<PListHeader>(find.byType(PListHeader)).toList();

/// 묶음마다 [제목, 줄 이름…] — 그려진 차례(위에서 아래)대로. 제목 없이 시작한 줄은 '' 묶음에 든다.
List<List<String>> _drawn(WidgetTester tester) {
  final marks = <(double, bool, String)>[
    for (final e in find.byType(PListHeader).evaluate())
      (
        tester.getTopLeft(find.byWidget(e.widget)).dy,
        true,
        (e.widget as PListHeader).title,
      ),
    for (final e in find.byType(PListButtonItem).evaluate())
      (
        tester.getTopLeft(find.byWidget(e.widget)).dy,
        false,
        (e.widget as PListButtonItem).title,
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <List<String>>[];
  for (final (_, isHead, text) in marks) {
    if (isHead) {
      out.add([text]);
    } else {
      if (out.isEmpty) out.add(['']);
      out.last.add(text);
    }
  }
  return out;
}

/// 의미 나무에서 이름이 [label] 인 노드들.
List<SemanticsData> _nodes(WidgetTester tester, String label) {
  final found = <SemanticsData>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.label == label) found.add(d);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester
        .renderObject(find.byType(Scaffold).first)
        .owner!
        .semanticsOwner!
        .rootSemanticsNode!,
  );
  return found;
}

void main() {
  group('categoryPickGroups — 묶음 나누기(한 곳)', () {
    test('최상위마다 한 묶음, 사용자 차례 그대로 — 하위 없으면 자기 자신 한 줄', () {
      final groups = categoryPickGroups(_mixed, 'EXPENSE');
      expect([
        for (final g in groups)
          [g.top.categoryName, ...g.items.map((c) => c.categoryName)],
      ], _mixedDrawn);
      // 하위 없는 최상위의 줄은 그 카테고리 자신(그 rowId 가 돌아온다)
      expect(groups[4].items.single.rowId, 5);
    });

    test('하위 없는 최상위가 없으면 하위 있는 묶음만', () {
      final groups = categoryPickGroups([
        _cat(4, '차량', 2),
        _cat(41, '주유', 1, parent: 4),
        _cat(2, '식비', 1),
        _cat(21, '점심', 1, parent: 2),
      ], 'EXPENSE');
      expect(groups.map((g) => g.top.categoryName), ['식비', '차량']);
      expect(groups.first.items.map((c) => c.categoryName), ['점심']);
    });

    test('모두 하위 없는 최상위면 저마다 제 묶음', () {
      final groups = categoryPickGroups([
        _cat(3, '선물', 2),
        _cat(1, '카페', 1),
      ], 'EXPENSE');
      expect(
        [
          for (final g in groups)
            [g.top.categoryName, ...g.items.map((c) => c.categoryName)],
        ],
        [
          ['카페', '카페'],
          ['선물', '선물'],
        ],
      );
    });

    test('그 종류의 카테고리가 없으면 빈 목록', () {
      expect(categoryPickGroups(_mixed, 'TRANSFER'), isEmpty);
    });
  });

  testWidgets(
    '섞인 경우 — 하위 없는 최상위도 제 이름 제목 + 같은 이름 줄, 차례 그대로 · 둘째 묶음부터 제목 위 24',
    (tester) async {
      await tester.pumpWidget(_app(_mixed));
      await tester.pumpAndSettle();

      expect(_drawn(tester), _mixedDrawn);
      expect(findText('월급'), findsNothing);

      final heads = _heads(tester);
      expect(heads.map((h) => h.headingLevel), everyElement(3));
      expect(
        heads.map((h) => h.variant),
        everyElement(PListHeaderVariant.mediumWeak),
      );
      // 첫 묶음은 기본(8), 둘째부터 8 + 16
      expect(heads.first.topInset, isNull);
      for (final h in heads.skip(1)) {
        expect(h.topInset, PSpacing.x2 + PSpacing.x4, reason: h.title);
      }
    },
  );

  testWidgets('하위 없는 최상위의 줄을 누르면 그 카테고리가 골라진다', (tester) async {
    int? picked;
    await tester.pumpWidget(
      _host(
        _mixed,
        Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: GestureDetector(
                key: const ValueKey('open'),
                behavior: HitTestBehavior.opaque,
                onTap: () async => picked = await showCategoryPickSheet(
                  c,
                  kind: 'EXPENSE',
                  selectedRowId: null,
                ),
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    final row = find.byWidgetPredicate(
      (w) => w is PListButtonItem && w.title == '카페 · 간식',
    );
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(picked, 1);
  });

  testWidgets('하위 없는 최상위가 하나도 없으면 하위 있는 묶음만', (tester) async {
    await tester.pumpWidget(
      _app([
        _cat(2, '식비', 1),
        _cat(21, '점심', 1, parent: 2),
        _cat(4, '차량', 2),
        _cat(41, '주유', 1, parent: 4),
      ]),
    );
    await tester.pumpAndSettle();
    expect(_drawn(tester), [
      ['식비', '점심'],
      ['차량', '주유'],
    ]);
    final heads = _heads(tester);
    expect(heads.first.topInset, isNull);
    expect(heads[1].topInset, PSpacing.x2 + PSpacing.x4);
  });

  testWidgets('모두 하위 없는 최상위면 저마다 제목 + 같은 이름 줄', (tester) async {
    await tester.pumpWidget(_app([_cat(1, '카페 · 간식', 1), _cat(3, '선물', 2)]));
    await tester.pumpAndSettle();
    expect(_drawn(tester), [
      ['카페 · 간식', '카페 · 간식'],
      ['선물', '선물'],
    ]);
  });

  testWidgets('읽기 — 묶음 제목은 머리말(3)로 한 번만, 목록에 "카테고리" 이름이 따로 붙지 않는다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_mixed));
    await tester.pumpAndSettle();

    for (final title in ['카페 · 간식', '식비', '선물', '차량', '여행', '반려']) {
      final heads = [
        for (final d in _nodes(tester, title))
          if (d.flagsCollection.isHeader) d,
      ];
      expect(heads, hasLength(1), reason: title);
      expect(heads.single.headingLevel, 3, reason: title);
    }
    // 하위 없는 최상위는 머리말 하나 + 머리말이 아닌 고르는 줄 하나로 읽는다
    final travel = _nodes(tester, '여행');
    expect(travel, hasLength(2));
    expect(travel.where((d) => !d.flagsCollection.isHeader), hasLength(1));
    // 하위 있는 최상위 이름은 제목으로만 — 고르는 줄이 아니다
    expect(_nodes(tester, '식비'), hasLength(1));
    expect(_nodes(tester, '카테고리'), isEmpty);
    handle.dispose();
  });
}
