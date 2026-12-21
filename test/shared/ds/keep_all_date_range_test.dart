// 날짜 구간(웹 #792 ds DateRangeText · DESIGN.md 날짜 구간) — 앞 날짜는 기호까지 한 덩어리, 뒤 날짜도 한 덩어리로 다니고 줄은
// 기호 뒤에서 먼저 바뀐다. 한 덩어리가 칸보다 넓을 때만 그 날짜 안의 띄어쓰기에서 바뀐다(새 줄 맨 앞에서 시작하고 뒤 말도 새 줄).
// 앱은 두 끝 안 띄어쓰기를 U+00A0 로 묶은 한 낱말(joinDateRange) — keepAll 이 기호 뒤를 끊는 자리로, keepAllFit 이 칸보다 넓은
// 덩어리를 연다.
//
// 웹 기대값 — 크로미움 141(headless, 앱에 묶인 PretendardVariable 400, word-break: keep-all)에서 웹 origin/main
// DateRangeText 앞뒤에 글을 붙여 그려 잰 줄. 칸 폭마다 같은 줄 모양이 이어지는 폭의 가운데를 골랐다. 앞 날짜 덩어리가 칸보다
// 넓으면 웹은 기호 앞에서 꺾어 "~" 를 줄 첫머리에 두는데(keep-all 이 글자 · 기호 사이를 연다), 앱은 규칙대로 기호를 앞 줄 끝에
// 둔다 — 그 폭은 넣지 않았다.
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/real_fonts.dart';

