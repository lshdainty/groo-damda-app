// 판정 2 — 내역 분할: 카테고리 질의가 실패하면 단계 전체가 실패(result-section.md "참조 없이는 그릴 수 없는 단계는 단계
// 전체가 실패입니다" · content-placeholder.md ① 표).
//
//   ① 목록 단계 — 줄에 "…" 를 남기지 않고 본문 자리에 Result Section failure "카테고리를 불러오지 못했어요" + [다시 시도].
//      머리(← "내역 분할")와 원 거래 줄은 남는다. 그동안 [저장] 은 누를 수 없다
//   ② 다시 시도가 성공하면 나눈 금액 · 입력값이 그대로 보인다
//   ③ 항목 단계(같은 질의) — 카테고리 값 "…" 대신 같은 실패, 입력한 이름 · 금액은 다시 시도 뒤 그대로
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/expense_split/data/expense_split_repository.dart';
import 'package:groo_damda_app/features/expense_split/presentation/split_step.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/forms/step_probe.dart';

import '../../support/plain_text.dart';
import '../../support/step_focus.dart';

const _furniture = ExpenseCategory(
  rowId: 11,
  categoryName: '가전·가구',
  expenseType: 'EXPENSE',
  sortOrder: 0,
  icon: 'sofa',
  color: '#2c70bf',
);
const _food = ExpenseCategory(
  rowId: 12,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 1,
  icon: 'utensils',
  color: '#e0702b',
);

const _ikea = Expense(
  rowId: 77,
  categoryRowId: 11,
  categoryName: '가전·가구',
  assetRowId: 3,
  expenseType: 'EXPENSE',
  amount: 120000,
  merchant: '이케아 광명점',
  expenseDate: '2026-12-10T12:00:00',
);

/// 사람이 이미 나눈 값 — 맞추기 모드(고쳐 쓰기 폼이 넘긴 진행 중 분할)라 서버에 없는 입력값이다.
const _inputs = [
  SplitInput(categoryRowId: 11, amount: 70000, label: '커튼', sortOrder: 0),
  SplitInput(categoryRowId: 12, amount: 50000, sortOrder: 1),
];

/// 카테고리 질의 — 시험마다 다음 결과를 정한다(실패 · 성공 · 끝나지 않음).
late Future<List<ExpenseCategory>> Function() _cats;

