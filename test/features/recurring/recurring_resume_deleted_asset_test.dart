// 지운 계좌를 쓰는 반복 다시 켜기(QA254) — 서버가 400 EXP_052 로 거절한다(백 #480). 다시 해도 같은 400 이라 [다시 시도] 는
// 소용없다 — 해결법 글 한 문장("삭제된 계좌를 쓰는 반복이라 계좌를 다시 골라야 해요." — snackbar.md: 액션이 있으면 한 문장, 버튼 말을
// 되풀이하지 않음) + [수정]. [수정] 은 상세를 닫고 수정
// 시트를 연다(상세 바닥 [수정] 과 같은 길). 다른 실패는 그대로 "반복을 다시 켜지 못했어요." + [다시 시도].
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/data/recurring_repository.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_screen.dart';

import 'recurring_test_support.dart';

class _Repo extends RecurringRepository {
  _Repo(this.items, this.code) : super(Dio());
  final List<RecurringTransaction> items;
  final String code;
  int toggles = 0;

  @override
  Future<List<RecurringTransaction>> list({
    bool? upcoming,
    int? limit,
    bool silent = false,
  }) async => [...items];

  @override
  Future<void> toggle(int id, {bool silent = false}) async {
    toggles++;
    throw ApiException(
      code: code,
      message: '삭제된 계좌를 쓰는 반복이에요. 수정에서 계좌를 다시 골라주세요',
      statusCode: 400,
    );
  }
}

final _paused = rec(
  80,
  '적금 이체',
  1000,
  type: 'TRANSFER',
  active: 'N',
).copyWith(assetRowId: 323, assetName: '옛 통장', assetDeleted: true);

Future<_Repo> _resume(WidgetTester tester, String code) async {
  final repo = _Repo([_paused], code);
  await pumpApp(tester, const RecurringScreen(), [
    recurringRepositoryProvider.overrideWith((ref) async => repo),
    categoriesProvider.overrideWith((ref) async => const []),
  ]);
  await tester.tap(plainStarts('적금 이체').first);
  await tester.pumpAndSettle();
  final footer = find.byKey(const ValueKey('p-bottom-sheet-footer'));
  await tester.tap(find.descendant(of: footer, matching: plain('다시 켜기')));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('EXP_052 — 해결법 글 + [수정], [다시 시도] 없음', (tester) async {
    final repo = await _resume(tester, 'EXP_052');
    expect(repo.toggles, 1);
    expect(plain('삭제된 계좌를 쓰는 반복이라 계좌를 다시 골라야 해요.'), findsOneWidget);
    expect(plain('반복을 다시 켜지 못했어요.'), findsNothing);
    expect(plain('다시 시도'), findsNothing);
    final snack = find.byKey(const ValueKey('snackbar-action'));
    expect(find.descendant(of: snack, matching: plain('수정')), findsOneWidget);
  });

  testWidgets('EXP_052 [수정] — 상세가 닫히고 수정 시트가 열린다, 다시 보내지 않는다', (tester) async {
    final repo = await _resume(tester, 'EXP_052');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('snackbar-action')),
        matching: plain('수정'),
      ),
    );
    await tester.pumpAndSettle();
    expect(plain('반복 거래 상세'), findsNothing);
    expect(plain('반복 거래 수정'), findsOneWidget);
    expect(repo.toggles, 1);
  });

  testWidgets('다른 실패는 그대로 — 다시 켜지 못했어요 + [다시 시도]', (tester) async {
    await _resume(tester, 'EXP_001');
    expect(plain('반복을 다시 켜지 못했어요.'), findsOneWidget);
    expect(plain('다시 시도'), findsOneWidget);
  });
}
