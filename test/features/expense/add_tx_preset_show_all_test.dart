// 프리셋 "모두 보기"(I-20 C 20) — 지금 종류의 프리셋이 칩 수(8)보다 많을 때만 칩 줄 끝에 뜨고, 누르면 고르기 시트가 열려
// 아홉 번째부터도 고를 수 있다. 전체 개수가 아니라 **지금 종류** 로 센다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_pick_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import '../../support/plain_text.dart';

const _cat = ExpenseCategory(
  rowId: 5,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 0,
  icon: 'utensils',
  color: '#2c70bf',
);

List<ExpenseTemplate> _nine() => [
  for (var i = 0; i < 9; i++)
    ExpenseTemplate(
      rowId: i + 1,
      templateName: '지출$i',
      expenseType: 'EXPENSE',
      categoryRowId: 5,
      useCount: 100 - i,
    ),
];

// 지출 3 + 수입 6 — 전체는 9 여도 지출 탭에는 "모두 보기" 가 없다
List<ExpenseTemplate> _mixed() => [
  for (var i = 0; i < 3; i++)
    ExpenseTemplate(
      rowId: i + 1,
      templateName: '지출$i',
      expenseType: 'EXPENSE',
      categoryRowId: 5,
    ),
  for (var i = 0; i < 6; i++)
    ExpenseTemplate(rowId: i + 10, templateName: '수입$i', expenseType: 'INCOME'),
];

