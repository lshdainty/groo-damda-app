import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart'
    show tradeQtyText;
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart_values.dart';

/// 디자인시스템 판정(2026-12-15) — 부호 붙은 금액이 "−" | "₩230,000" 으로 줄이 끊겼다(영어). 부호(− · +)와 통화 기호(₩ · $)는
/// 줄바꿈 규칙(UAX #14)에서 둘 다 앞붙이라 그 사이가 끊을 자리가 된다. 스펙 돈 규칙("줄은 띄어쓰기에서 먼저 넘기고, 쉼표 뒤는 금액
/// 낱말 하나가 칸보다 길 때만")에서 부호와 금액 사이는 끊을 자리가 아니다 — 공용 포매터가 부호 뒤에 U+2060(WORD JOINER)을 둔다.
/// 같은 판정의 둘째 — 거래 기록 영어 수량 "20sh" 는 줄임말이다 → "20 shares" · "1 share".
final _wj = String.fromCharCode(0x2060);

/// 좁은 칸에 [text] 를 그려 줄 번호를 글자 자리마다 돌려준다(글꼴은 시험 기본 Ahem — 글자마다 1em)
Future<int Function(int offset)> _lineOf(
  WidgetTester tester,
  String text,
  double width,
) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: width,
          child: Text(text, style: const TextStyle(fontSize: 10)),
        ),
      ),
    ),
  );
  final p = tester.renderObject<RenderParagraph>(find.byType(RichText));
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  final tops = boxes.map((b) => b.top).toSet().toList()..sort();
  return (offset) {
    final b = p.getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: offset + 1),
    );
    return tops.indexOf(b.first.top);
  };
}

