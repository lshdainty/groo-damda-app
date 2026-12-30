// 거래 쓰기가 마지막 쓰기를 남긴다 — 나중에 그 거래를 다시 보는 자리(더치페이 따라 바꾸기의 [다시 시도])가
// 그 사이 같은 거래를 또 저장하거나 지웠는지 안다(QA 승인 9 후속)
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/expense/data/expense_latest_write.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';

/// 응답을 차례로 돌려주는 Dio — 숫자면 그 상태 코드로 실패
Dio _dio(List<Object?> answers) {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  var i = 0;
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final a = answers[i++];
        if (a is int) {
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: a,
                data: {'success': false, 'code': 'HTTP_$a', 'message': 'x'},
              ),
              type: DioExceptionType.badResponse,
            ),
          );
          return;
        }
        handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 200,
            data: {
              'success': true,
              'code': 'COMMON_200',
              'message': 'OK',
              'data': a,
            },
          ),
        );
      },
    ),
  );
  return dio;
}

Map<String, dynamic> _tx(int rowId, int amount) => {
  'rowId': rowId,
  'expenseType': 'EXPENSE',
  'amount': amount,
};

void main() {
  test('수정은 저장된 금액, 고쳐 쓰기는 옛 거래 지움 + 새 거래 금액, 삭제는 지움', () async {
    final repo = ExpenseRepository(
      _dio([_tx(401, 60000), _tx(403, 45000), null]),
    );
    await repo.update(
      id: 401,
      categoryRowId: 1,
      expenseType: 'EXPENSE',
      amount: 60000,
      expenseDate: '2026-12-19T19:30:00',
    );
    expect(ExpenseLatestWrite.of(401), isA<ExpenseSaved>());
    expect((ExpenseLatestWrite.of(401)! as ExpenseSaved).amount, 60000);

    await repo.replace(
      402,
      categoryRowId: 1,
      expenseType: 'EXPENSE',
      amount: 45000,
      expenseDate: '2026-12-19T19:30:00',
    );
    expect(ExpenseLatestWrite.of(402), isA<ExpenseDeleted>());
    expect((ExpenseLatestWrite.of(403)! as ExpenseSaved).amount, 45000);

    await repo.delete(401);
    expect(ExpenseLatestWrite.of(401), isA<ExpenseDeleted>());
  });

  test('실패한 쓰기는 남기지 않는다', () async {
    final repo = ExpenseRepository(_dio([400, 400]));
    await expectLater(
      repo.update(
        id: 404,
        categoryRowId: 1,
        expenseType: 'EXPENSE',
        amount: 1,
        expenseDate: '2026-12-19T19:30:00',
      ),
      throwsA(anything),
    );
    await expectLater(repo.delete(405), throwsA(anything));
    expect(ExpenseLatestWrite.of(404), isNull);
    expect(ExpenseLatestWrite.of(405), isNull);
  });
}
