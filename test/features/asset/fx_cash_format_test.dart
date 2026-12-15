// 외화 예수금(2-C) 표기 · 입력 — 금액 · 환율은 서버 BigDecimal 이라 문자열 그대로 다듬는다(double 을 거치지 않는다).
// 음수가 정상이고(마이너스 예수금), USD 는 센트(소수 2자리)까지다.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';

/// 부호 뒤 잇는 글자(U+2060) — 부호와 통화 기호(₩ · $) 사이에서 줄이 꺾이지 않게 공용 포매터가 넣는다(sign_joiner_test).
final _wj = String.fromCharCode(0x2060);

void main() {
  group('formatFxAmount — 통화 자릿수 · 부호', () {
    test('센트까지 늘 두 자리', () {
      expect(formatFxAmount('1234.56', 'USD'), r'$1,234.56');
      expect(formatFxAmount('10', 'USD'), r'$10.00');
      expect(formatFxAmount('0.5', 'USD'), r'$0.50');
      expect(formatFxAmount('0', 'USD'), r'$0.00');
    });

    test('음수는 기호 앞 U+2212', () {
      expect(formatFxAmount('-10.5', 'USD'), '−$_wj\$10.50');
      expect(formatFxAmount('-1185.79', 'USD'), '−$_wj\$1,185.79');
    });

    test('서버 8자리 꼴은 통화 자릿수로 HALF_UP', () {
      expect(formatFxAmount('1234.56000000', 'USD'), r'$1,234.56');
      expect(formatFxAmount('0.005', 'USD'), r'$0.01');
      expect(formatFxAmount('-0.005', 'USD'), '−$_wj\$0.01');
      expect(formatFxAmount('0.004', 'USD'), r'$0.00');
    });

    test('plus 는 양수에만 +', () {
      expect(formatFxAmount('12', 'USD', plus: true), '+$_wj\$12.00');
      expect(formatFxAmount('-12', 'USD', plus: true), '−$_wj\$12.00');
      expect(formatFxAmount('0', 'USD', plus: true), r'$0.00');
    });

    test('천만 달러 이상도 자릿수가 흔들리지 않는다(double 아님)', () {
      expect(formatFxAmount('12345678901.23', 'USD'), r'$12,345,678,901.23');
    });

    test('못 읽으면 —', () {
      expect(formatFxAmount(null, 'USD'), '—');
      expect(formatFxAmount('abc', 'USD'), '—');
    });
  });

  group('입력 정규화 — 부호 허용 금액', () {
    test('맨 앞 빼기 하나 · 소수점 하나 · 자릿수 자르기', () {
      expect(sanitizeSignedDecimal('-12.345', maxDecimals: 2), '-12.34');
      expect(sanitizeSignedDecimal('1-2', maxDecimals: 2), '12');
      expect(sanitizeSignedDecimal('1.2.3', maxDecimals: 2), '1.23');
      expect(sanitizeSignedDecimal('1,234.5', maxDecimals: 2), '1234.5');
      expect(sanitizeSignedDecimal('-', maxDecimals: 2), '-');
      expect(sanitizeSignedDecimal('3.', maxDecimals: 2), '3.');
    });

    test('signed:false 면 빼기를 버린다', () {
      expect(
        sanitizeSignedDecimal('-5.25', maxDecimals: 2, signed: false),
        '5.25',
      );
    });

    test('요청 문자열 — 중간 상태를 서버가 읽는 꼴로', () {
      expect(signedDecimalText('-10.50'), '-10.50');
      expect(signedDecimalText('3.'), '3');
      expect(signedDecimalText('.5'), '0.5');
      expect(signedDecimalText('-.5'), '-0.5');
      expect(signedDecimalText('-0'), '0');
      expect(signedDecimalText('007'), '7');
      expect(signedDecimalText('-'), isNull);
      expect(signedDecimalText(''), isNull);
      expect(signedDecimalText('12.345', maxDecimals: 2), '12.34');
    });

    test('formatter 가 키 입력마다 다듬는다', () {
      const f = SignedDecimalInputFormatter(maxDecimals: 2);
      final out = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '-1.234',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(out.text, '-1.23');
      expect(out.selection.baseOffset, 5);
    });
  });

  group('원화 어림 · 환율 표기', () {
    test('round(금액 × 환율) HALF_UP — 서버 FxCashApiControllerTest 값과 같다', () {
      expect(fxKrwEstimate('1234.56', '1385.5'), 1710483);
      expect(fxKrwEstimate('1234.56000000', '1385.500000'), 1710483);
      // 0.5 는 0 에서 먼 쪽
      expect(fxKrwEstimate('0.01', '50'), 1);
      expect(fxKrwEstimate('-0.01', '50'), -1);
      expect(fxKrwEstimate('-10.5', '1300'), -13650);
      expect(fxKrwEstimate(null, '1300'), isNull);
      expect(fxKrwEstimate('10', ''), isNull);
    });

    test('환율 — 뒤 0 을 떼고 천단위 쉼표', () {
      expect(formatFxRate('1385.500000'), '1,385.5');
      expect(formatFxRate('1400'), '1,400');
      expect(formatFxRate(null), '—');
      expect(decimalTrim('10.00'), '10');
      expect(decimalTrim('-0.50'), '-0.5');
    });

    test('decimalPositive — 0 초과만', () {
      expect(decimalPositive('0.01'), isTrue);
      expect(decimalPositive('0'), isFalse);
      expect(decimalPositive('-1'), isFalse);
      expect(decimalPositive(null), isFalse);
    });
  });
}
