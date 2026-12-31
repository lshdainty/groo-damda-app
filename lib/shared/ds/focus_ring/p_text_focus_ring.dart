import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';

/// 단추가 아닌 글의 초점 링 — 두께 2 · 띄움 2 · 모서리 radius-r1(4), 색은 `stroke-focus-ring`(브랜드 채움 위는 [color] 로 흰색).
///
/// 링은 **글을 감싼 만큼**이다. 제목은 줄 폭을 다 받는 자리(늘린 열 · Expanded)에 놓이기도 해서 상자가 아니라 [child] 안에 그려진 글줄의
/// 자리를 재어 두른다 — 줄이 바뀌면 줄 전체를 하나로, 이름에 붙은 아이콘은 함께. 그리기만 하므로 배치 · 누름 · 읽기는 그대로다.
class PTextFocusRing extends SingleChildRenderObjectWidget {
  const PTextFocusRing({
    super.key,
    required this.visible,
    this.color,
    required Widget super.child,
  });

  final bool visible;
  final Color? color;

  @override
  RenderPTextFocusRing createRenderObject(BuildContext context) =>
      RenderPTextFocusRing(visible, color ?? context.colors.strokeFocusRing);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPTextFocusRing renderObject,
  ) => renderObject
    ..visible = visible
    ..color = color ?? context.colors.strokeFocusRing;
}

class RenderPTextFocusRing extends RenderProxyBox {
  RenderPTextFocusRing(this._visible, this._color);

  bool _visible;
  bool get visible => _visible;
  set visible(bool v) {
    if (v == _visible) return;
    _visible = v;
    markNeedsPaint();
  }

  Color _color;
  Color get color => _color;
  set color(Color v) {
    if (v == _color) return;
    _color = v;
    if (_visible) markNeedsPaint();
  }

  /// 링의 바깥 변(이 상자의 좌표) — 보이지 않거나 글이 없으면 null.
  Rect? get ringRect => _visible
      ? _textRect()?.inflate(kFocusRingOffset + kFocusRingWidth)
      : null;

  /// 안에 그려진 글줄(글꼴로 그리는 아이콘 포함)을 모두 품는 자리 — 좌우는 글줄, 위아래는 글 상자(줄 높이).
  Rect? _textRect() {
    Rect? all;
    void visit(RenderObject o) {
      if (o is RenderParagraph && o.hasSize) {
        // 읽는 이름(semanticsLabel)이 아니라 그려진 글로 센다 — 줄바꿈을 묶는 보이지 않는 글자까지 든 길이다
        final length = o.text.toPlainText(includeSemanticsLabels: false).length;
        final boxes = o.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: length),
        );
        if (boxes.isNotEmpty) {
          var left = double.infinity;
          var right = double.negativeInfinity;
          for (final b in boxes) {
            if (b.left < left) left = b.left;
            if (b.right > right) right = b.right;
          }
          // 말줄임으로 잘린 글은 글 상자까지만
          final box = Offset.zero & o.size;
          final r = MatrixUtils.transformRect(
            o.getTransformTo(this),
            Rect.fromLTRB(left, 0, right, o.size.height).intersect(box),
          );
          all = all?.expandToInclude(r) ?? r;
        }
      }
      o.visitChildren(visit);
    }

    visitChildren(visit);
    return all;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final rect = ringRect;
    if (rect == null) return;
    // 선은 바깥 변 안쪽으로 2 — 가운데 선의 모서리 = 글 모서리 4 + 띄움 2 + 두께의 반
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.shift(offset).deflate(kFocusRingWidth / 2),
        const Radius.circular(
          PRounded.r1 + kFocusRingOffset - kFocusRingWidth / 2,
        ),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = kFocusRingWidth
        ..color = _color,
    );
  }
}