/// 맞춘 글을 칸 폭으로 놓았을 때의 줄(이음 문자 · 너비 0 공백은 걷고, U+00A0 은 띄어쓰기로 본다).
List<String> _lines(String text, TextStyle style, double column) {
  const scaler = TextScaler.noScaling;
  final fit = keepAllFit(text, style: style, scaler: scaler, maxWidth: column);
  final tp = TextPainter(
    text: TextSpan(text: fit, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: column);
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(
      withoutJoiners(
        fit.substring(r.start, r.end),
      ).replaceAll('\u00a0', ' ').trim(),
    );
    start = r.end;
    while (start < fit.length && (fit[start] == ' ' || fit[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return [
    for (final l in out)
      if (l.isNotEmpty) l,
  ];
}

/// 크로미움 실측 줄 — (앞 글, 앞 날짜, 기호, 뒤 날짜, 뒤 글, 글자 크기, 칸 폭) → 줄.
const Map<(String, String, String, String, String, int, int), List<String>>
_web = {
  ('', '11월 29일', '~', '12월 2일', '', 16, 51): ['11월', '29일~', '12월', '2일'],
  ('', '11월 29일', '~', '12월 2일', '', 16, 61): ['11월', '29일~', '12월 2일'],
  ('', '11월 29일', '~', '12월 2일', '', 16, 104): ['11월 29일~', '12월 2일'],
  ('', '11월 29일', '~', '12월 2일', '', 13, 43): ['11월', '29일~', '12월', '2일'],
  ('', '11월 29일', '~', '12월 2일', '', 13, 50): ['11월', '29일~', '12월 2일'],
  ('', '11월 29일', '~', '12월 2일', '', 13, 84): ['11월 29일~', '12월 2일'],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 16, 51): [
    '종일 ·',
    '11월',
    '29일~',
    '12월',
    '2일',
    '· 우리',
    '가족',
  ],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 16, 61): [
    '종일 ·',
    '11월',
    '29일~',
    '12월 2일',
    '· 우리',
    '가족',
  ],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 16, 86): [
    '종일 ·',
    '11월 29일~',
    '12월 2일 ·',
    '우리 가족',
  ],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 13, 43): [
    '종일 ·',
    '11월',
    '29일~',
    '12월',
    '2일',
    '· 우리',
    '가족',
  ],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 13, 50): [
    '종일 ·',
    '11월',
    '29일~',
    '12월 2일',
    '· 우리',
    '가족',
  ],
  ('종일 · ', '11월 29일', '~', '12월 2일', ' · 우리 가족', 13, 70): [
    '종일 ·',
    '11월 29일~',
    '12월 2일 ·',
    '우리 가족',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 16, 53): [
    'All day',
    '·',
    'Nov',
    '29–',
    'Dec 2 ·',
    'Family',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 16, 80): [
    'All day ·',
    'Nov 29–',
    'Dec 2 ·',
    'Family',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 16, 106): [
    'All day ·',
    'Nov 29–Dec 2',
    '· Family',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 13, 65): [
    'All day ·',
    'Nov 29–',
    'Dec 2 ·',
    'Family',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 13, 86): [
    'All day ·',
    'Nov 29–Dec 2',
    '· Family',
  ],
  ('All day · ', 'Nov 29', '–', 'Dec 2', ' · Family', 13, 93): [
    'All day ·',
    'Nov 29–Dec 2 ·',
    'Family',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 16, 51): [
    'Sun,',
    'Nov',
    '29–',
    'Wed,',
    'Dec 2',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 16, 75): [
    'Sun, Nov',
    '29–',
    'Wed, Dec',
    '2',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 16, 89): [
    'Sun, Nov',
    '29–',
    'Wed, Dec 2',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 13, 44): [
    'Sun,',
    'Nov',
    '29–',
    'Wed,',
    'Dec 2',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 13, 61): [
    'Sun, Nov',
    '29–',
    'Wed, Dec',
    '2',
  ],
  ('', 'Sun, Nov 29', '–', 'Wed, Dec 2', '', 13, 72): [
    'Sun, Nov',
    '29–',
    'Wed, Dec 2',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 16, 51): [
    'Dec',
    '29,',
    '2025–',
    'Jan 4,',
    '2026',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 16, 71): [
    'Dec 29,',
    '2025–',
    'Jan 4,',
    '2026',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 16, 95): [
    'Dec 29,',
    '2025–',
    'Jan 4, 2026',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 13, 57): [
    'Dec 29,',
    '2025–',
    'Jan 4,',
    '2026',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 13, 77): [
    'Dec 29,',
    '2025–',
    'Jan 4, 2026',
  ],
  ('', 'Dec 29, 2025', '–', 'Jan 4, 2026', '', 13, 120): [
    'Dec 29, 2025–',
    'Jan 4, 2026',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 16, 60): [
    '2025년',
    '12월',
    '29일~',
    '2026년',
    '1월 4일',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 16, 82): [
    '2025년',
    '12월 29일~',
    '2026년 1월',
    '4일',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 16, 95): [
    '2025년 12월',
    '29일~',
    '2026년 1월',
    '4일',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 13, 49): [
    '2025년',
    '12월',
    '29일~',
    '2026년',
    '1월 4일',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 13, 66): [
    '2025년',
    '12월 29일~',
    '2026년 1월',
    '4일',
  ],
  ('', '2025년 12월 29일', '~', '2026년 1월 4일', '', 13, 78): [
    '2025년 12월',
    '29일~',
    '2026년 1월',
    '4일',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 16, 50): [
    '10월',
    '25일',
    '(토)~',
    '10월',
    '27일',
    '(월)',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 16, 64): [
    '10월',
    '25일',
    '(토)~',
    '10월',
    '27일 (월)',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 16, 82): [
    '10월 25일',
    '(토)~',
    '10월 27일',
    '(월)',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 13, 45): [
    '10월',
    '25일',
    '(토)~',
    '10월',
    '27일',
    '(월)',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 13, 66): [
    '10월 25일',
    '(토)~',
    '10월 27일',
    '(월)',
  ],
  ('', '10월 25일 (토)', '~', '10월 27일 (월)', '', 13, 82): [
    '10월 25일',
    '(토)~',
    '10월 27일 (월)',
  ],
  ('', '10월 1일', '~', '10월 31일', '', 16, 48): ['10월', '1일~', '10월', '31일'],
  ('', '10월 1일', '~', '10월 31일', '', 16, 98): ['10월 1일~', '10월 31일'],
  ('', '10월 1일', '~', '10월 31일', '', 16, 226): ['10월 1일~10월 31일'],
  ('', '10월 1일', '~', '10월 31일', '', 13, 80): ['10월 1일~', '10월 31일'],
  ('', '10월 1일', '~', '10월 31일', '', 13, 213): ['10월 1일~10월 31일'],
  ('', 'Oct 1', '–', '31', '', 16, 53): ['Oct 1–', '31'],
  ('', 'Oct 1', '–', '31', '', 16, 191): ['Oct 1–31'],
  ('', 'Oct 1', '–', '31', '', 13, 45): ['Oct 1–', '31'],
  ('', 'Oct 1', '–', '31', '', 13, 185): ['Oct 1–31'],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    16,
    53,
  ): [
    '12월',
    '1일~',
    '12월',
    '31일',
    '기간의',
    '거래예',
    '요. 매달',
    '같은',
    '이름으',
    '로',
    '나가는',
    '돈은 한',
    '줄로',
    '묶여',
    '있어요.',
  ],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    16,
    70,
  ): [
    '12월 1일~',
    '12월 31일',
    '기간의',
    '거래예요.',
    '매달 같은',
    '이름으로',
    '나가는',
    '돈은 한',
    '줄로 묶여',
    '있어요.',
  ],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    16,
    84,
  ): [
    '12월 1일~',
    '12월 31일',
    '기간의',
    '거래예요.',
    '매달 같은',
    '이름으로',
    '나가는 돈은',
    '한 줄로 묶여',
    '있어요.',
  ],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    13,
    56,
  ): [
    '12월 1일~',
    '12월 31일',
    '기간의',
    '거래예요.',
    '매달 같은',
    '이름으로',
    '나가는',
    '돈은 한',
    '줄로 묶여',
    '있어요.',
  ],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    13,
    68,
  ): [
    '12월 1일~',
    '12월 31일',
    '기간의',
    '거래예요.',
    '매달 같은',
    '이름으로',
    '나가는 돈은',
    '한 줄로 묶여',
    '있어요.',
  ],
  (
    '',
    '12월 1일',
    '~',
    '12월 31일',
    ' 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.',
    13,
    80,
  ): [
    '12월 1일~',
    '12월 31일',
    '기간의',
    '거래예요. 매달',
    '같은 이름으로',
    '나가는 돈은 한',
    '줄로 묶여',
    '있어요.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    16,
    71,
  ): [
    'Transacti',
    'ons in',
    'Dec 1–31.',
    'Items',
    'with the',
    'same',
    'name are',
    'grouped.',
    'Balances',
    'don\'t',
    'change.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    16,
    79,
  ): [
    'Transactio',
    'ns in',
    'Dec 1–31.',
    'Items with',
    'the same',
    'name are',
    'grouped.',
    'Balances',
    'don\'t',
    'change.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    16,
    87,
  ): [
    'Transaction',
    's in Dec 1–',
    '31. Items',
    'with the',
    'same name',
    'are',
    'grouped.',
    'Balances',
    'don\'t',
    'change.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    13,
    65,
  ): [
    'Transactio',
    'ns in',
    'Dec 1–31.',
    'Items with',
    'the same',
    'name are',
    'grouped.',
    'Balances',
    'don\'t',
    'change.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    13,
    99,
  ): [
    'Transactions in',
    'Dec 1–31. Items',
    'with the same',
    'name are',
    'grouped.',
    'Balances don\'t',
    'change.',
  ],
  (
    'Transactions in ',
    'Dec 1',
    '–',
    '31',
    '. Items with the same name are grouped. Balances don\'t change.',
    13,
    114,
  ): [
    'Transactions in',
    'Dec 1–31. Items',
    'with the same',
    'name are grouped.',
    'Balances don\'t',
    'change.',
  ],
};

