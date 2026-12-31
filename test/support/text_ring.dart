import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/focus_ring/p_text_focus_ring.dart';

/// [at] 아래의 글 링 — 그리지 않으면 null. 화면 좌표.
Rect? textRingOf(BuildContext at) {
  RenderPTextFocusRing? ring;
  void visit(Element e) {
    final ro = e.renderObject;
    if (ring == null && ro is RenderPTextFocusRing) ring = ro;
    if (ring == null) e.visitChildren(visit);
  }

  visit(at as Element);
  final rect = ring?.ringRect;
  return rect == null
      ? null
      : MatrixUtils.transformRect(ring!.getTransformTo(null), rect);
}

/// 링이 서 있고, 화면 안에 다 들어온다. 이름 글보다 넓게 퍼지지 않는다(글 끝에서 4).
void expectTextRing(WidgetTester tester, BuildContext at) {
  final ring = textRingOf(at);
  expect(ring, isNotNull, reason: '키보드로 누르면 링이 선다');
  final screen =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(
    screen.contains(ring!.topLeft) && screen.contains(ring.bottomRight),
    isTrue,
    reason: '화면 끝에서 잘리지 않는다 — $ring',
  );
}
