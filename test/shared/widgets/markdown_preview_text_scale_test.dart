// 메모 미리보기 글은 글자 크기 설정을 따라 커진다 — 메모는 읽는 내용이다(DESIGN.desk.md Typography "글자 크기 설정을 따르는 것과
// 그대로 두는 것": 본문 · 상세 · 시트 내용은 커진다). 예전에는 제목만 커지고 본문 · 목록 · 인용은 13 그대로였다(RichText 는 배율을
// 스스로 읽지 않는다). 체크 상자는 틀이라 크기 그대로 두고 글 첫 줄 가운데를 따라간다. 글머리 점은 글의 일부라 본문과 같은 배율로
// 커진다 — 점과 글의 사이 6 은 그대로다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/widgets/markdown_preview.dart';

import '../../support/android_font_scale.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _memo =
    '# 제목\n'
    '보통 글 **굵은 글** `코드`\n'
    '- 글머리 글\n'
    '- [ ] 할 일 글\n'
    '- [x] 끝낸 글\n'
    '> 인용 글';

const _body = ['보통 글', '글머리 글', '할 일 글', '끝낸 글', '인용 글'];

Future<void> _pump(WidgetTester tester, TextScaler scaler) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: const SingleChildScrollView(child: MarkdownPreview(_memo)),
          ),
        ),
      ),
    ),
  );
}

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate(
        (w) => w is RichText && plainOf(w.text.toPlainText()).startsWith(text),
      ),
    );

/// 첫 줄 가운데의 화면 높이.
double _firstLineCenter(RenderParagraph p) {
  final box = p.getBoxesForSelection(
    const TextSelection(baseOffset: 0, extentOffset: 1),
  );
  return p.localToGlobal(Offset(0, (box.first.top + box.first.bottom) / 2)).dy;
}

void main() {
  setUpAll(loadRealFonts);

  for (final (name, scaler) in <(String, TextScaler)>[
    ('200%', const TextScaler.linear(2)),
    ('310%', const TextScaler.linear(3.1)),
    ('안드로이드 200%', const AndroidNonlinearTextScaler()),
  ]) {
    testWidgets('본문 · 굵은 글 · 글머리 · 체크 · 인용 글이 $name 를 따른다', (tester) async {
      await _pump(tester, scaler);
      for (final t in ['제목', ..._body]) {
        expect(_paragraph(tester, t).textScaler, scaler, reason: t);
      }
    });

    testWidgets(
      '$name — 체크 상자는 크기 그대로, 글머리 점은 본문 배율로 커지고, 둘 다 글 첫 줄 가운데를 따라간다',
      (tester) async {
        final checks = find.byType(Icon);
        final dot = find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        );
        await _pump(tester, TextScaler.noScaling);
        expect(tester.getSize(dot), const Size(4, 4));
        final checkOff =
            tester.getCenter(checks.first).dy -
            _firstLineCenter(_paragraph(tester, '할 일 글'));
        final dotOff =
            tester.getCenter(dot).dy -
            _firstLineCenter(_paragraph(tester, '글머리 글'));

        await _pump(tester, scaler);
        expect(tester.getSize(checks.first), const Size(14, 14));
        final grown = scaler.scale(13) / 13;
        expect(tester.getSize(dot).width, moreOrLessEquals(4 * grown));
        expect(tester.getSize(dot).height, moreOrLessEquals(4 * grown));
        expect(
          _paragraph(tester, '글머리 글').localToGlobal(Offset.zero).dx -
              tester.getTopRight(dot).dx,
          moreOrLessEquals(6),
        );
        expect(
          tester.getCenter(checks.first).dy -
              _firstLineCenter(_paragraph(tester, '할 일 글')),
          moreOrLessEquals(checkOff, epsilon: 2),
        );
        expect(
          tester.getCenter(dot).dy -
              _firstLineCenter(_paragraph(tester, '글머리 글')),
          moreOrLessEquals(dotOff, epsilon: 2),
        );
      },
    );
  }
}
