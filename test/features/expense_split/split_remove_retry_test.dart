// 내역 분할 풀기의 [다시 시도] 는 처음 누를 때 보이던 분할만 푼다 — 실패한 뒤 새로 저장한 분할은 남긴다.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/expense_split/data/expense_split_repository.dart';
import 'package:groo_damda_app/features/expense_split/domain/expense_split.dart';
import 'package:groo_damda_app/features/expense_split/presentation/split_step.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/step_probe.dart';

import '../../support/plain_text.dart';

const _expense = Expense(
  rowId: 77,
  categoryRowId: 11,
  categoryName: '가구',
  expenseType: 'EXPENSE',
  amount: 120000,
  merchant: '이케아',
  expenseDate: '2026-12-10T12:00:00',
);

ExpenseSplit _split(int id, int amount, {String? label, int order = 0}) =>
    ExpenseSplit(
      rowId: id,
      expenseRowId: 77,
      categoryRowId: 11,
      amount: amount,
      label: label,
      sortOrder: order,
    );

class _Repo extends ExpenseSplitRepository {
  _Repo() : super(Dio());

  List<ExpenseSplit> server = [
    _split(1, 70000, label: '커튼'),
    _split(2, 50000, order: 1),
  ];
  bool failDelete = true;

  /// 분할 읽기가 던질 오류 코드.
  String? listError;
  int deletes = 0;

  @override
  Future<List<ExpenseSplit>> list(int expenseId) async {
    if (listError != null) {
      throw ApiException(code: listError!, message: 'boom');
    }
    return server;
  }

  @override
  Future<void> deleteAll(int expenseId, {bool silent = false}) async {
    deletes++;
    if (failDelete) throw ApiException(code: 'X', message: 'boom');
    server = const [];
  }
}

/// 분할 풀기를 확정해 실패한 상태까지.
Future<List<int>> _failOnce(WidgetTester tester, _Repo repo) async {
  tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final finished = <int>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith(
          (ref) async => const [
            ExpenseCategory(
              rowId: 11,
              categoryName: '가구',
              expenseType: 'EXPENSE',
            ),
          ],
        ),
        expenseSplitRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) =>
            PSnackbarHost(closeLabel: '닫기', child: child!),
        home: Scaffold(
          body: SplitStepFlow(
            expense: _expense,
            probe: StepProbe(),
            onBack: () {},
            onFinished: () => finished.add(1),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('내역 분할 풀기'));
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .descendant(
          of: find.byType(PAlertDialogView),
          matching: find.byType(GestureDetector),
        )
        .last,
  );
  await tester.pumpAndSettle();
  expect(repo.deletes, 1);
  expect(findText('다시 시도'), findsOneWidget);
  repo.failDelete = false;
  return finished;
}

Future<void> _retry(WidgetTester tester) async {
  await tester.tap(findText('다시 시도'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('그대로면 푼다', (tester) async {
    final repo = _Repo();
    final finished = await _failOnce(tester, repo);
    await _retry(tester);
    expect(repo.server, isEmpty);
    expect(finished, [1]);
  });

  testWidgets('실패한 뒤 새로 저장한 분할은 풀지 않는다', (tester) async {
    final repo = _Repo();
    final finished = await _failOnce(tester, repo);
    final newer = [_split(3, 60000), _split(4, 60000, order: 1)];
    repo.server = newer;
    await _retry(tester);
    expect(repo.server, newer);
    expect(repo.deletes, 1);
    expect(finished, isEmpty, reason: '풀린 것이 아니라 상세로 돌려보내지 않는다');
    expect(findText('다시 시도'), findsNothing);
  });

  testWidgets('같은 항목의 금액만 고쳐 저장했어도 풀지 않는다', (tester) async {
    final repo = _Repo();
    await _failOnce(tester, repo);
    final newer = [_split(1, 80000, label: '커튼'), _split(2, 40000, order: 1)];
    repo.server = newer;
    await _retry(tester);
    expect(repo.server, newer);
  });

  testWidgets('새 분할을 저장하는 중이면 끝난 뒤에 견준다', (tester) async {
    final repo = _Repo();
    await _failOnce(tester, repo);
    final gate = Completer<void>();
    final newer = [_split(3, 60000), _split(4, 60000, order: 1)];
    final saving = repo.whileWriting(77, () async {
      await gate.future;
      repo.server = newer;
    });
    await tester.tap(findText('다시 시도'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(repo.deletes, 1);
    gate.complete();
    await saving;
    await tester.pumpAndSettle();
    expect(repo.server, newer);
    expect(repo.deletes, 1);
  });

  testWidgets('이미 풀렸으면 요청하지 않고 상세로 돌아간다', (tester) async {
    final repo = _Repo();
    final finished = await _failOnce(tester, repo);
    repo.server = const [];
    await _retry(tester);
    expect(finished, [1]);
    expect(repo.deletes, 1);
  });

  // 읽기의 응답을 못 받은 것도 실패다 — 풀기는 보낸 적이 없으니 "삭제됐는지 확인하지 못했어요" 가 아니다
  for (final error in ['X', kApiNoResponseCode, kApiParseErrorCode]) {
    testWidgets('지금 분할을 못 읽으면($error) 풀지 않고 실패 띠를 다시 띄운다', (tester) async {
      final repo = _Repo();
      await _failOnce(tester, repo);
      repo.listError = error;
      await _retry(tester);
      expect(repo.deletes, 1);
      expect(findText('다시 시도'), findsOneWidget);
    });
  }
}
