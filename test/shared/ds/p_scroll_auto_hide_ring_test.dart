// 숨는 머리의 가장자리 단추 — 초점 링(바깥 2 · 띄움 2)이 이웃한 칸에 덮이거나 잘리지 않는다. 링은 놓인 자리를 차지하지 않으므로
// 그림의 픽셀로 본다. 초점이 없을 때의 배치 · 숨는 높이는 그대로다.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/scroll_auto_hide/p_scroll_auto_hide.dart';

final _shot = GlobalKey();
const _box = Size(300, 400);
const _ring = kFocusRingOffset + kFocusRingWidth;

/// 위 고정 줄 50 · 숨는 영역 100 · 아래 고정 줄 60 — 단추(높이 40)가 저마다 제 칸의 아래 끝에, 아래 고정 줄은 위 끝에 붙어 있다.
/// [ring] 의 단추에 링을 그리고, [node] 를 주면 그 단추가 초점을 받는다.
Widget _host({String? ring, FocusNode? node, ScrollController? controller}) {
  Widget edge(String name, [Alignment at = Alignment.bottomCenter]) => Align(
    alignment: at,
    child: Focus(
      focusNode: ring == name ? node : null,
      child: PFocusRing(
        visible: ring == name,
        style: const PFocusRingStyle(radius: PRounded.r2),
        child: SizedBox(key: ValueKey(name), width: 120, height: 40),
      ),
    ),
  );
  return MaterialApp(
    theme: GrooTheme.light(),
    home: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _shot,
        child: SizedBox.fromSize(
          size: _box,
          child: PScrollAutoHide(
            controller: controller,
            pinnedTop: SizedBox(height: 50, child: edge('위 줄')),
            header: SizedBox(height: 100, child: edge('숨는 영역')),
            pinnedBottom: SizedBox(
              height: 60,
              child: edge('아래 줄', Alignment.topCenter),
            ),
            builder: (context, c, h) => ListView(
              controller: c,
              padding: EdgeInsets.only(top: h),
              children: const [
                ColoredBox(
                  color: Color(0xFF00FF00),
                  child: SizedBox(height: 2000),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

typedef _Pixels = ({ByteData data, int width});

Future<_Pixels> _pixels(WidgetTester tester) async {
  final ro = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final img = await ro.toImage();
    return (data: (await img.toByteData())!, width: img.width);
  }))!;
}

Color _at(_Pixels p, double x, double y) {
  final k = (y.floor() * p.width + x.floor()) * 4;
  return Color.fromARGB(
    255,
    p.data.getUint8(k),
    p.data.getUint8(k + 1),
    p.data.getUint8(k + 2),
  );
}

void main() {
  Future<ScrollController> pump(
    WidgetTester tester,
    String ring, {
    bool focus = true,
  }) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _host(ring: ring, node: node, controller: controller),
    );
    await tester.pumpAndSettle();
    if (focus) {
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
    }
    return controller;
  }

  Color ringColor(WidgetTester tester) =>
      tester.element(find.byType(PScrollAutoHide)).colors.strokeFocusRing;

  /// 링의 네 변 가운데가 모두 그려졌다.
  Future<void> expectWholeRing(WidgetTester tester, String name) async {
    final r = tester.getRect(find.byKey(ValueKey(name))).inflate(_ring);
    final px = await _pixels(tester);
    final want = ringColor(tester);
    expect(_at(px, r.center.dx, r.top + 1), want, reason: '$name 위');
    expect(_at(px, r.center.dx, r.bottom - 1), want, reason: '$name 아래');
    expect(_at(px, r.left + 1, r.center.dy), want, reason: '$name 왼쪽');
    expect(_at(px, r.right - 1, r.center.dy), want, reason: '$name 오른쪽');
  }

  for (final name in ['위 줄', '숨는 영역']) {
    testWidgets('$name 맨 아래 단추의 링이 아래 칸에 덮이지 않는다', (tester) async {
      await pump(tester, name);
      await expectWholeRing(tester, name);
    });
  }

  testWidgets('아래 줄 맨 위 단추의 링이 위 칸에 덮이지 않는다 — 다 숨어 위 줄에 붙어도', (tester) async {
    await pump(tester, '아래 줄');
    await expectWholeRing(tester, '아래 줄');
    final g = await tester.startGesture(const Offset(150, 380));
    await g.moveBy(const Offset(0, -300));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('아래 줄'))).top, 50);
    await expectWholeRing(tester, '아래 줄');
  });

  testWidgets('초점이 없으면 그리는 차례가 그대로다 — 칸 밖은 이웃 칸의 바탕이다', (tester) async {
    await pump(tester, '숨는 영역', focus: false);
    final r = tester.getRect(find.byKey(const ValueKey('숨는 영역')));
    final px = await _pixels(tester);
    final fill = tester
        .element(find.byType(PScrollAutoHide))
        .colors
        .bgLayerDefault;
    expect(_at(px, r.center.dx, r.bottom + _ring - 1), fill);
  });

  testWidgets('숨는 영역이 반쯤 숨어도 링 아래가 남는다', (tester) async {
    final c = await pump(tester, '숨는 영역');
    // 스냅 없이 그 자리에 둔다(알림의 끝이 오지 않게 끄는 중에 본다)
    final g = await tester.startGesture(const Offset(150, 380));
    await g.moveBy(const Offset(0, -30));
    await tester.pump();
    expect(c.offset, 30);
    final r = tester.getRect(find.byKey(const ValueKey('숨는 영역')));
    expect(r.bottom, 50 + 100 - 30);
    final px = await _pixels(tester);
    expect(_at(px, r.center.dx, r.bottom + _ring - 1), ringColor(tester));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('다 숨으면 링도 남지 않고, 배치 · 숨는 높이는 그대로다', (tester) async {
    final c = await pump(tester, '숨는 영역');
    expect(
      tester
          .getSize(find.byKey(const ValueKey('pscrollautohide-header')))
          .height,
      100,
    );
    final g = await tester.startGesture(const Offset(150, 380));
    await g.moveBy(const Offset(0, -300));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(c.offset, 300);
    expect(
      tester.getRect(find.byKey(const ValueKey('숨는 영역'))).bottom,
      50,
      reason: '100 을 다 숨었다',
    );
    final px = await _pixels(tester);
    final fill = tester
        .element(find.byType(PScrollAutoHide))
        .colors
        .bgLayerDefault;
    // 위 줄 50 + 아래 줄 60 이 빈틈없이 바탕색이고 그 아래가 목록이다
    for (var y = 0.5; y < 110; y++) {
      expect(_at(px, 150, y), fill, reason: 'y $y');
    }
    expect(_at(px, 150, 110.5), const Color(0xFF00FF00));
  });
}
