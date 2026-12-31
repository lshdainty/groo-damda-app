// 키보드 초점은 떠 있는 하단 탭 바 · 고정 머리에 가리지 않는다 — 요소와 링(바깥 4)이 다 보일 만큼만 옮긴다(DESIGN WCAG 2.4.11).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/scroll/focus_clear_of_bars.dart';
import 'package:groo_damda_app/shared/ds/scroll_auto_hide/p_scroll_auto_hide.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

const _bar = 80.0;
const _view = 600.0;

Future<ScrollController> _pump(
  WidgetTester tester, {
  int count = 30,
  double height = 50,
  double gap = 10,
  bool reduce = false,
  bool head = false,
  double width = 400,
  AlignmentGeometry align = Alignment.center,
}) async {
  tester.view.physicalSize = Size(width, _view);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  Widget list([ScrollController? c, double inset = 0]) => SingleChildScrollView(
    controller: c ?? controller,
    padding: EdgeInsets.only(top: inset, bottom: _bar + 24),
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: Align(
              alignment: align,
              child: SizedBox(
                height: height,
                width: 200,
                child: TextButton(onPressed: () {}, child: Text('줄 $i')),
              ),
            ),
          ),
      ],
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: PSnackbarHost(
          closeLabel: '닫기',
          child: PFocusClearOfBars(child: child!),
        ),
      ),
      home: PFocusCover(
        bottom: _bar,
        child: head
            ? PScrollAutoHide(
                controller: controller,
                pinnedTop: const SizedBox(height: 40),
                header: const SizedBox(height: 120),
                builder: (_, c, inset) => list(c, inset),
              )
            : list(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Rect _focused(WidgetTester tester) =>
    FocusManager.instance.primaryFocus!.rect.inflate(4);

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
  await tester.pumpAndSettle();
}

void main() {
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  testWidgets('Tab 으로 내려가면 링 아래 끝이 바 윗변에 딱 닿는다 — 더 띄우지 않는다', (tester) async {
    final c = await _pump(tester);
    var moved = 0;
    for (var i = 0; i < 30; i++) {
      final before = c.offset;
      await _tab(tester);
      final r = _focused(tester);
      expect(r.bottom, lessThanOrEqualTo(_view - _bar + 0.5), reason: '줄 $i');
      if (c.offset != before) {
        moved++;
        expect(r.bottom, moreOrLessEquals(_view - _bar, epsilon: 0.5));
      }
    }
    expect(moved, greaterThan(10));
  });

  testWidgets('Shift+Tab 으로 올라가면 링 위 끝까지 보인다', (tester) async {
    await _pump(tester);
    for (var i = 0; i < 30; i++) {
      await _tab(tester);
    }
    for (var i = 28; i > 0; i--) {
      await _tab(tester, back: true);
      expect(_focused(tester).top, greaterThanOrEqualTo(-0.5), reason: '줄 $i');
    }
  });

  testWidgets('숨는 머리 — 드러난 머리 아래에 링까지 보인다', (tester) async {
    await _pump(tester, head: true);
    final head = tester.state<PScrollAutoHideState>(
      find.byType(PScrollAutoHide),
    );
    for (var i = 0; i < 30; i++) {
      await _tab(tester);
      expect(
        _focused(tester).bottom,
        lessThanOrEqualTo(_view - _bar + 0.5),
        reason: '줄 $i',
      );
    }
    for (var i = 28; i > 0; i--) {
      await _tab(tester, back: true);
      expect(
        _focused(tester).top,
        greaterThanOrEqualTo(head.visibleBottom - 0.5),
        reason: '줄 $i',
      );
    }
  });

  PSnackbarHostState host(WidgetTester tester) =>
      tester.state<PSnackbarHostState>(find.byType(PSnackbarHost));

  Future<void> focus(WidgetTester tester, String text) async {
    Focus.of(tester.element(find.text(text))).requestFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 400));
  }

  // 피할 것이 없어 띠는 화면 맨 아래에 선다 — 줄어든 탭 바를 따라 내려간 띠처럼, 펼친 바(80) 위로 센다
  for (final message in ['저장했어요.', '아주 긴 알림 글이라 여러 줄로 나뉘어요. ' * 4]) {
    testWidgets('스낵바가 떠 있으면 그 위까지 보인다(${message.length}자)', (tester) async {
      final c = await _pump(tester);
      host(tester).show(message: message);
      // 나타나는 중에 옮긴 초점도 다 선 자리로 센다
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await focus(tester, '줄 8');
      final height = tester
          .getSize(find.byKey(const ValueKey('snackbar-band')))
          .height;
      expect(height, message.length > 20 ? greaterThan(60) : 44);
      expect(
        _focused(tester).bottom,
        moreOrLessEquals(_view - _bar - 8 - height, epsilon: 0.5),
      );
      expect(c.offset, greaterThan(0));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });
  }

  testWidgets('넓은 화면 — 띠(최대 464) 옆으로 비켜 있으면 스낵바는 세지 않는다', (tester) async {
    await _pump(tester, width: 1000, align: Alignment.centerLeft);
    host(tester).show(message: '저장했어요.');
    await tester.pump(const Duration(milliseconds: 300));
    // 단추 0 ~ 200, 띠 268 ~ 732
    await focus(tester, '줄 8');
    expect(
      _focused(tester).bottom,
      moreOrLessEquals(_view - _bar, epsilon: 0.5),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('초점이 온 뒤에 뜬 스낵바 · 사라지는 스낵바 때문에는 움직이지 않는다', (tester) async {
    final c = await _pump(tester);
    // 줄 7 은 420 ~ 470 — 바(520) 위라 다 보이고, 띠(468)에는 가린다
    await focus(tester, '줄 7');
    expect(c.offset, 0);
    host(tester).show(message: '저장했어요.');
    await tester.pump(const Duration(milliseconds: 500));
    expect(host(tester).restingBand(floor: _view - _bar)!.top, 468);
    expect(c.offset, 0);
    host(tester).dismiss();
    await tester.pump();
    expect(host(tester).restingBand(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('다 보이면 움직이지 않는다 · 큰 요소는 윗변을 맞춘다', (tester) async {
    final small = await _pump(tester, count: 5);
    for (var i = 0; i < 5; i++) {
      await _tab(tester);
      expect(small.offset, 0);
    }
    final big = await _pump(tester, count: 4, height: 700);
    await _tab(tester);
    await _tab(tester);
    expect(big.offset, greaterThan(0));
    expect(_focused(tester).top, moreOrLessEquals(0, epsilon: 0.5));
  });

  testWidgets('모션 줄이기 — 바로 옮긴다', (tester) async {
    final c = await _pump(tester, reduce: true);
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump();
      expect(
        _focused(tester).bottom,
        lessThanOrEqualTo(_view - _bar + 0.5),
        reason: '줄 $i',
      );
      final at = c.offset;
      await tester.pumpAndSettle();
      expect(c.offset, at, reason: '줄 $i — 한 번에 옮겼다');
    }
  });

  testWidgets('손가락으로 쓰는 동안은 움직이지 않는다', (tester) async {
    final c = await _pump(tester);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    // 줄 8 은 480 ~ 530 — 바(520)에 걸친다
    Focus.of(tester.element(find.text('줄 8'))).requestFocus();
    await tester.pumpAndSettle();
    expect(_focused(tester).bottom, greaterThan(_view - _bar));
    expect(c.offset, 0);
  });
}
