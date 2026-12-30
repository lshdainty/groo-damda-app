// 고르기 목록(PickList) — 고른 줄은 단추 노드 자체가 "선택됨"으로 읽히고(승인 11), 열면 고른 줄이 목록 칸의
// 가운데에 있다(승인 10 — input-button.md "열면 고른 것이 보이게 스크롤합니다", searchable-list.md 가운데). 카테고리 고르기가 이 목록을 묶음마다 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/category_pick.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/forms/pick_list.dart';

import '../../support/plain_text.dart';

Widget _app(Widget home, {List<ExpenseCategory> cats = const []}) =>
    ProviderScope(
      overrides: [categoriesProvider.overrideWith((ref) async => cats)],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(body: home),
      ),
    );

Finder _row(String title) =>
    find.ancestor(of: findText(title), matching: find.byType(PListButtonItem));

/// 고르기 시트의 스크롤 상자 안에 [title] 줄이 통째로 보이는가.
bool _rowVisible(WidgetTester tester, String title) {
  final row = tester.getRect(_row(title));
  final box = tester.getRect(
    find.ancestor(of: _row(title), matching: find.byType(Scrollable)).first,
  );
  return row.top >= box.top && row.bottom <= box.bottom;
}

ScrollPosition _position(WidgetTester tester, String title) => tester
    .state<ScrollableState>(
      find.ancestor(of: _row(title), matching: find.byType(Scrollable)).first,
    )
    .position;

double _scrolled(WidgetTester tester, String title) =>
    _position(tester, title).pixels;

/// 줄 가운데 − 스크롤 상자 가운데(아래면 +).
double _offCenter(WidgetTester tester, String title) =>
    tester.getRect(_row(title)).center.dy -
    tester
        .getRect(
          find
              .ancestor(of: _row(title), matching: find.byType(Scrollable))
              .first,
        )
        .center
        .dy;

final _cats = [
  for (var i = 0; i < 30; i++)
    ExpenseCategory(
      rowId: 100 + i,
      categoryName: '카테고리$i',
      expenseType: 'EXPENSE',
      sortOrder: i,
      color: '#c73838',
    ),
];

Future<void> _openCategoryPick(WidgetTester tester, int? selected) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showCategoryPickSheet(
            ctx,
            kind: 'EXPENSE',
            selectedRowId: selected,
          ),
          child: const Text('open'),
        ),
      ),
      cats: _cats,
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('고른 줄의 낭독', () {
    testWidgets('고른 줄은 이름이 있는 단추 노드가 "선택됨", 다른 줄은 아니다', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          PickList<int>(
            label: '고르기',
            selected: 2,
            items: const [
              PickItem(value: 1, title: '하나'),
              PickItem(value: 2, title: '둘'),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel(RegExp('둘')),
        findsOne,
        reason: '이름이 있는 노드 하나',
      );
      final picked = tester.getSemantics(findText('둘'));
      expect(picked.label, contains('둘'));
      expect(picked, isSemantics(isButton: true, isSelected: true));
      final other = tester.getSemantics(findText('하나'));
      expect(other.label, contains('하나'));
      expect(other, isSemantics(isButton: true, isSelected: false));
      handle.dispose();
    });
  });

  group('열면 고른 줄이 목록 칸의 가운데', () {
    testWidgets('카테고리 고르기 — 가운데쯤의 고른 줄은 칸 가운데에 선다', (tester) async {
      await _openCategoryPick(tester, 118);
      expect(_offCenter(tester, '카테고리18').abs(), lessThan(1));
    });

    testWidgets('이미 보이는 줄이라도 가운데로 온다', (tester) async {
      await _openCategoryPick(tester, null);
      // 맨 위에서 보이지만 가운데보다 아래에 있는 줄을 고른다
      final below = [
        for (var i = 0; i < 30; i++)
          if (_rowVisible(tester, '카테고리$i') &&
              _offCenter(tester, '카테고리$i') > 40)
            i,
      ].first;
      await tester.tap(_row('카테고리$below'));
      await tester.pumpAndSettle();
      await _openCategoryPick(tester, 100 + below);
      expect(_scrolled(tester, '카테고리$below'), greaterThan(0));
      expect(_offCenter(tester, '카테고리$below').abs(), lessThan(1));
    });

    testWidgets('끝 쪽 줄이면 칸 끝까지만', (tester) async {
      await _openCategoryPick(tester, 129);
      expect(_rowVisible(tester, '카테고리29'), isTrue);
      final position = _position(tester, '카테고리29');
      expect(position.pixels, position.maxScrollExtent);
    });

    testWidgets('첫 쪽 줄이면 맨 위 그대로', (tester) async {
      await _openCategoryPick(tester, 100);
      expect(_scrolled(tester, '카테고리0'), 0);
    });

    testWidgets('열린 뒤에는 다시 옮기지 않는다 — 스크롤한 뒤 고른 값이 바뀌어도 그 자리', (tester) async {
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      late StateSetter set;
      var selected = 20;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (_, setState) {
              set = setState;
              return SingleChildScrollView(
                child: PickList<int>(
                  label: '고르기',
                  selected: selected,
                  items: [
                    for (var i = 0; i < 40; i++)
                      PickItem(value: i, title: '줄$i'),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_offCenter(tester, '줄20').abs(), lessThan(1));
      _position(tester, '줄20').jumpTo(100);
      set(() => selected = 35);
      await tester.pumpAndSettle();
      expect(_scrolled(tester, '줄20'), 100);
    });

    testWidgets('고른 것이 없으면 맨 위 그대로', (tester) async {
      await _openCategoryPick(tester, null);
      expect(_scrolled(tester, '카테고리0'), 0);
    });

    testWidgets('공용 목록 — 다른 고르기 시트(PickList 하나)도 같다', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (ctx) => TextButton(
              onPressed: () => PBottomSheet.show<int>(
                ctx,
                builder: (_) => PBottomSheetContent(
                  title: '고르기',
                  closeLabel: '닫기',
                  flushBody: true,
                  scrollFog: true,
                  body: PickList<int>(
                    label: '고르기',
                    selected: 39,
                    items: [
                      for (var i = 0; i < 40; i++)
                        PickItem(value: i, title: '줄$i'),
                    ],
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(findText('open'));
      await tester.pumpAndSettle();
      expect(_rowVisible(tester, '줄39'), isTrue);
    });
  });
}
