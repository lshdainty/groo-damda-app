// 종목 상세에서 Tab 으로 옮긴 초점은 늘 화면에 보인다 — 스크롤로 떨어져 나갔지만 살려 둔 띠(차트 · 호가)도 그 자리로 스크롤한다.
//
// 살려 둔 띠(StocksKeepAlive)는 목록이 자리를 잡아 주지 않는 동안에도 초점을 받는다. 그때 자리를 물으면 셈이 되지 않아(NaN) 초점은 보이지 않는
// 단추에 머물고 목록은 움직이지 않았다. 띠가 떨어져 나갈 만큼 목록이 길 때 생긴다 — 큰 글자 · 가로 화면.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/live_app.dart';
import '../support/tab_to.dart';

ScrollPosition _list(WidgetTester tester) => find
    .byType(Scrollable)
    .evaluate()
    .map((e) => (e as StatefulElement).state as ScrollableState)
    .where(
      (s) =>
          s.position.axis == Axis.vertical &&
          s.position.hasContentDimensions &&
          s.position.maxScrollExtent > 0,
    )
    .last
    .position;

void main() {
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final (name, size, scale, still) in [
    ('세로 · 보통 글자', const Size(390, 844), 1.0, false),
    ('세로 · 글자 200%', const Size(390, 844), 2.0, false),
    ('가로 · 보통 글자', const Size(844, 390), 1.0, false),
    ('가로 · 모션 줄이기', const Size(844, 390), 1.0, true),
  ]) {
    for (final broker in ['toss', 'namu']) {
      for (final back in [false, true]) {
        final key = back ? 'Shift+Tab' : 'Tab';
        testWidgets('$broker · $name — 목록 끝에서 $key 로 옮긴 초점은 늘 보인다', (
          tester,
        ) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          if (still) {
            tester.platformDispatcher.accessibilityFeaturesTestValue =
                const FakeAccessibilityFeatures(disableAnimations: true);
            addTearDown(
              tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
            );
          }
          final app = await openLiveApp(tester, '/more', size: size);
          app.router.push('/stocks/$broker/005930');
          await waitLive(tester, 2500);
          final list = _list(tester);
          list.jumpTo(list.maxScrollExtent);
          await waitLive(tester, 500);
          if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          final hidden = <String>[];
          for (var i = 1; i <= 14; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            // 스크롤이 다 끝난 뒤에 잰다
            await waitLive(tester, 1500);
            final rect = FocusManager.instance.primaryFocus!.rect;
            if (!rect.isFinite || rect.top < 0 || rect.bottom > size.height) {
              hidden.add('$key $i ${focusedText()} $rect @${list.pixels}');
            }
          }
          if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          expect(hidden, isEmpty);
          await tester.pump(const Duration(seconds: 15));
        });
      }
    }
  }
}
