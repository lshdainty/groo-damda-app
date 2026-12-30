// 거래 저장 뒤 "더치페이도 바꿀까요?" — 목록을 못 받으면 저장 전에 받아 둔 목록으로 세 경우를 나눈다(디자인시스템 판정):
// 바꿀 것이 있으면 바꾸기 실패 글, 없으면 이 안내는 띄우지 않고(화면이 그 목록을 그리면 공통 안내), 받아 둔 목록이 없으면 불러오기 실패 글(둘 다 + [다시 시도]).
// 다시 시도는 목록 받고 묻기부터, 거래의 지금 값으로 — 그 사이 다시 저장했으면 그 금액, 지웠으면 묻지 않는다(QA 승인 9 후속)
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/query_failure/query_failure_observer.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/data/dutch_pay_repository.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_follow.dart';
import 'package:groo_damda_app/features/expense/data/expense_latest_write.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

/// 시험용 저장소 — 목록 응답을 차례로 돌려준다(던질 것이면 던진다)
class _Repo extends DutchPayRepository {
  _Repo(this.answers)
    : super(Dio(BaseOptions(baseUrl: 'https://example.invalid')));
  final List<Object> answers;
  int calls = 0;
  @override
  Future<List<DutchPay>> list() async {
    final a = answers[calls++];
    if (a is List<DutchPay>) return a;
    throw a;
  }
}

// 지어낸 값
DutchPay _d(int id, {bool settled = false, int source = 50}) => DutchPay(
  rowId: id,
  sourceExpenseRowId: source,
  title: id == 1 ? '귀가 택시' : '금요일 저녁 회식',
  totalAmount: 30000,
  isSettled: settled,
  participants: const [],
);

Expense _tx(int amount, {int rowId = 50}) => Expense(
  rowId: rowId,
  categoryRowId: 1,
  expenseType: 'EXPENSE',
  amount: amount,
  paymentMethod: 'CASH',
  expenseDate: '2026-12-19T19:30:00',
);

final _action = find.byKey(const ValueKey('snackbar-action'));

/// [held] 면 저장 전에 거래 상세가 받아 둔 목록이 있다(저장소의 첫 응답을 먼저 한 번 읽는다).
/// [watched] 면 거래 상세처럼 그 목록을 지켜보는 화면이 있다 — 앱과 같은 조회 실패 관찰자도 붙인다.
Future<ProviderContainer> _mount(
  WidgetTester tester,
  _Repo repo, {
  bool held = false,
  bool watched = false,
  int beforeRowId = 50,
}) async {
  final host = GlobalKey<PSnackbarHostState>();
  final observer = QueryFailureObserver(
    refresh: RefreshFailureNotice(host: host),
    reference: ReferenceFailureNotice(
      host: host,
      openSheets: ValueNotifier(0),
      shownFailures: ValueNotifier(0),
    ),
  );
  addTearDown(observer.dispose);
  final c = ProviderContainer(
    // 앱과 같게 Riverpod 재시도는 끈다(appProviderRetry) — 읽기 다시 시도는 네트워크 층이 맡는다
    retry: appProviderRetry,
    observers: [observer],
    overrides: [
      dutchPayRepositoryProvider.overrideWith((ref) async => repo),
      hideCardProvider.overrideWith((ref, card) => false),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(
            key: host,
            closeLabel: '닫기',
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => askDutchFollow(
                context,
                c,
                before: _tx(30000, rowId: beforeRowId),
                after: _tx(45000),
              ),
              child: const Text('저장 뒤'),
            ),
          ),
        ),
      ),
    ),
  );
  if (watched) {
    // 거래 상세가 열려 있다 — 목록을 지켜본다
    final sub = c.listen(dutchPayListProvider, (_, _) {});
    addTearDown(sub.close);
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
  } else if (held) {
    // 거래 상세가 열려 있던 동안 받은 목록
    unawaited(c.read(dutchPayListProvider.future));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
  }
  return c;
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(findText('저장 뒤'));
  await tester.pumpAndSettle();
}

