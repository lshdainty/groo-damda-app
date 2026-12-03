// 종목 이름 고르기(2026-12-03 사용자 결정) — 앱 언어에 따라 한국어 nameKr → nameEn → holdingName → symbol,
// 영어 nameEn → nameKr → holdingName → symbol. 이름이 코드와 다르면 보조 줄에 코드.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_parts.dart';
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

void main() {
  group('pickStockName', () {
    test('한국어 — nameKr → nameEn → holdingName → symbol', () {
      String ko({String? kr, String? en, String? held, String? sym}) =>
          pickStockName(
            nameKr: kr,
            nameEn: en,
            holdingName: held,
            symbol: sym,
            en: false,
          );
      expect(
        ko(kr: '삼성전자', en: 'Samsung Electronics', held: '삼전', sym: '005930'),
        '삼성전자',
      );
      expect(ko(en: 'Apple', held: '애플 주식', sym: 'AAPL'), 'Apple');
      expect(ko(held: '내 금', sym: 'GLD'), '내 금');
      expect(ko(sym: '005930'), '005930');
    });

    test('영어 — nameEn → nameKr → holdingName → symbol', () {
      String en({String? kr, String? en, String? held, String? sym}) =>
          pickStockName(
            nameKr: kr,
            nameEn: en,
            holdingName: held,
            symbol: sym,
            en: true,
          );
      expect(
        en(kr: '삼성전자', en: 'Samsung Electronics', held: '삼전', sym: '005930'),
        'Samsung Electronics',
      );
      expect(en(kr: '삼성전자', held: '삼전', sym: '005930'), '삼성전자');
      expect(en(held: '삼전', sym: '005930'), '삼전');
      expect(en(sym: '005930'), '005930');
    });

    test('빈 글 · 공백은 없는 값 — 다음으로 넘어가고, 다 없으면 빈 글', () {
      expect(
        pickStockName(nameKr: '', nameEn: '  ', symbol: 'SPY', en: false),
        'SPY',
      );
      expect(pickStockName(nameEn: '', nameKr: ' 삼성전자 ', en: true), '삼성전자');
      expect(pickStockName(en: false), '');
      expect(pickStockName(nameKr: ' ', holdingName: '', en: true), '');
    });

    test('언어를 안 넘기면 앱 언어(Intl.defaultLocale)를 따른다', () {
      final saved = Intl.defaultLocale;
      addTearDown(() => Intl.defaultLocale = saved);
      Intl.defaultLocale = 'en';
      expect(pickStockName(nameKr: '애플', nameEn: 'Apple'), 'Apple');
      Intl.defaultLocale = 'ko';
      expect(pickStockName(nameKr: '애플', nameEn: 'Apple'), '애플');
    });
  });

  test('stockCodeSub — 이름이 코드와 다를 때만 코드', () {
    expect(stockCodeSub('삼성전자', '005930'), '005930');
    expect(stockCodeSub('SPY', 'SPY'), isNull);
    expect(stockCodeSub('금', null), isNull);
    expect(stockCodeSub('금', ' '), isNull);
    expect(withStockCode('005930', '10주'), '005930 · 10주');
    expect(withStockCode(null, '10주'), '10주');
  });

  group('AssetHolding.displayName · codeSub', () {
    const linked = AssetHolding(
      linked: true,
      tossSymbol: '005930',
      nameKr: '삼성전자',
      nameEn: 'Samsung Electronics',
    );
    late String? saved;
    setUp(() => saved = Intl.defaultLocale);
    tearDown(() => Intl.defaultLocale = saved);

    test('연동 — 마스터 이름 + 보조 줄 코드, 언어 순서', () {
      Intl.defaultLocale = 'ko';
      expect(linked.displayName, '삼성전자');
      expect(linked.codeSub, '005930');
      Intl.defaultLocale = 'en';
      expect(linked.displayName, 'Samsung Electronics');
    });

    test('마스터 이름이 없으면 holdingName, 그것도 없으면 코드(보조 줄 없음)', () {
      Intl.defaultLocale = 'ko';
      const noMaster = AssetHolding(linked: true, tossSymbol: 'SPY');
      expect(noMaster.displayName, 'SPY');
      expect(noMaster.codeSub, isNull);
      const manual = AssetHolding(holdingName: '내 금 보유분');
      expect(manual.displayName, '내 금 보유분');
      expect(manual.codeSub, isNull);
    });

    test('자산 줄 요약(holdingsRep)도 같은 이름', () {
      Intl.defaultLocale = 'ko';
      final l = lookupAppLocalizations(const Locale('ko'));
      expect(holdingsRep(l, const [linked]), '삼성전자');
      expect(
        holdingsRep(l, const [linked, AssetHolding(holdingName: '금')]),
        '삼성전자 외 1종목',
      );
    });
  });
}