Future<void> _open(
  WidgetTester tester, {
  List<SplitInput>? initialSplits = _inputs,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) => _cats()),
        expenseSplitsProvider.overrideWith((ref, id) async => const []),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => PBottomSheet.show<void>(
                ctx,
                builder: (_) => SplitStepFlow(
                  expense: _ikea,
                  probe: StepProbe(),
                  onBack: () {},
                  overrideTotal: 120000,
                  initialSplits: initialSplits,
                  onReconciled: (_) {},
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder get _failure => find.byKey(const ValueKey('split-category-failure'));
PButton _save(WidgetTester tester) =>
    tester.widget<PButton>(find.byKey(const ValueKey('split-save')));

/// 화면 어디에도 "…" 자리 글이 없다(제목 · 태그 · 카테고리 값).
void _noEllipsis() => expect(findPlainContaining('…'), findsNothing);

void main() {
  testWidgets('① 목록 단계 — "…" 줄 대신 본문 자리 failure, 머리 · 원 거래 줄은 남고 저장은 누를 수 없다', (
    tester,
  ) async {
    _cats = () async => throw Exception('서버 원문 — 그리지 않는다');
    await _open(tester);

    expect(_failure, findsOneWidget);
    final rs = tester.widget<PResultSection>(_failure);
    expect(rs.kind, PResultKind.failure);
    expect(rs.title, '카테고리를 불러오지 못했어요');
    expect(rs.primaryAction?.label, '다시 시도');
    expect(findPlain('서버 원문 — 그리지 않는다'), findsNothing);

    // 머리 · 원 거래 줄은 남는다
    expect(findPlain('내역 분할'), findsOneWidget);
    expect(find.byKey(const ValueKey('split-source')), findsOneWidget);
    expect(findPlain('이케아 광명점'), findsOneWidget);

    // 줄은 그리지 않는다 — "…" 가 남지 않는다
    expect(find.byKey(const ValueKey('split-item-0')), findsNothing);
    _noEllipsis();

    // 실패한 동안 저장은 누를 수 없다
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('② 다시 시도가 성공하면 나눈 금액 · 입력값이 그대로 보이고 저장이 열린다', (tester) async {
    _cats = () async => throw Exception('fail');
    await _open(tester);
    expect(_failure, findsOneWidget);

    _cats = () async => const [_furniture, _food];
    await tester.tap(findPlain('다시 시도'));
    await tester.pumpAndSettle();

    expect(_failure, findsNothing);
    expect(find.byKey(const ValueKey('split-item-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('split-item-1')), findsOneWidget);
    expect(findPlain('커튼'), findsOneWidget, reason: '입력한 이름 그대로');
    expect(findPlainContaining('70,000원'), findsWidgets);
    expect(findPlainContaining('50,000원'), findsWidgets);
    expect(findPlainContaining('식비'), findsWidgets);
    _noEllipsis();
    expect(_save(tester).onPressed, isNotNull);
  });

  testWidgets('③ 항목 단계도 같은 실패 — 입력한 이름 · 금액은 다시 시도 뒤 그대로', (tester) async {
    // 처음 받는 중에 항목을 열고 값을 넣었는데, 그 질의가 실패했다
    final pending = Completer<List<ExpenseCategory>>();
    _cats = () => pending.future;
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('split-item-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-item-step-0')), findsOneWidget);

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), '거실 커튼');
    await tester.enterText(fields.at(1), '65000');
    await tester.pump();

    pending.completeError(Exception('fail'));
    await tester.pumpAndSettle();

    expect(_failure, findsOneWidget);
    expect(tester.widget<PResultSection>(_failure).title, '카테고리를 불러오지 못했어요');
    expect(findPlain('항목 1'), findsOneWidget, reason: '머리는 남는다');
    _noEllipsis();

    _cats = () async => const [_furniture, _food];
    await tester.tap(findPlain('다시 시도'));
    await tester.pumpAndSettle();

    expect(_failure, findsNothing);
    expect(findPlain('가전·가구'), findsOneWidget, reason: '카테고리 값');
    expect(findText('거실 커튼'), findsOneWidget, reason: '입력한 이름 그대로');
    expect(findTextContaining('65,000'), findsOneWidget, reason: '입력한 금액 그대로');
  });

  // 두 단계 시트의 초점(bottom-sheet.md "초점 · 뒤로 가기") — 목록과 항목은 깊이가 같고 내용 key 로 단계를 가른다
  testWidgets('항목 줄 → 항목 단계 제목에 초점, ← 로 목록의 그 줄에 초점', (tester) async {
    _cats = () async => const [_furniture, _food];
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('split-item-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-item-step-1')), findsOneWidget);
    expect(focusedStepLabel(), 'title');

    await tester.tap(find.byKey(const ValueKey('p-bottom-sheet-back-slot')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-step')), findsOneWidget);
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('split-item-1')),
        matching: find.byElementPredicate((e) => identical(e, focused)),
        matchRoot: true,
      ),
      findsOneWidget,
    );
  });

  // 화면 낭독기의 두 번 탭(semantics 탭)은 입력 초점을 옮기지 않는다 — 줄은 누름 동작에서 누른 자리를 적는다
  testWidgets('화면 낭독기로 항목 줄을 눌러도 ← 뒤에 그 줄에 초점', (tester) async {
    final semantics = tester.ensureSemantics();
    _cats = () async => const [_furniture, _food];
    await _open(tester);
    // 그 자리의 누를 수 있는 semantics 노드(줄 · ← 자리) — 안쪽에 있으면 안쪽, 아니면 위로
    void semanticTap(Finder f) {
      SemanticsNode? tappable(SemanticsNode n) {
        if (n.getSemanticsData().hasAction(SemanticsAction.tap)) return n;
        SemanticsNode? found;
        n.visitChildren((c) {
          found ??= tappable(c);
          return found == null;
        });
        return found;
      }

      var node = tester.getSemantics(f);
      var hit = tappable(node);
      while (hit == null && node.parent != null) {
        node = node.parent!;
        if (node.getSemanticsData().hasAction(SemanticsAction.tap)) hit = node;
      }
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        hit!.id,
        SemanticsAction.tap,
      );
    }

    semanticTap(find.byKey(const ValueKey('split-item-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-item-step-1')), findsOneWidget);
    expect(focusedStepLabel(), 'title');

    semanticTap(find.byKey(const ValueKey('p-bottom-sheet-back-slot')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-step')), findsOneWidget);
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('split-item-1')),
        matching: find.byElementPredicate((e) => identical(e, focused)),
        matchRoot: true,
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
