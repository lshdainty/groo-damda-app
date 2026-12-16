// 더치페이 비율 칸 — 내 칸의 낭독 이름(QA254). 칸 이름을 "{name} 몫" · "{name}'s share" 로 바꾼 뒤(#719) 내 칸이 "나 몫" ·
// "Me's share" 가 됐다. 내 칸은 ko "내 몫" · en "Your share"(웹 fromTx.ratioLabelMe 와 같은 글), 남의 칸은 그대로 "{name} 몫" ·
// "{name}'s share"(이름은 사용자 데이터라 en 에서도 넣은 그대로).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import '../../support/dutch_flow_harness.dart';
import '../../support/plain_text.dart';

String _fieldLabel(WidgetTester tester, String rowKey) {
  final input = find.descendant(
    of: find.byKey(ValueKey(rowKey)),
    matching: find.byType(PInput),
  );
  final editable = find.descendant(
    of: input,
    matching: find.byType(EditableText),
  );
  return tester.getSemantics(editable).getSemanticsData().label;
}

void main() {
  for (final (lang, me, other) in [
    ('en', 'Your share', "Jiho's share"),
    ('ko', '내 몫', 'Jiho 몫'),
  ]) {
    testWidgets('$lang — 내 칸 "$me", 남의 칸 "$other"', (tester) async {
      final handle = tester.ensureSemantics();
      final (_, l) = await openDutchFlow(
        tester,
        size: const Size(402, 3000),
        locale: Locale(lang),
      );
      await tester.enterText(find.byType(EditableText).first, 'Jiho');
      await tester.tap(findWidgetWithText(PButton, l.dutchAdd));
      await tester.pumpAndSettle();
      await tester.tap(findText(l.dutchSplitRatioTitle));
      await tester.pumpAndSettle();

      expect(_fieldLabel(tester, 'dutch-share-me'), me);
      expect(_fieldLabel(tester, 'dutch-share-p0'), other);
      handle.dispose();
    });
  }
}
