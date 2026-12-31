import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 가로 스크롤 줄(탭 · 칩)의 스크롤 — 키보드로 옮긴 칸을 드러낼 때 줄 끝에서 [padding] 을 띄운다(웹 `scroll-padding`).
///
/// Flutter 는 초점 칸의 변을 줄 끝에 딱 맞춰 세워, 상자 밖 4 를 쓰는 초점 링이 잘리고 양 끝 흐림 아래에 걸린다. 여유는 스펙의
/// scrollPadding 이다 — 칩 줄 · Chip Tabs 24, Line 16. 줄보다 긴 칸이면 남는 만큼만 띄운다.
///
/// 순회 방침(Tab `keepVisibleAtEnd` · Shift+Tab `keepVisibleAtStart`)은 가는 쪽을 먼저 보고, 반대쪽에 숨은 칸도 드러낸다
/// (끝 ↔ 처음을 돌아갈 때 — 시트 본문 [PBottomSheetBodyScrollController] 와 같다). 이미 여유 안에 있으면 그대로다.
class PRowScrollController extends ScrollController {
  PRowScrollController({required this.padding, super.debugLabel});

  final double padding;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _RowScrollPosition(
    padding: padding,
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

/// [context] 의 칸 전체를 그 칸이 든 가로 줄에서 드러낸다 — 초점이 칸 안의 작은 단추에 있거나(입력값 칩의 지우기), 초점만 옮기고
/// 드러내지 않는 길(라디오 묶음의 화살표)에서 부른다. 줄은 [PRowScrollController] 를 쓴다.
void revealInRow(BuildContext context) {
  final row = Scrollable.maybeOf(context, axis: Axis.horizontal);
  final box = context.findRenderObject();
  if (row == null || box == null) return;
  row.position.ensureVisible(
    box,
    alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
  );
}

class _RowScrollPosition extends ScrollPositionWithSingleContext {
  _RowScrollPosition({
    required this.padding,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  final double padding;

  @override
  Future<void> ensureVisible(
    RenderObject object, {
    double alignment = 0.0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
    RenderObject? targetRenderObject,
  }) {
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (viewport == null ||
        alignmentPolicy == ScrollPositionAlignmentPolicy.explicit) {
      return super.ensureVisible(
        object,
        alignment: alignment,
        duration: duration,
        curve: curve,
        alignmentPolicy: alignmentPolicy,
        targetRenderObject: targetRenderObject,
      );
    }
    var rect = object.paintBounds;
    if (targetRenderObject != null && targetRenderObject != object) {
      rect = MatrixUtils.transformRect(
        targetRenderObject.getTransformTo(object),
        rect.intersect(targetRenderObject.paintBounds),
      );
    }
    final room = math.max(0.0, viewportDimension - rect.width);
    final pad = math.min(padding, room / 2);
    rect = Rect.fromLTRB(
      rect.left - pad,
      rect.top,
      rect.right + pad,
      rect.bottom,
    );
    double reveal(double at) => clampDouble(
      viewport.getOffsetToReveal(object, at, rect: rect, axis: axis).offset,
      minScrollExtent,
      maxScrollExtent,
    );
    final end = reveal(1);
    final start = reveal(0);
    final after = end > pixels ? end : null;
    final before = start < pixels ? start : null;
    final to = alignmentPolicy == ScrollPositionAlignmentPolicy.keepVisibleAtEnd
        ? after ?? before
        : before ?? after;
    if (to == null) return Future<void>.value();
    if (duration == Duration.zero) {
      jumpTo(to);
      return Future<void>.value();
    }
    return animateTo(to, duration: duration, curve: curve);
  }
}
