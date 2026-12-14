// 증권 저장소는 네트워크 실패를 ApiException 으로 정규화해서 내보내야 한다.
//
// 예전 토스 캔들 경로가 `return _getCandlePage(...)` 로 await 없이 반환하고 있었다. async 함수에서 Future 를 await 없이
// return 하면 그 Future 는 try 블록이 끝난 뒤에 완료되므로 catch 가 잡지 못하고, 그 경로만 DioException 이 그대로 샜다.
// 공통 경로(`/securities/**`)의 모든 조회가 같은 예외 타입을 내보내는지 고정한다. 409 SEC_013(증권사 미지원)은
// 화면이 실패가 아니라 "그 부분 숨김" 으로 읽는다.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/securities_repository.dart';

/// 모든 요청을 DioException 으로 거절하는 Dio — 네트워크 무응답 상황.
Dio _failingDio() {
  final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      ),
    ),
  );
  return dio;
}

Future<Object?> _thrownBy(Future<void> Function() body) async {
  try {
    await body();
    return null;
  } catch (e) {
    return e;
  }
}

void main() {
  late SecuritiesRepository repo;

  setUp(() => repo = SecuritiesRepository(_failingDio()));

  const toss = SecuritiesBroker.toss;
  final calls = <String, Future<void> Function()>{
    'prices': () => repo.getPrices(['005930'], broker: toss),
    'exchange-rate': () => repo.getExchangeRate(broker: toss),
    'candles': () => repo.getCandles('005930', '1d', size: 10, broker: toss),
    'quote': () => repo.getQuote('005930', broker: toss),
    'orderbook': () => repo.getOrderbook('005930', broker: toss),
    'trades': () => repo.getTrades('005930', broker: toss),
    'investor-trading': () => repo.getInvestorTrading('005930', broker: toss),
    'market-status': () =>
        repo.getMarketStatus(SecuritiesMarket.kr, broker: toss),
    'instruments': () => repo.getInstruments(['005930'], broker: toss),
    'holdings': () => repo.getHoldings(toss),
    'cash': () => repo.getCash(toss, currency: 'KRW'),
  };
  for (final e in calls.entries) {
    test('${e.key} — 네트워크 무응답은 NETWORK 코드의 ApiException 이다', () async {
      final thrown = await _thrownBy(e.value);
      expect(
        thrown,
        isA<ApiException>(),
        reason: 'DioException 이 그대로 나오면 await 가 빠져 try 를 벗어난 것',
      );
      expect((thrown! as ApiException).code, 'NETWORK');
    });
  }

  test('409 SEC_013 만 "증권사 미지원" 이다', () {
    expect(
      isSecuritiesUnsupported(
        ApiException(code: 'SEC_013', message: '', statusCode: 409),
      ),
      isTrue,
    );
    expect(
      isSecuritiesUnsupported(
        ApiException(code: 'SEC_003', message: '', statusCode: 502),
      ),
      isFalse,
    );
    expect(isSecuritiesUnsupported(Exception('x')), isFalse);
  });
}
