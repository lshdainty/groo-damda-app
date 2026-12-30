// 하늘 카드의 키보드 — Tab 으로 닿고, 카드 바깥에 2 링이 보이고, Enter · Space 로 눌린다. 읽는 이름과 역할(단추)은 그대로다.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/constellation/presentation/night_sky_hero.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';

import '../todo/todo_test_support.dart';

final _hero = find.byKey(const ValueKey('night-sky-hero'));
final _ring = find.descendant(
  of: find.byType(NightSkyHero),
  matching: find.byKey(const ValueKey('focus-ring')),
);

void main() {
  late int opened;

  Future<void> pump(WidgetTester tester, {bool openable = true}) async {
    opened = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(PSpacing.x6),
          children: [
            NightSkyHero(
              today: constToday(),
              doneToday: 1,
              onOpen: openable ? () => opened++ : null,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }

  testWidgets('Tab 으로 닿으면 카드 바깥에 2 링 — 띄움 2 · 모서리는 카드를 따라간다', (tester) async {
    await pump(tester);
    expect(_ring, findsNothing);
    await tab(tester);
    expect(_ring, findsOneWidget);
    expect(
      tester.getRect(_ring),
      tester.getRect(_hero).inflate(kFocusRingOffset + kFocusRingWidth),
    );
    final deco = tester.widget<DecoratedBox>(_ring).decoration as BoxDecoration;
    expect(deco.border!.top.width, 2);
    expect(
      deco.border!.top.color,
      tester.element(_hero).colors.strokeFocusRing,
    );
    expect(
      deco.borderRadius,
      BorderRadius.circular(PRounded.r4 + kFocusRingOffset),
    );
  });

  for (final (name, key) in [
    ('Enter', LogicalKeyboardKey.enter),
    ('Space', LogicalKeyboardKey.space),
  ]) {
    testWidgets('$name 로 눌린다 — 한 번에 한 번', (tester) async {
      await pump(tester);
      await tab(tester);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(opened, 1);
    });
  }

  testWidgets('손가락으로 누르면 열리고 링은 없다', (tester) async {
    await pump(tester);
    await tester.tap(_hero);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(_ring, findsNothing);
  });

  testWidgets('읽기 — 이름 하나짜리 단추이고 초점 받은 것이 말해진다', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tab(tester);
    final node = tester.getSemantics(_hero);
    expect(node.label, startsWith('오늘의 목표 별자리'));
    expect(node.hint, isNotEmpty);
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isFocused, Tristate.isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    var children = 0;
    node.visitChildren((_) {
      children++;
      return true;
    });
    expect(children, 0, reason: '그림 안 글이 한 번 더 읽히지 않는다');
    handle.dispose();
  });

  testWidgets('여는 것이 없으면 단추가 아니고 Tab 이 지나친다', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, openable: false);
    await tab(tester);
    expect(_ring, findsNothing);
    final data = tester.getSemantics(_hero).getSemanticsData();
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });
}
