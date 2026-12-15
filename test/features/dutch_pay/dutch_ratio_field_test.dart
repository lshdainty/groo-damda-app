// 더치페이 비율 칸(실제 DutchStepFlow) — 칸에는 숫자만 둔다(사용자 결정 2026-12-16).
//
// 단위("몫" · "share")를 칸 안 뒤 글자로 두면 en "shares" 가 칸 폭 96 을 넘어 수가 잘렸다. 칸 폭 96 · 문턱은 그대로 두고 단위를
// 뺐다. 칸이 무엇인지는 칸 이름(dutchRatioLabel — ko "{name} 몫" · en "{name}'s share", 웹 fromTx.ratioLabel 과 같은 글)이 알린다.
// 폭 320 · 375 · 402 × 글자 100 · 200% × ko · en 에서 "1" · "2" · "10" · "12.5" · "100" 의 넘침이 0 이고, 글자 100% 는 칸 안에
// 다 보이며(가로 스크롤 0), 200% 는 칸 안 가로 스크롤로 값 전체를 읽는다(input.md WCAG 1.4.4 — "12.5" 가 6.1 밀린다).
// 낭독 이름은 칸 이름 하나 · 단위 설명이 없다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import '../../support/dutch_flow_harness.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _values = ['1', '2', '10', '12.5', '100'];
const _name = 'Jiho';

void main() {
  setUpAll(loadRealFonts);
  final rows = <String>[];
  tearDownAll(() {
    // ignore: avoid_print
    print(rows.join('\n'));
  });

  for (final (lang, label) in [('en', "$_name's share"), ('ko', '$_name 몫')]) {
    for (final w in [320.0, 375.0, 402.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          '$lang · 폭 ${w.toInt()} · 글자 ${(scale * 100).toInt()}% — 숫자만, 다 보인다',
          (tester) async {
            final handle = tester.ensureSemantics();
            final (_, l) = await openDutchFlow(
              tester,
              size: Size(w, 3000),
              textScale: scale,
              locale: Locale(lang),
            );
            await tester.enterText(find.byType(EditableText).first, _name);
            await tester.tap(findWidgetWithText(PButton, l.dutchAdd));
            await tester.pumpAndSettle();
            await tester.tap(findText(l.dutchSplitRatioTitle));
            await tester.pumpAndSettle();

            final row = find.byKey(const ValueKey('dutch-share-p0'));
            final input = find.descendant(
              of: row,
              matching: find.byType(PInput),
            );
            expect(input, findsOneWidget);
            final editable = find.descendant(
              of: input,
              matching: find.byType(EditableText),
            );

            // 칸 안에는 입력 글 말고 다른 글(단위 붙이개)이 없다
            final texts = find
                .descendant(of: input, matching: find.byType(Text))
                .evaluate()
                .map((e) => (e.widget as Text).data)
                .toList();
            expect(texts, isEmpty, reason: 'suffix $texts');

            final rowRect = tester.getRect(row);
            final rect = tester.getRect(input);
            for (final v in _values) {
              await tester.enterText(editable, v);
              await tester.pumpAndSettle();
              // 넘침(RenderFlex overflow 포함)이 없다
              expect(tester.takeException(), isNull, reason: v);
              final re = tester
                  .state<EditableTextState>(editable)
                  .renderEditable;
              rows.add(
                '$lang | 폭 ${w.toInt()} | ${(scale * 100).toInt()}% | "$v" | 칸 ${rect.width.toStringAsFixed(0)} | 글 자리 ${re.size.width.toStringAsFixed(1)} | 스크롤 ${re.maxScrollExtent.toStringAsFixed(1)}',
              );
              if (scale == 1.0) {
                // 보통 글자 — 글 전체가 칸 안에 보인다(가로로 밀린 글이 없다)
                expect(re.maxScrollExtent, lessThanOrEqualTo(0.5), reason: v);
              } else {
                // 큰 글자 — 칸 폭은 px 라(list.md) 긴 값("12.5")은 칸 안에서 가로로 스크롤해 모두 읽는다(input.md WCAG 1.4.4).
                // 넣은 뒤 칸이 값 끝(캐럿)까지 밀려 끝 글자가 보이고, 스크롤 거리가 유한해 앞쪽도 밀어 읽을 수 있다
                expect(re.maxScrollExtent.isFinite, isTrue, reason: v);
                final caret = re.getLocalRectForCaret(
                  TextPosition(offset: v.length),
                );
                expect(caret.left, greaterThanOrEqualTo(-0.5), reason: v);
                expect(
                  caret.left,
                  lessThanOrEqualTo(re.size.width + 0.5),
                  reason: v,
                );
                re.offset.jumpTo(0);
                await tester.pump();
                final start = re.getLocalRectForCaret(
                  const TextPosition(offset: 0),
                );
                expect(start.left, greaterThanOrEqualTo(-0.5), reason: v);
              }
              expect(rect.left, greaterThanOrEqualTo(rowRect.left));
              expect(rect.right, lessThanOrEqualTo(rowRect.right));

              // 낭독 — 칸 이름 하나 + 값, 단위가 설명(hint)으로 따로 읽히지 않는다
              final node = tester.getSemantics(editable);
              final data = node.getSemanticsData();
              expect(data.label, label, reason: v);
              expect(data.value, v);
              expect(data.hint, isEmpty, reason: '$v hint ${data.hint}');
            }
            handle.dispose();
          },
        );
      }
    }
  }
}
