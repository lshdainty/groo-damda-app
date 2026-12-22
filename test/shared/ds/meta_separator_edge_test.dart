// 구분 "·" 는 앞 항목 끝 낱말에 붙어 줄 끝에 남는다 — 줄 첫머리에 오거나 칸 밖으로 넘치지 않는다(groo-design #325 · #326, 웹 #795 ·
// #797 · #798 의 앱 짝). 앞 항목이 금액 · 숫자 구간 · 날짜 구간으로 끝나도 같다: 끝 낱말을 뒤 구분 머리("\u00a0·")까지 한 덩이로
// 재(keepAllFit tail) 덩이가 칸에 들지 않으면 낱말이 새 줄 맨 앞에서 시작해 안(띄어쓰기 → 쉼표 · 구간 기호 뒤)에서 꺾인다.
//
// 웹 check-a11y-text 와 같은 훑기 — 칸 폭 40~360 을 1px 씩(글자 200% 는 2px 씩) 넓히며 잰다. 끊을 수 없는 조각과 "·" 만으로 칸보다
// 넓은 폭(어디에 둬도 한 줄에 들지 않는 자리)은 세지 않는다(웹 #798 과 같은 판정).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

import '../../support/real_fonts.dart';

/// 그린 글의 줄(이음 문자 · 너비 0 공백은 걷고 U+00A0 은 띄어쓰기로).
List<String> _linesOf(RenderParagraph p) {
  final shown = p.text.toPlainText(includeSemanticsLabels: false);
  final out = <String>[];
  final cur = StringBuffer();
  double? lastY;
  for (var i = 0; i < shown.length; i++) {
    final y = p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;
    if (lastY != null && y > lastY + 1) {
      out.add(cur.toString());
      cur.clear();
    }
    cur.write(shown[i]);
    lastY = y;
  }
  out.add(cur.toString());
  return [
    for (final l in out)
      withoutJoiners(
        l,
      ).replaceAll('\u00a0', ' ').replaceAll('\uFFFC', '').trim(),
  ];
}

/// 끊을 수 없는 조각 + "·" 가 칸보다 넓다 — 띄어쓰기 · 쉼표 · 구간 기호 뒤에서 나눈 조각 중 하나라도(구분 앞 조각은 "·" 까지).
bool _tooWide(String text, double scale, double column) {
  double width(String s) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: PTypography.t3),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(scale),
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  final metas = text.replaceAll('\u00a0', ' ').split(' · ');
  for (var i = 0; i < metas.length; i++) {
    final frags = metas[i].split(RegExp(r'(?<=[ ,~–])'));
    for (var k = 0; k < frags.length; k++) {
      final last = k == frags.length - 1 && i < metas.length - 1;
      if (width('${frags[k].trim()}${last ? '\u00a0·' : ''}') > column) {
        return true;
      }
    }
  }
  return false;
}

/// 칸 폭을 넓히며 그려 구분 "·" 가 줄 첫머리 · 칸 밖에 온 폭 — "@폭 [줄]".
Future<List<String>> _sweep(
  WidgetTester tester,
  Widget Function() build,
  String text,
  double scale,
) async {
  final bad = <String>[];
  for (var w = 40; w <= 360; w += scale > 1 ? 2 : 1) {
    final column = w.toDouble();
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: column, child: build()),
          ),
        ),
      ),
    );
    final p = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
    final lines = _linesOf(p);
    final shown = p.text.toPlainText(includeSemanticsLabels: false);
    var over = false;
    for (var i = 0; i < shown.length; i++) {
      if (shown[i] != '·') continue;
      final box = p
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          )
          .first;
      if (box.right > column + 0.5) over = true;
    }
    final head = lines.any((l) => l.startsWith('·'));
    if ((head || over) && !_tooWide(text, scale, column)) {
      bad.add('@$w ${head ? 'head ' : ''}${over ? 'over ' : ''}$lines');
    }
  }
  return bad;
}

