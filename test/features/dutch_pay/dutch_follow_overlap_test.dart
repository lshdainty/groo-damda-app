// 저장 · [다시 시도] · 바꾸기가 겹칠 때 — 물음이 뜨는 대로 모두 [바꾸기] 하면 **서버에 남는 거래 금액과 더치페이 총액이 늘 같다**.
// QA iOS: 30,000 → 3,000 저장(목록 실패) → 300 저장이 도는 중 [다시 시도] → 옛 3,000 으로 묻고 그 위에 300 확인창이 겹쳤고,
// 둘 다 바꾸면 거래 300 · 더치 3,000 이 남았다. 한 금액 저장에는 한 번만, 도는 쓰기가 끝난 뒤의 금액으로 묻는다.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/data/dutch_pay_repository.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_follow.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

/// 거래 하나와 그 거래로 만든 더치페이 하나를 가진 가짜 서버 — 요청은 저장소의 실제 길(dio)로 온다
class _Server {
  int expense = 30000;
  int dutch = 30000;

  /// 다른 거래(51)로 만든 더치페이 총액
  int? otherDutch;

  /// 다음 목록 요청들의 실패 — 비면 성공
  final listFails = <bool>[];

  /// 다음 저장이 걸리는 시간 · 결과
  Duration saveTakes = Duration.zero;
  Duration listTakes = Duration.zero;
  Duration changeTakes = Duration.zero;
  bool saveFails = false;

  /// 서버는 저장했는데 응답이 오지 않는다
  bool saveUnanswered = false;
  bool changeFails = false;
  int lists = 0;
  int changes = 0;

  late final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
    ..interceptors.add(InterceptorsWrapper(onRequest: _answer));

  Future<void> _answer(
    RequestOptions o,
    RequestInterceptorHandler handler,
  ) async {
    void ok(Object? data) => handler.resolve(
      Response<Map<String, dynamic>>(
        requestOptions: o,
        statusCode: 200,
        data: {'success': true, 'code': 'OK', 'message': '', 'data': data},
      ),
    );
    void fail() => handler.reject(
      DioException(
        requestOptions: o,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: o,
          statusCode: 500,
          data: {'success': false, 'code': 'X', 'message': 'x'},
        ),
      ),
    );
    if (o.method == 'PUT') {
      final fails = saveFails;
      final unanswered = saveUnanswered;
      final amount = (o.data as Map)['amount'] as int;
      await Future<void>.delayed(saveTakes);
      if (fails) return fail();
      expense = amount;
      if (unanswered) {
        return handler.reject(
          DioException(
            requestOptions: o,
            type: DioExceptionType.receiveTimeout,
          ),
        );
      }
      return ok({
        'rowId': 50,
        'categoryRowId': 1,
        'expenseType': 'EXPENSE',
        'amount': amount,
      });
    }
    if (o.method == 'GET') {
      lists++;
      final fails = listFails.isNotEmpty && listFails.removeAt(0);
      final total = dutch;
      await Future<void>.delayed(listTakes);
      if (fails) return fail();
      return ok({
        'dutchPays': [
          _dutch(total),
          if (otherDutch case final other?)
            {..._dutch(other), 'rowId': 2, 'sourceExpenseRowId': 51},
        ],
      });
    }
    // 총액 바꾸기
    changes++;
    final fails = changeFails;
    final total = (o.data as Map)['totalAmount'] as int;
    await Future<void>.delayed(changeTakes);
    if (fails) return fail();
    if ((o.data as Map)['sourceExpenseRowId'] == 51) {
      otherDutch = total;
    } else {
      dutch = total;
    }
    ok({
      'dutchPays': [_dutch(total)],
    });
  }

  Map<String, Object?> _dutch(int total) => {
    'rowId': 1,
    'sourceExpenseRowId': 50,
    'title': '금요일 저녁 회식',
    'totalAmount': total,
    'isSettled': false,
    'participants': <Object>[],
  };
}

Expense _tx(int amount) => Expense(
  rowId: 50,
  categoryRowId: 1,
  expenseType: 'EXPENSE',
  amount: amount,
  paymentMethod: 'CASH',
  expenseDate: '2026-12-19T19:30:00',
);

class _App {
  _App(this.tester, this.server);
  final WidgetTester tester;
  final _Server server;
  late final ExpenseRepository repo = ExpenseRepository(server.dio);
  late BuildContext host;
  late ProviderContainer container;
  int shown = 30000;

