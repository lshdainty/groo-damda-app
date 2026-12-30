// 거래 저장 뒤 "더치페이도 바꿀까요?" — 목록을 못 받으면 조용히 끝내지 않고 실패 스낵바 + [다시 시도],
// 다시 시도는 목록 받고 묻기부터(정산 끝난 건 빼기 그대로) (QA 승인 9)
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
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_follow.dart';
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
DutchPay _d(int id, {bool settled = false}) => DutchPay(
  rowId: id,
  sourceExpenseRowId: 50,
  title: id == 1 ? '귀가 택시' : '금요일 저녁 회식',
  totalAmount: 30000,
  isSettled: settled,
  participants: const [],
);

Expense _tx(int amount) => Expense(
  rowId: 50,
  categoryRowId: 1,
  expenseType: 'EXPENSE',
  amount: amount,
  paymentMethod: 'CASH',
  expenseDate: '2026-12-19T19:30:00',
);

final _action = find.byKey(const ValueKey('snackbar-action'));

Future<ProviderContainer> _mount(WidgetTester tester, _Repo repo) async {
  final c = ProviderContainer(
    // 앱과 같게 Riverpod 재시도는 끈다(appProviderRetry) — 읽기 다시 시도는 네트워크 층이 맡는다
    retry: appProviderRetry,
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
                before: _tx(30000),
                after: _tx(45000),
              ),
              child: const Text('저장 뒤'),
            ),
          ),
        ),
      ),
    ),
  );
  return c;
}

void main() {
  testWidgets('목록을 못 받으면 실패 스낵바 + [다시 시도] — 다시 시도는 목록 받고 묻기부터', (tester) async {
    // 응답 전에 끊긴 읽기(NO_RESPONSE)도 "확인하지 못했어요" 가 아니다 — 읽기는 다시 해도 된다
    final lost = ApiException(code: kApiNoResponseCode, message: 'raw');
    final repo = _Repo([
      lost,
      lost,
      [_d(1, settled: true), _d(2)],
    ]);
    await _mount(tester, repo);

    await tester.tap(findText('저장 뒤'));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
    expect(findTextContaining('확인하지 못했어요'), findsNothing);
    expect(findText('더치페이도 바꿀까요?'), findsNothing);

    // 다시 시도도 못 받으면 같은 스낵바가 다시 뜬다
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(repo.calls, 2);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsOneWidget);
    expect(findText('더치페이도 바꿀까요?'), findsNothing);

    // 받으면 정산 끝난 건은 빼고 묻는다
    await tester.tap(_action);
    await tester.pumpAndSettle();
    expect(repo.calls, 3);
    expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
    expect(findTextContaining('"금요일 저녁 회식"'), findsOneWidget);
    expect(findTextContaining('귀가 택시'), findsNothing);
  });

  testWidgets('받은 목록에 물을 것이 없으면 스낵바도 확인창도 없다', (tester) async {
    final repo = _Repo([
      [_d(1, settled: true)],
    ]);
    await _mount(tester, repo);
    await tester.tap(findText('저장 뒤'));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
    expect(findText('더치페이를 바꾸지 못했어요.'), findsNothing);
    expect(findText('더치페이도 바꿀까요?'), findsNothing);
  });
}
