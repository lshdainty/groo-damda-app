// 굵은 글과 보통 글이 띄어쓰기 없이 이어진 자리는 낱말 안이다 — "10:30" + "예요." 가 그 사이에서 갈리지 않는다. 묶음(U+00A0)은 새 줄
// 맨 앞에서 시작하고, 한 줄보다 길 때만 안의 띄어쓰기에서 바뀐다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';

import '../../support/real_fonts.dart';

const _base = TextStyle(fontFamily: 'Pretendard', fontSize: 16);
const _bold = TextStyle(fontWeight: FontWeight.w700);

/// 그려진 줄마다의 글(이음 문자는 걷고 U+00A0 은 띄어쓰기로).
List<String> _lines(WidgetTester t) {
  final p = t.renderObject<RenderParagraph>(find.byType(RichText));
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final rows = <int, StringBuffer>{};
  for (var i = 0; i < text.length; i++) {
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    (rows[boxes.first.top.round()] ??= StringBuffer()).write(text[i]);
  }
  return [
    for (final k in rows.keys.toList()..sort())
      withoutJoiners(rows[k]!.toString()).replaceAll('\u00a0', ' ').trim(),
  ];
}

Future<List<String>> _wrap(
  WidgetTester t,
  List<InlineSpan> spans,
  double width,
) async {
  await t.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: KeepAllFit(
            child: Text.rich(TextSpan(children: spans, style: _base)),
          ),
        ),
      ),
    ),
  );
  return _lines(t);
}

double _w(String bold, [String plain = '']) => (TextPainter(
  text: TextSpan(
    style: _base,
    children: [
      TextSpan(text: bold, style: _bold),
      TextSpan(text: plain),
    ],
  ),
  textDirection: TextDirection.ltr,
)..layout()).width;

List<InlineSpan> _next(String next, {String post = '예요.'}) => [
  TextSpan(text: keepAll('다음은 ')),
  TextSpan(text: keepAll(joinBox(next)), style: _bold),
  TextSpan(text: keepAll(post)),
];

void main() {
  setUpAll(loadRealFonts);

  testWidgets('묶음 + 뒤 글이 한 줄에 들면 통째로 새 줄에서 시작한다', (t) async {
    final all = _w('1월 5일 오전 10:30', '예요.');
    expect(await _wrap(t, _next('1월 5일 오전 10:30'), all + 1), [
      '다음은',
      '1월 5일 오전 10:30예요.',
    ]);
  });

  testWidgets('뒤 글까지 재서 넘치면 묶음 안의 띄어쓰기에서 바뀐다(시각과 "예요." 는 같이 간다)', (t) async {
    final all = _w('1월 5일 오전 10:30', '예요.');
    expect(await _wrap(t, _next('1월 5일 오전 10:30'), all - 1), [
      '다음은',
      '1월 5일 오전',
      '10:30예요.',
    ]);
  });

  testWidgets('묶음이 아닌 굵은 낱말도 뒤 글과 갈리지 않는다', (t) async {
    final spans = [
      TextSpan(text: keepAll('모두 ')),
      TextSpan(text: keepAll('10:30'), style: _bold),
      TextSpan(text: keepAll('예요. 다음')),
    ];
    final w = _w('모두 10:30') + 4;
    expect(await _wrap(t, spans, w), ['모두', '10:30예요.', '다음']);
  });

  testWidgets('뒤 글이 띄어쓰기로 시작하면 그 자리에서 바뀐다', (t) async {
    expect(
      await _wrap(t, _next('오전 10:30', post: ' 기록해요.'), _w('오전 10:30') + 1),
      ['다음은', '오전 10:30', '기록해요.'],
    );
  });

  testWidgets('낱말 하나가 한 줄보다 길 때만 낱말 안에서 끊긴다', (t) async {
    final lines = await _wrap(t, _next('오전 10:30'), _w('10:30', '예') + 1);
    expect(lines, ['다음은', '오전', '10:30예', '요.']);
  });

  testWidgets('하이픈 뒤는 조각이 갈려도 끊는 자리다 · 재는 표시는 그리는 글에 남지 않는다', (t) async {
    final spans = [
      TextSpan(text: keepAll('already-'), style: _bold),
      TextSpan(text: keepAll('recorded')),
    ];
    expect(await _wrap(t, spans, _w('already-') + 6), ['already-', 'recorded']);
    await _wrap(t, _next('1월 5일 오전 10:30'), 90);
    final p = t.renderObject<RenderParagraph>(find.byType(RichText));
    expect(p.text.toPlainText().contains('\u2064'), isFalse);
  });
}
