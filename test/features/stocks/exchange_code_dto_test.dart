// 종목 마스터가 미국을 시장 `US` 하나로 묶고 거래소를 `exchangeCode` 로 따로 준다(back #476). 응답마다 그 칸을
// 읽는지, 없을 땐(옛 서버 · 아직 못 채운 행) null 인지 고정한다.
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';

void main() {
  const us = {'symbol': 'AAPL', 'marketCode': 'US', 'exchangeCode': 'NASDAQ'};
  const old = {'symbol': 'AAPL', 'marketCode': 'US'};

  test('종목 검색 · 관심 종목', () {
    expect(StockMasterItem.fromJson(us).exchangeCode, 'NASDAQ');
    expect(StockMasterItem.fromJson(old).exchangeCode, isNull);
    final watch = {...us, 'rowId': 1, 'stockMasterRowId': 2};
    expect(WatchItem.fromJson(watch).exchangeCode, 'NASDAQ');
    expect(
      WatchItem.fromJson({
        ...old,
        'rowId': 1,
        'stockMasterRowId': 2,
      }).exchangeCode,
      isNull,
    );
    final group = StockWatchGroup.fromJson({
      'rowId': 1,
      'groupName': '관심',
      'items': [watch],
    });
    expect(group.items.single.exchangeCode, 'NASDAQ');
  });

  test('시세 · 상세 시세 · 종목 정보', () {
    expect(
      SecuritiesQuote.fromJson({...us, 'price': 1}).exchangeCode,
      'NASDAQ',
    );
    expect(SecuritiesQuote.fromJson(old).exchangeCode, isNull);
    expect(SecuritiesQuoteDetail.fromJson(us).exchangeCode, 'NASDAQ');
    expect(SecuritiesQuoteDetail.fromJson(old).exchangeCode, isNull);
    expect(SecuritiesInstrument.fromJson(us).exchangeCode, 'NASDAQ');
    // 빈 글은 없는 값
    expect(
      SecuritiesInstrument.fromJson({...old, 'exchangeCode': ''}).exchangeCode,
      isNull,
    );
  });

  test('자산 보유 · 매매', () {
    expect(
      AssetHolding.fromJson({
        'marketCode': 'US',
        'exchangeCode': 'NYSE',
        'tossSymbol': 'KO',
      }).exchangeCode,
      'NYSE',
    );
    expect(AssetHolding.fromJson({'marketCode': 'US'}).exchangeCode, isNull);
    final trade = {
      'rowId': 1,
      'assetRowId': 2,
      'tradeType': 'BUY',
      'holdingKey': 'KO',
      'marketCode': 'US',
    };
    expect(
      AssetTrade.fromJson({...trade, 'exchangeCode': 'NYSE'}).exchangeCode,
      'NYSE',
    );
    expect(AssetTrade.fromJson(trade).exchangeCode, isNull);
  });
}
