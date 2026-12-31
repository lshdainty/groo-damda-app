import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/rendering.dart'
    show FlexParentData, RenderFlex, RenderViewportBase;
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';

/// 스냅 기준 — 숨는 영역 높이의 50%(SEED `SNAP_THRESHOLD_RATIO`).
const double kScrollAutoHideSnapRatio = 0.5;

/// 안의 스크롤 상자를 만드는 함수 — [controller] 는 그 스크롤 상자에 그대로 넘긴다(영역 위의 끌기를 목록에 이어 준다),
/// [headerHeight] 는 숨는 영역의 높이다. 스크롤 상자의 맨 위 여백으로 넣어 목록이 숨는 영역 아래에서 시작하게 한다(웹은 영역이
/// 스크롤 상자 안 맨 위에 sticky 로 놓여 영역 위를 끌어도 스크롤된다).
typedef PScrollAutoHideBuilder =
    Widget Function(
      BuildContext context,
      ScrollController controller,
      double headerHeight,
    );

/// Scroll Auto Hide — 스크롤 상자 맨 위에 붙은 영역이 아래로 스크롤하면 그 거리만큼 위로 숨고, 위로 스크롤하면 같은 거리만큼
/// 드러난다. 구조는 SEED Breeze ScrollAutoHide(Apache-2.0), 수치 원본은 groo-design
/// `specs/components/scroll-auto-hide.yaml`(값은 `test/fixtures/design_spec/scroll-auto-hide.json`), 웹은 desk-front
/// `src/shared/ds/scroll-auto-hide` 다 — 같은 규칙이다.
///
///   따라가기 — 스크롤 거리를 1:1 로(시간 · 곡선 없음). 맨 위 근처에서는 스크롤한 거리보다 더 숨지 않는다
///   스냅 — 스크롤이 끝나면 영역 높이의 50% 를 기준으로 다 숨거나 다 드러난다(200ms [PEasing.enter]). 머리가 스크롤 상자보다
///   크면 스냅하지 않고 손을 뗀 자리에 둔다(다 드러내도 아래가 보이지 않으므로)
///   높이 — 바꾸지 않고 위로 옮기기만 한다(레이아웃은 그대로). 영역은 스크롤 상자 위에 겹쳐 서고 목록은 [builder] 가 받은 높이만큼
///   위 여백을 둔다
///   모션 줄이기 — 자동 숨김을 끈다(늘 보인다)
///   포커스 — 숨은 영역 안으로 포커스가 오면 바로 다 드러난다. 숨겨도 의미 트리에서 빼지 않는다(inert · aria-hidden 을 걸지
///   않는다 — 포커스가 오면 드러나므로)
///
/// 고정 줄 — [pinnedTop] · [pinnedBottom] 을 주면 그 둘은 숨지 않고 [header] 만 숨는다. 위 고정 줄은 그 자리에 있고, 아래 고정
/// 줄은 [header] 가 숨는 거리만큼 함께 올라가 위 고정 줄 바로 아래에 붙는다(원장 — 달 이동 줄 · 주 달력 · 펼침 꺾쇠는 남고 총액 ·
/// 지난달 비교 · 소비 요약만 숨는다). 이것도 옮기기만 한다 — 레이아웃 높이는 그대로라 목록이 당겨지지 않는다(짧은 목록에서 깜빡이지
/// 않는다).
///
/// 상단 바 · Line Tabs · 시트 머리는 숨기지 않는다. 바탕은 [color] 로 정한다(기본 `bg-layer-default` — 목록이 영역 뒤로 비치지
/// 않게). 웹과 달리 키보드로 스크롤한 뒤의 즉시 스냅은 없다(앱은 손가락 스크롤이 중심이다).
class PScrollAutoHide extends StatefulWidget {
  const PScrollAutoHide({
    super.key,
    required this.header,
    required this.builder,
    this.controller,
    this.color,
    this.pinnedTop,
    this.pinnedBottom,
    this.onMoved,
  });

  /// 숨는 영역이 옮겨질 때마다(따라가기 · 스냅) — 옮긴 거리(0 ~ −높이). 스냅은 목록을 스크롤하지 않고 남는 머리를 옮기므로, 남는 머리
  /// 아래 선에 기대는 쪽(원장의 스크롤 스파이)은 이것도 듣는다.
  final ValueChanged<double>? onMoved;

