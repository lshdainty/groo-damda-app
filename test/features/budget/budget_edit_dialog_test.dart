// 예산 폼(I-19 C) — 총 예산 · 카테고리 예산 추가 · 수정 한 시트.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/data/budget_repository.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_edit_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

class _FakeRepo extends BudgetRepository {
  _FakeRepo() : super(Dio());
  final calls = <String>[];
  bool fail = false;

  /// 응답만 못 읽은 쓰기(PARSE) — 서버는 저장했다.
  bool parseFail = false;
  int lists = 0;

  @override
  Future<List<Budget>> list({int? year, int? month}) async {
    lists++;
    return const [];
  }

  /// 있으면 응답을 이 값이 끝날 때까지 미룬다 — 저장 중인 시트를 본다.
  Completer<void>? gate;

  @override
  Future<int?> create({
    int? categoryRowId,
    required int budgetAmount,
    required int budgetYear,
    required int budgetMonth,
    bool silent = false,
  }) async {
    calls.add('create:$categoryRowId:$budgetAmount:$budgetYear-$budgetMonth');
    return null;
  }

  @override
  Future<void> update({
    required int id,
    required int budgetAmount,
    bool silent = false,
  }) async {
    calls.add('update:$id:$budgetAmount');
    if (!silent) calls.add('NOT-SILENT');
    if (gate != null) await gate!.future;
    if (parseFail) {
      throw ApiException(code: kApiParseErrorCode, message: '응답 원문');
    }
    if (fail) throw ApiException(code: 'X', message: '서버 원문');
  }

  @override
  Future<void> delete(int id, {bool silent = false}) async {
    calls.add('delete:$id');
    if (!silent) calls.add('NOT-SILENT');
    if (fail) throw ApiException(code: 'X', message: '서버 원문');
  }
}

const _cats = [
  ExpenseCategory(
    rowId: 1,
    categoryName: '식비',
    expenseType: 'EXPENSE',
    color: '#c73838',
    icon: 'utensils',
  ),
  ExpenseCategory(
    rowId: 2,
    categoryName: '카페·간식·디저트 모임 지출 항목',
    expenseType: 'EXPENSE',
    color: '#2c70bf',
  ),
  ExpenseCategory(rowId: 3, categoryName: '월급', expenseType: 'INCOME'),
];

String _plain(String s) =>
    s.replaceAll('⁠', '').replaceAll('​', '').replaceAll('￼', '');

Finder _t(String s) => find.byWidgetPredicate(
  (w) => w is Text && _plain(w.data ?? w.textSpan?.toPlainText() ?? '') == s,
  description: 'Text "$s"',
);

Finder _inputs() => find.byType(TextField);
String _amount(WidgetTester t) =>
    t.widget<TextField>(_inputs().first).controller!.text;

