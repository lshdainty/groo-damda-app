import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/scroll_auto_hide/p_scroll_auto_hide.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

/// [child] 의 아래를 덮는 떠 있는 바의 높이 — [PFocusClearOfBars] 가 이 위까지를 보이는 곳으로 본다. 셸이 본문에 한 번 감싼다.
class PFocusCover extends StatelessWidget {
  const PFocusCover({super.key, required this.bottom, required this.child});

  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// 키보드로 옮긴 초점이 떠 있는 하단 탭 바 · 스낵바 · 고정 머리에 가리지 않게 스크롤한다(DESIGN "WCAG 2.4.11"). 앱 맨 위에 한 번 둔다.
///
/// Flutter 의 Tab 은 초점 받은 것을 스크롤 상자 끝에 맞출 뿐, 상자 위에 떠 있는 것은 모른다. 그 뒤에 한 번 더 본다.
///
///   요소와 링(바깥 4)이 다 보일 만큼만 옮긴다. 이미 다 보이면 움직이지 않는다
///   보이는 곳보다 큰 요소는 윗변을 맞춘다
///   손가락으로 쓰는 동안(링이 없다)은 움직이지 않는다. 모션 줄이기면 바로 옮긴다
///   스크롤로 떨어져 나갔지만 살려 둔 것(KeepAlive — 종목 상세의 차트 · 호가)은 지금 자리가 없다. 목록이 기억하는 자리로 먼저
///   스크롤해 다시 붙인 뒤 맞춘다
///
/// 스낵바는 가로로도 겹칠 때만 센다. 초점이 온 뒤에 뜬 스낵바 때문에는 움직이지 않는다 — 다음에 옮긴 초점부터 그 위에 보인다.
///
/// 숨는 머리([PScrollAutoHide]) 안의 초점은 스크롤 상자 밖이라 여기서 다루지 않는다 — 그 위젯이 드러낸다.
class PFocusClearOfBars extends StatefulWidget {
  const PFocusClearOfBars({super.key, required this.child});

  final Widget child;

  @override
  State<PFocusClearOfBars> createState() => _PFocusClearOfBarsState();
}

class _PFocusClearOfBarsState extends State<PFocusClearOfBars> {
  FocusNode? _last;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    final node = FocusManager.instance.primaryFocus;
    if (identical(node, _last)) return;
    _last = node;
    if (node == null || node is FocusScopeNode) return;
    // Tab 이 옮긴 스크롤이 자리를 잡은 뒤에 잰다
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && node.hasPrimaryFocus) _clear(node);
      })
      ..ensureVisualUpdate();
  }

  /// [reattached] — 떨어져 나간 것을 한 번 데려온 뒤다. 그래도 붙지 않았으면 되풀이하지 않는다.
  void _clear(FocusNode node, {bool reattached = false}) {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    final target = node.context;
    final box = target?.findRenderObject();
    if (target == null || box is! RenderBox || !box.hasSize) return;
    final scrollable = _verticalScrollableOf(target);
    final view = scrollable?.context.findRenderObject();
    if (scrollable == null || view is! RenderBox || !view.hasSize) return;
    final position = scrollable.position;
    if (!position.hasPixels || !position.hasContentDimensions) return;

    if (_isDetached(box)) {
      if (!reattached) _reattach(node, target, box, position);
      return;
    }

    final rect = MatrixUtils.transformRect(
      box.getTransformTo(view),
      Offset.zero & box.size,
    ).inflate(kFocusRingOffset + kFocusRingWidth);
    final head = scrollable.context
        .findAncestorStateOfType<PScrollAutoHideState>();
    final top = head?.restingBottom(position) ?? 0.0;
    final bottom = _bottomOf(scrollable.context, view, rect);

    final double to;
    if (rect.top < top || rect.height > bottom - top) {
      // 위로 스크롤하면 숨은 머리가 드러난다 — 드러날 만큼까지 친 자리는 머리가 안다
      to =
          head?.scrollTargetFor(
            target,
            gap: kFocusRingOffset + kFocusRingWidth,
          ) ??
          position.pixels + rect.top;
    } else if (rect.bottom > bottom) {
      to = position.pixels + rect.bottom - bottom;
    } else {
      return;
    }
    final clamped = to.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((clamped - position.pixels).abs() < 0.5) return;
    _scrollTo(position, clamped, target);
  }

  static Future<void> _scrollTo(
    ScrollPosition position,
    double to,
    BuildContext target,
  ) async {
    if (MediaQuery.disableAnimationsOf(target)) {
      position.jumpTo(to);
    } else {
      await position.animateTo(
        to,
        duration: PDuration.d4,
        curve: PEasing.easing,
      );
    }
  }

  /// 게으른 목록이 떼어 놓았지만 살려 둔 것 안에 있는가 — 그동안은 화면의 어디인지 셈할 수 없다.
  static bool _isDetached(RenderObject box) {
    for (RenderObject? at = box; at != null; at = at.parent) {
      final data = at.parentData;
      if (data is SliverMultiBoxAdaptorParentData && data.keptAlive) {
        return true;
      }
    }
    return false;
  }

  /// 목록이 마지막으로 놓았던 자리로 스크롤해 다시 붙이고, 붙은 뒤의 진짜 자리로 한 번 더 맞춘다(그 사이 위의 높이가 바뀌었을 수 있다).
  Future<void> _reattach(
    FocusNode node,
    BuildContext target,
    RenderBox box,
    ScrollPosition position,
  ) async {
    final to = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    await _scrollTo(
      position,
      (to - kFocusRingOffset - kFocusRingWidth).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
      target,
    );
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && node.hasPrimaryFocus) _clear(node, reattached: true);
      })
      ..ensureVisualUpdate();
  }

  /// 가장 가까운 세로 스크롤 상자 — 가로 줄(칩 · 표)은 지난다. 돌림판은 칸에 맞춰 서므로 건드리지 않는다.
  static ScrollableState? _verticalScrollableOf(BuildContext from) {
    final found = Scrollable.maybeOf(from, axis: Axis.vertical);
    final wheel = found?.context
        .findAncestorWidgetOfExactType<ListWheelScrollView>();
    return wheel == null ? found : null;
  }

  /// [view] 안에서 [rect] 가 보이는 아래 끝 — 품은 [PFocusCover] 들과 떠 있는 스낵바가 덮는 만큼 올라간다.
  double _bottomOf(BuildContext scrollable, RenderBox view, Rect rect) {
    var bottom = view.size.height;
    var cover = double.infinity;
    scrollable.visitAncestorElements((a) {
      final w = a.widget;
      final area = a.findRenderObject();
      if (w is PFocusCover && area is RenderBox && area.hasSize) {
        final edge = area.localToGlobal(Offset(0, area.size.height - w.bottom));
        cover = math.min(cover, edge.dy);
        bottom = math.min(bottom, view.globalToLocal(edge).dy);
      }
      return true;
    });
    final band = context
        .findAncestorStateOfType<PSnackbarHostState>()
        ?.restingBand(floor: cover);
    if (band != null) {
      final from = view.globalToLocal(band.topLeft);
      final to = view.globalToLocal(band.topRight);
      if (rect.right > from.dx && rect.left < to.dx) {
        bottom = math.min(bottom, from.dy);
      }
    }
    return bottom;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
