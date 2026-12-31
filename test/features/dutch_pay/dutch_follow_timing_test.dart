// 거래 저장 뒤 더치페이 안내가 뜨는 때 — 저장이 끝난 때부터 10초 안(연결 없음은 약 3초, 디자인시스템 판정, 웹과 같게).
// 상세에서 고치면 그 달 거래 목록을 다시 받은 다음 상세로 돌아가 묻는다. 더치페이 목록을 그 뒤에야 요청하면 저장부터 최대
// 19.9초가 걸렸다 — 저장 직후 요청하고 그 결과를 이어받는다. 요청 수 · 상세로 돌아가는 순서는 그대로다.
// 안내가 10초 안에 **보이게** 목록을 8초까지만 기다린다(그리는 시간 여유 2초). 요청은 10초까지 두어 늦은 답에도 묻는다.
// 실제 시트 · 실제 dio 층(10초 어댑터 · 다시 시도 인터셉터) · 가짜 시계로 잰다
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/interceptors/read_retry_interceptor.dart';
import 'package:groo_damda_app/core/network/patch.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/data/dutch_pay_repository.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_latest_write.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_detail_dialog.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/expense_split/data/expense_split_repository.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

const _category = ExpenseCategory(
  rowId: 11,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  sortOrder: 0,
  icon: 'utensils',
  color: '#2c70bf',
);

// 지어낸 값
const _tx = Expense(
  rowId: 78,
  categoryRowId: 11,
  categoryName: '식비',
  expenseType: 'EXPENSE',
  amount: 40000,
  merchant: '버스',
  paymentMethod: 'CASH',
  expenseDate: '2026-09-10T10:00:00',
);

enum _Net { hang, serverError, slowServerError, offline, ok, late, lateOnce }

/// 더치페이 목록을 답하는 가짜 서버 — 그 앞의 10초 어댑터 · 다시 시도 인터셉터는 실제 것이다
class _Server implements HttpClientAdapter {
  _Server(this.net, this.now);
  final _Net net;
  final DateTime Function() now;
  final requests = <DateTime>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(now());
    switch (net) {
      case _Net.hang:
        return Completer<ResponseBody>().future;
      case _Net.offline:
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'offline',
        );
      case _Net.lateOnce when requests.length > 1:
        return Completer<ResponseBody>().future;
      case _Net.late || _Net.lateOnce:
        await Future<void>.delayed(const Duration(milliseconds: 9500));
        return _dutchPays();
      case _Net.ok:
        return _dutchPays();
      case _Net.slowServerError:
        await Future<void>.delayed(const Duration(seconds: 2));
      case _Net.serverError:
    }
    return _json(500, {'success': false});
  }

  ResponseBody _dutchPays() => _json(200, {
    'success': true,
    'code': 'OK',
    'message': '',
    'data': {
      'dutchPays': [
        {
          'rowId': 1,
          'sourceExpenseRowId': 78,
          'title': '금요일 저녁 회식',
          'totalAmount': 40000,
          'isSettled': false,
          'participants': <Object>[],
        },
      ],
    },
  });

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      'content-type': ['application/json'],
    },
  );
}

class _ExpenseRepo extends ExpenseRepository {
  _ExpenseRepo(this.onSaved)
    : super(Dio(BaseOptions(baseUrl: 'https://example.invalid')));
  final void Function() onSaved;

  @override
  Future<Expense> update({
    required int id,
    required int categoryRowId,
    Patch<int> assetRowId = const Patch.keep(),
    required String expenseType,
    required int amount,
    required String expenseDate,
    Patch<String> description = const Patch.keep(),
    Patch<String> merchant = const Patch.keep(),
    Patch<String> paymentMethod = const Patch.keep(),
    Patch<int> installmentMonths = const Patch.keep(),
    Patch<double> originalAmount = const Patch.keep(),
    Patch<String> originalCurrency = const Patch.keep(),
    Patch<double> exchangeRate = const Patch.keep(),
    List<SplitInput>? splits,
    Patch<bool> isFixed = const Patch.keep(),
    bool silent = false,
  }) async {
    onSaved();
    // 실제 저장소처럼 마지막 저장을 남긴다 — 저장 하나에 한 번만 묻는다
    ExpenseLatestWrite.noteSaved(id, amount);
    return _tx.copyWith(amount: amount);
  }
}

