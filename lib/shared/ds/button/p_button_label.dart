import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';

/// 버튼 라벨 — 한 줄이 기본이고, 받은 폭을 다 써도 들지 않을 때만 낱말 사이에서 줄을 바꾼다("…" 로 줄이지 않는다). 낱말 하나가
/// 버튼보다 길면 칸 끝에서 끊는다(DESIGN.md "줄바꿈"). 여러 줄이면 가운데 맞춤이고, 글 상자는 가장 긴 줄 폭이라 앞 아이콘이 글
/// 옆에 붙는다. 읽는 이름은 원래 글이다.
///
/// [singleLine] — 날짜 기간이 든 라벨. 줄을 바꾸지 않는다(부르는 쪽이 날짜 표기를 줄인다, button.md "긴 라벨").
class PButtonLabel extends StatelessWidget {
  const PButtonLabel(
    this.label, {
    super.key,
    required this.style,
    this.singleLine = false,
    this.textKey,
  });

  final String label;
  final TextStyle style;
  final bool singleLine;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    if (singleLine) {
      return Text(
        label,
        key: textKey,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: style,
      );
    }
    return KeepAllFit(
      joinOnlyWhenWrapped: true,
      child: Text(
        label,
        key: textKey,
        semanticsLabel: label,
        textAlign: TextAlign.center,
        textWidthBasis: TextWidthBasis.longestLine,
        style: style,
      ),
    );
  }
}

/// 버튼 안 내용([PButtonLabel] + 아이콘)의 자리 — 폭은 내용만큼이고, 한 줄로 다 들지 않아 라벨이 줄을 바꾸면 놓인 폭을 다 쓴다(웹의
/// 버튼 상자와 같다). 줄을 바꾼 뒤의 좁은 글 폭을 버튼 폭으로 돌려주면, 둘레(목록 줄 · 카드 머리)가 "옆에 든다" 고 보고 두 줄 버튼을
/// 글 옆에 끼운다. 부모가 폭 · 높이를 정하면 그 가운데에 선다.
class PButtonLabelBox extends SingleChildRenderObjectWidget {
  const PButtonLabelBox({super.key, required Widget super.child});

  @override
  RenderPButtonLabelBox createRenderObject(BuildContext context) =>
      RenderPButtonLabelBox();
}

class RenderPButtonLabelBox extends RenderAligningShiftedBox {
  RenderPButtonLabelBox()
    : super(alignment: Alignment.center, textDirection: null);

  Size _sizeFor(BoxConstraints c, Size content, double oneLine) {
    final wrapped = c.hasBoundedWidth && oneLine > c.maxWidth;
    return c.constrain(
      Size(
        wrapped ? c.maxWidth : math.max(content.width, c.minWidth),
        content.height,
      ),
    );
  }

  @override
  void performLayout() {
    final box = child!;
    box.layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeFor(
      constraints,
      box.size,
      box.getMaxIntrinsicWidth(double.infinity),
    );
    alignChild();
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sizeFor(
    constraints,
    child!.getDryLayout(constraints.loosen()),
    child!.getMaxIntrinsicWidth(double.infinity),
  );
}
