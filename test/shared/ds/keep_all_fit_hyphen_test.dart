// groo-design #307 Typography 규칙 ① — 한 줄보다 긴 낱말을 나눌 때 하이픈(U+002D) 뒤를 먼저 줄바꿈 자리로 쓴다(웹 UAX #14 —
// keep-all + break-word 는 "already-" / "recorded" 로 꺾는다). 그래도 한 줄보다 긴 조각만 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다.
//
// 지키는 것: 붙임표 없는 낱말은 그대로, 맨 앞 하이픈(음수 "-1,000") · 숫자 앞 하이픈 · 잇기 글자(U+2060 · U+00A0)로 묶인 자리 ·
// U+2011(끊기지 않는 하이픈)은 줄바꿈 자리가 아니고, 금액 상자 · 구간 기호(~ · –) 규칙도 그대로다. 칸에 드는 낱말은 keepAll 그대로다.
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);
final _zwsp = String.fromCharCode(0x200B);

String _fit(
  String text, {
  TextStyle style = PTypography.t5,
  double width = 286,
  TextScaler scaler = _ax5,
}) => keepAllFit(text, style: style, scaler: scaler, maxWidth: width);

/// 맞춘 글을 칸 폭으로 놓았을 때의 줄(이음 문자 · 너비 0 공백은 걷는다).
List<String> _lines(
  String text, {
  TextStyle style = PTypography.t5,
  double width = 286,
}) {
  final fit = _fit(text, style: style, width: width);
  final tp = TextPainter(
    text: TextSpan(text: fit, style: style),
    textDirection: TextDirection.ltr,
    textScaler: _ax5,
  )..layout(maxWidth: width);
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(withoutJoiners(fit.substring(r.start, r.end)).trim());
    start = r.end;
    while (start < fit.length && (fit[start] == ' ' || fit[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return out;
}

void main() {
  setUpAll(loadRealFonts);

  group('하이픈 뒤가 먼저 꺾는 자리 — 긴 낱말만', () {
    test(
      '긴 낱말 "already-recorded" 는 하이픈 뒤에 끊는 자리를 두고, 첫 조각이 칸에 들면 앞 낱말 줄에 이어 선다',
      () {
        const text = 'All already-recorded transactions';
        expect(
          _fit(text),
          '${keepAll('All')} ${keepAll('already-')}$_zwsp${keepAll('recorded')} '
          '${keepAll('transactions')}',
        );
        expect(_lines(text), ['All already-', 'recorded', 'transactions']);
      },
    );

    test('칸에 드는 하이픈 낱말은 keepAll 그대로(끊는 자리를 더하지 않는다)', () {
      const text = 'All already-recorded transactions';
      expect(_fit(text, scaler: TextScaler.noScaling), keepAll(text));
      expect(_fit('Move to-dos', width: 354), keepAll('Move to-dos'));
    });

    test('하이픈 조각도 한 줄보다 길면 그 조각만 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다', () {
      const text = 'All super-internationalizationally';
      expect(
        _fit(text),
        '${keepAll('All')} ${keepAll('super-')}\n'
        '${keepAll('internationalizationally')}',
      );
    });

    test('첫 조각이 한 줄보다 길면 낱말 앞에서 새 줄(붙임표 없는 긴 낱말과 같다)', () {
      const text = 'All internationalizationally-done';
      expect(
        _fit(text),
        '${keepAll('All')}\n${keepAll('internationalizationally-')}$_zwsp'
        '${keepAll('done')}',
      );
    });
  });

  group('줄바꿈 자리가 아닌 하이픈 — 기존 잇기 처리는 그대로', () {
    test('맨 앞 하이픈(음수 · 기호)은 자리가 아니다', () {
      const word = '-abcdefghijklmnopqrstuvwxyz';
      expect(_fit('All $word').contains('-$_zwsp'), isFalse);
    });

    test('숫자 앞 하이픈(10-20 · UAX #14 LB25)은 자리가 아니다', () {
      const word = 'abcdefghijklmnopqrst10-20uvwxyz';
      expect(_fit('All $word').contains('-$_zwsp'), isFalse);
    });

    test('잇기 글자(U+2060)가 붙은 하이픈은 자리가 아니다', () {
      final word = 'abcdefghijklmnop-${String.fromCharCode(0x2060)}qrstuvwxyz';
      expect(_fit('All $word').contains('-$_zwsp'), isFalse);
      expect(_fit('All $word').contains(_zwsp), isFalse);
    });

    test('U+2011(끊기지 않는 하이픈)은 하이픈이 아니라 그대로 묶인다', () {
      final word = 'abcdefghij${String.fromCharCode(0x2011)}klmnopqrstuvwxyz';
      expect(_fit('All $word').contains(_zwsp), isFalse);
    });

    test('숫자와 단위를 잇는 U+00A0 은 그대로 묶인다("3 to-dos")', () {
      final text = 'Move 3${String.fromCharCode(0x00A0)}to-dos';
      expect(_fit(text, width: 354), keepAll(text));
      // 칸이 좁아 낱말이 길어져도 숫자와 단위 사이는 끊는 자리가 아니다
      final narrow = _fit(text, width: 120);
      final at = narrow.indexOf('3');
      final unit = narrow.indexOf('t', at);
      expect(
        narrow.substring(at, unit).contains(RegExp('[\u200B\n ]')),
        isFalse,
      );
    });

    test('금액 상자 — 맨 앞 하이픈 금액은 하이픈이 아니라 쉼표 규칙(keepAllRange)', () {
      const word = '-123,456,789,012,345,678원';
      expect(_fit(word, width: 200), keepAllRange(word));
    });

    test('구간 기호(~ · –) 낱말은 구간 기호 규칙(keepAllRange)', () {
      const word = 'abcdefghijk-lmnop~qrstuvwxyz-abcdefg';
      expect(_fit(word), keepAllRange(word));
    });
  });

  group('붙임표 없는 긴 낱말은 그대로 — 웹(크로미움)과 같은 줄', () {
    // 크로미움에서 같은 글 · 칸 폭 · 글자 크기(× 53/17) · 굵기로 잰 줄(Google Chrome 159.0.8154.112 headless,
    // Pretendard Variable, word-break: keep-all; overflow-wrap: break-word)
    test('카드 머리 제목(t5 · 700 · 362)', () {
      expect(
        _lines(
          'Your internationalization settings',
          style: PTypography.t5.copyWith(fontWeight: FontWeight.w700),
          width: 362,
        ),
        ['Your', 'internationaliz', 'ation settings'],
      );
    });

    test('메뉴 시트 줄 이름(t5 · 286)', () {
      expect(_lines('Your internationalization settings'), [
        'Your',
        'international',
        'ization',
        'settings',
      ]);
    });

    test('콜아웃 본문(t4 · 306)', () {
      expect(
        _lines(
          'Review your internationalization settings first.',
          style: PTypography.t4,
          width: 306,
        ),
        ['Review your', 'internationaliza', 'tion settings', 'first.'],
      );
    });
  });
}
