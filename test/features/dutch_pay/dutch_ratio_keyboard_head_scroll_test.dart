// 더치페이 비율 칸 · 큰 글자(iOS AX5 — 53/17) en — 키보드가 뜨면 머리가 본문과 함께 스크롤되어 위로 밀려나고 초점 칸 전부가
// 보인다(bottom-sheet.md 키보드 규정, 결정 "나"). QA 실기기(402 × 874, 키보드 위 572)에서 지금 짜임은 머리가 322 를 차지해 본문
// 61 에 칸 일부만 보였다. 맨 위로 올리면 머리가 다시 보이고, 키보드를 내리면 원래 짜임으로 돌아오며 입력값 · 초점이 남는다.
// 100% ko 는 조건이 걸리지 않아 지금 짜임 그대로다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import '../../support/dutch_flow_harness.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';
import '../../support/sheet_keyboard_probe.dart';

const _keyboard = 302.0;
const _ax5 = 53 / 17;

Finder get _row => find.byKey(const ValueKey('dutch-share-p0'));
Finder get _input =>
    find.descendant(of: _row, matching: find.byType(PInput)).first;
Finder get _editable =>
    find.descendant(of: _input, matching: find.byType(EditableText));

/// 초점 칸 — Field 한 벌이 있으면 그 상자, 없으면 입력칸.
Finder get _field {
  final field = find.ancestor(of: _input, matching: find.byType(PField));
  return field.evaluate().isEmpty ? _input : field.first;
}

Future<void> _openRatio(WidgetTester tester, double scale, String lang) async {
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
  await tester.tap(_editable);
  await tester.pumpAndSettle();
  tester.view.physicalSize = const Size(402, 874);
  await tester.pumpAndSettle();
}

Future<void> _keyboardTo(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('AX5 en — 키보드가 뜨면 머리가 스크롤로 들어가고 칸 전부가 보인다 · 맨 위면 머리 · 내리면 원래 짜임', (
    tester,
  ) async {
    await _openRatio(tester, _ax5, 'en');
    addTearDown(tester.view.resetViewInsets);
    expect(sheetHeaderScrolls(), isFalse, reason: '키보드 전에는 머리 고정');
    final before = sheetVisibleBody(tester);

    await _keyboardTo(tester, _keyboard);
    final after = sheetVisibleBody(tester);
    // ignore: avoid_print
    print(
      'dutch AX5 en — 보이는 본문 $before → $after, 칸 ${tester.getRect(_field).height}',
    );
    expect(sheetHeaderScrolls(), isTrue, reason: '머리가 본문과 함께 스크롤');
    expectFieldFullyShown(tester, _field, keyboardTop: 874 - _keyboard);
    // 머리는 밀려났다 — 칸 위로
    final header = tester.getRect(find.byKey(sheetHeaderKey));
    expect(header.bottom, lessThanOrEqualTo(tester.getRect(_field).top));
    // 바닥은 키보드 위 고정
    final footer = tester.getRect(find.byKey(sheetFooterKey));
    expect(footer.bottom, lessThanOrEqualTo(874 - _keyboard + 0.5));

    // 맨 위로 올리면 머리가 보인다
    sheetScrollPosition(tester).jumpTo(0);
    await tester.pumpAndSettle();
    final top = tester.getRect(find.byKey(sheetHeaderKey));
    expect(top.top, greaterThanOrEqualTo(sheetScrollBox(tester).top - 0.5));
    expect(top.top, greaterThanOrEqualTo(0));

    // 값을 넣고 키보드를 내리면 원래 짜임 · 값 · 초점 그대로
    await tester.enterText(_editable, '3');
    await tester.pumpAndSettle();
    final focusBefore = FocusManager.instance.primaryFocus;
    await _keyboardTo(tester, 0);
    expect(sheetHeaderScrolls(), isFalse, reason: '키보드가 내려가면 머리 고정');
    expect(FocusManager.instance.primaryFocus, same(focusBefore));
    expect(tester.widget<EditableText>(_editable).controller.text, '3');
    expect(tester.widget<EditableText>(_editable).focusNode.hasFocus, isTrue);
  });

  testWidgets('100% ko — 조건이 걸리지 않아 지금 짜임 그대로(머리 고정 · 칸 전부 보임)', (
    tester,
  ) async {
    await _openRatio(tester, 1.0, 'ko');
    addTearDown(tester.view.resetViewInsets);
    final header = tester.getRect(find.byKey(sheetHeaderKey));
    await _keyboardTo(tester, _keyboard);
    expect(sheetHeaderScrolls(), isFalse);
    expectFieldFullyShown(tester, _field, keyboardTop: 874 - _keyboard);
    // 머리 높이 그대로
    expect(tester.getRect(find.byKey(sheetHeaderKey)).height, header.height);
  });
}