/// 저장이 끝난 때부터 [shown] 이 보일 때까지, 그동안의 목록 요청 시각(ms)
typedef _Result = ({int? shownAt, List<int> requests, int monthReads});

/// 금액을 고쳐 저장한다. [fromDetail] 이면 상세의 [수정], 아니면 줄을 밀어 연 폼(뒤에 상세가 없다).
/// 그 달 거래 목록은 저장 뒤 [monthTakes] 가 걸린다.
Future<_Result> _editAmount(
  WidgetTester tester, {
  required _Net net,
  required bool fromDetail,
  required Duration monthTakes,
  required String shown,
  String? amount = '55000',
  Future<void> Function(int Function() ms)? then,
}) async {
  tester.view.physicalSize = const Size(1500, 2600);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  DateTime now() => tester.binding.clock.now();
  final server = _Server(net, now);
  final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
    ..httpClientAdapter = ReadDeadlineAdapter(server, now: now);
  dio.interceptors.insert(0, ReadRetryInterceptor(dio, now: now));
  DateTime? saved;
  var monthReads = 0;
  await tester.pumpWidget(
    ProviderScope(
      retry: appProviderRetry,
      overrides: [
        expenseRepositoryProvider.overrideWith(
          (ref) async => _ExpenseRepo(() => saved = now()),
        ),
        dutchPayRepositoryProvider.overrideWith(
          (ref) async => DutchPayRepository(dio),
        ),
        // 상세가 그리는 목록은 따로다 — 여기서는 저장 뒤의 받기만 센다
        dutchPayListProvider.overrideWith(
          (ref) async => throw StateError('아직 못 받았다'),
        ),
        assetsProvider.overrideWith((ref) async => const []),
        categoriesProvider.overrideWith((ref) async => const [_category]),
        presetListProvider.overrideWith((ref) async => const []),
        expenseSplitsProvider.overrideWith((ref, id) async => const []),
        merchantMonthExpensesProvider.overrideWith(
          (ref, key) async => const [],
        ),
        recurringListProvider.overrideWith((ref) async => const []),
        hideCardProvider.overrideWith((ref, card) => false),
        monthExpensesProvider.overrideWith((ref, key) async {
          if (saved != null) {
            monthReads++;
            await Future<void>.delayed(monthTakes);
          }
          return const [];
        }),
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
          // 가계부 화면처럼 그 달 거래 목록을 지켜본다
          body: Consumer(
            builder: (context, ref, _) {
              ref.watch(monthExpensesProvider((year: 2026, month: 9)));
              return TextButton(
                onPressed: () => fromDetail
                    ? showTxDetailDialog(context, _tx)
                    : showAddTxSheet(context, edit: _tx),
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
  if (fromDetail) {
    await tester.tap(findText('수정').last);
    await tester.pumpAndSettle();
  }
  if (amount != null) {
    await tester.tap(findText('금액').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, amount);
    await tester.pump();
    await tester.tap(findText('완료').last);
    await tester.pumpAndSettle();
  }
  expect(server.requests, isEmpty);
  await tester.tap(findText('저장').last);
  int? shownAt;
  for (var i = 0; i < 250; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (saved != null && findTextContaining(shown).evaluate().isNotEmpty) {
      shownAt = now().difference(saved!).inMilliseconds;
      break;
    }
  }
  await then?.call(() => now().difference(saved!).inMilliseconds);
  final requests = [
    for (final at in server.requests) at.difference(saved!).inMilliseconds,
  ];
  // 띠의 남은 타이머를 흘려보낸다
  await tester.pump(const Duration(seconds: 30));
  await tester.pumpAndSettle();
  return (shownAt: shownAt, requests: requests, monthReads: monthReads);
}

void main() {
  const failed = '더치페이를 불러오지 못했어요';
  const slowMonth = Duration(milliseconds: 9900);
  const ask = '더치페이도 바꿀까요?';
  // 안내를 띄우는 때 — 잰 지연(0.4~0.9 + 0.2~0.8초)을 더해도 10초 안이다
  const due = 8000;
  // 목록이 실패하는 네 가지 — 저장부터 안내까지(ms)와 요청 시각
  const cases = [
    (name: '응답 없음', net: _Net.hang, at: 8000, requests: [0]),
    (name: '서버 오류', net: _Net.serverError, at: 3000, requests: [0, 1000, 3000]),
    (
      name: '느린 서버 오류',
      net: _Net.slowServerError,
      at: 8000,
      requests: [0, 3000, 7000],
    ),
    (name: '연결 없음', net: _Net.offline, at: 3000, requests: [0, 1000, 3000]),
  ];
  const places = [
    (name: '줄을 밀어 연 폼', fromDetail: false, month: slowMonth),
    (name: '상세 — 다른 조회 바로 끝남', fromDetail: true, month: Duration.zero),
    (name: '상세 — 거래 목록 9.9초', fromDetail: true, month: slowMonth),
  ];
  for (final p in places) {
    for (final c in cases) {
      testWidgets('${p.name} · ${c.name} — 저장부터 10초 안에 안내하고 요청은 늘지 않는다', (
        tester,
      ) async {
        final r = await _editAmount(
          tester,
          net: c.net,
          fromDetail: p.fromDetail,
          monthTakes: p.month,
          shown: failed,
        );
        // 상세는 거래 목록을 다시 받은 다음 돌아가 묻는다 — 그 전에 띄우지 않되, 안내할 때가 되면 더 기다리지 않는다
        final back = !p.fromDetail
            ? 0
            : p.month.inMilliseconds < due
            ? p.month.inMilliseconds
            : due;
        final want = c.at > back ? c.at : back;
        printOnFailure('$r');
        expect(r.shownAt, isNotNull);
        expect(r.shownAt, inInclusiveRange(want, want + 100));
        expect(r.requests, c.requests);
        expect(r.monthReads, 1);
      });
    }
  }

  testWidgets('목록을 먼저 받았으면 상세로 돌아간 뒤 한 번 묻는다 — 또 받지 않는다', (tester) async {
    final r = await _editAmount(
      tester,
      net: _Net.ok,
      fromDetail: true,
      monthTakes: slowMonth,
      shown: '더치페이도 바꿀까요?',
    );
    expect(r.shownAt, inInclusiveRange(9900, 10300));
    expect(r.requests, [0]);
    expect(r.monthReads, 1);
  });

  for (final fromDetail in [false, true]) {
    final place = fromDetail ? '상세' : '줄을 밀어 연 폼';
    testWidgets('$place · 답이 9.5초에 오면 — 먼저 띄운 안내를 걷고 묻는다. 요청은 한 번', (
      tester,
    ) async {
      final r = await _editAmount(
        tester,
        net: _Net.late,
        fromDetail: fromDetail,
        monthTakes: Duration.zero,
        shown: failed,
        then: (ms) async {
          while (ms() < 9400) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(findTextContaining(ask), findsNothing);
          expect(findTextContaining(failed), findsOneWidget);
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(findTextContaining(ask), findsOneWidget);
          expect(findTextContaining(failed), findsNothing);
          await tester.tap(findText('그대로 두기'));
          await tester.pumpAndSettle();
        },
      );
      expect(r.shownAt, inInclusiveRange(due, due + 100));
      expect(r.requests, [0]);
    });
  }

  testWidgets('안내의 [다시 시도]를 누른 뒤 첫 답이 늦게 오면 한 번만 묻고, 다시 시도가 실패해도 알리지 않는다', (
    tester,
  ) async {
    await _editAmount(
      tester,
      net: _Net.lateOnce,
      fromDetail: false,
      monthTakes: Duration.zero,
      shown: failed,
      then: (ms) async {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(findText('다시 시도'));
        while (ms() < 10500) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(findTextContaining(ask), findsOneWidget);
        await tester.tap(findText('그대로 두기'));
        while (ms() < 20000) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(findTextContaining(failed), findsNothing);
        }
        expect(findTextContaining(ask), findsNothing);
      },
    );
  });

  testWidgets('금액이 그대로면 더치페이 목록을 요청하지 않는다', (tester) async {
    final r = await _editAmount(
      tester,
      net: _Net.ok,
      fromDetail: true,
      monthTakes: slowMonth,
      shown: '더치페이도 바꿀까요?',
      amount: null,
    );
    expect(r.shownAt, isNull);
    expect(r.requests, isEmpty);
  });
}
