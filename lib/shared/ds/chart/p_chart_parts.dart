import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/l10n/ds_l10n.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/bottom_navigation/p_bottom_navigation.dart'
    show bottomNavigationTopInset;
import 'package:groo_damda_app/shared/ds/chart/p_chart_values.dart';
import 'package:groo_damda_app/shared/ds/chip/press_area.dart';
import 'package:groo_damda_app/shared/ds/list/list_row.dart'
    show kPListStackBelowEm;
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';

/// Chart 의 부품 — 차트 상자 · 툴팁 · 지표 타일 · 도넛 범례 · 표로 보기. 규칙은 p_chart.dart 머리 설명이다.

const _tabular = [FontFeature.tabularFigures()];

// ── 그려짐 ───────────────────────────────────────────────────

/// 그려짐 — 처음 그릴 때 한 번 300ms(막대 높이 · 선 길이 · 조각 각도), 모션 줄이기면 바로 그린다. [builder] 가 0 → 1 의
/// 진행을 받아 그린다. 다 그려진 뒤에는 늘 1 이다(다시 그려도 처음처럼 돌지 않는다).
class PChartDrawIn extends StatefulWidget {
  const PChartDrawIn({super.key, required this.builder});

  final Widget Function(BuildContext context, double progress) builder;

  @override
  State<PChartDrawIn> createState() => _PChartDrawInState();
}

class _PChartDrawInState extends State<PChartDrawIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PDuration.d6,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) =>
        widget.builder(context, PEasing.enter.transform(_controller.value)),
  );
}

// ── 차트 상자 ─────────────────────────────────────────────────

/// 차트 상자 — 카드 본문 안 폭 100% · 바탕 없음. 높이는 쓰는 자리가 정한다(고정 비율을 두지 않는다).
///
/// 접근성: 상자 하나가 이름 있는 이미지다 — [label] 이 요약 이름("10월 수입 · 지출 추이, 수입 4,200,000원 · …"),
/// [description] 이 대체 글(지표 타일 · 목록 범례의 요약). 안의 그림 · 툴팁은 보조 기술에서 뺀다 — 같은 값은 범례 · 표로 보기가
/// 준다.
class PChartFrame extends StatelessWidget {
  const PChartFrame({
    super.key,
    required this.label,
    required this.child,
    this.description,
    this.height,
  });

  /// 요약 이름 — "{기간} {무엇} — {핵심 값}".
  final String label;

  /// 대체가 되는 범례(지표 타일 · 목록)의 글 — 읽는 값.
  final String? description;

  /// 높이(px) — 쓰는 자리가 정한다.
  final double? height;

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: label,
    value: description,
    child: ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('chart-frame'),
        width: double.infinity,
        height: height,
        child: child,
      ),
    ),
  );
}

// ── 툴팁 ─────────────────────────────────────────────────────

/// 글 옆 표시(색 네모)를 그 글 첫 줄의 세로 가운데에 둔다 — 글과 위를 맞춰 놓을 때(CrossAxisAlignment.start) 쓴다. 높이가
/// [style] 의 글줄 하나(글자 배율 포함)라 한 줄 글에서는 가운데 맞춤과 같다.
class PFirstLineCenter extends StatelessWidget {
  const PFirstLineCenter({super.key, required this.style, required this.child});

  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height:
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!,
    child: Center(widthFactor: 1, child: child),
  );
}

/// 툴팁 줄 "■ 라벨 값" — 색 네모 8(모서리 2) ↔ 라벨 6 · 라벨 13 fg-neutral-muted ↔ 값(12 이상) · 값 13 · 700 · fg-neutral ·
/// 고정폭 숫자(오른쪽).
///
/// 칸이 모자라면 **이름이 먼저 낱말 단위로 줄을 바꾸고 금액은 한 줄을 지킨다**. 금액이 이름 옆에 못 서면 통째로 다음 줄 오른쪽으로
/// 가고, 새 줄에서도 넘칠 때만 쉼표 뒤에서 꺾는다(DESIGN.md "줄바꿈" 의 금액 규칙, 디자인시스템 판정 12-30 9번) — 큰 글자에서
/// 이름이 한 줄을 다 차지해 금액이 세 자리 묶음마다 쪼개지지 않게.
class PChartTooltipRow extends StatelessWidget {
  const PChartTooltipRow({
    super.key,
    this.swatch,
    required this.name,
    required this.value,
  });

