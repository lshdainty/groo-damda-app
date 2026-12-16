// 더치페이 비율 칸 — 키보드가 뜨면 초점 칸이 바닥 위에 보인다(QA254 G, bottom-sheet.md "키보드(폰)": "초점 칸 전체가 바닥 위에
// 보이게 본문을 스크롤합니다"). 시트 본문 스크롤(PBottomSheetBodyScrollPosition)이 키보드가 오를 때 초점 칸을 드러낸다 — 화면
// 402 × 874 · 숫자 키보드 303 에서 맨 아래 칸(남의 칸)에 들어가 키보드를 올린 뒤 칸이 머리 아래 · 바닥 위 보이는 자리 안에 있다.
// 글자 310%(iOS AX5 쯤)는 머리 제목 · 바닥 버튼이 함께 커져(bottom-sheet.md "글자 크기 설정") 키보드 위 본문 자리가 칸 + 끝 흐림 여유
// (위 20 · 아래 80)보다 작다 — en 은 본문 자리 126 에 칸 68 이라 여유를 다 두면 칸 윗부분 22 가 머리 뒤로 들어갔다. 여유를 줄여 칸
// 전체를 먼저 보인다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import '../../support/dutch_flow_harness.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _keyboard = 303.0;

Future<Map<String, double>> _measure(
  WidgetTester tester,
  double scale,
  String lang,
) async {
  // 칸을 고르기까지는 높은 화면에서(모두 보이는 채) — 고른 뒤 폰 높이로 줄이고 키보드를 올린다
  final (_, l) = await openDutchFlow(
    tester,
    size: const Size(402, 3000),
    textScale: scale,
    locale: Locale(lang),
  );
  await tester.enterText(find.byType(EditableText).first, 'Jiho');
  await tester.tap(findWidgetWithText(PButton, l.dutchAdd));
  await tester.pumpAndSettle();
  await tester.tap(findText(l.dutchSplitRatioTitle));
  await tester.pumpAndSettle();
  final input = find.descendant(
    of: find.byKey(const ValueKey('dutch-share-p0')),
    matching: find.byType(PInput),
  );
  final editable = find.descendant(
    of: input,
    matching: find.byType(EditableText),
  );
  await tester.tap(editable);
  await tester.pumpAndSettle();
  tester.view.physicalSize = const Size(402, 874);
  await tester.pumpAndSettle();
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpAndSettle();
  final header = tester.getRect(
    find.byKey(const ValueKey('p-bottom-sheet-header')),
  );
  final footer = tester.getRect(
    find.byKey(const ValueKey('p-bottom-sheet-footer')),
  );
  final field = tester.getRect(input);
  return {
    'headerBottom': header.bottom,
    'footerTop': footer.top,
    'fieldTop': field.top,
    'fieldBottom': field.bottom,
    'fieldHeight': field.height,
    'visible': footer.top - header.bottom,
  };
}

void main() {
  setUpAll(loadRealFonts);
  for (final lang in ['ko', 'en']) {
    for (final scale in [1.0, 2.0, 3.1]) {
      testWidgets('$lang · 글자 ${(scale * 100).toInt()}% — 키보드 위로 칸 전체가 보인다', (
        tester,
      ) async {
        final m = await _measure(tester, scale, lang);
        // ignore: avoid_print
        print('$lang ${scale}x $m');
        expect(m['footerTop']!, lessThanOrEqualTo(874 - _keyboard + 0.5));
        expect(m['fieldTop']!, greaterThanOrEqualTo(m['headerBottom']! - 0.5));
        expect(m['fieldBottom']!, lessThanOrEqualTo(m['footerTop']! + 0.5));
      });
    }
  }
}