Future<void> _open(
  WidgetTester tester,
  List<ExpenseTemplate> presets, {
  Future<List<ExpenseCategory>> Function()? categories,
  Size size = const Size(500, 2600 / 3),
  double scale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith(
          (ref) => categories?.call() ?? Future.value([_cat]),
        ),
        assetsProvider.overrideWith((ref) async => []),
        presetListProvider.overrideWith((ref) async => presets),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAddTxSheet(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

/// 프리셋 칩 묶음은 줄을 바꾼다(chip.md "묶음 배치", groo-design #254) — 끝 칩 "모두 보기" 도 묶음 안에 보인다.
/// 시트가 길면 그 자리까지 내려 본다.
Future<void> _revealShowAll(WidgetTester tester, AppLocalizations l) async {
  await tester.ensureVisible(findText(l.txfShowAll));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l;
  setUpAll(
    () async => l = await AppLocalizations.delegate.load(const Locale('ko')),
  );

  testWidgets('지금 종류가 9개면 "모두 보기" 가 보이고, 누르면 아홉째도 고를 수 있다', (tester) async {
    await _open(tester, _nine());
    await _revealShowAll(tester, l);
    expect(findText(l.txfShowAll), findsOneWidget);
    await tester.tap(findText(l.txfShowAll));
    await tester.pumpAndSettle();
    expect(findText(l.presetPickTitle), findsOneWidget);
    expect(findText('지출8'), findsOneWidget, reason: '칩에 못 든 아홉째가 고르기 목록에 있다');
  });

  testWidgets('지출 3 + 수입 6 이면 지출 탭에 "모두 보기" 가 없다', (tester) async {
    await _open(tester, _mixed());
    expect(findText(l.txfShowAll), findsNothing);
  });

  // result-section.md 「검색 0건」 — 검색칸으로 걸러 0건이면 Searchable List 의 0건과 같은 Result Section medium(search-x ·
  // 검색어로 만든 제목 · 버튼 없음)이다
  testWidgets('찾기 0건이면 검색 0건 안내(search-x · 검색어 제목 · 버튼 없음)', (tester) async {
    await _open(tester, _nine());
    await _revealShowAll(tester, l);
    await tester.tap(findText(l.txfShowAll));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, ' 없는이름 ');
    await tester.pumpAndSettle();
    final section = find.byType(PResultSection);
    expect(section, findsOneWidget);
    final widget = tester.widget<PResultSection>(section);
    expect(widget.kind, PResultKind.empty);
    expect(widget.size, PResultSize.medium);
    expect(widget.icon, LucideIcons.searchX);
    expect(widget.primaryAction, isNull);
    expect(findText(l.assetSearchEmpty('없는이름')), findsOneWidget);
  });

  // 0건 안내도 결과 자리 안에서 스크롤한다 — 큰 글자 · 키보드가 올라온 폰에서 넘쳐 검색칸 위로 올라가거나 잘리지 않는다
  for (final scale in [1.0, 2.0]) {
    testWidgets('찾기 0건 안내가 넘치지 않고 검색칸은 제자리 · 글자 ${scale * 100}%', (
      tester,
    ) async {
      await _open(tester, _nine(), size: const Size(360, 760), scale: scale);
      await _revealShowAll(tester, l);
      await tester.tap(findText(l.txfShowAll));
      await tester.pumpAndSettle();
      tester.view.padding = const FakeViewPadding(top: 24 * 3);
      tester.view.viewPadding = const FakeViewPadding(top: 24 * 3);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(PresetPickBody),
        matching: find.byType(TextField),
      );
      // 시트는 내용만큼 서므로(0건이면 낮아진다) 검색칸 자리는 시트 머리에서 잰다
      final sheet = find.byKey(const ValueKey('p-bottom-sheet-root'));
      double fieldTop() =>
          tester.getTopLeft(field).dy - tester.getTopLeft(sheet).dy;
      final top = fieldTop();
      await tester.enterText(field, 'ㅋㅋㅋㅋㅋㅋㅋㅋ');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '넘치지 않는다');
      expect(fieldTop(), top, reason: '검색칸은 제자리다');
      expect(Scrollable.of(tester.element(field)).position.maxScrollExtent, 0);
      final icon = find.byIcon(LucideIcons.searchX);
      expect(
        tester.getRect(icon).top,
        greaterThanOrEqualTo(tester.getRect(field).bottom),
        reason: '안내가 검색칸 위로 올라가지 않는다',
      );
      // 끝까지 끌면 제목 끝이 보인다 — 잘리지 않는다
      final title = findText(l.assetSearchEmpty('ㅋㅋㅋㅋㅋㅋㅋㅋ'));
      await tester.drag(icon, const Offset(0, -600), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(fieldTop(), top, reason: '안내만 스크롤한다');
      final viewBottom = 760 - 300.0;
      expect(tester.getRect(title).bottom, lessThanOrEqualTo(viewBottom));
    });
  }

  // B2 — 고르기 시트가 카테고리 조회를 스스로 지켜본다: 실패 → [다시 시도] → 받으면 화면이 줄로 바뀐다
  testWidgets('카테고리 조회가 실패하면 실패 화면 · 다시 시도로 받으면 줄이 나온다', (tester) async {
    // riverpod 3 은 실패를 스스로 다시 받는다 — [다시 시도] 를 누를 때까지 계속 실패시킨다
    var down = true;
    await _open(
      tester,
      _nine(),
      categories: () async {
        if (down) throw Exception('x');
        return [_cat];
      },
    );
    await _revealShowAll(tester, l);
    await tester.tap(findText(l.txfShowAll));
    await tester.pumpAndSettle();
    expect(findText(l.presetCategoryLoadFailed), findsOneWidget);
    down = false;
    await tester.tap(findText(l.actionRetry));
    await tester.pumpAndSettle();
    expect(findText(l.presetCategoryLoadFailed), findsNothing);
    expect(findText('지출8'), findsOneWidget);
  });

  // 검색칸으로 거르는 고르기 목록은 Searchable List 꼴이다(searchable-list.md 「끝 흐림은 결과에만」) — 검색칸은 머리 아래에
  // 붙고 결과만 스크롤한다. 예전에는 검색칸이 시트 본문 끝 흐림 안에 있어 결과를 위로 끌면 함께 밀려 사라졌다.
  group('검색칸은 머리 아래에 붙는다', () {
    List<ExpenseTemplate> many() => [
      for (var i = 0; i < 20; i++)
        ExpenseTemplate(
          rowId: i + 1,
          templateName: '지출$i',
          expenseType: 'EXPENSE',
          categoryRowId: 5,
          amount: 4500,
          lockAmount: 'Y',
          useCount: 100 - i,
        ),
    ];

    for (final scale in [1.0, 2.0]) {
      testWidgets('상태 표시줄 24 + 키보드 300 · 글자 ${scale * 100}%', (tester) async {
        await _open(tester, many(), size: const Size(360, 760), scale: scale);
        await _revealShowAll(tester, l);
        await tester.tap(findText(l.txfShowAll));
        await tester.pumpAndSettle();
        tester.view.padding = const FakeViewPadding(top: 24 * 3);
        tester.view.viewPadding = const FakeViewPadding(top: 24 * 3);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
        await tester.pumpAndSettle();

        final field = find.descendant(
          of: find.byType(PresetPickBody),
          matching: find.byType(TextField),
        );
        // 검색칸을 품은 스크롤 = 시트 본문. 스크롤할 거리가 있으면 검색칸이 결과와 함께 밀려 올라간다
        final body = Scrollable.of(tester.element(field)).position;
        expect(body.maxScrollExtent, 0, reason: '시트 본문은 스크롤하지 않는다');
        final top = tester.getTopLeft(field).dy;

        await tester.drag(field, const Offset(0, -200));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(const ValueKey('preset-pick-1')),
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();

        expect(body.pixels, 0);
        expect(tester.getTopLeft(field).dy, top, reason: '검색칸은 제자리다');
        final results = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('preset-pick-results')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        expect(results.pixels, greaterThan(0), reason: '결과만 스크롤한다');
      });
    }
  });
}