  /// 색 네모 — 없으면(지출 · 한도 같은 덧줄) 네모 없이 글만.
  final Color? swatch;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _TooltipRowLayout(
      key: const ValueKey('chart-tooltip-row'),
      name: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (swatch != null) ...[
            // 네모는 이름 첫 줄의 가운데 — 이름이 여러 줄이어도 묶음 가운데로 내려가지 않는다
            PFirstLineCenter(
              style: PTypography.t3,
              child: Container(
                key: const ValueKey('chart-tooltip-swatch'),
                width: PSpacing.x2,
                height: PSpacing.x2,
                decoration: BoxDecoration(
                  color: swatch,
                  borderRadius: BorderRadius.circular(PRounded.r0_5),
                ),
              ),
            ),
            const SizedBox(width: PSpacing.x1_5),
          ],
          // 이름은 낱말 단위로 줄을 바꾼다(낱말 안에서 끊지 않는다) — 읽는 이름은 원래 글
          Flexible(
            child: Text(
              keepAll(name),
              semanticsLabel: name,
              key: const ValueKey('chart-tooltip-label'),
              style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
            ),
          ),
        ],
      ),
      // 금액은 쉼표 뒤에서만 줄을 바꾼다(DESIGN.md "줄바꿈" 의 금액 예외) — 칸보다 긴 금액이 세 자리 묶음 가운데서 갈라지지
      // 않게. 읽는 이름은 원래 글
      value: Text(
        keepAllAmount(value),
        semanticsLabel: value,
        key: const ValueKey('chart-tooltip-value'),
        textAlign: TextAlign.end,
        style: PTypography.t3.copyWith(
          color: c.fgNeutral,
          fontWeight: FontWeight.w700,
          fontFeatures: _tabular,
        ),
      ),
    );
  }
}

/// 툴팁 줄의 배치 — 앞(네모 + 이름) · 뒤(금액) 둘, 사이 12 이상. 이름의 가장 긴 낱말과 금액(한 줄)이 한 줄에 들면 금액은 줄 오른쪽
/// 끝, 이름은 남는 폭에서 낱말 단위로 줄을 바꾸고 둘은 세로 가운데다. 들지 않으면 금액이 **통째로 다음 줄 오른쪽**으로 간다(이름
/// 줄과 사이 0, 이름은 줄 폭 전체) — 쉼표 뒤에서 꺾는 것은 새 줄에서도 넘칠 때만이다(DESIGN.md "줄바꿈" 의 "띄어쓰기에서 먼저
/// 넘깁니다" — "이체" / "100,000원", 웹 #863 과 같은 차례, 디자인시스템 판정 12-30). LayoutBuilder 를 쓰지 않아 툴팁의
/// IntrinsicWidth 질의에도 선다.
class _TooltipRowLayout extends MultiChildRenderObjectWidget {
  _TooltipRowLayout({super.key, required Widget name, required Widget value})
    : super(children: [name, value]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTooltipRow();
}

class _TooltipRowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTooltipRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TooltipRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TooltipRowParentData> {
  // 라벨 ↔ 값 12
  static const double _gap = PSpacing.x3;

  RenderBox get _name => firstChild!;
  RenderBox get _value => lastChild!;

  /// 이름을 한 줄("…")로 줄인다 — 놓을 높이가 모자랄 때 [_RenderTipFit] 이 켠다. 금액은 그대로다.
  void setOneLineName(bool value) {
    void visit(RenderObject o) {
      if (o is RenderParagraph) {
        o
          ..maxLines = value ? 1 : null
          ..overflow = value ? TextOverflow.ellipsis : TextOverflow.clip;
        return;
      }
      o.visitChildren(visit);
    }

    visit(_name);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TooltipRowParentData) {
      child.parentData = _TooltipRowParentData();
    }
  }

  double _naturalWidth() =>
      _name.getMaxIntrinsicWidth(double.infinity) +
      _gap +
      _value.getMaxIntrinsicWidth(double.infinity);

  double _widthFor(BoxConstraints c) =>
      c.hasBoundedWidth ? c.maxWidth : _naturalWidth();

  /// 폭 [width] 에서 금액이 이름 옆 한 줄에 서나 — 이름의 가장 긴 낱말 + 사이 + 금액 한 줄 폭.
  bool _inline(double width) =>
      !width.isFinite ||
      _name.getMinIntrinsicWidth(double.infinity) +
              _gap +
              _value.getMaxIntrinsicWidth(double.infinity) <=
          width + 0.01;

  /// 폭 [width] 에서 이름 · 금액이 받는 폭 — 한 줄이면 금액은 한 줄 폭, 이름은 나머지. 내려가면 둘 다 줄 폭 전체.
  ({double name, double value}) _split(double width) {
    if (!width.isFinite) {
      return (
        name: _name.getMaxIntrinsicWidth(double.infinity),
        value: _value.getMaxIntrinsicWidth(double.infinity),
      );
    }
    if (_inline(width)) {
      final value = _value.getMaxIntrinsicWidth(double.infinity);
      return (name: math.max(0.0, width - _gap - value), value: value);
    }
    return (name: width, value: width);
  }

  // 내려가면 금액 줄 하나로 선다 — 이름의 가장 긴 낱말과 금액의 가장 긴 조각 중 넓은 쪽
  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _name.getMinIntrinsicWidth(double.infinity),
    _value.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _naturalWidth();

