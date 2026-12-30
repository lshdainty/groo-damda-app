// 할 일 화면 — 별자리(오늘) 질의가 실패하면 [밤하늘] 을 눌러도 아무 일이 없었다(QA 12-25 report_nightsky_noopen — 나갔다 와도
// 같고, 당겨서 새로 고쳐야 풀렸다). 펼친 자리에 실패 상자 + [다시 시도] 를 두고, 목록 [다시 시도] 도 별자리를 함께 받는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/todo/presentation/todo_screen.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import 'todo_test_support.dart';

void main() {
  testWidgets('별자리를 받지 못하면 [밤하늘] 을 펼친 자리에 실패 상자 — [다시 시도] 로 다시 받아 밤하늘이 뜬다', (
    tester,
  ) async {
    var fail = true;
    var calls = 0;
    await pumpApp(
      tester,
      const TodoScreen(),
      overrides: todoOverrides(
        todos: [todo(1, '할 일', due: today())],
        loadToday: () async {
          calls++;
          if (fail) throw 'x';
          return constToday();
        },
      ),
    );
    expect(calls, 1);
    await tester.tap(findText('밤하늘'));
    await tester.pumpAndSettle();
    final box = find.byKey(const ValueKey('todo-sky-failure'));
    expect(box, findsOneWidget);
    expect(findText('밤하늘을 불러오지 못했어요'), findsOneWidget);
    expect(find.byKey(const ValueKey('night-sky-hero')), findsNothing);

    fail = false;
    await tester.tap(
      find.descendant(of: box, matching: findWidgetWithText(PButton, '다시 시도')),
    );
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(box, findsNothing);
    expect(find.byKey(const ValueKey('night-sky-hero')), findsOneWidget);
  });

  testWidgets('목록 · 별자리가 함께 실패하면 목록 [다시 시도] 가 별자리도 다시 받는다', (tester) async {
    var fail = true;
    var skyCalls = 0;
    await pumpApp(
      tester,
      const TodoScreen(),
      overrides: todoOverrides(
        todos: [todo(1, '목록 할 일 하나', due: today())],
        listFails: () => fail,
        loadToday: () async {
          skyCalls++;
          if (fail) throw 'x';
          return constToday();
        },
      ),
    );
    expect(skyCalls, 1);
    fail = false;
    await tester.tap(findWidgetWithText(PButton, '다시 시도'));
    await tester.pumpAndSettle();
    expect(skyCalls, 2);
    expect(findText('목록 할 일 하나'), findsOneWidget);
  });
}