void main() {
  tearDown(() => Intl.defaultLocale = null);

  group('부호 뒤 잇기 — 공용 포매터', () {
    test('영어 원화는 부호와 ₩ 사이를 잇는다 — −₩230,000 · +₩152,000', () {
      Intl.defaultLocale = 'en';
      expect(
        krwSigned(230000, false, sign: kMinus, unit: true),
        '−$_wj₩230,000',
      );
      expect(krwSigned(152000, false, sign: '+', unit: true), '+$_wj₩152,000');
      expect(krwSigned(-1000, false, unit: true), '−$_wj₩1,000');
      expect(krwSigned(1000, false, unit: true), '₩1,000');
      expect(krwSigned(0, false, sign: '+', unit: true), '₩0');
      expect(formatWon(-1240000), '−$_wj₩1,240,000');
      expect(formatWon(1240000), '₩1,240,000');
    });

    test('한국어 원화는 부호 뒤가 숫자라 그대로 — −230,000원', () {
      Intl.defaultLocale = 'ko';
      expect(krwSigned(230000, false, sign: kMinus, unit: true), '−230,000원');
      expect(krwSigned(-1000, false, unit: true), '−1,000원');
      expect(formatWon(-1240000), '−1,240,000원');
    });

    test('외화는 언어와 상관없이 부호와 기호 사이를 잇는다 — −\$5.50 · +\$12.00', () {
      for (final loc in ['ko', 'en']) {
        Intl.defaultLocale = loc;
        expect(formatOriginalAmount(-5.5, 'USD', loc), '−$_wj\$5.50');
        expect(formatAssetAmount(-900, 'USD', loc), '−$_wj\$900');
        expect(formatFxAmount('-10.5', 'USD'), '−$_wj\$10.50');
        expect(formatFxAmount('12', 'USD', plus: true), '+$_wj\$12.00');
        expect(formatFxAmount('12', 'USD'), '\$12.00');
      }
    });

    test('joinSign — 빈 부호는 빈 글, 이미 이은 부호는 그대로', () {
      expect(joinSign(''), '');
      expect(joinSign(kMinus), '$kMinus$_wj');
      expect(joinSign(joinSign('+')), '+$_wj');
    });
  });

  group('부호 붙은 금액은 한 덩어리 — 좁은 칸에서도 부호와 ₩ 가 같은 줄', () {
    testWidgets('금액만 — "₩230,000" 만 들어가는 칸에서 부호가 홀로 윗줄에 남지 않는다', (
      tester,
    ) async {
      Intl.defaultLocale = 'en';
      final text = krwSigned(230000, false, sign: kMinus, unit: true);
      // 글자마다 10 — "₩230,000"(8자) 80 은 들고 "−₩230,000"(9자) 90 은 넘는 칸
      final lineOf = await _lineOf(tester, text, 85);
      expect(lineOf(0), lineOf(text.indexOf('₩')));
    });

    testWidgets('문장 속 금액 — 띄어쓰기에서 먼저 넘기고 "+₩152,000" 은 한 덩어리로 다음 줄', (
      tester,
    ) async {
      Intl.defaultLocale = 'en';
      final amount = krwSigned(152000, false, sign: '+', unit: true);
      final text = 'Realized P/L $amount';
      // "Realized P/L +" 까지(14자) 140 은 들고 금액까지는 넘는 칸
      final lineOf = await _lineOf(tester, text, 150);
      final plus = text.indexOf('+');
      expect(lineOf(plus), lineOf(text.indexOf('₩')));
      expect(lineOf(plus), greaterThan(lineOf(0)));
    });

    testWidgets('외화 — "−\$1,185.79" 도 부호와 \$ 가 같은 줄', (tester) async {
      Intl.defaultLocale = 'en';
      final text = formatFxAmount('-1185.79', 'USD');
      final lineOf = await _lineOf(tester, text, 95);
      expect(lineOf(0), lineOf(text.indexOf('\$')));
    });
  });

  group('거래 기록 수량 — 줄임말 없이 수에 맞춰', () {
    AssetTrade trade(String qty, [String type = 'STOCK']) => AssetTrade(
      rowId: 1,
      assetRowId: 9,
      tradeType: 'BUY',
      holdingType: type,
      holdingKey: 'AAPL',
      quantity: qty,
    );

    // 영어 수와 낱말 단위 사이는 U+00A0(끊기지 않는 띄어쓰기) — "20 shares" 가 "20" / "shares" 로 갈리지 않는다
    // 금은 "3.75 g" — g 는 측정 단위 기호라 숫자와 띄운다("5 min" · "2 hr" 과 같은 갈래, 붙이는 것은 ₩ · $ · % 뿐 — 디자인시스템
    // 판정 2026-12-15). 보유 줄(assetHoldingQtyUnit)과 같은 꼴.
    test('en — "20 shares" · "1 share" · "0.5 shares", 금은 "3.75 g"', () {
      final l = lookupAppLocalizations(const Locale('en'));
      expect(tradeQtyText(l, trade('20.00000000')), '20\u00A0shares');
      expect(tradeQtyText(l, trade('1.00000000')), '1\u00A0share');
      expect(tradeQtyText(l, trade('0.50000000')), '0.5\u00A0shares');
      expect(tradeQtyText(l, trade('3.75000000', 'GOLD')), '3.75\u00A0g');
      expect(
        holdingQtyWithUnit(l, '3.75', AssetHoldingType.gold),
        '3.75\u00A0g',
      );
      expect(
        holdingQtyWithUnit(l, '5', AssetHoldingType.stock),
        '5\u00A0shares',
      );
    });

    // 예전 en "0.5units" · "1units"(단위 글을 숫자에 바로 붙였다)를 막는다(디자인시스템 판정 2026-12-15)
    test('en 코인 — "0.5 units" · "1 unit"', () {
      final l = lookupAppLocalizations(const Locale('en'));
      expect(tradeQtyText(l, trade('0.50000000', 'CRYPTO')), '0.5\u00A0units');
      expect(tradeQtyText(l, trade('1.00000000', 'CRYPTO')), '1\u00A0unit');
      expect(
        holdingQtyWithUnit(l, '0.00012345', AssetHoldingType.crypto),
        '0.00012345\u00A0units',
      );
    });

    test('ko 는 그대로 — "20주" · "1주" · 코인 "0.5개"', () {
      final l = lookupAppLocalizations(const Locale('ko'));
      expect(tradeQtyText(l, trade('20.00000000')), '20주');
      expect(tradeQtyText(l, trade('1.00000000')), '1주');
      expect(tradeQtyText(l, trade('3.75000000', 'GOLD')), '3.75g');
      expect(tradeQtyText(l, trade('0.50000000', 'CRYPTO')), '0.5개');
      expect(tradeQtyText(l, trade('1.00000000', 'CRYPTO')), '1개');
    });
  });
}