  double _heightFor(double width, double Function(RenderBox, double) of) {
    final w = _split(width);
    final name = of(_name, w.name);
    final value = of(_value, w.value);
    return _inline(width) ? math.max(name, value) : name + value;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightFor(width, (b, w) => b.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightFor(width, (b, w) => b.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = _widthFor(constraints);
    final w = _split(width);
    final name = _name.getDryLayout(BoxConstraints(maxWidth: w.name));
    final value = _value.getDryLayout(BoxConstraints(maxWidth: w.value));
    final height = _inline(width)
        ? math.max(name.height, value.height)
        : name.height + value.height;
    return constraints.constrain(Size(width, height));
  }

  @override
  void performLayout() {
    final width = _widthFor(constraints);
    final w = _split(width);
    _name.layout(BoxConstraints(maxWidth: w.name), parentUsesSize: true);
    _value.layout(BoxConstraints(maxWidth: w.value), parentUsesSize: true);
    final name = _name.parentData! as _TooltipRowParentData;
    final value = _value.parentData! as _TooltipRowParentData;
    if (_inline(width)) {
      size = constraints.constrain(
        Size(width, math.max(_name.size.height, _value.size.height)),
      );
      name.offset = Offset(0, (size.height - _name.size.height) / 2);
      value.offset = Offset(
        size.width - _value.size.width,
        (size.height - _value.size.height) / 2,
      );
    } else {
      // 금액은 이름 줄 바로 아래(사이 0) 오른쪽 끝
      size = constraints.constrain(
        Size(width, _name.size.height + _value.size.height),
      );
      name.offset = Offset.zero;
      value.offset = Offset(size.width - _value.size.width, _name.size.height);
    }
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 툴팁을 놓을 높이에 맞춘다 — 다 들어가면 그대로, 안 들어가면 이름을 한 줄로 줄이고("…", 온전한 이름은 범례에 있다), 그래도
/// 넘치면 금액 줄이 보이게 아래 끝에 맞춘다(위가 넘친다). 디자인시스템 판정 2026-12-31 T1.
class _TipFit extends SingleChildRenderObjectWidget {
  const _TipFit({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTipFit();
}

class _RenderTipFit extends RenderShiftedBox {
  _RenderTipFit() : super(null);

  void _oneLineNames(bool value) {
    void visit(RenderObject o) {
      if (o is _RenderTooltipRow) {
        o.setOneLineName(value);
      } else {
        o.visitChildren(visit);
      }
    }

    // 배치 도중 아래 글의 줄 수를 바꾼다 — 배치 콜백 안에서만 허락된다
    invokeLayoutCallback<BoxConstraints>((_) => visit(child!));
  }

  @override
  void performLayout() {
    final box = child!;
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    _oneLineNames(false);
    box.layout(loose, parentUsesSize: true);
    if (box.size.height > constraints.maxHeight) {
      _oneLineNames(true);
      box.layout(loose, parentUsesSize: true);
    }
    size = constraints.constrain(box.size);
    (box.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - box.size.height,
    );
  }
}

/// 툴팁 — 떠 있는 표면: bg-layer-floating · s3 · 모서리 12 · 위아래 10 · 좌우 12 · 최소 128 · 테두리 없음 · 머리 ↔ 줄 ·
/// 줄 사이 4. 머리는 날짜 · 기간(12 · fg-neutral-subtle). 터치로 띄우면 손을 떼도 남고, 다른 곳을 누르면 닫힌다.
class PChartTooltip extends StatelessWidget {
  const PChartTooltip({super.key, this.head, required this.rows});

  final String? head;
  final List<PChartTooltipRow> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 128),
      child: IntrinsicWidth(
        child: DecoratedBox(
          key: const ValueKey('chart-tooltip'),
          decoration: BoxDecoration(
            color: c.bgLayerFloating,
            borderRadius: BorderRadius.circular(PRounded.r3),
            boxShadow: context.shadows.s3,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PSpacing.x3,
              vertical: PSpacing.x2_5,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: PSpacing.x1,
              children: [
                if (head != null && head!.isNotEmpty)
                  Text(
                    head!,
                    key: const ValueKey('chart-tooltip-head'),
                    style: PTypography.t2.copyWith(color: c.fgNeutralSubtle),
                  ),
                ...rows,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 툴팁을 앵커 곁에 둔다 — [side] 가 [PChartTipSide.beside] 면 앵커 오른쪽 12(모자라면 왼쪽), [above] 면 앵커 위 8(모자라면
/// 아래). 가장자리와 8 을 지킨다. 크기는 툴팁이 정하므로 배치는 크기를 안 뒤에 한다. 둘 다 Overlay(떠 있는 층)에서 쓴다.
///
/// [area] 는 차트 상자(층 좌표)다 — [beside] 는 폭 · 좌우 · 위아래 자리를 상자 기준으로 먼저 정하고, [above] 의 폭 · 좌우는
/// 층(화면) 기준이다. 위아래는 둘 다 [top] ~ [bottom](층 좌표 — 고정된 머리 · 탭의 아랫변 ~ 메뉴 막대의 윗변) 안에 놓는다.
/// 툴팁이 상자보다 길면(큰 글자) 상자 밖으로 나가 차트 뒤 내용 위에 그려진다. 아래가 모자라면 올린다.
enum PChartTipSide { beside, above }

class PChartTipLayout extends SingleChildLayoutDelegate {
  PChartTipLayout({
    required this.anchor,
    required this.side,
    required this.area,
    required this.top,
    required this.bottom,
  });

  /// 짚은 자리 — 차트 상자 안 좌표.
  final Offset anchor;
  final PChartTipSide side;
  final Rect area;
  final double top;
  final double bottom;

  static const double _edge = PSpacing.x2;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(
          0,
          (side == PChartTipSide.beside ? area.width : constraints.maxWidth) -
              2 * _edge,
        ),
        maxHeight: math.max(0, bottom - top - 2 * _edge),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    double clampX(double x, double width) => math.max(
      _edge,
      math.min(x, math.max(_edge, width - _edge - childSize.width)),
    );
    // 놓일 수 있는 자리 — 위 끝 · 아래 끝과 8. 아래가 넘치면 올린다
    double clampY(double y) =>
        math.max(top + _edge, math.min(y, bottom - _edge - childSize.height));
    switch (side) {
      case PChartTipSide.beside:
        final right = anchor.dx + PSpacing.x3;
        final x = right + childSize.width + _edge <= area.width
            ? right
            : anchor.dx - PSpacing.x3 - childSize.width;
        // 차트 상자 안에서 짚은 높이의 가운데
        final y = math.max(
          0.0,
          math.min(
            anchor.dy - childSize.height / 2,
            math.max(0.0, area.height - childSize.height),
          ),
        );
        return Offset(area.left + clampX(x, area.width), clampY(area.top + y));
      case PChartTipSide.above:
        final at = area.topLeft + anchor;
        // 칸 위 8 — 위 끝에 못 들어가면 아래로 뒤집는다
        final above = at.dy - PSpacing.x2 - childSize.height;
        return Offset(
          clampX(at.dx - childSize.width / 2, size.width),
          clampY(above >= top + _edge ? above : at.dy + PSpacing.x2),
        );
    }
  }

  @override
  bool shouldRelayout(PChartTipLayout old) =>
      old.anchor != anchor ||
      old.side != side ||
      old.area != area ||
      old.top != top ||
      old.bottom != bottom;
}

/// 툴팁 층 — 차트 상자([Stack] 을 꽉 채운다) 위에 띄우되, 떠 있는 층(chart.yaml tooltip zIndex 200 — z-floating)이라
/// Overlay 에 그린다. 큰 글자에서 툴팁이 상자보다 길어져도 차트 뒤 내용(다음 카드 · 구획)이 그 위에 그려지지 않는다. 자리는
/// [PChartTipLayout] 이 정하고, 위아래 끝은 이 층이 잰다 — 품은 세로 스크롤이 보이는 자리(고정된 머리 · 탭 아래, 바닥 버튼 위)와
/// 메뉴 막대의 윗변. 툴팁이 있는 차트는 모두 이 층을 쓴다(터치를 받지 않는다). 화면이 밀리면 [onScroll] 로 닫는다 — 떠 있는 층은 상단 바보다
/// 위라 따라가게 두면 바를 덮는다(디자인시스템 판정, 열지도와 같다). 차트 위에서 시작한 스크롤도 닫는다.
class PChartTipLayer extends StatefulWidget {
  const PChartTipLayer({
    super.key,
    required this.anchor,
    required this.side,
    required this.onScroll,
    required this.child,
  });

  final Offset anchor;
  final PChartTipSide side;

  /// 품은 스크롤(세로 화면 · 가로 탭 넘김 모두)이 밀리면 — 부르는 쪽이 툴팁을 닫는다.
  final VoidCallback onScroll;
  final Widget child;

  @override
  State<PChartTipLayer> createState() => _PChartTipLayerState();
}

class _PChartTipLayerState extends State<PChartTipLayer> {
  // 층은 이 위젯이 있는 동안 늘 떠 있다 — 툴팁을 닫으면 부르는 쪽이 이 위젯을 뺀다
  final _portal = OverlayPortalController()..show();

  // 지켜보는 스크롤 — 가까운 것부터 바깥까지
  List<ScrollPosition> _scrolls = const [];

  // 차트를 품은 가장 가까운 세로 스크롤 — 그 보이는 자리가 툴팁의 위아래 끝이다
  ScrollableState? _view;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = <ScrollPosition>[];
    var scrollable = Scrollable.maybeOf(context);
    _view = null;
    while (scrollable != null) {
      if (axisDirectionToAxis(scrollable.axisDirection) == Axis.vertical) {
        _view ??= scrollable;
      }
      next.add(scrollable.position);
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    if (listEquals(next, _scrolls)) return;
    _unlisten();
    _scrolls = next;
    for (final p in _scrolls) {
      p.addListener(_onScroll);
    }
  }

  void _onScroll() {
    // 레이아웃 중 위치 보정으로 불릴 수도 있다 — 그때는 그 프레임 뒤에 닫는다
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onScroll();
      });
      return;
    }
    widget.onScroll();
  }

  void _unlisten() {
    for (final p in _scrolls) {
      p.removeListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _unlisten();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        final topLeft = MatrixUtils.transformPoint(
          info.childPaintTransform,
          Offset.zero,
        );
        var top = 0.0;
        var bottom =
            info.overlaySize.height - bottomNavigationTopInset(this.context);
        final layer = this.context.findRenderObject();
        final view = _view;
        final viewBox = view?.context.findRenderObject();
        if (layer != null && viewBox != null) {
          // 이 상자에서 본 스크롤의 윗변을 층 좌표로 옮긴다
          final inView = MatrixUtils.transformPoint(
            layer.getTransformTo(viewBox),
            Offset.zero,
          );
          final viewTop = topLeft.dy - inView.dy;
          top = math.max(top, viewTop);
          bottom = math.min(bottom, viewTop + view!.position.viewportDimension);
        }
        // 보조 기술에는 숨긴다 — 같은 값을 표 · 범례가 준다(chart.md ARIA). 차트 상자 밖 층이라 상자의 숨김이 닿지 않는다
        return ExcludeSemantics(
          child: IgnorePointer(
            child: CustomSingleChildLayout(
              delegate: PChartTipLayout(
                anchor: widget.anchor,
                side: widget.side,
                area: topLeft & info.childSize,
                top: top,
                bottom: bottom,
              ),
              child: _TipFit(child: widget.child),
            ),
          ),
        );
      },
      child: const SizedBox.expand(),
    ),
  );
}

// ── 지표 타일 ─────────────────────────────────────────────────

/// 지표 타일 하나 — 계열 하나.
class PChartLegendItem {
  const PChartLegendItem({
    required this.key,
    required this.label,
    required this.color,
    required this.total,
    this.weak = false,
  });

  final String key;
  final String label;
  final PChartColor color;

  /// 합계 — 원까지 만든 글("4,200,000원").
  final String total;

  /// 같은 색의 옅은 단계 — 강조하지 않는 비교 계열의 점. 켠 타일 바탕은 그 색의 옅은 바탕 그대로다.
  final bool weak;
}

/// 지표 타일 높이 — 위 10 + 이름 18 + 2 + 합계 22 + 아래 10.
const double kChartLegendTileHeight = 62;

/// 지표 타일 최소 폭.
const double kChartLegendTileMinWidth = 100;

/// 선 · 막대 차트 위 지표 타일 — 범례 겸 합계. 타일 하나가 계열 하나, 누르면 그 계열을 켜고 끈다. 마지막 하나는 끌 수 없다
/// (잠김 — 눌러도 그대로이고 읽는 쪽에는 막힌 버튼이다). 켠 타일은 그 색의 옅은 바탕(테두리 없음), 끈 타일은 흰 면 + 안쪽 1px
/// stroke-neutral-weak. 타일 사이 8, 타일 ↔ 차트 8. 누르면 2px 거리 축소(모션 줄이기면 하지 않는다). 이름은 읽는 쪽에
/// "{이름} {합계}" 이고 켬 · 끔이 눌림 상태다.
class PChartLegendTiles extends StatelessWidget {
  const PChartLegendTiles({
    super.key,
    required this.items,
    this.hidden = const {},
    this.onHiddenChanged,
    this.semanticLabel,
  });

  final List<PChartLegendItem> items;

  /// 숨긴 계열의 key.
  final Set<String> hidden;
  final ValueChanged<Set<String>>? onHiddenChanged;

  /// 묶음의 이름.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final shown = items.where((i) => !hidden.contains(i.key)).length;
    return Semantics(
      container: true,
      label: semanticLabel ?? dsL(context)?.dsChartLegend ?? '범례',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          // 타일 폭은 100 이상이고, 합계의 쉼표 묶음("₩234,") 하나가 한 줄에 드는 폭 이상이다 — 큰 글자에서 묶음이 반 폭 타일에
          // 들지 않으면 쉼표 앞에서 꺾이므로("₩234" / ",567,") 타일이 줄을 바꾼다(chart.yaml legendTile "넘치면 줄바꿈" ·
          // DESIGN.md "줄바꿈" — 금액은 쉼표 뒤에서만)
          final tileMin = math.max(
            kChartLegendTileMinWidth,
            _widestTotalPiece(context) + 2 * PSpacing.x3,
          );
          // 한 줄에 들어가는 개수 — 넘치면 줄바꿈하고, 줄마다 타일이 그 줄의 폭을 똑같이 나눈다(flex 1 1 0)
          final perLine = math.max(
            1,
            ((width + PSpacing.x2) / (tileMin + PSpacing.x2)).floor(),
          );
          final lines = <List<PChartLegendItem>>[];
          for (var i = 0; i < items.length; i += perLine) {
            lines.add(items.sublist(i, math.min(i + perLine, items.length)));
          }
          return Column(
            key: const ValueKey('chart-legend-list'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: PSpacing.x2,
            children: [
              for (final line in lines)
                Row(
                  spacing: PSpacing.x2,
                  children: [
                    for (final item in line)
                      Expanded(
                        child: _LegendTile(
                          item: item,
                          on: !hidden.contains(item.key),
                          locked: !hidden.contains(item.key) && shown <= 1,
                          onToggle: () {
                            final next = {...hidden};
                            if (hidden.contains(item.key)) {
                              next.remove(item.key);
                            } else {
                              next.add(item.key);
                            }
                            onHiddenChanged?.call(next);
                          },
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  /// 합계 글에서 줄을 바꿀 수 없는 가장 넓은 조각(쉼표 뒤 줄바꿈 자리 사이 — "₩234,")의 폭. 타일 글과 같은 글자 · 크기로 잰다.
  double _widestTotalPiece(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final item in items) {
      for (final piece in keepAllAmount(
        item.total,
      ).split(String.fromCharCode(0x200B))) {
        if (piece.isEmpty) continue;
        final painter = TextPainter(
          text: TextSpan(text: piece, style: _legendTotalStyle),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
    }
    return widest.ceilToDouble();
  }
}

class _LegendTile extends StatelessWidget {
  const _LegendTile({
    required this.item,
    required this.on,
    required this.locked,
    required this.onToggle,
  });

  final PChartLegendItem item;
  final bool on;
  final bool locked;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PressArea(
      enabled: true,
      // 마지막 하나는 끌 수 없다
      onTap: locked ? null : onToggle,
      touchMin: 0,
      focusRing: const PFocusRingStyle(radius: PRounded.r3),
      semantics: (child, enabled, tap) => Semantics(
        button: true,
        toggled: on,
        enabled: !locked,
        onTap: locked ? null : tap,
        child: child,
      ),
      builder: (context, pressed, size) => PressScale(
        pressed: pressed && !locked,
        size: size,
        child: Container(
          key: ValueKey('chart-legend-tile-${item.key}'),
          constraints: const BoxConstraints(minHeight: kChartLegendTileHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: PSpacing.x3,
            vertical: PSpacing.x2_5,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PRounded.r3),
            color: on ? item.color.subtleOf(c) : c.bgLayerDefault,
          ),
          // 끈 타일의 안쪽 1px 은 레이아웃을 밀지 않게 위에 덧그린다(웹 inset 그림자) — 켠 타일과 높이가 같다
          foregroundDecoration: on
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(PRounded.r3),
                  border: Border.all(
                    color: c.strokeNeutralWeak,
                    strokeAlign: BorderSide.strokeAlignInside,
                  ),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: const ValueKey('chart-legend-dot'),
                    width: PSpacing.x2,
                    height: PSpacing.x2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: item.weak
                          ? item.color.weakOf(c)
                          : item.color.of(c),
                    ),
                  ),
                  const SizedBox(width: PSpacing.x1_5),
                  Flexible(
                    child: Text(
                      item.label,
                      key: const ValueKey('chart-legend-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PSpacing.x0_5),
              Text(
                // 금액은 쉼표 뒤에서만 줄을 바꾼다 — 숫자 가운데 · "원" 앞에서 꺾지 않는다(v114)
                keepAllAmount(item.total),
                semanticsLabel: item.total,
                key: const ValueKey('chart-legend-total'),
                style: _legendTotalStyle.copyWith(color: c.fgNeutral),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 지표 타일 합계 글 — 16 / 22 · 700 · 고정폭 숫자(색은 그릴 때). 줄바꿈 폭을 잴 때도 같은 글자로 잰다.
final TextStyle _legendTotalStyle = PTypography.t5.copyWith(
  fontWeight: FontWeight.w700,
  fontFeatures: _tabular,
);

// ── 도넛 범례 ─────────────────────────────────────────────────

/// 도넛 범례 줄 하나 — 카테고리 하나.
class PChartDonutLegendItem {
  const PChartDonutLegendItem({
    required this.key,
    required this.label,
    required this.color,
    required this.percent,
    required this.amount,
    this.onTap,
  });

  final String key;
  final String label;
  final PChartColor color;

  /// "31%".
  final String percent;

  /// 원까지 — "384,400원".
  final String amount;

  /// 하위 카테고리가 있는 줄만 — 누르는 줄.
  final VoidCallback? onTap;
}

/// 도넛 범례 줄 최소 높이.
const double kChartDonutRowHeight = 44;

/// 도넛 범례 — 카테고리 목록. 줄마다 색 네모 10(모서리 2) · 이름 14 · % 14 fg-neutral-subtle · 금액 14 · 700 · "원", 사이 8,
/// 높이 44 이상. [PChartDonutLegendItem.onTap] 이 있는 줄만 누르는 줄이다 — List 줄처럼 카드 끝까지 [bleed] 만큼 넓게 그리고
/// (본문 여백 24 를 되돌린다) 글자는 그대로 선다. 눌린 줄은 `bg-layer-default-pressed` 알약(좌우 6 들어온 모서리 10).
class PChartDonutLegend extends StatelessWidget {
  const PChartDonutLegend({super.key, required this.items, this.bleed = 0});

  final List<PChartDonutLegendItem> items;

  /// 누르는 줄을 양옆으로 이만큼 넓힌다 — 카드 본문 여백(24)을 되돌릴 때 [PSpacing.x6]. 넓힌 자리는 눈에만 보이고 누르는
  /// 자리는 이 목록의 폭 안이다(Flutter 는 부모 상자 밖을 받지 않는다).
  final double bleed;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('chart-donut-legend'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        item.onTap == null
            ? _DonutRow(item: item)
            : _PressableDonutRow(item: item, bleed: bleed),
    ],
  );
}

class _DonutRow extends StatelessWidget {
  const _DonutRow({required this.item, this.pressed = false});

  final PChartDonutLegendItem item;
  final bool pressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = PTypography.t4;
    final swatch = Container(
      key: const ValueKey('chart-donut-swatch'),
      width: PSpacing.x2_5,
      height: PSpacing.x2_5,
      decoration: BoxDecoration(
        color: item.color.of(c),
        borderRadius: BorderRadius.circular(PRounded.r0_5),
      ),
    );
    final label = Text(
      keepAll(item.label),
      semanticsLabel: item.label,
      key: const ValueKey('chart-donut-label'),
      style: base.copyWith(color: c.fgNeutral),
    );
    final percent = Text(
      item.percent,
      key: const ValueKey('chart-donut-percent'),
      style: base.copyWith(color: c.fgNeutralSubtle, fontFeatures: _tabular),
    );
    final amount = Text(
      keepAllAmount(item.amount),
      semanticsLabel: item.amount,
      key: const ValueKey('chart-donut-amount'),
      style: base.copyWith(
        color: c.fgNeutral,
        fontWeight: FontWeight.w700,
        fontFeatures: _tabular,
      ),
    );
    // 줄 안 폭이 글자 16개(16em)보다 좁으면(큰 글자) 이름이 한 글자 폭이 되지 않게 % · 금액을 이름 아래로 내린다
    // (List "큰 글자에서 값을 본문 아래로" 와 같은 문턱 — I-06 20, 스펙 보강 질문)
    final scaler = MediaQuery.textScalerOf(context);
    final narrowBelow =
        kPListStackBelowEm * scaler.scale(PTypography.t5.fontSize!);
    return ConstrainedBox(
      key: const ValueKey('chart-donut-row'),
      constraints: const BoxConstraints(minHeight: kChartDonutRowHeight),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < narrowBelow) {
            return Padding(
              // 줄 위아래는 List 줄과 같은 12. 네모(10 px)는 크기를 그대로 두고 이름 · % · 금액 묶음 전체의 세로 가운데에
              // 선다 — 첫 글줄이 아니다(groo-design #269 chart.md 도넛 범례)
              padding: const EdgeInsets.symmetric(vertical: PSpacing.x3),
              child: Row(
                spacing: PSpacing.x2,
                children: [
                  swatch,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label,
                        Wrap(spacing: PSpacing.x2, children: [percent, amount]),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return Row(
            spacing: PSpacing.x2,
            children: [
              swatch,
              Expanded(child: label),
              percent,
              amount,
            ],
          );
        },
      ),
    );
  }
}

class _PressableDonutRow extends StatelessWidget {
  const _PressableDonutRow({required this.item, required this.bleed});

  final PChartDonutLegendItem item;
  final double bleed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final row = PressArea(
          enabled: true,
          onTap: item.onTap,
          touchMin: 0,
          focusRing: const PFocusRingStyle(inset: true),
          semantics: (child, enabled, tap) =>
              Semantics(button: true, onTap: tap, child: child),
          builder: (context, pressed, size) => Stack(
            children: [
              // 눌림 바탕(알약) — 좌우 6 들어온 모서리 10(카드 16 − 6 — List 의 동심 모서리)
              Positioned.fill(
                left: PSpacing.x1_5,
                right: PSpacing.x1_5,
                child: AnimatedContainer(
                  key: const ValueKey('chart-donut-pill'),
                  duration: PDuration.colorTransition,
                  curve: PEasing.easing,
                  decoration: BoxDecoration(
                    color: pressed
                        ? c.bgLayerDefaultPressed
                        : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(PRounded.r2_5),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: bleed),
                child: _DonutRow(item: item, pressed: pressed),
              ),
            ],
          ),
        );
        if (bleed == 0) return row;
        // 부모 폭보다 넓게 깐다 — 높이는 줄이 정하므로 OverflowBox(늘 최대 크기)가 아니라 이 상자를 쓴다
        return FractionallySizedBox(
          widthFactor:
              (constraints.maxWidth + 2 * bleed) /
              math.max(1, constraints.maxWidth),
          child: row,
        );
      },
    );
  }
}

// ── 표로 보기 ─────────────────────────────────────────────────

/// 표로 보기 열 — [align] 을 주지 않으면 첫 열은 왼쪽(그 줄의 이름), 나머지는 오른쪽(숫자).
class PChartDataColumn {
  const PChartDataColumn(this.label, {this.align});

  final String label;
  final TextAlign? align;
}

/// 숨은 표의 의미 상자 — 눈에는 자리도 그림도 없고(크기 0) 의미 트리에만 있다. [label] 을 주면 읽는 줄 하나([order] 차례), 주지
/// 않으면 그 줄들을 담는 묶음이다.
///
/// Flutter 는 넓이나 높이가 0 인 의미 노드를 보조 기술에 보내지 않는다. 배치 크기는 0 으로 두고 의미 테두리만 1 로 내민다(웹의
/// 1px 숨김 상자와 같다). 줄이 몇이든 같은 1px 띠에 겹쳐 둬 아래 글이나 차트를 덮지 않고, 차례는 자리가 아니라 [order] 가 정한다.
/// 테두리는 아래로 내민다(위로 내밀면 앞 글과 겹쳐 읽는 순서가 바뀐다) — 자르는 상자의 맨 끝에 두면 다시 빠지니 뒤에 여백을 둔다.
class _SpokenBox extends SingleChildRenderObjectWidget {
  const _SpokenBox.group({super.key, required super.child})
    : label = null,
      order = null;
  const _SpokenBox.line(String this.label, {required int this.order});

  final String? label;
  final int? order;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSpokenBox(label, order, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderSpokenBox ro) =>
      ro.update(label, order, Directionality.of(context));
}

class _RenderSpokenBox extends RenderProxyBox {
  _RenderSpokenBox(this._label, this._order, this._textDirection);

  String? _label;
  int? _order;
  TextDirection _textDirection;

  void update(String? label, int? order, TextDirection textDirection) {
    if (label == _label && order == _order && textDirection == _textDirection) {
      return;
    }
    _label = label;
    _order = order;
    _textDirection = textDirection;
    markNeedsSemanticsUpdate();
  }

  @override
  Rect get semanticBounds =>
      Rect.fromLTWH(0, 0, math.max(1, size.width), math.max(1, size.height));

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
    if (_label case final label?) {
      config
        ..textDirection = _textDirection
        ..label = label
        ..sortKey = OrdinalSortKey(_order!.toDouble());
    } else {
      config.explicitChildNodes = true;
    }
  }
}

/// 표로 보기 — 날짜마다 값을 읽어야 하는 차트의 대체(앱은 단순한 표다 — Table 은 768 이상 전용). [visuallyHidden] 이 true(기본)
/// 면 눈에는 보이지 않고 보조 기술에만 읽힌다 — 표 이름 한 번, 이어서 줄마다 한 번씩 따로 넘긴다("10월 2일, 수입 4,200,000원, 지출
/// 36,000원"). 열 이름은 줄에 들어 있어 머리 줄은 따로 읽지 않고, 줄이 없으면 아무것도 내지 않는다. 읽는 차례가 차트 · 범례 다음이
/// 되게 **범례 뒤에** 둔다. false 면 차트 아래 펼친 표다.
/// 첫 열은 그 줄의 이름(날짜), 돈은 원까지 만든 글을 넘긴다.
class PChartDataTable extends StatelessWidget {
  const PChartDataTable({
    super.key,
    required this.caption,
    required this.columns,
    required this.rows,
    this.visuallyHidden = true,
  });

  /// 표 이름 — "10월 날짜별 수입 · 지출".
  final String caption;
  final List<PChartDataColumn> columns;
  final List<List<String>> rows;
  final bool visuallyHidden;

  TextAlign _align(int i) =>
      columns[i].align ?? (i == 0 ? TextAlign.start : TextAlign.end);

  @override
  Widget build(BuildContext context) {
    if (visuallyHidden) {
      const key = ValueKey('chart-data-table');
      if (rows.isEmpty) return const SizedBox.shrink(key: key);
      return _SpokenBox.group(
        key: key,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            _SpokenBox.line(caption, order: 0),
            for (final (i, row) in rows.indexed)
              _SpokenBox.line(
                [
                  row.first,
                  for (var c = 1; c < row.length; c++)
                    '${columns[c].label} ${row[c]}',
                ].join(', '),
                order: i + 1,
              ),
          ],
        ),
      );
    }
    final c = context.colors;
    return Column(
      key: const ValueKey('chart-data-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: PSpacing.x2),
          child: Text(
            caption,
            style: PTypography.t3.copyWith(
              color: c.fgNeutralMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < columns.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(PSpacing.x2),
                  child: Text(
                    columns[i].label,
                    textAlign: _align(i),
                    style: PTypography.t2.copyWith(
                      color: c.fgNeutralSubtle,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (final row in rows)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.strokeNeutralWeak)),
            ),
            child: Row(
              children: [
                for (var i = 0; i < row.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(PSpacing.x2),
                      child: Text(
                        row[i],
                        textAlign: _align(i),
                        style: PTypography.t3.copyWith(
                          color: c.fgNeutral,
                          fontFeatures: i == 0 ? null : _tabular,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