  /// 숨는 영역 — 원장 머리의 총액 · 지난달 비교 · 소비 요약.
  final Widget header;

  /// 숨는 영역 위의 고정 줄 — 원장의 달 이동 줄. 숨지 않는다.
  final Widget? pinnedTop;

  /// 숨는 영역 아래의 고정 줄 — 원장의 주 달력(펼친 월 달력) · 펼침 꺾쇠 · 구분선. 숨지 않고 [header] 가 숨는 만큼 올라간다.
  final Widget? pinnedBottom;

  /// 스크롤 상자 — 안의 스크롤은 세로여야 한다.
  final PScrollAutoHideBuilder builder;

  /// 스크롤 제어 — 없으면 이 위젯이 만들어 [builder] 에 넘긴다.
  final ScrollController? controller;

  /// 영역의 바탕 — 기본 `bg-layer-default`.
  final Color? color;

  @override
  State<PScrollAutoHide> createState() => PScrollAutoHideState();
}

/// 목록을 프로그램으로 옮기는 쪽(날짜로 가기)이 [scrollTargetFor] 로 남는 머리 바로 아래에 맞출 수 있게 열어 둔다 —
/// `GlobalKey<PScrollAutoHideState>` 로 잡는다.
class PScrollAutoHideState extends State<PScrollAutoHide>
    with SingleTickerProviderStateMixin {
  /// 영역의 위로 옮긴 거리 — 0(다 드러남) ~ −높이(다 숨음).
  final ValueNotifier<double> _translate = ValueNotifier<double>(0);

  late final AnimationController _snap;
  Animation<double>? _snapAnimation;

  ScrollController? _ownController;
  ScrollController get _controller =>
      widget.controller ?? (_ownController ??= ScrollController());
  Drag? _headerDrag;

  final GlobalKey _headerKey = GlobalKey();
  final GlobalKey _hideKey = GlobalKey();

  /// 숨는 영역의 높이 — 옮기는 범위(0 ~ −높이).
  double _height = 0;

  /// 머리 전체(고정 줄 + 숨는 영역)의 높이 — 목록 위 여백.
  double _total = 0;
  double _previousPixels = 0;

  /// 머리에서 초점이 있는 칸 — 그동안만 그 칸 가장자리의 초점 링을 이웃 칸 위로 그린다. 없으면 null.
  _HeadPart? _focusedPart;
  bool _reduceMotion = false;

  void _onMoved() => widget.onMoved?.call(_translate.value);

  void _onSnapTick() {
    final a = _snapAnimation;
    if (a != null) _translate.value = a.value;
  }

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(vsync: this)..addListener(_onSnapTick);
    _translate.addListener(_onMoved);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      // 모션 줄이기를 켜고 끄면 — 켜면 늘 보인다
      _stopSnap();
      _translate.value = 0;
    }
  }

  @override
  void dispose() {
    _ownController?.dispose();
    _snap.dispose();
    _translate.dispose();
    super.dispose();
  }

  static double _heightOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0.0;
  }

  /// 영역 높이를 잰다 — 바뀌면 목록 위 여백을 다시 준다.
  void _measure() {
    if (!mounted) return;
    final h = _heightOf(_hideKey);
    final total = _heightOf(_headerKey);
    if (h == _height && total == _total) return;
    setState(() {
      _height = h;
      _total = total;
      _translate.value = _translate.value.clamp(-h, 0.0).toDouble();
    });
  }

  void _stopSnap() {
    _snap.stop();
    _snapAnimation = null;
  }

  /// 스크롤한 거리보다 더 숨지 않는다 — 맨 위 근처에서는 스크롤한 만큼만.
  double _minTranslate(double scrollTop) {
    if (_height == 0 || scrollTop <= 0) return 0;
    if (scrollTop >= _height) return -_height;
    return -scrollTop;
  }

  double _pixels(ScrollMetrics m) =>
      m.pixels.clamp(0.0, math.max(0.0, m.maxScrollExtent));

  bool _mine(ScrollNotification n) =>
      n.depth == 0 && n.metrics.axis == Axis.vertical;

  // 스크롤하는 동안 — 거리를 1:1 로 따라간다
  void _follow(ScrollMetrics metrics) {
    final scrollTop = _pixels(metrics);
    final delta = scrollTop - _previousPixels;
    _previousPixels = scrollTop;
    if (_reduceMotion) {
      _translate.value = 0;
      return;
    }
    _stopSnap();
    _translate.value = (_translate.value - delta)
        .clamp(_minTranslate(scrollTop), 0.0)
        .toDouble();
  }

  /// 머리 전체가 스크롤 상자 안에 들어가야 스냅한다. 머리가 상자보다 크면(가장 큰 글자에서 펼친 밤하늘) 다 드러내도 아래가
  /// 상자 밖이라, 스냅이 도로 다 드러내거나 다 숨겨 머리 아래쪽(관측 리포트 단추)에 멈출 수 없었다(QA 12-30 2). 그때는 손을 뗀
  /// 자리에 둔다 — 따라가기는 그대로다.
  bool _snaps(double viewport) => _total < viewport;

  // 스크롤이 끝남 — 50% 를 기준으로 다 숨거나 다 드러난다
  void _settle(ScrollMetrics metrics) {
    if (_reduceMotion || _height == 0) return;
    if (!_snaps(metrics.viewportDimension)) return;
    final from = _translate.value;
    final visibleRatio = 1 + from / _height;
    final min = _minTranslate(_pixels(metrics));
    final target = visibleRatio >= kScrollAutoHideSnapRatio
        ? 0.0
        : (-_height).clamp(min, 0.0).toDouble();
    if (target == from) return;
    _snapAnimation = Tween<double>(
      begin: from,
      end: target,
    ).animate(CurvedAnimation(parent: _snap, curve: PEasing.enter));
    _snap
      ..duration = PDuration.d4
      ..forward(from: 0);
  }

  bool _onScroll(ScrollNotification n) {
    if (!_mine(n)) return false;
    if (n is ScrollStartNotification) {
      _stopSnap();
      _previousPixels = _pixels(n.metrics);
    } else if (n is ScrollUpdateNotification) {
      _follow(n.metrics);
    } else if (n is ScrollEndNotification) {
      _follow(n.metrics);
      _settle(n.metrics);
    }
    return false;
  }

  /// 목록을 [from] 에서 [to] 로 곧장 옮겨 멈췄을 때 숨는 영역이 옮겨진 거리(0 ~ −높이) — 따라가기와 스냅을 그대로 셈한다.
  double _translateAfter(double from, double to, double viewport) {
    if (_reduceMotion || _height == 0) return 0;
    final lo = _minTranslate(to);
    final t = _translate.value;
    final follow = to >= from
        ? math.max(t - (to - from), lo)
        : math.max(math.min(0.0, t + (from - to)), lo);
    if (!_snaps(viewport)) return follow;
    return 1 + follow / _height >= kScrollAutoHideSnapRatio ? 0.0 : lo;
  }

  /// 남는 머리(위 고정 줄 + 아직 보이는 숨는 영역 + 아래 고정 줄)의 아래 끝 — 스크롤 상자 맨 위 기준 y.
  double get visibleBottom => _total + _translate.value;

  /// 스크롤이 이 자리에서 멈춘 뒤 남는 머리의 아래 끝 — 스냅이 도는 중이면 다 돈 뒤의 값이다.
  double restingBottom(ScrollMetrics m) =>
      _total + _translateAfter(m.pixels, m.pixels, m.viewportDimension);

  /// [ctx] 의 항목이 남는 머리 바로 아래(+[gap])에 오게 할 스크롤 값 — 옮긴 뒤 숨는 영역이 숨거나 드러나는 거리까지 친다(내려가면
  /// 숨고 올라가면 드러나므로 맞출 선이 움직인다). 스크롤 상자를 못 찾으면 `null`.
  double? scrollTargetFor(BuildContext ctx, {double gap = 0}) {
    final box = ctx.findRenderObject();
    final scrollable = Scrollable.maybeOf(ctx);
    final viewport = scrollable?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox || scrollable == null) {
      return null;
    }
    final itemTop =
        box.localToGlobal(Offset.zero).dy -
        viewport.localToGlobal(Offset.zero).dy;
    final p = scrollable.position;
    final from = p.pixels;
    var to = from;
    // 맞출 선이 옮긴 거리에 따라 달라진다 — 몇 번 되풀이해 맞춘다
    for (var i = 0; i < 4; i++) {
      final line = _total + _translateAfter(from, to, p.viewportDimension);
      to = (from + itemTop - line - gap)
          .clamp(p.minScrollExtent, p.maxScrollExtent)
          .toDouble();
    }
    return to;
  }

  /// 고정 줄이 다음 프레임에 [shrink] 만큼 줄어들 때 부른다 — 목록 위 여백은 그 다음 프레임에야 줄어(높이를 배치 뒤에 잰다) 한
  /// 프레임 동안 목록이 [shrink] 만큼 아래에 떠 보인다. 그 프레임만 스크롤을 [shrink] 만큼 더 내려 두었다가, 여백이 줄어드는
  /// 프레임에 되돌린다 — 목록은 줄어든 머리 바로 아래에 그대로 남는다. 알림 없이 옮겨(숨김 · 스파이가 움직이지 않는다) 따라가기
  /// 기준도 같이 옮긴다.
  void holdListThroughShrink(double shrink) {
    if (shrink <= 0 || !_controller.hasClients) return;
    _correctBy(shrink);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _correctBy(-shrink);
    });
  }

  void _correctBy(double d) {
    final p = _controller.position;
    p.correctPixels(p.pixels + d);
    _previousPixels += d;
    // correctPixels 는 다시 배치하라고 알리지 않는다 — 목록 뷰포트를 직접 깨운다
    void visit(RenderObject o) {
      if (o is RenderViewportBase) {
        o.markNeedsLayout();
        return;
      }
      o.visitChildren(visit);
    }

    final root = p.context.notificationContext?.findRenderObject();
    if (root != null) visit(root);
  }

  void _dragStart(DragStartDetails details) {
    if (!_controller.hasClients) return;
    _headerDrag = _controller.position.drag(details, () => _headerDrag = null);
  }

  // 숨은 영역 안으로 포커스가 오면 바로 다 드러낸다
  void _onFocusChange(bool focused) {
    if (!focused) return;
    _stopSnap();
    _translate.value = 0;
  }

  /// 영역 위를 끌어도 목록이 스크롤된다 — 영역이 목록 위에 겹쳐 서 있어 끌기를 이어 준다. 조각마다 따로 건다 — 숨는 영역이 숨고
  /// 아래 고정 줄이 올라가면 머리 틀의 맨 아래가 비는데, 그 빈 자리는 목록이 받아야 한다.
  Widget _part(Widget child, Color color, {Key? key}) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: _dragStart,
    onVerticalDragUpdate: (d) => _headerDrag?.update(d),
    onVerticalDragEnd: (d) {
      _headerDrag?.end(d);
      _headerDrag = null;
    },
    onVerticalDragCancel: () {
      _headerDrag?.cancel();
      _headerDrag = null;
    },
    child: ColoredBox(key: key, color: color, child: child),
  );

  Widget _watched(_HeadPart part, Widget child) => Focus(
    includeSemantics: false,
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) {
      if (focused) {
        setState(() => _focusedPart = part);
      } else if (_focusedPart == part) {
        setState(() => _focusedPart = null);
      }
    },
    child: child,
  );

  Widget _moved(Key key, Widget child) => ValueListenableBuilder<double>(
    valueListenable: _translate,
    builder: (context, dy, child) =>
        Transform.translate(key: key, offset: Offset(0, dy), child: child),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.bgLayerDefault;
    final top = widget.pinnedTop;
    final bottom = widget.pinnedBottom;
    return ClipRect(
      clipper: const _VisualClip(),
      child: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: widget.builder(context, _controller, _total),
            ),
          ),
          // 바탕 한 장 — 조각마다 따로 칠하면 조각 높이 · 옮긴 거리가 소수라 맞닿는 물리 픽셀 한 줄을 위아래가 일부씩만 덮어
          // 뒤 목록이 비친다. 보이는 머리 높이만큼 한 장을 먼저 깔아 이음매 밑을 막는다.
          ValueListenableBuilder<double>(
            valueListenable: _translate,
            builder: (context, dy, _) => Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: math.max(0.0, _total + dy),
              child: ColoredBox(color: color),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
                return false;
              },
              child: SizeChangedLayoutNotifier(
                child: _HeadColumn(
                  key: _headerKey,
                  focused: switch (_focusedPart) {
                    null => null,
                    _HeadPart.top => 0,
                    _HeadPart.hide => top == null ? 0 : 1,
                    _HeadPart.bottom => top == null ? 1 : 2,
                  },
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (top != null) _watched(_HeadPart.top, _part(top, color)),
                    // 숨는 영역 — 제 자리 밖(위 고정 줄 쪽)으로 옮겨진 부분은 잘라 그리지 않는다. 초점이 있으면 아래로 링만큼 더 그린다
                    _watched(
                      _HeadPart.hide,
                      ClipRect(
                        clipper: _focusedPart == _HeadPart.hide
                            ? _RingClip(_translate)
                            : const _VisualClip(),
                        child: _moved(
                          const ValueKey('pscrollautohide-header'),
                          SizeChangedLayoutNotifier(
                            child: Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              onFocusChange: _onFocusChange,
                              child: _part(widget.header, color, key: _hideKey),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 아래 고정 줄 — 숨는 만큼 함께 올라가 위 고정 줄 바로 아래에 붙는다
                    if (bottom != null)
                      _watched(
                        _HeadPart.bottom,
                        _moved(
                          const ValueKey('pscrollautohide-pinned-bottom'),
                          _part(bottom, color),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _HeadPart { top, hide, bottom }

/// 머리의 세 칸 — [Column] 과 배치는 같다. 칸마다 바탕을 칠하므로 칸 가장자리 단추의 초점 링(바깥 4)을 이웃 칸의 바탕이 덮는다.
/// 초점이 있는 동안만 그 칸([focused] 번째)을 맨 나중에 그려 링이 위에 온다 — 초점이 없으면 그리는 차례도 그대로라 소수 자리에서
/// 맞닿는 픽셀 한 줄까지 같다.
class _HeadColumn extends Column {
  const _HeadColumn({
    super.key,
    required this.focused,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.children,
  });

  final int? focused;

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderHeadColumn(
    focused: focused,
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: getEffectiveTextDirection(context),
    verticalDirection: verticalDirection,
    textBaseline: textBaseline,
    clipBehavior: clipBehavior,
    spacing: spacing,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderHeadColumn renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.focused = focused;
  }
}

class _RenderHeadColumn extends RenderFlex {
  _RenderHeadColumn({
    required int? focused,
    super.direction,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.clipBehavior,
    super.spacing,
  }) : _focused = focused;

  int? _focused;
  set focused(int? value) {
    if (_focused == value) return;
    _focused = value;
    markNeedsPaint();
  }

  @override
  void defaultPaint(PaintingContext context, Offset offset) {
    final focused = _focused;
    if (focused == null) return super.defaultPaint(context, offset);
    void paint(RenderBox child) {
      final data = child.parentData! as FlexParentData;
      context.paintChild(child, data.offset + offset);
    }

    final parts = getChildrenAsList();
    for (var i = 0; i < parts.length; i++) {
      if (i != focused) paint(parts[i]);
    }
    paint(parts[focused]);
  }
}

/// 머리 안에 초점이 있는 동안 숨는 영역의 자르기 — 위는 제 자리까지, 아래는 지금 보이는 끝에서 초점 링만큼 더. 다 숨으면 링도 남지
/// 않는다(보이는 높이보다 더 내어 주지 않는다).
class _RingClip extends _VisualClip {
  const _RingClip(this.translate) : super(reclip: translate);

  final ValueNotifier<double> translate;

  @override
  Rect getClip(Size size) {
    final shown = math.max(0.0, size.height + translate.value);
    final ring = math.min(kFocusRingOffset + kFocusRingWidth, shown);
    return Rect.fromLTWH(0, 0, size.width, shown + ring);
  }
}

/// 보이는 곳만 자른다 — 영역이 위로 옮겨져 잘려 나가도 의미 트리에서는 빠지지 않는다(웹은 inert · aria-hidden 을 걸지 않는다 —
/// 포커스가 오면 드러나므로). 기본 [ClipRect] 는 잘린 노드를 의미 트리에서 뺀다.
class _VisualClip extends CustomClipper<Rect> {
  const _VisualClip({super.reclip});

  @override
  Rect getClip(Size size) => Offset.zero & size;

  @override
  Rect getApproximateClipRect(Size size) =>
      Rect.fromLTRB(0, -size.height * 8, size.width, size.height * 9);

  @override
  bool shouldReclip(_VisualClip oldClipper) =>
      oldClipper.runtimeType != runtimeType;
}
