// 탭 화면에서 키보드 초점은 떠 있는 하단 탭 바에 가리지 않는다 — 진짜 앱에서 Tab 으로 끝까지 내려갔다가 Shift+Tab 으로 올라온다.
// (QA 2026-12-31 안드로이드 — 화면 아래쪽 단추의 테두리가 바 뒤로 들어갔다. DESIGN "WCAG 2.4.11")
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/bottom_navigation/p_bottom_navigation.dart';
import 'package:groo_damda_app/shared/ds/scroll_auto_hide/p_scroll_auto_hide.dart';

import '../support/live_app.dart';
import '../support/tab_to.dart';

void main() {
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final path in [
    '/home',
    '/expense',
    '/expense?tab=assets',
    '/expense?tab=stats',
    '/expense?tab=budget',
    '/calendar',
    '/more',
  ]) {
    testWidgets('$path — 세로 스크롤 안의 초점은 링까지 바 위 · 머리 아래', (tester) async {
      const size = Size(360, 520);
      await openLiveApp(tester, path, size: size);
      final hidden = <String>[];
      final seen = <FocusNode>{};

      Future<void> check() async {
        await waitLive(tester, 500);
        final node = FocusManager.instance.primaryFocus!;
        final at = node.context!;
        final list = Scrollable.maybeOf(at, axis: Axis.vertical);
        if (list == null) return;
        seen.add(node);
        final view = list.context.findRenderObject()! as RenderBox;
        final top = view.localToGlobal(Offset.zero).dy;
        final head = list.context
            .findAncestorStateOfType<PScrollAutoHideState>();
        // 펼친 바의 윗변 — 아래 14 + 66
        const bar = 520 - 14 - kBottomNavigationHeight;
        final ring = node.rect.inflate(4);
        final low = top + (head?.visibleBottom ?? 0);
        // 보이는 곳보다 큰 것은 윗변을 맞춘다 · 목록 맨 위에서는 더 내릴 수 없다(링을 안쪽에 그리는 캘린더 칸)
        final under = ring.top < low - 0.5 && list.position.pixels > 0;
        final over = ring.bottom > bar + 0.5 && ring.height <= bar - low;
        if (under || over) {
          hidden.add('${focusedText()} $ring (보이는 곳 $low ~ $bar)');
        }
      }

      for (var i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await check();
      }
      for (var i = 0; i < 40; i++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
        await check();
      }
      expect(seen, isNotEmpty, reason: '전제 — 스크롤 안의 자리를 지났다');
      expect(hidden, isEmpty);
      await tester.pump(const Duration(seconds: 15));
    });
  }
}
