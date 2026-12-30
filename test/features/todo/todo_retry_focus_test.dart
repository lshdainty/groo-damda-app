// 할 일 화면 — 키보드로 누른 [다시 시도] 가 성공해 단추가 사라지면 초점이 화면 제목 "할 일" 로 간다(result-section.md Behavior ·
// 디자인시스템 판정 16 — "오늘 할 일 N개" 는 제목이 아니다). 전에는 라우트 범위로 빠졌다(웹 body 와 같은 꼴).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/todo/presentation/todo_screen.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';

import '../../support/plain_text.dart';
import 'todo_test_support.dart';

String _focusedAt() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null) return '(없음)';
  if (node is FocusScopeNode) return '(범위)';
  final texts = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text) {
      final s = w.data ?? w.textSpan?.toPlainText(includePlaceholders: false);
      if (s != null && s.trim().isNotEmpty) texts.add(plainOf(s).trim());
    }
    e.visitChildren(visit);
  }

  final ctx = node.context;
  if (ctx is! Element) return '(떨어짐)';
  ctx.visitChildren(visit);
  return texts.isEmpty ? '(${node.debugLabel})' : texts.first;
}

Future<void> _pressByKeyboard(WidgetTester tester, Finder button) async {
  Focus.of(
    tester.element(find.descendant(of: button, matching: find.byType(Text))),
  ).requestFocus();
  await tester.pump();
  expect(_focusedAt(), '다시 시도');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  testWidgets('밤하늘 실패 상자의 [다시 시도] 성공 → 화면 제목 "할 일"', (tester) async {
    var fail = true;
    await pumpApp(
      tester,
      const TodoScreen(),
      overrides: todoOverrides(
        todos: [todo(1, '할 일 하나', due: today())],
        loadToday: () async {
          if (fail) throw 'x';
          return constToday();
        },
      ),
    );
    await tester.tap(findText('밤하늘'));
    await tester.pumpAndSettle();
    final box = find.byKey(const ValueKey('todo-sky-failure'));
    fail = false;
    await _pressByKeyboard(
      tester,
      find.descendant(of: box, matching: findWidgetWithText(PButton, '다시 시도')),
    );
    expect(box, findsNothing);
    expect(find.byKey(const ValueKey('night-sky-hero')), findsOneWidget);
    expect(_focusedAt(), '할 일');
  });

  testWidgets('할 일 목록 실패의 [다시 시도] 성공 → 화면 제목 "할 일"', (tester) async {
    var fail = true;
    await pumpApp(
      tester,
      const TodoScreen(),
      overrides: todoOverrides(
        todos: [todo(1, '목록 할 일 하나', due: today())],
        listFails: () => fail,
      ),
    );
    await tester.pumpAndSettle();
    fail = false;
    await _pressByKeyboard(tester, findWidgetWithText(PButton, '다시 시도').first);
    expect(findText('목록 할 일 하나'), findsOneWidget);
    expect(_focusedAt(), '할 일');
  });
}
