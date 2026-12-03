// 소수 숫자 칸의 천 단위 쉼표 — groo-design input.md 「숫자 · 금액」 "쓰는 동안 천 단위 쉼표를 넣습니다"(숫자 칸 전체).
//
// 외화 예수금 금액 · 보유 수량 · 환율 · 매매 시트의 $ 금액 · 수수료 · 적용 환율 · 수량이 대상이다. 소수는 그대로 받고(1,234.56 ·
// 0.05 · 1,385.5), 음수 부호도 지킨다. 쉼표는 화면 글에만 있다 — 서버로 보내는 글(signedDecimalText · holdingQtyText)에는 없다.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/format/amount_input_formatter.dart';
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';

/// [old] 칸에서 캐럿 자리 [at] 에 [typed] 를 넣은 편집 한 번.
TextEditingValue _type(
  TextInputFormatter f,
  TextEditingValue old,
  String typed, {
  int? at,
}) {
  final pos = at ?? old.selection.extentOffset;
  final text = old.text.replaceRange(pos, pos, typed);
  return f.formatEditUpdate(
    old,
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: pos + typed.length),
    ),
  );
}

/// [old] 칸에서 캐럿 앞 한 글자를 지운다(백스페이스).
TextEditingValue _backspace(TextInputFormatter f, TextEditingValue old) {
  final pos = old.selection.extentOffset;
  return f.formatEditUpdate(
    old,
    TextEditingValue(
      text: old.text.replaceRange(pos - 1, pos, ''),
      selection: TextSelection.collapsed(offset: pos - 1),
    ),
  );
}

/// 빈 칸에서 [keys] 를 한 글자씩 끝에 친다.
TextEditingValue _typeAll(TextInputFormatter f, String keys) {
  var v = TextEditingValue.empty;
  for (final k in keys.split('')) {
    v = _type(f, v, k, at: v.text.length);
  }
  return v;
}

void main() {
  test('groupDecimal — 정수부만 쉼표, 소수 · 부호 · 입력 중 모양은 그대로', () {
    expect(groupDecimal('1234.56'), '1,234.56');
    expect(groupDecimal('0.05'), '0.05');
    expect(groupDecimal('1385.5'), '1,385.5');
    expect(groupDecimal('-1234.5'), '-1,234.5');
    expect(groupDecimal('-123'), '-123');
    expect(groupDecimal('-123456'), '-123,456');
    expect(groupDecimal('1234567'), '1,234,567');
    expect(groupDecimal('-'), '-');
    expect(groupDecimal('3.'), '3.');
    expect(groupDecimal('1,2,34.5'), '1,234.5', reason: '쉼표는 걷고 다시 찍는다');
    expect(groupDecimal(''), '');
  });

  group('외화 금액(부호 · 2자리)', () {
    const f = SignedDecimalInputFormatter(maxDecimals: 2);

    test('쓰는 동안 쉼표 — 캐럿은 끝', () {
      final v = _typeAll(f, '-1234.567');
      expect(v.text, '-1,234.56');
      expect(v.selection.extentOffset, v.text.length);
      expect(signedDecimalText(v.text, maxDecimals: 2), '-1234.56');
    });

    test('가운데에 끼워 넣어도 캐럿은 친 글자 바로 뒤', () {
      // "1,234|" 에서 캐럿을 1 뒤에 두고 5 → "15,234", 캐럿은 5 뒤(2)
      const old = TextEditingValue(
        text: '1,234',
        selection: TextSelection.collapsed(offset: 1),
      );
      final v = _type(f, old, '5');
      expect(v.text, '15,234');
      expect(v.selection.extentOffset, 2);
      // "123|,456" 에서 7 → "1,237,456", 캐럿은 7 뒤(5)
      const old2 = TextEditingValue(
        text: '123,456',
        selection: TextSelection.collapsed(offset: 3),
      );
      final v2 = _type(f, old2, '7');
      expect(v2.text, '1,237,456');
      expect(v2.selection.extentOffset, 5);
    });

    test('지우면 쉼표가 빠지고 캐럿은 지운 자리', () {
      const old = TextEditingValue(
        text: '1,234',
        selection: TextSelection.collapsed(offset: 5),
      );
      final v = _backspace(f, old);
      expect(v.text, '123');
      expect(v.selection.extentOffset, 3);
      // 쉼표 바로 뒤에서 지우면 그 앞 숫자는 남고(쉼표만 지운 꼴) 다시 찍힌다
      const old2 = TextEditingValue(
        text: '1,234',
        selection: TextSelection.collapsed(offset: 2),
      );
      final v2 = _backspace(f, old2);
      expect(v2.text, '1,234');
      expect(v2.selection.extentOffset, 1);
    });

    test('부호 없는 칸(매매 금액 · 수수료 · 환율 6자리)은 빼기를 버린다', () {
      const rate = SignedDecimalInputFormatter(maxDecimals: 6, signed: false);
      final v = _typeAll(rate, '-1385.5');
      expect(v.text, '1,385.5');
      expect(signedDecimalText(v.text, maxDecimals: 6), '1385.5');
    });

    test('붙여 넣은 쉼표 글도 받아 다시 찍는다', () {
      final v = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '12,34567.8',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );
      expect(v.text, '1,234,567.8');
      expect(v.selection.extentOffset, v.text.length);
    });
  });

  group('보유 수량', () {
    const f = HoldingQtyInputFormatter();

    test('쓰는 동안 쉼표, 소수는 그대로 — 보낼 때는 쉼표가 없다', () {
      final v = _typeAll(f, '12345.678');
      expect(v.text, '12,345.678');
      expect(holdingQtyText(v.text), '12345.678');
      expect(_typeAll(f, '0.05').text, '0.05');
      expect(_typeAll(f, '3.').text, '3.', reason: '소수점을 찍는 중간 모양');
    });
  });
}
