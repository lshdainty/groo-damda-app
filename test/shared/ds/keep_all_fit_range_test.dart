// groo-design #319 — 칸보다 긴 숫자 구간(숫자~숫자 · 숫자–숫자)은 구간 앞뒤 띄어쓰기 → 구간 기호(~ · – U+2013) 뒤 → 쉼표 뒤
// (숫자 하나가 칸보다 길 때만) → 칸 끝 차례로 꺾는다. 기호는 앞 줄 끝에 남고 뒤 숫자는 새 줄 맨 앞에서 시작한다 —
// "6,172,701–" / "6,172,800"(틀린 모양 "6,172,701–6," / "172,800"). 칸에 드는 구간("11~20" · "1,231–1,240")은 한 덩이다.
//
// 웹 기대값 — 크로미움에서 같은 글 · 칸 폭 · 글자 크기로 잰 줄(Google Chrome 159.0.8154.112 headless, Pretendard Variable 400,
// word-break: keep-all; overflow-wrap: break-word). 금액 낱말은 withCommaBreaks 상자(inline-block max-w-full, 쉼표 뒤 <wbr>),
// 구간은 기호 뒤 <wbr> 로 나눈 숫자마다 같은 상자. min-content 는 기호 뒤 <wbr> 만 둔 글(쉼표 뒤 자리 없음)로 잰 값이다.
//
// 칸 폭은 100% 칸 90 · 60 · 200 에 상당하는 폭 — 글자 크기 배율을 곱한다(AX5 53/17 은 280.6 · 187.1 · 623.5).
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);
const _style = PTypography.t5;

String _fit(String text, TextScaler scaler, double column) => keepAllFit(
  text,
  style: _style,
  scaler: scaler,
  maxWidth: scaler.scale(column),
);

