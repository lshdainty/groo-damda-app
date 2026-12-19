import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';

/// 시트 짜임이 넘친 채 그려질 프레임을 건너뛰는 덮개 — 시트의 보통 짜임(머리 · 본문 · 바닥 고정)을 감싼다.
///
/// 시트 짜임은 지난 레이아웃에서 잰 머리 · 바닥 높이로 고른다. 처음 열린 시트(잰 값이 없다)나 화면을 돌린 직후(머리가 다른 폭에서
/// 잰 높이다)에는 그 값이 이번 프레임과 달라, 머리 + 바닥이 시트를 넘는데도(넘침 규정) 보통 짜임이 한 번 놓일 수 있다. 그 프레임을
/// 그대로 그리면 넘친 줄무늬(넘침 경고)가 한 번 보이고 다음 프레임에 머리 스크롤 짜임으로 바뀐다. 이 덮개는 그리기 직전에 이번
/// 레이아웃의 실제 높이로 넘침을 다시 세어([overflowing]) 넘치면 그 한 프레임의 내용을 그리지 않는다 — 시트 바탕은 그대로이고,
/// [overflowing] 이 다음 프레임에 짜임을 바꾸도록 맡는다.
class SheetOverflowPaintGuard extends SingleChildRenderObjectWidget {
  const SheetOverflowPaintGuard({
    super.key,
    required this.overflowing,
    super.child,
  });

  /// 이번 레이아웃의 시트 최대 높이로 센 넘침 — 참이면 이 프레임을 그리지 않는다.
  final bool Function(double maxHeight) overflowing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderSheetOverflowPaintGuard(overflowing);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSheetOverflowPaintGuard renderObject,
  ) {
    renderObject.overflowing = overflowing;
  }
}

/// [SheetOverflowPaintGuard] 의 렌더 상자.
class RenderSheetOverflowPaintGuard extends RenderProxyBox {
  RenderSheetOverflowPaintGuard(this.overflowing);

  bool Function(double maxHeight) overflowing;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (overflowing(constraints.maxHeight)) return;
    super.paint(context, offset);
  }
}