void main() {
  // 앞 시험이 남긴 기록(지움)을 덮는다 — 이 저장이 마지막 쓰기다
  setUp(() => ExpenseLatestWrite.noteSaved(50, 45000));
  final lost = ApiException(code: kApiNoResponseCode, message: 'raw');

  testWidgets(
    '목록을 못 받고 받아 둔 목록에 바꿀 것이 있으면 — 바꾸기 실패 글 + [다시 시도], 다시 시도는 목록 받고 묻기부터',
    (tester) async {
      // 응답 전에 끊긴 읽기(NO_RESPONSE)도 "확인하지 못했어요" 가 아니다 — 읽기는 다시 해도 된다
      final repo = _Repo([
        [_d(2)],
        lost,
        lost,
        [_d(1, settled: true), _d(2)],
      ]);
      await _mount(tester, repo, held: true);

      await _save(tester);
      expect(repo.calls, 2);
      expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
      expect(findTextContaining('확인하지 못했어요'), findsNothing);
      expect(findText('더치페이도 바꿀까요?'), findsNothing);

      // 다시 시도도 못 받으면 같은 스낵바가 다시 뜬다
      await tester.tap(_action);
      await tester.pumpAndSettle();
      expect(repo.calls, 3);
      expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);

      // 받으면 정산 끝난 건은 빼고 묻는다
      await tester.tap(_action);
      await tester.pumpAndSettle();
      expect(repo.calls, 4);
      expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
      expect(findTextContaining('"금요일 저녁 회식"'), findsOneWidget);
      expect(findTextContaining('귀가 택시'), findsNothing);
    },
  );

  testWidgets(
    '목록을 못 받았는데 받아 둔 목록에 바꿀 것이 없으면(없음 · 모두 냄) — 그 목록을 그리는 화면이 없으면 아무것도 띄우지 않는다',
    (tester) async {
      final repo = _Repo([
        [_d(1, settled: true)],
        lost,
      ]);
      await _mount(tester, repo, held: true);
      await _save(tester);
      expect(repo.calls, 2);
      expect(findTextContaining('못했어요'), findsNothing);
      expect(findText('더치페이도 바꿀까요?'), findsNothing);
    },
  );

  testWidgets(
    '바꿀 것이 없어 더치페이 안내를 띄우지 않으면 화면의 목록도 다시 받는다 — 또 실패하면 공통 안내가 한 번 뜬다(디자인시스템 판정, 웹과 같게)',
    (tester) async {
      final repo = _Repo([
        [_d(1, settled: true)],
        lost,
        lost,
      ]);
      await _mount(tester, repo, watched: true);
      await _save(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(repo.calls, 3);
      expect(findText('새로 고치지 못했어요.'), findsOneWidget);
      expect(findTextContaining('더치페이를'), findsNothing);
      // 알림이 닫힐 때까지(남은 타이머)
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('바꿀 것이 없고 다시 받아 성공하면 아무 안내도 없다', (tester) async {
    final repo = _Repo([
      [_d(1, settled: true)],
      lost,
      [_d(1, settled: true)],
    ]);
    await _mount(tester, repo, watched: true);
    await _save(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.calls, 3);
    expect(findTextContaining('못했어요'), findsNothing);
  });

  testWidgets('목록을 못 받았고 받아 둔 목록도 없으면 — 불러오기 실패 글 + [다시 시도]', (tester) async {
    final repo = _Repo([
      lost,
      [_d(2)],
    ]);
    await _mount(tester, repo);
    await _save(tester);
    expect(findText('더치페이를 불러오지 못했어요.'), findsOneWidget);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsNothing);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
  });

  testWidgets('고쳐 쓰기(번호가 바뀜)는 받아 둔 목록에서 고치기 전 번호로 찾는다', (tester) async {
    final repo = _Repo([
      [_d(2, source: 49)],
      lost,
    ]);
    await _mount(tester, repo, held: true, beforeRowId: 49);
    await _save(tester);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
  });

  testWidgets('안내가 떠 있는 사이 거래를 다시 저장했으면 옛 [다시 시도]는 지금 금액으로 묻는다', (
    tester,
  ) async {
    final repo = _Repo([
      [_d(2)],
      lost,
      [_d(2)],
    ]);
    await _mount(tester, repo, held: true);
    ExpenseLatestWrite.noteSaved(50, 45000);
    await _save(tester);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
    // 6초 안에 60,000 으로 다시 저장 — 새 물음은 [그대로 두기]
    ExpenseLatestWrite.noteSaved(50, 60000);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(findTextContaining('60,000원으로'), findsOneWidget);
    expect(findTextContaining('45,000원으로'), findsNothing);
  });

  testWidgets('안내가 떠 있는 사이 거래를 지웠으면 옛 [다시 시도]는 묻지 않는다', (tester) async {
    final repo = _Repo([
      [_d(2)],
      lost,
      [_d(2)],
    ]);
    await _mount(tester, repo, held: true);
    ExpenseLatestWrite.noteSaved(50, 45000);
    await _save(tester);
    ExpenseLatestWrite.noteDeleted(50);
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(repo.calls, 2, reason: '지운 거래는 목록도 다시 받지 않는다');
    expect(findText('더치페이도 바꿀까요?'), findsNothing);
  });

  testWidgets(
    '목록 실패는 이 안내 하나로만 알린다 — [다시 시도]가 성공한 뒤 "새로 고치지 못했어요." 가 뒤따르지 않는다(QA iOS)',
    (tester) async {
      final repo = _Repo([
        [_d(2)],
        lost,
        [_d(2)],
        [_d(2)],
        [_d(2)],
      ]);
      await _mount(tester, repo, watched: true);
      // 저장소가 적어 둔 이 저장(앞 시험이 남긴 기록을 덮는다)
      ExpenseLatestWrite.noteSaved(50, 45000);
      await _save(tester);
      expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
      // 모아 띄우는 시간이 지나도 같은 실패를 또 알리지 않는다
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(_action);
      await tester.pumpAndSettle();
      expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
      expect(findText('새로 고치지 못했어요.'), findsNothing);
      await tester.tap(findText('그대로 두기'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(findText('새로 고치지 못했어요.'), findsNothing);
    },
  );

  testWidgets('[다시 시도]를 누르지 않고 안내가 저절로 닫혀도 "새로 고치지 못했어요." 가 뒤따르지 않는다', (
    tester,
  ) async {
    final repo = _Repo([
      [_d(2)],
      lost,
      [_d(2)],
    ]);
    await _mount(tester, repo, watched: true);
    ExpenseLatestWrite.noteSaved(50, 45000);
    await _save(tester);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(findText('더치페이를 바꾸지 못했어요.'), findsNothing);
    expect(findText('새로 고치지 못했어요.'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(findText('새로 고치지 못했어요.'), findsNothing);
  });

  for (final fails in [false, true]) {
    testWidgets(
      '거래를 지우는 요청이 도는 중의 [다시 시도]는 끝나기를 기다린다 — ${fails ? '지우지 못했으면 묻는다' : '지웠으면 묻지 않는다'}(QA iOS)',
      (tester) async {
        final repo = _Repo([
          [_d(2)],
          lost,
          [_d(2)],
        ]);
        await _mount(tester, repo, held: true);
        ExpenseLatestWrite.noteSaved(50, 45000);
        await _save(tester);
        final request = Completer<void>();
        final deleting = ExpenseLatestWrite.whileDeleting(50, () async {
          await request.future;
          // 저장소가 성공한 뒤 남긴다
          ExpenseLatestWrite.noteDeleted(50);
        }).then((_) => true, onError: (_) => false);
        await tester.tap(_action);
        await tester.pumpAndSettle();
        expect(findText('더치페이도 바꿀까요?'), findsNothing);
        if (fails) {
          request.completeError(StateError('못 지움'));
        } else {
          request.complete();
        }
        expect(await deleting, !fails);
        await tester.pumpAndSettle();
        expect(findText('더치페이도 바꿀까요?'), fails ? findsOneWidget : findsNothing);
      },
    );
  }

  testWidgets('받은 목록에 물을 것이 없으면 스낵바도 확인창도 없다', (tester) async {
    final repo = _Repo([
      [_d(1, settled: true)],
    ]);
    await _mount(tester, repo);
    await _save(tester);
    expect(repo.calls, 1);
    expect(findTextContaining('못했어요'), findsNothing);
    expect(findText('더치페이도 바꿀까요?'), findsNothing);
  });
}