/// 맞춘 글을 칸 폭으로 놓았을 때의 줄(이음 문자 · 너비 0 공백은 걷는다).
List<String> _lines(String text, TextScaler scaler, double column) {
  final fit = _fit(text, scaler, column);
  final tp = TextPainter(
    text: TextSpan(text: fit, style: _style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: scaler.scale(column));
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

double _minContent(String shown, TextScaler scaler) => keepAllMinContent(
  TextSpan(text: shown, style: _style),
  scaler: scaler,
)!;

/// 크로미움 실측 줄 — (글, 칸) → 줄. 100% · AX5 가 같다.
final Map<(String, double), List<String>> _web = {
  ('6,172,701–6,172,800', 90): ['6,172,701–', '6,172,800'],
  ('6,172,701–6,172,800', 60): ['6,172,', '701–', '6,172,', '800'],
  ('6,172,701–6,172,800', 200): ['6,172,701–6,172,800'],
  ('6,172,701~6,172,800', 90): ['6,172,701~', '6,172,800'],
  ('6,172,701~6,172,800', 60): ['6,172,', '701~', '6,172,', '800'],
  ('6,172,701~6,172,800', 200): ['6,172,701~6,172,800'],
  ('1,231–1,240', 90): ['1,231–1,240'],
  ('1,231–1,240', 60): ['1,231–', '1,240'],
  ('1,231–1,240', 200): ['1,231–1,240'],
  ('11~20', 90): ['11~20'],
  ('11~20', 60): ['11~20'],
  ('11~20', 200): ['11~20'],
  ('Rows 6,172,701–6,172,800', 90): ['Rows', '6,172,701–', '6,172,800'],
  ('Rows 6,172,701–6,172,800', 60): ['Rows', '6,172,', '701–', '6,172,', '800'],
  ('Rows 6,172,701–6,172,800', 200): ['Rows 6,172,701–6,172,800'],
  ('Rows 1,231–1,240', 90): ['Rows', '1,231–1,240'],
  ('Rows 1,231–1,240', 60): ['Rows', '1,231–', '1,240'],
  ('Rows 1,231–1,240', 200): ['Rows 1,231–1,240'],
  // 금액 — 기존 결과 그대로(구간 기호가 없다)
  ('Limit 1,234,567,890,123,456', 90): [
    'Limit',
    '1,234,567,',
    '890,123,',
    '456',
  ],
  ('Limit 1,234,567,890,123,456', 60): [
    'Limit',
    '1,234,',
    '567,',
    '890,',
    '123,456',
  ],
  ('Limit 1,234,567,890,123,456', 200): ['Limit', '1,234,567,890,123,456'],
};

/// 크로미움 실측 min-content(기호 뒤 <wbr>) — (글) → (100%, AX5).
const Map<String, (double, double)> _webMin = {
  '6,172,701–6,172,800': (73.86, 230.23),
  '6,172,701~6,172,800': (76.36, 238.03),
  '1,231–1,240': (44.30, 138.08),
  '11~20': (24.06, 75.02),
  'Rows 1,231–1,240': (44.28, 138.08),
  'Rows 6,172,701–6,172,800': (73.84, 230.23),
};

void main() {
  setUpAll(loadRealFonts);

  group('긴 숫자 구간은 구간 기호 뒤에서 먼저 꺾는다 — 웹(크로미움)과 같은 줄', () {
    for (final MapEntry(key: (text, column), value: web) in _web.entries) {
      for (final (name, scaler) in [
        ('100%', TextScaler.noScaling),
        ('AX5', _ax5),
      ]) {
        test('"$text" · 칸 $column · $name', () {
          expect(_lines(text, scaler, column), web);
        });
      }
    }
  });

  group('칸에 드는 구간은 한 덩이 — keepAll 그대로', () {
    for (final text in [
      '11~20',
      '1,231–1,240',
      '6,172,701–6,172,800',
      '6,172,701~6,172,800',
    ]) {
      test(text, () {
        expect(_fit(text, TextScaler.noScaling, 200), keepAll(text));
        expect(_fit(text, _ax5, 200), keepAll(text));
      });
    }

    test('구간 기호 뒤에 끊는 자리를 두는 것은 긴 구간뿐이다', () {
      final zwsp = String.fromCharCode(0x200B);
      expect(_fit('1,231–1,240', _ax5, 90).contains('–$zwsp'), isFalse);
      // 두 숫자가 칸에 들면 기호 뒤는 끊는 자리(너비 0 공백), 쉼표 뒤는 그대로 잇는다
      expect(
        _fit('1,231–1,240', _ax5, 60),
        '${keepAll('1,231–')}$zwsp${keepAll('1,240')}',
      );
    });
  });

  group('ko · 100% 보통 문구는 그대로', () {
    for (final text in [
      '1~10위 종목을 보여 줘요',
      '10월 1일~10월 31일 거래',
      '11~20 / 120건',
      '한도 1,000,000원',
      '이체 100,000원',
    ]) {
      test(text, () {
        expect(
          keepAllFit(
            text,
            style: _style,
            scaler: TextScaler.noScaling,
            maxWidth: 354,
          ),
          keepAll(text),
        );
      });
    }

    test('기호 앞이 글자인 날짜 구간은 기존 규칙(keepAllRange) 그대로', () {
      const word = '2026년10월1일~2026년10월31일';
      expect(_fit(word, _ax5, 90), keepAllRange(word));
    });
  });

  group('min-content — 웹(기호 뒤 <wbr>)과 같은 조각 폭', () {
    for (final MapEntry(key: text, value: (plain, ax5)) in _webMin.entries) {
      test(text, () {
        expect(
          _minContent(keepAll(text), TextScaler.noScaling),
          closeTo(plain, 0.1),
        );
        expect(_minContent(keepAll(text), _ax5), closeTo(ax5, 0.1));
        // 이음 문자 없는 원래 글 · 맞춘 글(숫자가 칸에 드는 폭 — 쉼표 뒤 자리 없음)도 같다
        expect(_minContent(text, _ax5), closeTo(ax5, 0.1));
        expect(_minContent(_fit(text, _ax5, 90), _ax5), closeTo(ax5, 0.1));
      });
    }

    test('구간이 아닌 글은 그대로 — 금액(쉼표 뒤 자리 없는 keepAll 글)은 낱말 폭', () {
      expect(
        _minContent(
          keepAll('Limit 1,234,567,890,123,456'),
          TextScaler.noScaling,
        ),
        closeTo(163.95, 0.1),
      );
    });
  });
}
