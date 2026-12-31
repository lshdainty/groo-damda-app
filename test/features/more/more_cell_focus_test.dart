// "전체" 의 메뉴 칸 — 키보드로 닿고(초점 · 안쪽 링 · Enter · Space), 눌림 모양과 읽는 말은 그대로다.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/more/presentation/more_screen.dart';

import '../../support/live_app.dart';
import '../../support/plain_text.dart';
import '../../support/tab_to.dart';

Finder _cell(String label) =>
    find.ancestor(of: findPlain(label), matching: find.byType(AnimatedScale));

void main() {
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final (name, key) in [
    ('Enter', LogicalKeyboardKey.enter),
    ('Space', LogicalKeyboardKey.space),
  ]) {
    testWidgets('Tab 으로 닿고 안쪽 링이 서며 $name 로 열린다', (tester) async {
      await openLiveApp(tester, '/more');
      await tabTo(tester, () => focusedText() == '카테고리');
      final ring = find.byKey(const ValueKey('focus-ring'));
      expect(ring, findsOneWidget);
      final surface = find
          .ancestor(
            of: findPlain('카테고리'),
            matching: find.byType(AnimatedContainer),
          )
          .first;
      expect(tester.getRect(ring), tester.getRect(surface));
      await tester.sendKeyEvent(key);
      await waitLive(tester, 1500);
      expect(find.byType(MoreScreen), findsNothing);
      await tester.pump(const Duration(seconds: 15));
    });
  }

  testWidgets('Tab 은 모든 칸을 보이는 차례(왼쪽 → 오른쪽, 위 → 아래)로 한 번씩 지난다', (tester) async {
    await openLiveApp(tester, '/more');
    final all = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(IntrinsicHeight),
            matching: find.byType(Text),
          ),
        )
        .map((t) => plainOf(t.data!))
        .toList();
    expect(all, hasLength(greaterThan(15)));
    await tabTo(tester, () => focusedText() == all.first);
    final seen = [focusedText()];
    for (var i = 1; i < all.length; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      seen.add(focusedText());
      expect(find.byKey(const ValueKey('focus-ring')), findsOneWidget);
    }
    debugPrint('CELLS ${seen.length} ${seen.join(' > ')}');
    expect(seen, all);
    await tester.pump(const Duration(seconds: 15));
  });

  for (final reduce in [false, true]) {
    testWidgets(
      '눌림 — 칸 전체 바탕(모서리 10) · 내용 2px 축소${reduce ? " 없음(모션 줄이기)" : ""}',
      (tester) async {
        if (reduce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        await openLiveApp(tester, '/more');
        final surface = find
            .ancestor(
              of: findPlain('가계부'),
              matching: find.byType(AnimatedContainer),
            )
            .first;
        BoxDecoration face() =>
            tester.widget<AnimatedContainer>(surface).decoration!
                as BoxDecoration;
        final size = tester.getSize(surface);
        expect(size.height, 46);
        expect(face().color, const Color(0x00000000));
        final g = await tester.startGesture(tester.getCenter(surface));
        await tester.pump(const Duration(milliseconds: 150));
        final colors = Theme.of(tester.element(surface)).extension<PColors>()!;
        expect(face().color, colors.bgLayerDefaultPressed);
        expect(face().borderRadius, BorderRadius.circular(PRounded.r2_5));
        expect(
          tester.widget<AnimatedScale>(_cell('가계부').first).scale,
          reduce ? 1 : (46 - 2) / 46,
        );
        expect(tester.getSize(surface), size);
        await g.cancel();
        await tester.pump();
        expect(face().color, const Color(0x00000000));
        await tester.pump(const Duration(seconds: 15));
      },
    );
  }

  testWidgets('읽기 — 칸 하나가 이름만 읽는 버튼이고 읽기 도구로도 열린다', (tester) async {
    final handle = tester.ensureSemantics();
    await openLiveApp(tester, '/more');
    final node = find.semantics
        .byLabel('가계부')
        .evaluate()
        .where((n) => n.rect.height == 46);
    expect(node, hasLength(1));
    final data = node.single.getSemanticsData();
    expect(data.label, '가계부');
    expect(data.hint, isEmpty);
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(node.single.childrenCount, 0);
    tester.semantics.tap(find.semantics.byPredicate((n) => n == node.single));
    await waitLive(tester, 1500);
    expect(find.byType(MoreScreen), findsNothing);
    handle.dispose();
    await tester.pump(const Duration(seconds: 15));
  });
}
