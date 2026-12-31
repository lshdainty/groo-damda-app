/// 증권 화면의 증권사 무관 조회가 아닌 것 — 종목 마스터 검색 · 관심목록(서버 `stock-watch`) · 토스에만 있는
/// 랭킹 · 시장 지표(`/toss/rankings` · `/toss/market-indicators/**`).
///
/// 시세 · 보유 · 상세 같은 증권 조회는 증권사 무관 공통 경로(`/securities/**`)를 쓴다 — `SecuritiesRepository`.
/// Dio baseUrl 이 이미 `/api/v1` 이므로 경로는 `/stocks` · `/toss/...` · `/stock-watch/...`.
library;

import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/core/async/running_by_id.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/silent_error_toast.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/data/toss_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';

class StocksRepository {
  StocksRepository(this._dio);
  final Dio _dio;

  final _writes = RunningById();

  /// 도는 종목 담기가 끝날 때까지 기다린다 — 그룹을 지우기 전에 담긴 종목을 다시 볼 때 먼저 부른다
  Future<void> writesSettled() => _writes.settled(0);

  /// ApiResponse envelope({success, code, message, data})에서 data 추출.
  dynamic _payload(Response<dynamic> res) {
    final body = res.data;
    if (body is Map<String, dynamic>) return body['data'];
    return body;
  }

  // 종목 마스터 검색 (구독 게이트 없음 — 로그인만 필요) ---------------------

  /// 한글명·영문명·심볼 부분일치 검색 상위 [size]개.
  /// 정확 일치 > prefix > 부분 일치 정렬은 서버(stock_master)가 보장한다.
  Future<List<StockMasterItem>> searchStocks(
    String keyword, {
    int size = 8,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/stocks',
        queryParameters: {'keyword': keyword, 'size': size},
      );
      final page = _payload(res) as Map<String, dynamic>? ?? {};
      final list = (page['content'] as List? ?? []);
      return list
          .map((e) => StockMasterItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// KRX 금시장 금현물 상품(금 99.99_1Kg · 미니금 99.99_100g) — `marketCode=KRX_GOLD` 로 받는다(검색어 없음).
  /// 종목 검색([searchStocks])은 시장을 안 줘서 금 상품이 섞이지 않는다. 차례는 종목코드 순(1Kg → 100g)으로 고정한다.
  Future<List<StockMasterItem>> goldProducts() async {
    try {
      final res = await _dio.get<dynamic>(
        '/stocks',
        queryParameters: {'marketCode': kKrxGoldMarket, 'size': 10},
      );
      final page = _payload(res) as Map<String, dynamic>? ?? {};
      final list = (page['content'] as List? ?? []);
      return list
          .map((e) => StockMasterItem.fromJson(e as Map<String, dynamic>))
          .where((s) => s.marketCode == kKrxGoldMarket && s.symbol.isNotEmpty)
          .toList()
        ..sort((a, b) => a.symbol.compareTo(b.symbol));
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  // 랭킹 / 시장 지표 ------------------------------------------------------

  /// 주식 랭킹 (등락률 포함, 상위 100). TOP_GAINERS/LOSERS 는 realtime 미지원.
  Future<TossRankingResponse> getRankings({
    required String type,
    required String marketCountry,
    required String duration,
    int count = 10,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/toss/rankings',
        queryParameters: {
          'type': type,
          'marketCountry': marketCountry,
          'duration': duration,
          'count': count,
        },
      );
      return TossRankingResponse.fromJson(
        _payload(res) as Map<String, dynamic>? ?? {},
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 시장 지표 현재가 (KOSPI·KOSDAQ 지수 등 토스 카탈로그 8종).
  Future<List<TossIndicatorPrice>> getIndicatorPrices(
    List<String> symbols,
  ) async {
    try {
      final res = await _dio.get<dynamic>(
        '/toss/market-indicators/prices',
        queryParameters: {'symbols': symbols.join(',')},
      );
      final list = (_payload(res) as List? ?? []);
      return list
          .map((e) => TossIndicatorPrice.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 시장 지표 캔들 종가(과거 → 현재) — 지수 줄의 추이선. 점이 둘 미만이면 빈 목록.
  Future<List<double>> getIndicatorCloses(
    String symbol, {
    int size = 60,
  }) async {
    try {
      final res = await _dio.get<dynamic>(
        '/toss/market-indicators/$symbol/candles',
        queryParameters: {'interval': '1m', 'size': size},
      );
      final payload = _payload(res);
      final list = (payload is Map ? payload['content'] : payload) as List?;
      final rows = [
        for (final e in list ?? const [])
          if (e is Map<String, dynamic>)
            (
              e['timestamp'] as String? ?? '',
              double.tryParse((e['closePrice'] as String?) ?? ''),
            ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final closes = [
        for (final r in rows)
          if (r.$2 != null) r.$2!,
      ];
      return closes.length >= 2 ? closes : const [];
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  // 관심목록 (서버 stock-watch, 게이트 없음) --------------------------------

  Future<List<StockWatchGroup>> getWatchGroups() async {
    try {
      final res = await _dio.get<dynamic>('/stock-watch/groups');
      final list = (_payload(res) as List? ?? []);
      return list
          .map((e) => StockWatchGroup.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// [silent] 면 kSilentErrorToast 표식을 싣는다 — 화면이 자기 문장으로 말한다.
  Future<StockWatchGroup> createWatchGroup(
    String groupName, {
    bool silent = false,
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        '/stock-watch/groups',
        data: {'groupName': groupName},
        options: silent ? Options(extra: {kSilentErrorToast: true}) : null,
      );
      return StockWatchGroup.fromJson(_payload(res) as Map<String, dynamic>);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<StockWatchGroup> renameWatchGroup(
    int groupId,
    String groupName, {
    bool silent = false,
  }) async {
    try {
      final res = await _dio.put<dynamic>(
        '/stock-watch/groups/$groupId',
        data: {'groupName': groupName},
        options: silent ? Options(extra: {kSilentErrorToast: true}) : null,
      );
      return StockWatchGroup.fromJson(_payload(res) as Map<String, dynamic>);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<void> deleteWatchGroup(int groupId, {bool silent = false}) =>
      DeletedRows.whileDeleting(RowKind.watchGroup, groupId, () async {
        try {
          await _dio.delete<dynamic>(
            '/stock-watch/groups/$groupId',
            options: silent ? Options(extra: {kSilentErrorToast: true}) : null,
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  /// marketCode 미지정 시 서버가 심볼 정확 일치 중 KR/US 시장을 우선 해석한다.
  Future<WatchItem> addWatchItem(
    int groupId,
    String symbol, {
    String? marketCode,
    bool silent = false,
  }) => _writes.run(0, () async {
    try {
      final res = await _dio.post<dynamic>(
        '/stock-watch/groups/$groupId/items',
        data: {'symbol': symbol, 'marketCode': ?marketCode},
        options: silent ? Options(extra: {kSilentErrorToast: true}) : null,
      );
      return WatchItem.fromJson(_payload(res) as Map<String, dynamic>);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  });

  Future<void> removeWatchItem(int itemId, {bool silent = false}) async {
    try {
      await _dio.delete<dynamic>(
        '/stock-watch/items/$itemId',
        options: silent ? Options(extra: {kSilentErrorToast: true}) : null,
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }
}