void main() {
  setUpAll(loadRealFonts);

  // Tag Group 항목(앞) — 웹 TAG_AMOUNT 와 같은 글. 뒤 항목은 "실적 300,000원"
  final tagItems = <String>[
    '연회비 15,000원',
    '연회비 국내 10,000원 해외 12,000원',
    'Annual fee ₩15,000',
    'Annual fee 국내 10,000원 해외 12,000원',
    '국내전용 1,000,000,000원 해외겸용 3,000,000,000원',
    '쪽 1,231~1,240',
    joinDateRange('10월 25일 (토)', '~', '10월 27일 (월)'),
    '이용 기간 ${joinDateRange('11월 29일', '~', '12월 2일')}',
    joinDateRange('2025년 12월 29일', '~', '2026년 1월 4일'),
  ];
  // 일정 줄 설명(하루 시트 — joinMeta + 날짜 구간 덩어리) · 메타 줄
  final metaLines = <String>[
    joinMeta(['종일', joinDateRange('12월 14일', '~', '17일'), '우리 가족 여행', '중요']),
    joinMeta([
      '종일',
      joinDateRange('11월 29일', '~', '12월 2일'),
      '우리 가족 여행 공유 캘린더',
    ]),
    joinMeta(['All day', joinDateRange('Dec 13', '–', 'Jan 4'), 'Personal']),
    joinMeta(['오전 9:00~오전 10:00', '우리 가족 12', '중요']),
    // 여러 날에 걸친 시각 일정(웹 eventLineParts — 날짜 + 시각 구간)
    joinMeta([joinDateRange('12월 15일 오후 3:00', '~', '12월 16일 오전 11:00'), '회사']),
  ];

  for (final scale in [1.0, 2.0]) {
    testWidgets('Tag Group 금액 · 구간 항목 뒤 구분 — 글자 ${scale * 100}%', (
      tester,
    ) async {
      for (final item in tagItems) {
        final bad = await _sweep(
          tester,
          () => PTagGroup(
            size: PTagGroupSize.t3,
            items: [PTag(item), const PTag('실적 300,000원')],
          ),
          '$item$metaSeparator실적 300,000원',
          scale,
        );
        expect(bad, isEmpty, reason: item);
      }
    });

    testWidgets('일정 줄 · 메타 줄 날짜 구간 뒤 구분 — 글자 ${scale * 100}%', (tester) async {
      for (final text in metaLines) {
        final bad = await _sweep(
          tester,
          () => KeepAllFit(child: Text(keepAll(text), style: PTypography.t3)),
          text,
          scale,
        );
        expect(bad, isEmpty, reason: text);
      }
    });
  }

  // 구간 기호 "~" · "–" 는 줄 첫머리에 오지 않는다 — 앞쪽(금액 "10,000원~" · 날짜 "11월 29일~")이 칸보다 넓어 안에서 꺾여도 기호는
  // 앞 줄 끝에 남는다(groo-design #319 · #320 · DESIGN.md 2859). 웹은 크로미움 keep-all 이 한글과 "~" 사이를 열어 기호가 혼자 다음
  // 줄로 갔다(웹 후속 PR 에서 고침). 앱은 keepAll 이 낱말 안을 이어 처음부터 그 자리가 없다 — 시험으로 고정한다. 기호와 그 앞 끊을 수
  // 없는 조각("000원~")만으로 칸보다 넓은 폭은 세지 않는다.
  final rangeTexts = <String>[
    '10,000원~50,000원',
    '한도 10,000,000원~50,000,000원',
    '3개월~6개월간 할인',
    '1일~30일',
    '₩10,000–₩50,000',
    joinDateRange('11월 29일', '~', '12월 2일'),
    joinDateRange('10월 1일', '~', '10월 31일'),
    joinDateRange('2025년 12월 29일', '~', '2026년 1월 4일'),
    joinDateRange('Dec 29, 2025', '–', 'Jan 4, 2026'),
    joinDateRange('12월 15일 오후 3:00', '~', '12월 16일 오전 11:00'),
  ];
  for (final scale in [1.0, 2.0]) {
    testWidgets('구간 기호는 줄 첫머리에 오지 않는다 — 글자 ${scale * 100}%', (tester) async {
      final style = PTypography.t5;
      double width(String s) {
        final tp = TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
        )..layout();
        final w = tp.width;
        tp.dispose();
        return w;
      }

      for (final text in rangeTexts) {
        final plain = text.replaceAll('\u00a0', ' ');
        // 기호와 그 앞 끊을 수 없는 조각 — 띄어쓰기 · 쉼표 뒤부터 기호까지
        final frags = [
          for (final m in RegExp('[~–]').allMatches(plain))
            plain.substring(0, m.end).split(RegExp(r'(?<=[ ,])')).last,
        ];
        final bad = <String>[];
        for (var w = 24; w <= 240; w += scale > 1 ? 2 : 1) {
          final column = w.toDouble();
          if (frags.any((f) => width(f) > column)) continue;
          await tester.pumpWidget(
            MaterialApp(
              theme: GrooTheme.light(),
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: column,
                    child: KeepAllFit(child: Text(keepAll(text), style: style)),
                  ),
                ),
              ),
            ),
          );
          final lines = _linesOf(
            tester.renderObject<RenderParagraph>(find.byType(RichText).first),
          );
          if (lines.any((l) => l.startsWith('~') || l.startsWith('–'))) {
            bad.add('@$w $lines');
          }
        }
        expect(bad, isEmpty, reason: text);
      }
    });
  }

  test('keepAllFit tail — 끝 낱말을 뒤 구분 머리까지 재고, 돌려주는 글에는 넣지 않는다', () {
    const scaler = TextScaler.noScaling;
    final style = PTypography.t3;
    double width(String s) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = tp.width;
      tp.dispose();
      return w;
    }

    // 금액 낱말 "15,000원" 은 드는데 "·" 까지는 들지 않는 폭 — 금액 상자로 새 줄에서 시작해 쉼표 뒤에서 꺾인다
    final column = (width('15,000원') + width('15,000원\u00a0·')) / 2;
    final plain = keepAllFit(
      '연회비 15,000원',
      style: style,
      scaler: scaler,
      maxWidth: column,
    );
    final glued = keepAllFit(
      '연회비 15,000원',
      style: style,
      scaler: scaler,
      maxWidth: column,
      tail: '\u00a0·',
    );
    expect(withoutJoiners(plain), '연회비 15,000원');
    expect(withoutJoiners(glued), '연회비\n15,000원');
    expect(glued, contains(',\u200b'));
    expect(glued.endsWith('원'), isTrue);
    // 끝이 띄어쓰기면 뒤 글이 붙지 않는다
    expect(
      keepAllFit(
        '연회비 15,000원 ',
        style: style,
        scaler: scaler,
        maxWidth: column,
        tail: '\u00a0·',
      ),
      keepAllFit(
        '연회비 15,000원 ',
        style: style,
        scaler: scaler,
        maxWidth: column,
      ),
    );
  });

  test('joinBox — 칸에 들면 한 덩이, 넓으면 새 줄에서 안 띄어쓰기를 연다', () {
    const scaler = TextScaler.noScaling;
    final style = PTypography.t3;
    final box = joinBox('실적 300,000원');
    expect(box, '실적\u00a0300,000원');
    expect(
      keepAllFit('연회비 없음 $box', style: style, scaler: scaler, maxWidth: 400),
      keepAll('연회비 없음 $box'),
    );
    // 상자가 칸보다 넓다 — 새 줄 맨 앞에서 시작하고 안 띄어쓰기를 연다(그리면 띄어쓰기에서 먼저 꺾인다 — 쉼표 뒤가 아니다)
    final fit = keepAllFit(
      '연회비 없음 $box',
      style: style,
      scaler: scaler,
      maxWidth: 70,
    );
    expect(withoutJoiners(fit), '연회비 없음\n실적 300,000원');
  });
}
