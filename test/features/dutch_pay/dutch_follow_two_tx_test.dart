// 거래 A 의 물음이 떠 있는 채 거래 B 의 저장이 끝날 때 — A 의 물음은 답할 때까지 남고, B 의 폼만 닫히고, B 의 물음은 그 뒤에 뜬다.
// QA iOS: A 의 물음이 저절로 닫혀 거래 3,000 · 더치 30,000 이 남고 B 의 폼은 그대로 남았다. 폼을 닫는 일이 맨 위 창(A 의 물음)을
// 닫았기 때문이다(시트는 자기 창만 닫는다). 진짜 폼 · 진짜 저장소를 가짜 서버에 잇는다.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/data/dutch_pay_repository.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_detail_dialog.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

const _category = ExpenseCategory(
  rowId: 11,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 0,
);

Expense _tx(int id, int amount) => Expense(
  rowId: id,
  categoryRowId: 11,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  amount: amount,
  merchant: id == 50 ? '한우마을' : '버스',
  paymentMethod: 'CASH',
  expenseDate: '2026-09-10T10:00:00',
);

/// 거래 A(50) · B(51)와 그 거래로 만든 더치페이 하나씩
class _Server implements HttpClientAdapter {
  final tx = {50: 30000, 51: 20000};
  final dutch = {50: 30000, 51: 20000};
  bool listFails = false;
  Duration saveTakes = Duration.zero;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (options.method == 'PUT' && path.startsWith('/expense/')) {
      final id = int.parse(path.split('/').last);
      final amount = ((options.data as Map)['amount'] as num).toInt();
      await Future<void>.delayed(saveTakes);
      tx[id] = amount;
      return _ok(_tx(id, amount).toJson());
    }
    if (options.method == 'PATCH' && path == '/dutch-pays/total') {
      final body = options.data as Map;
      dutch[body['sourceExpenseRowId'] as int] = body['totalAmount'] as int;
      return _ok({'dutchPays': <Object>[]});
    }
    if (path == '/dutch-pays') {
      if (listFails) return _json(500, {'success': false});
      return _ok({
        'dutchPays': [
          for (final MapEntry(key: id, value: total) in dutch.entries)
            {
              'rowId': id - 49,
              'sourceExpenseRowId': id,
              'title': id == 50 ? 'A 회식' : 'B 택시',
              'totalAmount': total,
              'isSettled': false,
              'participants': <Object>[],
            },
        ],
      });
    }
    return _json(404, {'success': false});
  }

  ResponseBody _ok(Object data) =>
      _json(200, {'success': true, 'code': 'OK', 'message': '', 'data': data});

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _App {
  _App(this.t, this.server);
  final WidgetTester t;
  final _Server server;
  late BuildContext page;

  Future<void> pass(int ms) async {
    for (var i = 0; i < ms; i += 100) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// 폼에서 금액을 고쳐 [저장] 을 누른다
  Future<void> edit(int id, int to, {bool detail = false}) async {
    final before = _tx(id, server.tx[id]!);
    if (detail) {
      unawaited(showTxDetailDialog(page, before));
      await pass(800);
      t
          .widget<PButton>(
            find.byWidgetPredicate((w) => w is PButton && w.label == '수정'),
          )
          .onPressed!();
    } else {
      showAddTxSheet(page, edit: before);
    }
    await pass(800);
    await t.tap(findText('금액').last);
    await pass(600);
    await t.enterText(find.byType(EditableText).first, '$to');
    await pass(100);
    await t.tap(findText('완료').last);
    await pass(600);
    await t.tap(findText('저장').last);
    await pass(300);
  }

  /// A 의 실패 안내가 뜬 채 B 를 저장하고, 저장 중에 A 의 [다시 시도] 를 눌러 A 의 물음을 띄운다
  Future<void> askAWhileSavingB({bool detail = false}) async {
    server.listFails = true;
    await edit(50, 3000);
    await pass(500);
    expect(findText('더치페이를 불러오지 못했어요.'), findsOneWidget);
    server
      ..listFails = false
      ..saveTakes = const Duration(seconds: 7);
    await edit(51, 700, detail: detail);
    await t.tap(find.byKey(const ValueKey('snackbar-action')));
    await pass(1000);
    expect(server.tx[51], 20000, reason: '전제 — B 의 저장이 도는 중이다');
    expect(asked('A 회식'), findsOneWidget);
  }

  Finder asked(String name) => findTextContaining('"$name" 더치페이 총액이');

  void expectAmounts({required int dutchA, required int dutchB}) {
    expect(server.tx, {50: 3000, 51: 700});
    expect(server.dutch, {50: dutchA, 51: dutchB});
  }
}

Future<_App> _open(WidgetTester t) async {
  t.view.physicalSize = const Size(1500, 2600);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
  final server = _Server();
  final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
    ..httpClientAdapter = server;
  final app = _App(t, server);
  await t.pumpWidget(
    ProviderScope(
      retry: appProviderRetry,
      overrides: [
        expenseRepositoryProvider.overrideWith(
          (ref) async => ExpenseRepository(dio),
        ),
        dutchPayRepositoryProvider.overrideWith(
          (ref) async => DutchPayRepository(dio),
        ),
        assetsProvider.overrideWith((ref) async => const []),
        categoriesProvider.overrideWith((ref) async => const [_category]),
        presetListProvider.overrideWith((ref) async => const []),
        expenseSplitsProvider.overrideWith((ref, id) async => const []),
        merchantMonthExpensesProvider.overrideWith(
          (ref, key) async => const [],
        ),
        monthExpensesProvider.overrideWith((ref, key) async => const []),
        recurringListProvider.overrideWith((ref) async => const []),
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
            builder: (context) {
              app.page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return app;
}

void main() {
  testWidgets(
    'A 의 물음이 떠 있는 채 B 의 저장이 끝나면 — B 의 폼만 닫히고 A 의 물음은 답할 때까지 남는다(QA iOS)',
    (t) async {
      final app = await _open(t);
      await app.askAWhileSavingB();
      await app.pass(8000);
      expect(app.server.tx[51], 700, reason: '전제 — B 의 저장이 끝났다');
      expect(app.asked('A 회식'), findsOneWidget);
      expect(app.asked('B 택시'), findsNothing);
      expect(findText('거래 수정'), findsNothing);
      expect(pBottomSheetOpenCount.value, 0);

      await t.tap(findText('바꾸기').last);
      await app.pass(1500);
      expect(app.asked('A 회식'), findsNothing);
      expect(app.asked('B 택시'), findsOneWidget);
      await t.tap(findText('바꾸기').last);
      await app.pass(1500);
      expect(findText('더치페이도 바꿀까요?'), findsNothing);
      app.expectAmounts(dutchA: 3000, dutchB: 700);
    },
  );

  testWidgets('상세에서 연 B 도 같다 — 저장이 끝나면 상세로 돌아가고 A 의 물음은 남는다', (t) async {
    final app = await _open(t);
    await app.askAWhileSavingB(detail: true);
    await app.pass(8000);
    expect(app.server.tx[51], 700, reason: '전제 — B 의 저장이 끝났다');
    expect(app.asked('A 회식'), findsOneWidget);
    expect(app.asked('B 택시'), findsNothing);
    expect(findText('거래 수정'), findsNothing);
    expect(pBottomSheetOpenCount.value, 1);

    await t.tap(findText('바꾸기').last);
    await app.pass(1500);
    expect(app.asked('B 택시'), findsOneWidget);
    await t.tap(findText('바꾸기').last);
    await app.pass(1500);
    expect(pBottomSheetOpenCount.value, 1);
    app.expectAmounts(dutchA: 3000, dutchB: 700);
  });

  testWidgets('바깥을 눌러서는 물음이 닫히지 않고, 뒤로 가기는 그 물음의 [그대로 두기] 다 — B 의 물음은 이어서 뜬다', (
    t,
  ) async {
    final app = await _open(t);
    await app.askAWhileSavingB();
    await t.tapAt(const Offset(5, 5));
    await app.pass(500);
    expect(app.asked('A 회식'), findsOneWidget);
    await t.binding.handlePopRoute();
    await app.pass(500);
    expect(app.asked('A 회식'), findsNothing);
    expect(findText('거래 수정'), findsOneWidget, reason: '물음만 닫힌다');
    await app.pass(8000);
    expect(app.asked('B 택시'), findsOneWidget);
    expect(pBottomSheetOpenCount.value, 0);
    await t.tap(findText('바꾸기').last);
    await app.pass(1500);
    app.expectAmounts(dutchA: 30000, dutchB: 700);
  });
}