Future<_FakeRepo> _open(
  WidgetTester tester, {
  Budget? edit,
  bool overallNew = false,
  Set<int> used = const {},
  Locale locale = const Locale('ko'),
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final repo = _FakeRepo();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        budgetRepositoryProvider.overrideWith((ref) async => repo),
        categoriesProvider.overrideWith((ref) async => _cats),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        // 삭제 실패는 앱 뿌리 띠(스낵바)로 알린다 — 앱처럼 맨 위에 둔다
        builder: (c, child) => PSnackbarHost(closeLabel: '닫기', child: child!),
        home: Scaffold(
          body: Consumer(
            builder: (ctx, ref, _) {
              ref.watch(categoriesProvider);
              return TextButton(
                onPressed: () => showBudgetEditDialog(
                  ctx,
                  year: 2026,
                  month: 10,
                  edit: edit,
                  overallNew: overallNew,
                  usedCategoryIds: used,
                ),
                child: const Text('open'),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(
    find.ancestor(of: _t(label), matching: find.byType(PButton)).last,
  );
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  testWidgets('영어 — 제안 칩은 ₩ 를 붙인 원 단위 돈(₩1,500,000, 웹 money 와 같다)', (
    tester,
  ) async {
    // 돈 포맷터는 전역 로케일을 읽는다(앱은 MaterialApp.builder 의 syncIntlLocale)
    Intl.defaultLocale = 'en';
    addTearDown(() => Intl.defaultLocale = null);
    await _open(tester, overallNew: true, locale: const Locale('en'));
    expect(_t('₩1,500,000'), findsOneWidget);
    expect(_t('₩3,000,000'), findsOneWidget);
    expect(_t('1,500,000'), findsNothing);
  });

  testWidgets('총 예산(없음) — 제목 · 칸 이름 · 제안 칩 넷 · 머리 카드 없음 · [추가]', (
    tester,
  ) async {
    final repo = await _open(tester, overallNew: true);
    expect(_t('10월 총 예산'), findsOneWidget);
    expect(_t('총 예산'), findsOneWidget);
    expect(find.byType(PChip), findsNWidgets(4));
    expect(_t('150만원'), findsOneWidget);
    expect(_t('300만원'), findsOneWidget);
    expect(_t('카테고리'), findsNothing);
    expect(_t('월 한도'), findsNothing);
    // 빈 채 누르면 칸 아래 오류 · 요청 0 · 버튼은 켜져 있다
    await _press(tester, l.budgetSubmitAdd);
    expect(_t(l.budgetFormErrTotal), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('칩을 누르면 칸에 쉼표로 넣고 쓰는 동안 쉼표가 찍힌다', (tester) async {
    final repo = await _open(tester, overallNew: true);
    await tester.tap(_t('200만원'));
    await tester.pumpAndSettle();
    expect(_amount(tester), '2,000,000');
    // 칩은 골라지지 않는다 — 다시 눌러도 같은 값
    await tester.tap(_t('150만원'));
    await tester.pumpAndSettle();
    expect(_amount(tester), '1,500,000');
    await tester.enterText(_inputs().first, '1234');
    expect(_amount(tester), '1,234');
    await _press(tester, l.budgetSubmitAdd);
    expect(repo.calls, ['create:null:1234:2026-10']);
  });

  testWidgets('총 예산(있음) — [저장] 은 금액만 고친다', (tester) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 9876543210,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    expect(_amount(tester), '9,876,543,210');
    await _press(tester, l.actionSave);
    expect(repo.calls, ['update:7:9876543210']);
  });

  testWidgets(
    '총 예산(있음) — 바닥 왼쪽 [삭제] → 달을 짚는 확인창 → 지우면 시트가 닫힌다(QA 12-25 결정 1)',
    (tester) async {
      const edit = Budget(
        rowId: 7,
        budgetAmount: 3000000,
        budgetYear: 2026,
        budgetMonth: 10,
      );
      final repo = await _open(tester, edit: edit);
      // 카테고리 예산 수정과 같은 자리 — 바닥 왼쪽 [삭제] · 남은 폭 [저장]
      final footerBox = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-footer')),
      );
      Finder btn(String label) =>
          find.byWidgetPredicate((w) => w is PButton && w.label == label);
      final del = tester.getRect(btn(l.actionDelete));
      final save = tester.getRect(btn(l.actionSave));
      expect(del.left, closeTo(footerBox.left + 24, 0.5));
      expect(save.left, closeTo(del.right + 8, 0.5));

      await _press(tester, l.actionDelete);
      expect(findPlain(l.budgetDeleteTotalTitle(10, 'Oct')), findsOneWidget);
      expect(findPlain(l.budgetDeleteTotalConfirm), findsOneWidget);
      expect(repo.calls, isEmpty);
      // 확인창의 [삭제](두 번째 — 시트 바닥 것 위에 뜬다)
      await tester.tap(
        find
            .byWidgetPredicate((w) => w is PButton && w.label == l.actionDelete)
            .last,
      );
      await tester.pumpAndSettle();
      expect(repo.calls, ['delete:7']);
      expect(_t(l.budgetMonthTotal(10, 'Oct')), findsNothing);
    },
  );

  testWidgets('총 예산 삭제 실패 — 확인창을 닫고 실패 띠 + [다시 시도], 다시 시도는 같은 총 예산을 지운다', (
    tester,
  ) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 3000000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    repo.fail = true;
    await _press(tester, l.actionDelete);
    await tester.tap(
      find
          .byWidgetPredicate((w) => w is PButton && w.label == l.actionDelete)
          .last,
    );
    await tester.pumpAndSettle();
    expect(findPlain(l.budgetDeleteTotalTitle(10, 'Oct')), findsNothing);
    expect(findPlain(l.budgetDeleteFailed), findsOneWidget);
    repo.fail = false;
    await tester.tap(findPlain(l.actionRetry));
    await tester.pumpAndSettle();
    expect(repo.calls, ['delete:7', 'delete:7']);
  });

  testWidgets('총 예산 삭제 확인창에서 [취소] — 지우지 않고 시트는 남는다', (tester) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 3000000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    await _press(tester, l.actionDelete);
    await tester.tap(
      find.byWidgetPredicate((w) => w is PButton && w.label == l.actionCancel),
    );
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);
    expect(_t(l.budgetMonthTotal(10, 'Oct')), findsOneWidget);
  });

  testWidgets('총 예산(없음) · 카테고리 추가 — 처음 정하는 시트에는 [삭제] 가 없다', (tester) async {
    await _open(tester, overallNew: true);
    expect(
      find.byWidgetPredicate((w) => w is PButton && w.label == l.actionDelete),
      findsNothing,
    );
  });

  testWidgets('저장 실패 — 시트는 열린 채 맨 위에 우리 글 Callout, 서버 글 없음, 값은 남는다', (
    tester,
  ) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 500000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    repo.fail = true;
    await _press(tester, l.actionSave);
    expect(_t(l.budgetSaveFailed), findsOneWidget);
    expect(findTextContaining('서버 원문'), findsNothing);
    expect(_amount(tester), '500,000');
    expect(repo.calls, ['update:7:500000']);
  });

  testWidgets('3-a 100억 넘게 저장된 옛 값은 열자마자 칸 아래에 말이 나오고 그 값으로 저장은 막힌다', (
    tester,
  ) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 20000000000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    expect(_t(l.amountTooLarge), findsOneWidget);
    await _press(tester, l.actionSave);
    expect(_t(l.amountTooLarge), findsOneWidget);
    expect(repo.calls, isEmpty, reason: '깎아서 저장하지 않는다');
    // 줄이는 입력은 받는다 — 상한 안이 되면 오류가 사라지고 저장된다
    await tester.enterText(_inputs().first, '5000000000');
    await tester.pump();
    expect(_t(l.amountTooLarge), findsNothing);
  });

  testWidgets('카테고리 추가 — 처음엔 고르지 않음 · 제안 여섯 · 빈 저장은 두 칸 오류', (tester) async {
    final repo = await _open(tester, used: {1});
    expect(_t('카테고리 추가'), findsNothing);
    expect(_t(l.budgetCategoryAdd), findsOneWidget);
    expect(_t(l.budgetFormCategoryPlaceholder), findsOneWidget);
    expect(_t(l.budgetFormAmountLabel), findsOneWidget);
    expect(find.byType(PChip), findsNWidgets(6));
    expect(_amount(tester), '');
    await _press(tester, l.budgetSubmitAdd);
    expect(_t(l.budgetFormErrCategory), findsOneWidget);
    expect(_t(l.budgetFormErrAmount), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('카테고리 줄 오류 글은 줄의 설명으로 읽힌다', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    await _press(tester, l.budgetSubmitAdd);
    // 이름이 "카테고리…" 이고 버튼인 노드 — 낭독기가 읽는 그 노드에 오류가 붙어야 한다
    final nodes = find.semantics.byPredicate(
      (n) => n.label.startsWith('카테고리') && n.flagsCollection.isButton,
    );
    expect(nodes, findsOneWidget);
    expect(nodes.evaluate().single.hint, contains(l.budgetFormErrCategory));
    handle.dispose();
  });

  testWidgets('고르기 시트 — 예산 있는 카테고리는 막힌 줄 · 누르면 바로 넣고 닫힌다', (tester) async {
    final repo = await _open(tester, used: {1});
    await tester.tap(_t(l.budgetFormCategoryPlaceholder));
    await tester.pumpAndSettle();
    // 지출 최상위만 — 월급(수입)은 없다
    expect(_t('월급'), findsNothing);
    expect(_t(l.budgetPickUsed), findsOneWidget);
    final used = tester.widget<PListButtonItem>(
      find.ancestor(of: _t('식비'), matching: find.byType(PListButtonItem)).first,
    );
    expect(used.onTap, isNull);
    // 18자 이름이 말줄임 없이 그대로
    await tester.tap(
      find.ancestor(of: _t(_longName), matching: find.byType(PListButtonItem)),
    );
    await tester.pumpAndSettle();
    expect(_t(l.budgetPickUsed), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            _plain(w.textSpan?.toPlainText() ?? '').endsWith(_longName),
      ),
      findsOneWidget,
    );
    await tester.tap(_t('30만원'));
    await tester.pumpAndSettle();
    expect(_amount(tester), '300,000');
    await _press(tester, l.budgetSubmitAdd);
    expect(repo.calls, ['create:2:300000:2026-10']);
  });

  testWidgets('카테고리 수정 — 줄은 읽기만이고 저장은 금액만', (tester) async {
    const edit = Budget(
      rowId: 5,
      categoryRowId: 1,
      categoryName: '식비',
      budgetAmount: 400000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit, used: {1});
    expect(_t(l.budgetCategoryEdit), findsOneWidget);

    // 바닥 왼쪽 [삭제] 는 바닥 여백 24 에서 시작해 글자만큼, [저장] 이 남은 폭 — 옛 Transform(−20) 으로 옮기지 않는다
    final footerBox = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-footer')),
    );
    Finder btn(String label) =>
        find.byWidgetPredicate((w) => w is PButton && w.label == label);
    final del = tester.getRect(btn(l.actionDelete));
    final save = tester.getRect(btn(l.actionSave));
    expect(del.left, closeTo(footerBox.left + 24, 0.5));
    expect(save.left, closeTo(del.right + 8, 0.5));
    expect(save.right, closeTo(footerBox.right - 24, 0.5));
    expect(find.byType(PListButtonItem), findsNothing);
    expect(find.byType(PListItem), findsOneWidget);
    await tester.enterText(_inputs().first, '450000');
    await _press(tester, l.actionSave);
    expect(repo.calls, ['update:5:450000']);
  });

  testWidgets('저장 중 화면이 사라져도 await 뒤에서 터지지 않는다(ApiException 만 잡는 자리)', (
    tester,
  ) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 500000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    await tester.enterText(_inputs().first, '600000');
    repo.gate = Completer<void>();
    await tester.tap(
      find.ancestor(of: _t(l.actionSave), matching: find.byType(PButton)).last,
    );
    await tester.pump();
    // 저장 중 시트는 사용자가 못 닫지만 라우트가 코드로 걷힐 수는 있다(로그아웃 등)
    Navigator.of(tester.element(findText('open'))).pop();
    await tester.pumpAndSettle();
    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('저장 중에는 X · 뒤로 · Esc 로 닫히지 않고 묻지도 않는다 — 실패하면 맨 위 Callout', (
    tester,
  ) async {
    const edit = Budget(
      rowId: 7,
      budgetAmount: 500000,
      budgetYear: 2026,
      budgetMonth: 10,
    );
    final repo = await _open(tester, edit: edit);
    await tester.enterText(_inputs().first, '600000');
    repo
      ..fail = true
      ..gate = Completer<void>();
    await tester.tap(
      find.ancestor(of: _t(l.actionSave), matching: find.byType(PButton)).last,
    );
    await tester.pump();
    expect(repo.calls, ['update:7:600000']);
    final close = find.byKey(const ValueKey('p-bottom-sheet-close'));
    await tester.tap(close, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_t(l.sheetLeaveTitle), findsNothing, reason: '저장 중에는 묻지도 않는다');
    expect(find.byKey(const ValueKey('p-bottom-sheet-root')), findsOneWidget);

    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('p-bottom-sheet-root')), findsOneWidget);
    expect(_t(l.budgetSaveFailed), findsOneWidget);
    expect(_amount(tester), '600,000');
  });

  testWidgets(
    '응답만 못 읽은 저장(PARSE)은 실패라 하지 않는다 — 확인 Callout · 목록을 비운다 · 폼은 남는다(검수 M3)',
    (tester) async {
      const edit = Budget(
        rowId: 7,
        budgetAmount: 500000,
        budgetYear: 2026,
        budgetMonth: 10,
      );
      final repo = await _open(tester, edit: edit);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TextButton).first),
      );
      // 예산 목록을 지켜보는 화면이 있다 — 비우면 다시 받는다
      final sub = container.listen(
        monthBudgetsProvider((year: 2026, month: 10)),
        (_, _) {},
      );
      addTearDown(sub.close);
      await tester.pumpAndSettle();
      final before = repo.lists;
      repo.parseFail = true;
      await _press(tester, l.actionSave);
      expect(_t(l.saveUnconfirmed), findsOneWidget);
      expect(_t(l.budgetSaveFailed), findsNothing);
      expect(findTextContaining('응답 원문'), findsNothing);
      expect(find.byKey(const ValueKey('p-bottom-sheet-root')), findsOneWidget);
      expect(repo.lists, greaterThan(before), reason: '성공 때와 같은 목록을 비운다');
    },
  );

  testWidgets('100억을 넘겨 치면 막고 칸 아래에 알린다 — 다음 유효한 입력에서 사라진다', (tester) async {
    await _open(tester, overallNew: true);
    await tester.enterText(_inputs().first, '10000000000');
    await tester.pump();
    expect(_amount(tester), '10,000,000,000');
    expect(_t(l.amountTooLarge), findsNothing, reason: '정확히 100억은 받는다');

    await tester.enterText(_inputs().first, '100000000000');
    await tester.pump();
    expect(_amount(tester), '10,000,000,000', reason: '넘는 글자는 받지 않는다');
    expect(_t(l.amountTooLarge), findsOneWidget);
    expect(_t('금액은 100억원까지 입력할 수 있어요.'), findsOneWidget);

    await tester.enterText(_inputs().first, '1000000000');
    await tester.pump();
    expect(_amount(tester), '1,000,000,000');
    expect(_t(l.amountTooLarge), findsNothing);
  });

  testWidgets('3-c 빈 칸에 넘는 값을 붙이고 저장을 누르면 필수 오류가 이긴다', (tester) async {
    final repo = await _open(tester, overallNew: true);
    await tester.enterText(_inputs().first, '100000000000');
    await tester.pump();
    expect(_t(l.amountTooLarge), findsOneWidget);
    expect(_amount(tester), '', reason: '빈 채로 막혔다');

    await _press(tester, l.budgetSubmitAdd);
    expect(_t(l.budgetFormErrTotal), findsOneWidget);
    expect(_t(l.amountTooLarge), findsNothing);
    expect(repo.calls, isEmpty);
  });

  testWidgets('3-b 막힌 뒤 제안 칩이 값을 넣으면 상한 오류는 사라진다', (tester) async {
    await _open(tester, overallNew: true);
    await tester.enterText(_inputs().first, '100000000000');
    await tester.pump();
    expect(_t(l.amountTooLarge), findsOneWidget);
    await tester.tap(_t('150만원'));
    await tester.pumpAndSettle();
    expect(_amount(tester), '1,500,000');
    expect(_t(l.amountTooLarge), findsNothing);
  });

  testWidgets('바뀐 채 닫으면 확인창 · 안 바뀌면 묻지 않는다', (tester) async {
    await _open(tester, overallNew: true);
    await tester.tap(find.byKey(const ValueKey('p-bottom-sheet-close')));
    await tester.pumpAndSettle();
    expect(_t(l.sheetLeaveTitle), findsNothing);

    await _open(tester, overallNew: true);
    await tester.enterText(_inputs().first, '5');
    await tester.tap(find.byKey(const ValueKey('p-bottom-sheet-close')));
    await tester.pumpAndSettle();
    expect(_t(l.sheetLeaveTitle), findsOneWidget);
  });
}

const _longName = '카페·간식·디저트 모임 지출 항목';