  Future<void> mount() async {
    container = ProviderContainer(
      retry: appProviderRetry,
      overrides: [
        dutchPayRepositoryProvider.overrideWith(
          (ref) async => DutchPayRepository(server.dio),
        ),
        hideCardProvider.overrideWith((ref, card) => false),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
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
                host = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 이 거래의 마지막 쓰기를 처음 금액으로(앞 시험이 남긴 기록을 덮는다)
    await tester.runAsync(() => _put(30000));
    server.lists = 0;
  }

  Future<Expense> _put(int amount) => repo.update(
    id: 50,
    categoryRowId: 1,
    expenseType: 'EXPENSE',
    amount: amount,
    expenseDate: '2026-12-19T19:30:00',
    silent: true,
  );

  /// 거래 수정 시트의 저장과 같은 이음 — 저장 · 목록 앞당기기 · 묻기
  void save(int amount) {
    final before = _tx(shown);
    unawaited(() async {
      final Expense saved;
      try {
        saved = await _put(amount);
      } on ApiException {
        return;
      }
      shown = saved.amount;
      final started = startDutchFollowList(
        container,
        before: before,
        after: saved,
      );
      await askDutchFollow(
        host,
        container,
        before: before,
        after: saved,
        started: started,
      );
    }());
  }

  Future<void> pass(int ms) async {
    for (var i = 0; i < ms; i += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder get dialogs => findText('더치페이도 바꿀까요?');

  Future<void> retry() async {
    await tester.tap(find.byKey(const ValueKey('snackbar-action')));
    await pass(500);
  }

  /// 뜬 물음을 모두 [바꾸기] — 한 번에 하나만 떠 있어야 한다. 물은 글을 돌려준다
  Future<List<String>> acceptAll({int ms = 15000}) async {
    final asked = <String>[];
    for (var i = 0; i < ms; i += 500) {
      await pass(500);
      final n = dialogs.evaluate().length;
      if (n == 0) continue;
      expect(n, 1, reason: '확인창이 겹쳤다');
      asked.add(
        RegExp(r'([\d,]+)원으로')
            .firstMatch(
              plainOf(
                tester
                    .widgetList<Text>(find.byType(Text))
                    .map(
                      (t) => plainOf(t.data ?? t.textSpan?.toPlainText() ?? ''),
                    )
                    .firstWhere((t) => t.contains('원으로')),
              ),
            )!
            .group(1)!,
      );
      await tester.tap(findText('바꾸기').last);
      await closed(asked.last);
    }
    return asked;
  }

  /// [amount] 를 물은 확인창이 요청을 마치고 닫힐 때까지 — 닫히는 움직임(0.3초) 밖에서는 다른 물음과 겹치지 않는다
  Future<void> closed(String amount) async {
    var both = 0;
    for (var i = 0; i < 15000; i += 100) {
      if (findTextContaining('$amount원으로').evaluate().isEmpty) return;
      both = dialogs.evaluate().length > 1 ? both + 1 : 0;
      expect(both, lessThan(4), reason: '확인창이 겹쳤다');
      await pass(100);
    }
    fail('$amount원 확인창이 닫히지 않는다');
  }

  void expectSame(int amount) {
    expect(server.expense, amount);
    expect(server.dutch, server.expense, reason: '거래 금액과 더치페이 총액이 어긋났다');
  }
}

void main() {
  Future<_App> open(WidgetTester tester) async {
    final app = _App(tester, _Server());
    await app.mount();
    return app;
  }

  /// 3,000 저장 뒤 목록 실패 안내가 떠 있다
  Future<_App> openFailed(WidgetTester tester) async {
    final app = await open(tester);
    app.server.listFails.add(true);
    app.save(3000);
    await app.pass(500);
    expect(findText('더치페이를 불러오지 못했어요.'), findsOneWidget);
    return app;
  }

  testWidgets('저장이 도는 중의 [다시 시도]는 끝난 뒤 새 금액으로 한 번만 묻는다(QA iOS)', (
    tester,
  ) async {
    final app = await openFailed(tester);
    app.server.saveTakes = const Duration(seconds: 6);
    app.save(300);
    await app.pass(500);
    await app.retry();
    await app.pass(3000);
    expect(app.dialogs, findsNothing);
    expect(await app.acceptAll(), ['300']);
    app.expectSame(300);
  });

  testWidgets('도는 저장이 실패로 끝나면 [다시 시도]는 저장돼 있는 금액으로 한 번 묻는다', (tester) async {
    final app = await openFailed(tester);
    app.server
      ..saveTakes = const Duration(seconds: 6)
      ..saveFails = true;
    app.save(300);
    await app.pass(500);
    await app.retry();
    await app.pass(3000);
    expect(app.dialogs, findsNothing);
    expect(await app.acceptAll(), ['3,000']);
    app.expectSame(3000);
  });

  testWidgets('도는 저장이 금액을 그대로 두면 [다시 시도]가 묻는다', (tester) async {
    final app = await openFailed(tester);
    app.server.saveTakes = const Duration(seconds: 6);
    app.save(3000);
    await app.pass(500);
    await app.retry();
    expect(await app.acceptAll(), ['3,000']);
    app.expectSame(3000);
  });

  testWidgets('도는 저장의 응답을 못 받으면 옛 금액으로 묻지 않는다 — 서버 금액을 모른다', (tester) async {
    final app = await openFailed(tester);
    app.server
      ..saveTakes = const Duration(seconds: 6)
      ..saveUnanswered = true;
    app.save(300);
    await app.pass(500);
    await app.retry();
    expect(await app.acceptAll(), isEmpty);
    expect(app.server.changes, 0);
  });

  testWidgets('저장 중 [다시 시도]를 두 번 눌러도(두 안내) 한 번만 묻는다', (tester) async {
    final app = await openFailed(tester);
    app.server.saveTakes = const Duration(seconds: 6);
    app.save(300);
    await app.pass(500);
    final retry = find.byKey(const ValueKey('snackbar-action'));
    await tester.tap(retry);
    await tester.tap(retry, warnIfMissed: false);
    await app.pass(500);
    expect(await app.acceptAll(), ['300']);
    app.expectSame(300);
  });

  testWidgets('첫 물음의 목록이 늦는 사이 또 저장하면 옛 금액으로는 묻지 않는다', (tester) async {
    final app = await open(tester);
    app.server.listTakes = const Duration(seconds: 4);
    app.save(3000);
    await app.pass(1000);
    app.server
      ..saveTakes = const Duration(seconds: 6)
      ..listTakes = Duration.zero;
    app.save(300);
    await app.pass(4500);
    expect(app.dialogs, findsNothing);
    expect(await app.acceptAll(), ['300']);
    app.expectSame(300);
  });

  testWidgets('첫 물음의 목록이 늦게 실패해도 그 사이 또 저장했으면 옛 저장의 안내는 띄우지 않는다', (
    tester,
  ) async {
    final app = await open(tester);
    app.server
      ..listTakes = const Duration(seconds: 4)
      ..listFails.add(true);
    app.save(3000);
    await app.pass(1000);
    app.server.listTakes = Duration.zero;
    app.save(300);
    expect(await app.acceptAll(), ['300']);
    expect(findTextContaining('못했어요'), findsNothing);
    app.expectSame(300);
  });

  testWidgets('확인창이 떠 있는 채 다른 저장이 끝나면 [바꾸기]는 옛 금액을 보내지 않는다', (tester) async {
    final app = await open(tester);
    app.save(3000);
    await app.pass(500);
    expect(app.dialogs, findsOneWidget);
    app.server.saveTakes = const Duration(seconds: 2);
    app.save(300);
    await app.pass(200);
    // 저장이 도는 중에 누른다 — 끝난 뒤 정한다
    await tester.tap(findText('바꾸기').last);
    await app.closed('3,000');
    expect(app.server.changes, 0);
    expect(await app.acceptAll(), ['300']);
    app.expectSame(300);
  });

  testWidgets('바꾸기가 실패한 안내의 [다시 시도]는 그 사이 금액을 또 고쳤으면 옛 금액을 보내지 않는다', (
    tester,
  ) async {
    final app = await open(tester);
    app.server.changeFails = true;
    app.save(3000);
    await app.pass(500);
    await tester.tap(findText('바꾸기').last);
    await app.pass(500);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
    app.server
      ..changeFails = false
      ..saveTakes = const Duration(seconds: 2);
    app.save(300);
    await app.pass(200);
    await app.retry();
    expect(await app.acceptAll(), ['300']);
    app.expectSame(300);
  });

  testWidgets('바꾸기 [다시 시도]가 도는 중 금액을 되돌려도 더치페이가 옛 금액으로 남지 않는다', (tester) async {
    final app = await open(tester);
    app.server.changeFails = true;
    app.save(3000);
    await app.pass(500);
    await tester.tap(findText('바꾸기').last);
    await app.pass(500);
    app.server
      ..changeFails = false
      ..changeTakes = const Duration(seconds: 3);
    await app.retry();
    app.save(30000);
    expect(await app.acceptAll(), ['30,000']);
    app.expectSame(30000);
  });

  testWidgets('한 저장에 이미 물었으면(그대로 두기) 늦은 [다시 시도]가 또 묻지 않는다', (tester) async {
    final app = await openFailed(tester);
    app.save(300);
    await app.pass(500);
    expect(app.dialogs, findsOneWidget);
    await tester.tap(findText('그대로 두기'));
    await app.pass(500);
    final retry = find.byKey(const ValueKey('snackbar-action'));
    if (retry.evaluate().isNotEmpty) await app.retry();
    expect(await app.acceptAll(), isEmpty);
    expect(app.server.changes, 0);
  });

  testWidgets('다른 거래의 물음은 떠 있는 확인창이 닫힌 뒤에 뜬다 — 겹치지 않는다', (tester) async {
    final app = await open(tester);
    app.save(3000);
    await app.pass(500);
    expect(app.dialogs, findsOneWidget);
    final other = _tx(700).copyWith(rowId: 51);
    app.server.otherDutch = 900;
    unawaited(
      askDutchFollow(
        app.host,
        app.container,
        before: other.copyWith(amount: 900),
        after: other,
      ),
    );
    expect(await app.acceptAll(), ['3,000', '700']);
    app.expectSame(3000);
    expect(app.server.otherDutch, 700);
  });
}
