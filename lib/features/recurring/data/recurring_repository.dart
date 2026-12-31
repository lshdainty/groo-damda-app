import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/core/async/running_by_id.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/api_response.dart';
import 'package:groo_damda_app/core/network/silent_error_toast.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';

class RecurringRepository {
  RecurringRepository(this._dio);
  final Dio _dio;

  final _writes = RunningById();

  /// 도는 반복 저장(만들기 · 고치기 · 켜고 끄기)이 모두 끝날 때까지 기다린다 — 자산을 지우기 전에 켜 둔 반복을 다시 볼 때
  /// 방금 만들던 것을 놓치지 않게 먼저 부른다.
  Future<void> writesSettled() => _writes.settled(0);

  /// [silent] 면 kSilentErrorToast 표식을 싣는다 — 화면이 자기 자리에서 고정 글로 알린다(서버 글은 보이지 않는다).
  static Options? _opts(bool silent) =>
      silent ? Options(extra: {kSilentErrorToast: true}) : null;

  Future<List<RecurringTransaction>> list({
    bool? upcoming,
    int? limit,
    bool silent = false,
  }) => _getList(
    '/recurring-transactions',
    queryParameters: {'upcoming': ?upcoming, 'limit': ?limit},
    silent: silent,
  );

  /// 이 자산을 보내는(결제) · 받는 계좌로 쓰는 **켜 둔** 반복 — 자산을 지우기 전 확인창이 개수 · 이름을 보인다.
  Future<List<RecurringTransaction>> listActiveUsingAsset(
    int assetId, {
    bool silent = false,
  }) => _getList('/asset/$assetId/recurring-transactions', silent: silent);

  Future<List<RecurringTransaction>> _getList(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool silent = false,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
        options: _opts(silent),
      );
      final body = ApiResponse<Map<String, dynamic>>.fromJson(
        res.data ?? const {},
        (raw) => raw! as Map<String, dynamic>,
      );
      if (!body.success || body.data == null) {
        throw ApiException(code: body.code, message: body.message);
      }
      final list =
          (body.data!['recurringTransactions'] as List<dynamic>?) ?? const [];
      return list
          .map((e) => RecurringTransaction.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 이체 반복은 [categoryRowId] 가 없고 [toAssetRowId] 가 있다 — 서버가 둘을 짝으로 본다
  /// (`RecurringTransferValidator`). 지출·수입에 이체 칸이 실려 가면 400 이다.
  Future<void> create({
    int? categoryRowId,
    int? assetRowId, // 자산 미연결 반복거래 허용 — 서버도 nullable
    /// 이체면 받는 자산.
    int? toAssetRowId,
    int? fee,
    int? interestAmount,
    int? sourceExpenseRowId,
    required String expenseType,
    required int amount,
    required String frequency,
    int? intervalValue,
    int? dayOfWeek, // ISO 1=월 ~ 7=일
    int? dayOfMonth,
    String? executionTime, // 'HH:mm:ss'
    required String startDate, // 'YYYY-MM-DD'
    String? endDate,
    int? maxOccurrences,
    String? description,
    String? merchant,
    String? paymentMethod,
    bool autoLog = false,
    bool notifyDayBefore = false,

    /// 고정 수입·지출 — 이체에는 싣지 않는다(서버도 무시한다).
    bool isFixed = false,
    bool silent = false,
  }) => _writes.run(0, () async {
    try {
      await _dio.post<dynamic>(
        '/recurring-transaction',
        options: _opts(silent),
        data: {
          'categoryRowId': ?categoryRowId,
          'assetRowId': assetRowId,
          'toAssetRowId': ?toAssetRowId,
          'fee': ?fee,
          'interestAmount': ?interestAmount,
          'sourceExpenseRowId': ?sourceExpenseRowId,
          'expenseType': expenseType,
          'amount': amount,
          'frequency': frequency,
          'intervalValue': ?intervalValue,
          'dayOfWeek': ?dayOfWeek,
          'dayOfMonth': ?dayOfMonth,
          'executionTime': ?executionTime,
          'startDate': startDate,
          'endDate': ?endDate,
          'maxOccurrences': ?maxOccurrences,
          'description': ?description,
          'merchant': ?merchant,
          'paymentMethod': ?paymentMethod,
          'autoLog': autoLog,
          'notifyDayBefore': notifyDayBefore,
          'isFixed': isFixed,
        },
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  });

  Future<void> update({
    required int id,
    int? categoryRowId,
    int? assetRowId, // 자산 미연결 반복거래 허용 — 서버도 nullable
    /// 이체면 받는 자산. 안 실으면 서버가 지운다(이 화면의 PUT 은 전체 치환이다).
    int? toAssetRowId,

    /// 거래에서 만든 반복이면 그 거래 — PUT 은 빠진 키를 지우므로 연결을 지키려면 싣는다.
    int? sourceExpenseRowId,
    int? fee,
    int? interestAmount,
    required String expenseType,
    required int amount,
    required String frequency,
    int? intervalValue,
    int? dayOfWeek,
    int? dayOfMonth,
    String? executionTime, // 'HH:mm:ss'
    required String startDate,
    String? endDate,
    int? maxOccurrences,
    String? description,
    String? merchant,
    String? paymentMethod,
    bool autoLog = false,
    bool notifyDayBefore = false,

    /// 고정 수입·지출 — 이체에는 싣지 않는다(서버도 무시한다).
    bool isFixed = false,
    bool silent = false,
  }) => _writes.run(0, () async {
    try {
      await _dio.put<dynamic>(
        '/recurring-transaction/$id',
        options: _opts(silent),
        data: {
          'categoryRowId': ?categoryRowId,
          'assetRowId': assetRowId,
          'sourceExpenseRowId': ?sourceExpenseRowId,
          'toAssetRowId': ?toAssetRowId,
          'fee': ?fee,
          'interestAmount': ?interestAmount,
          'expenseType': expenseType,
          'amount': amount,
          'frequency': frequency,
          'intervalValue': ?intervalValue,
          'dayOfWeek': ?dayOfWeek,
          'dayOfMonth': ?dayOfMonth,
          'executionTime': ?executionTime,
          'startDate': startDate,
          'endDate': ?endDate,
          'maxOccurrences': ?maxOccurrences,
          'description': ?description,
          'merchant': ?merchant,
          'paymentMethod': ?paymentMethod,
          'autoLog': autoLog,
          'notifyDayBefore': notifyDayBefore,
          'isFixed': isFixed,
        },
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  });

  Future<void> delete(int id, {bool silent = false}) =>
      DeletedRows.whileDeleting(RowKind.recurring, id, () async {
        try {
          await _dio.delete<void>(
            '/recurring-transaction/$id',
            options: _opts(silent),
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  /// isActive 토글 (PATCH).
  Future<void> toggle(int id, {bool silent = false}) =>
      _writes.run(0, () async {
        try {
          await _dio.patch<dynamic>(
            '/recurring-transaction/$id/toggle',
            options: _opts(silent),
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });
}
