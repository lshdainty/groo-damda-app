// 거래 · 이체를 지운 뒤에 남은 실패 띠의 [다시 시도] — 없는 거래로 요청을 또 보내지 않는다.
//
// 지우기가 한 번 실패하면 "거래를 삭제하지 못했어요." + [다시 시도] 가 6초 떠 있다. 그 사이 상세의 [삭제] 로 다시 지워 성공하고
// 남은 [다시 시도] 를 누르면 지운 거래를 또 지우려다 서버가 404 를 주고, 지워졌는데도 "삭제하지 못했어요." 가 다시 떴다.
// 환불 취소 · 분할 풀기의 [다시 시도] 도 같았다.
//
// 저장소는 진짜고 서버만 가짜다 — 지운 것은 404(서버가 지운 거래를 찾지 않는다).
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/transfer_detail_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_detail_dialog.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/expense_split/data/expense_split_repository.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

Expense _tx(int id, {String? refundedAt}) => Expense(
  rowId: id,
  categoryRowId: 5,
  assetRowId: 3,
  expenseType: 'EXPENSE',
  amount: 12000,
  merchant: '점심',
  expenseDate: '2026-10-28T00:00:00',
  refundedAt: refundedAt,
);

class _Server implements HttpClientAdapter {
  /// 이 요청은 500 으로 실패한다("DELETE /expense/1")
  final failing = <String>{};
  final writes = <String>[];
  final _gone = <String>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final key = '${options.method} $path';
    var status = 200;
    Object? data = <String, Object>{};
    if (options.method == 'DELETE') {
      writes.add(key);
      if (failing.contains(key)) {
        status = 500;
      } else if (_gone.any((g) => path == g || path.startsWith('$g/'))) {
        status = 404;
      } else if (path.split('/').length == 3) {
        _gone.add(path);
      }
    } else if (path.endsWith('/splits')) {
      data = {
        'splits': [
          for (final i in [1, 2])
            {
              'rowId': i,
              'expenseRowId': 3,
              'categoryRowId': 5,
              'categoryName': '식비',
              'amount': 6000,
            },
        ],
      };
    } else if (path == '/expenses') {
      data = {'expenses': <Object>[]};
    }
    return ResponseBody.fromString(
      jsonEncode(
        status == 200
            ? {'success': true, 'data': data}
            : {'success': false, 'code': 'E$status', 'message': '서버 원문'},
      ),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<_Server> _open(
  WidgetTester tester,
  void Function(BuildContext) open,
) async {
  tester.view.physicalSize = const Size(390 * 3, 2600);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final server = _Server();
  final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid'))
    ..httpClientAdapter = server;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        expenseRepositoryProvider.overrideWith(
          (ref) async => ExpenseRepository(dio),
        ),
        assetRepositoryProvider.overrideWith(
          (ref) async => AssetRepository(dio),
        ),
        expenseSplitRepositoryProvider.overrideWith(
          (ref) async => ExpenseSplitRepository(dio),
        ),
        assetsProvider.overrideWith(
          (ref) async => const [
            Asset(
              rowId: 3,
              assetName: '생활비 통장',
              assetType: 'BANK_ACCOUNT',
              balance: 1000000,
            ),
          ],
        ),
        categoriesProvider.overrideWith(
          (ref) async => const [
            ExpenseCategory(
              rowId: 5,
              categoryName: '식비',
              expenseType: 'EXPENSE',
              sortOrder: 0,
            ),
          ],
        ),
        merchantMonthExpensesProvider.overrideWith(
          (ref, key) async => const [],
        ),
        recurringListProvider.overrideWith((ref) async => const []),
        dutchPayListProvider.overrideWith((ref) async => const []),
        hideCardProvider.overrideWith((ref, card) => false),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => open(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  return server;
}

Future<void> _confirmDelete(WidgetTester tester) async {
  await tester.tap(findWidgetWithText(PButton, '삭제').last);
  await tester.pumpAndSettle();
  await tester.tap(findText('삭제').last);
  await tester.pumpAndSettle();
}

/// 남은 [다시 시도] 를 누른다 — 요청이 더 나가지 않고 실패 띠도 다시 뜨지 않는다.
Future<void> _retryQuiet(WidgetTester tester, _Server server) async {
  expect(findText('다시 시도'), findsOneWidget, reason: '전제 — 띠가 남아 있다');
  final before = [...server.writes];
  await tester.tap(findText('다시 시도'));
  await tester.pumpAndSettle();
  expect(server.writes, before);
  expect(find.textContaining('못했어요'), findsNothing);
  expect(findText('다시 시도'), findsNothing);
}

void main() {
  testWidgets('거래 — 지우기 실패 → 다시 [삭제] 로 성공 → 남은 [다시 시도]', (tester) async {
    final server = await _open(tester, (c) => showTxDetailDialog(c, _tx(101)));
    server.failing.add('DELETE /expense/101');
    await _confirmDelete(tester);
    expect(findText('거래를 삭제하지 못했어요.'), findsOneWidget);
    server.failing.clear();
    await _confirmDelete(tester);
    expect(server.writes, ['DELETE /expense/101', 'DELETE /expense/101']);
    await _retryQuiet(tester, server);
  });

  testWidgets('이체 — 지우기 실패 → 다시 [삭제] 로 성공 → 남은 [다시 시도]', (tester) async {
    const t = AssetTransfer(
      rowId: 102,
      fromAssetRowId: 3,
      toAssetRowId: 4,
      amount: 5000,
      transferDate: '2026-10-28T10:00:00',
    );
    final server = await _open(tester, (c) => showTransferDetailSheet(c, t));
    server.failing.add('DELETE /asset-transfer/102');
    await _confirmDelete(tester);
    expect(findText('이체를 삭제하지 못했어요.'), findsOneWidget);
    server.failing.clear();
    await _confirmDelete(tester);
    expect(server.writes, hasLength(2), reason: '전제 — 두 번째에 지웠다');
    await _retryQuiet(tester, server);
  });

  testWidgets('환불 취소 실패 → 거래를 지움 → 남은 [다시 시도]', (tester) async {
    final server = await _open(
      tester,
      (c) => showTxDetailDialog(c, _tx(103, refundedAt: '2026-10-29T12:00:00')),
    );
    server.failing.add('DELETE /expense/103/refund');
    await tester.tap(findText('환불 취소').last);
    await tester.pumpAndSettle();
    await tester.tap(findText('환불 취소').last);
    await tester.pumpAndSettle();
    expect(findText('환불을 취소하지 못했어요.'), findsOneWidget);
    server.failing.clear();
    await _confirmDelete(tester);
    await _retryQuiet(tester, server);
  });

  testWidgets('분할 풀기 실패 → 상세로 돌아와 거래를 지움 → 남은 [다시 시도]', (tester) async {
    final server = await _open(tester, (c) => showTxDetailDialog(c, _tx(104)));
    server.failing.add('DELETE /expense/104/splits');
    await tester.tap(findText('내역 분할').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('내역 분할 풀기'));
    await tester.tap(findText('내역 분할 풀기'));
    await tester.pumpAndSettle();
    await tester.tap(findText('풀기').last);
    await tester.pumpAndSettle();
    expect(findText('내역 분할을 풀지 못했어요.'), findsOneWidget);
    server.failing.clear();
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == '뒤로',
          )
          .first,
    );
    await tester.pumpAndSettle();
    await _confirmDelete(tester);
    await _retryQuiet(tester, server);
  });
}