void main() {
  setUpAll(loadRealFonts);

  test('joinDateRange — 두 끝 안 띄어쓰기를 묶고, keepAll 이 기호 뒤만 연다', () {
    final shown = joinDateRange('11월 29일', '~', '12월 2일');
    expect(shown, '11월\u00a029일~12월\u00a02일');
    final kept = keepAll(shown);
    expect(kept, contains('~\u200b1'));
    expect(withoutJoiners(kept), shown);
    expect(keepAll(kept), kept); // 멱등
    // 숫자 구간 · 메타 구분 뒤 U+00A0 은 그대로(기호 뒤를 늘 열지는 않는다)
    expect(keepAll('3개월~6개월간'), isNot(contains('\u200b')));
    expect(keepAll('가족\u00a0· 1일~30일'), isNot(contains('\u200b')));
  });

  test('웹과 같은 줄 — 기호 뒤에서 먼저, 칸보다 넓은 날짜만 안에서', () {
    for (final MapEntry(
          key: (pre, start, sep, end, post, size, column),
          value: want,
        )
        in _web.entries) {
      final style = size == 16 ? PTypography.t5 : PTypography.t3;
      expect(
        _lines(
          '$pre${joinDateRange(start, sep, end)}$post',
          style,
          column.toDouble(),
        ),
        want,
        reason: '"$pre[$start$sep$end]$post" $size @$column',
      );
    }
  });
}
