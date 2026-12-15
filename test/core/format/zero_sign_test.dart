// 0 금액에는 부호를 붙이지 않는다 — "+0원 / +₩0" · "−0원 / −₩0" 이 아니라 "0원 / ₩0"(content-placeholder.md "정말 0 이면
// '0원'"), 색도 수입의 fg-brand 가 아니라 fg-neutral(DESIGN.desk.md 금액 색 — "+" 는 fg-brand 와 짝). 수입 · 지출 · 증감을
// 만드는 공용 함수(krwSigned · formatAssetAmount · formatOriginalAmount · formatChartAxis · amountColor · deltaDirection)가
// 막는다 — 홈 · 가계부 · 통계 · 자산 · 매매가 모두 이 함수를 거친다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/amount_color.dart';
import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart'
    show tradeSignedKrw;
import 'package:groo_damda_app/features/budget/presentation/budget_parts.dart'
    show budgetWon;
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_format.dart'
    show recAmountColor, recAmountText;
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart'
    show statsWon;
import 'package:groo_damda_app/features/stocks/presentation/stocks_parts.dart'
    show stocksRoleTrend;
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';

/// 부호 뒤 잇는 글자(U+2060) — 부호와 통화 기호(₩ · $) 사이에서 줄이 꺾이지 않게 공용 포매터가 넣는다(sign_joiner_test).
final _wj = String.fromCharCode(0x2060);

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  for (final (loc, zero, plus, minus) in [
    ('ko', '0원', '+1,000원', '−1,000원'),
    ('en', '₩0', '+$_wj₩1,000', '−$_wj₩1,000'),
  ]) {
    group(loc, () {
      setUp(() => Intl.defaultLocale = loc);
      tearDown(() => Intl.defaultLocale = null);

      test('krwSigned — 0 은 부호를 줘도 부호 없이, 양수 · 음수는 그대로', () {
        expect(krwSigned(0, false, sign: '+', unit: true), zero);
        expect(krwSigned(0, false, sign: kMinus, unit: true), zero);
        expect(krwSigned(0, false, sign: '−', unit: true), zero);
        expect(krwSigned(0, false, sign: '+'), '0');
        expect(krwSigned(1000, false, sign: '+', unit: true), plus);
        expect(krwSigned(1000, false, sign: kMinus, unit: true), minus);
        // 음수 값 그대로(부호 없이 부르는 자리) — U+2212 하나
        expect(krwSigned(-1000, false, unit: true), minus);
        // 가리면 점만 — 0 이어도 같다(0 인지 드러내지 않는다)
        expect(krwSigned(0, true, sign: '+', unit: true), kHideMask);
      });

      test('krwSigned 를 거치는 자리 — 가계부 · 통계 · 예산 · 매매 실현손익', () {
        expect(budgetWon(0, false, sign: '+'), zero);
        expect(statsWon(0, false, sign: '+'), zero);
        expect(statsWon(0, false, sign: kMinus), zero);
        // 실현손익 — 0 이 "−0원" 이던 자리(v > 0 ? '+' : −)
        expect(tradeSignedKrw(0), zero);
        expect(tradeSignedKrw(1000), plus);
        expect(tradeSignedKrw(-1000), minus);
      });

      test('반복 거래 금액 글 — 0 은 수입 · 지출 모두 부호 없이', () {
        RecurringTransaction rec(String type, int amount) =>
            RecurringTransaction(
              rowId: 1,
              expenseType: type,
              amount: amount,
              frequency: 'MONTHLY',
            );
        expect(recAmountText(rec('INCOME', 0)), zero);
        expect(recAmountText(rec('EXPENSE', 0)), zero);
        expect(recAmountText(rec('INCOME', 1000)), plus);
        expect(recAmountText(rec('EXPENSE', 1000)), minus);
      });

      test('formatAssetAmount — 반올림해 0 이면 부호 없이', () {
        expect(formatAssetAmount(0, 'USD', loc), r'$0');
        expect(formatAssetAmount(-0.4, 'USD', loc), r'$0');
        expect(formatAssetAmount(-1.6, 'USD', loc), '−$_wj\$2');
        expect(formatAssetAmount(100, 'USD', loc), r'$100');
      });

      test('formatOriginalAmount — 자릿수에서 0 이면 부호 없이', () {
        expect(formatOriginalAmount(-0.001, 'USD', loc), r'$0.00');
        expect(formatOriginalAmount(-0.4, 'JPY', loc), '¥0');
        expect(formatOriginalAmount(-5.5, 'USD', loc), '−$_wj\$5.50');
        expect(formatOriginalAmount(5.5, 'USD', loc), r'$5.50');
      });

      test('formatChartAxis — 줄여 0 이면 부호 없이', () {
        expect(formatChartAxis(0), '0');
        expect(formatChartAxis(-0.04), '0');
        expect(formatChartAxis(-3), '${kMinus}3');
      });
    });
  }

  group('amountColor — 수입만 fg-brand, 0 · 지출 · 이체는 fg-neutral', () {
    for (final mode in Brightness.values) {
      test(mode.name, () {
        final theme = mode == Brightness.dark
            ? GrooTheme.dark()
            : GrooTheme.light();
        final c = theme.extension<PColors>()!;
        expect(amountColor(c, income: true, amount: 0), c.fgNeutral);
        expect(amountColor(c, income: true, amount: 1000), c.fgBrand);
        expect(amountColor(c, income: true, amount: -1000), c.fgBrand);
        expect(amountColor(c, income: false, amount: 1000), c.fgNeutral);
        expect(amountColor(c, income: false, amount: 0), c.fgNeutral);
        // 가린 0 은 종류 색 그대로 — 색으로 0 이 드러나지 않는다
        expect(
          amountColor(c, income: true, amount: 0, masked: true),
          c.fgBrand,
        );
        expect(c.fgNeutral, isNot(c.fgBrand));
      });
    }
  });

  testWidgets('색을 고르는 공용 함수 — 반복 거래 · 시세 등락도 0 은 fg-neutral', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final c = Theme.of(context).extension<PColors>()!;
    RecurringTransaction rec(String type, int amount) => RecurringTransaction(
      rowId: 1,
      expenseType: type,
      amount: amount,
      frequency: 'MONTHLY',
    );
    expect(recAmountColor(context, rec('INCOME', 0)), c.fgNeutral);
    expect(recAmountColor(context, rec('INCOME', 1000)), c.fgBrand);
    expect(recAmountColor(context, rec('EXPENSE', 1000)), c.fgNeutral);
    expect(stocksRoleTrend(context, 0), c.fgNeutral);
    expect(stocksRoleTrend(context, 1.2), c.fgCritical);
    expect(stocksRoleTrend(context, -1.2), c.fgInformative);
  });

  test('deltaDirection — 0 은 flat(▲ +0 이 아니다)', () {
    expect(deltaDirection(0), PDeltaDirection.flat);
    expect(deltaDirection(0.0), PDeltaDirection.flat);
    expect(deltaDirection(1), PDeltaDirection.up);
    expect(deltaDirection(-1), PDeltaDirection.down);
  });
}
