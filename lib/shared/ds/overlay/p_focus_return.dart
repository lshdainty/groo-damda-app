import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_parent_item.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart';

/// 연 자리의 둘레 — 겹침 표면(확인창 · 시트)을 열 때 잡아 둔다. 연 자리가 닫힌 뒤 사라졌으면(지운 줄 · 닫힌 트레이 · 함께 닫힌
/// 시트의 [삭제]) 그 줄 → 목록 머리 순으로 남아 있는 첫 곳에 초점을 둔다(alert-dialog.md 닫힌 뒤). 웹 desk-front
/// `shared/ds/overlay/overlay-utils.ts` 의 `FocusAnchor` 와 같은 짜임이다.
@immutable
class PFocusAnchor {
  const PFocusAnchor({
    this.opener,
    this.row,
    this.head,
    this.surface,
    this.parent,
  });

  /// 연 자리 — 열 때 초점이 있던 곳, 초점 없이 눌렀으면 방금 누른 곳.
  final FocusNode? opener;

  /// 연 자리를 품은 목록 줄(밀기 줄째).
  final Element? row;

  /// 그 줄이 든 목록의 머리([PListHeader]).
  final Element? head;

  /// 연 자리를 품은 라우트(시트 안의 [삭제] 면 그 시트).
  final Route<dynamic>? surface;

  /// 그 표면을 열 때의 둘레 — 표면째 사라졌으면 여기서 이어 찾는다(시트 [삭제] → 확정 → 시트도 닫힘 → 시트를 연 줄 → 머리).
  final PFocusAnchor? parent;

  static const empty = PFocusAnchor();
}

/// 겹침 표면이 닫힌 뒤 초점을 연 자리로 돌려주는 길. 확인창([PAlertDialog]) · 시트(PBottomSheet · PMenuSheet) 라우트가 열 때
/// [capture] · [register] 하고, 닫힌 뒤 [restore] 한다.
///
/// 손가락 누름은 초점을 옮기지 않는다 — 줄 · 단추를 눌러 연 표면은 열 때 초점이 라우트 범위에 있다. 그래서 누르는 순간 누른 곳의
/// 둘레를 잡아 두었다가(1초 안), 열 때 초점이 연 자리가 아니면 그 둘레를 쓴다. 자리는 입력 초점(FocusNode)으로 옮긴다 — 화면마다
/// 따로 초점을 돌려주는 길을 두지 않는다(카테고리 관리도 이 길 하나).
abstract final class PFocusReturn {
  static bool _installed = false;

  /// 누름 · 키 기록을 건다 — 앱 뿌리가 한 번 부른다(겹침 표면도 열 때 부른다). 여러 번 불러도 한 번만 건다.
  static void ensureInstalled() {
    if (!_installed) {
      _installed = true;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
      HardwareKeyboard.instance.addHandler(_onKey);
    }
    // 초점 관리자는 바뀔 수 있다(시험마다 새로 만든다) — 지금 것에 건다
    final manager = FocusManager.instance;
    if (!identical(_manager, manager)) {
      _manager?.removeListener(_onFocusChange);
      _manager = manager..addListener(_onFocusChange);
    }
  }

  static FocusManager? _manager;

  /// 시험 사이에 기록을 비운다.
  @visibleForTesting
  static void debugReset() {
    _lastPress = null;
    _watch = null;
  }

  /// 시험이 시각을 옮긴다.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  // ── 누름 ─────────────────────────────────────────────────────

  /// 누른 지 오래면 쓰지 않는다 — 그 사이 다른 일로 연 표면에 엉뚱한 자리를 물려주지 않게.
  static const Duration pressFresh = Duration(seconds: 1);
  static ({PFocusAnchor anchor, DateTime at})? _lastPress;

  static void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    // 사용자가 다른 곳을 눌렀다 — 둔 자리를 더 지켜보지 않는다
    _watch = null;
    final node = _pressedNode(event);
    _lastPress = node == null ? null : (anchor: _anchorOf(node), at: now());
  }

  static bool _onKey(KeyEvent event) {
    // 확정을 누른 키를 떼는 것(KeyUp)은 새 동작이 아니다 — 누를 때만
    if (event is KeyDownEvent) _watch = null;
    return false;
  }

  /// 누른 자리의 맨 안쪽 초점 노드 — 누름이 닿은 렌더 객체(맨 위 라우트의 것)를 품은 노드 가운데 가장 깊은 것.
  static FocusNode? _pressedNode(PointerDownEvent event) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    final depth = <RenderObject, int>{};
    var i = 0;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderObject) depth.putIfAbsent(target, () => i);
      i++;
    }
    FocusNode? best;
    var bestDepth = 1 << 30;
    var bestSkips = true;
    for (final node in FocusManager.instance.rootScope.descendants) {
      if (node is FocusScopeNode || !_live(node)) continue;
      final ro = node.context!.findRenderObject();
      final d = ro == null ? null : depth[ro];
      if (d == null) continue;
      // 건너뛰는 노드(밀기 줄 · 머리 자리)보다 보통 노드를, 같으면 더 깊은 것을
      final skips = node.skipTraversal;
      if ((bestSkips && !skips) || (skips == bestSkips && d < bestDepth)) {
        best = node;
        bestDepth = d;
        bestSkips = skips;
      }
    }
    return best;
  }

  // ── 둘레 잡기 ─────────────────────────────────────────────────

  static final Expando<PFocusAnchor> _routeAnchors = Expando('PFocusAnchor');
  static final Expando<bool> _surfaceNodes = Expando('PFocusSurface');

  /// 표면 몸통의 초점 노드(시트 컨테이너) — 초점이 여기 있으면 연 자리가 아니다.
  static void markSurface(FocusNode node) => _surfaceNodes[node] = true;

  /// 표면을 열 때의 둘레 — 지금 초점이 연 자리(단추 · 줄)면 그 둘레, 아니면(손가락으로 눌러 초점이 라우트 범위 · 시트 몸통) 방금
  /// 누른 곳의 둘레.
  static PFocusAnchor capture() {
    ensureInstalled();
    final primary = FocusManager.instance.primaryFocus;
    final press = _lastPress;
    final pressed = press != null && now().difference(press.at) <= pressFresh;
    // 입력 칸에 초점이 남은 채 다른 줄을 손가락으로 눌러 열었다 — 누름은 초점을 옮기지 않으니 입력 칸은 연 자리가 아니다(닫힌 뒤
    // 입력 칸으로 돌아가면 키보드가 다시 오른다). 입력 칸 자신을 누른 것이면 그 칸이 연 자리다.
    if (pressed &&
        primary != null &&
        _typesText(primary) &&
        !identical(press.anchor.opener, primary)) {
      return press.anchor;
    }
    if (primary != null && _isPlace(primary) && !primary.skipTraversal) {
      return _anchorOf(primary);
    }
    if (pressed) return press.anchor;
    if (primary != null && _isPlace(primary)) return _anchorOf(primary);
    return PFocusAnchor.empty;
  }

  /// 열린 표면(라우트)의 둘레를 맡겨 둔다 — 그 안에서 연 확인창이 [PFocusAnchor.parent] 로 잇는다.
  static void register(Route<dynamic> route, PFocusAnchor anchor) =>
      _routeAnchors[route] = anchor;

  static PFocusAnchor _anchorOf(FocusNode node) {
    final ctx = node.context!;
    final row = _rowOf(ctx as Element);
    final route = ModalRoute.of(ctx);
    return PFocusAnchor(
      opener: node,
      row: row,
      head: row == null ? null : _headOf(row),
      surface: route,
      parent: route == null ? null : _routeAnchors[route],
    );
  }

  static bool _rowish(Widget w) =>
      w is PSwipeActions || w is PListItemBase || w is PListParentItem;

  /// 연 자리를 품은 줄 — 목록([PList]) 바로 안의 가장 바깥 줄(밀기 줄 · 목록 줄).
  static Element? _rowOf(Element from) {
    Element? row = _rowish(from.widget) ? from : null;
    from.visitAncestorElements((a) {
      if (a.widget is PList) return false;
      if (_rowish(a.widget)) row = a;
      return a.widget is! Navigator && a.widget is! Overlay;
    });
    return row;
  }

  /// 줄에서 목록 머리 — 줄을 품은 상자들을 거슬러 오르며 앞 형제(가까운 것부터)의 [PListHeader].
  static Element? _headOf(Element row) {
    final chain = <Element>[row];
    row.visitAncestorElements((a) {
      chain.add(a);
      return a.widget is! Navigator && a.widget is! Overlay;
    });
    for (var i = 0; i + 1 < chain.length; i++) {
      final kids = <Element>[];
      chain[i + 1].visitChildren(kids.add);
      final at = kids.indexOf(chain[i]);
      for (var j = at - 1; j >= 0; j--) {
        final head = _lastHeaderIn(kids[j]);
        if (head != null) return head;
      }
    }
    return null;
  }

  static Element? _lastHeaderIn(Element root) {
    Element? found;
    void visit(Element e) {
      if (e.widget is PListHeader) found = e;
      e.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  // ── 돌려주기 ─────────────────────────────────────────────────

  /// 둔 자리를 지켜보는 시간 — 확정 뒤 목록은 닫힌 다음에 다시 받아 줄이 빠진다. 그동안 초점이 떨어지면 다음 곳으로 옮긴다.
  static const Duration keepPlaced = Duration(seconds: 10);
  static ({PFocusAnchor anchor, FocusNode node, DateTime until})? _watch;

  /// 표면이 닫힌 뒤 — 초점이 떨어져 있으면(라우트 범위 · 시트 몸통 · 떨어져 나간 노드) 연 자리 → 그 줄 → 목록 머리 → (표면을
  /// 품은 표면의 둘레) 순으로 남은 첫 곳에 둔다. 초점이 이미 자리(단추 · 줄)에 있으면(키보드로 연 자리를 Flutter 가 돌려줬거나
  /// 부른 쪽이 옮겼다) 그대로 두고 지켜보기만 한다 — 그 자리가 곧 지워지면 다음 곳으로 옮긴다.
  static void restore(PFocusAnchor anchor) {
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && !_fallen(primary)) {
      _watch = (anchor: anchor, node: primary, until: now().add(keepPlaced));
      return;
    }
    _place(anchor);
  }

  static void _place(PFocusAnchor anchor) {
    final target = _placeFor(anchor);
    if (target == null) {
      _watch = null;
      return;
    }
    _watch = (anchor: anchor, node: target, until: now().add(keepPlaced));
    target.requestFocus();
  }

  static void _onFocusChange() {
    final w = _watch;
    if (w == null) return;
    if (now().isAfter(w.until)) {
      _watch = null;
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (identical(primary, w.node)) return;
    if (primary != null && !_fallen(primary)) {
      // 라우트가 돌려준 자리 · 부른 쪽이 옮긴 자리 — 그 자리를 이어 지켜본다
      _watch = (anchor: w.anchor, node: primary, until: w.until);
      return;
    }
    _place(w.anchor);
  }

  static FocusNode? _placeFor(PFocusAnchor a) {
    if (_usable(a.opener)) return a.opener;
    for (PFocusAnchor? cur = a; cur != null; cur = cur.parent) {
      if (!identical(cur, a) && _usable(cur.opener)) return cur.opener;
      final row = _rowFocus(cur.row);
      if (row != null) return row;
      final head = _headFocus(cur.head);
      if (head != null) return head;
      // 연 자리를 품은 표면이 아직 열려 있다 — 그 표면 밖으로 빠지지 않게 표면에 맡긴다
      final surface = cur.surface;
      if (surface != null && surface.isActive && surface.isCurrent) {
        return null;
      }
    }
    return null;
  }

  static bool _typesText(FocusNode node) {
    final ctx = node.context;
    if (ctx == null || !ctx.mounted) return false;
    final editable = ctx.findAncestorStateOfType<EditableTextState>();
    return editable != null && !editable.widget.readOnly;
  }

  static bool _live(FocusNode node) {
    final ctx = node.context;
    return ctx is Element && ctx.mounted;
  }

  static bool _isPlace(FocusNode node) =>
      node is! FocusScopeNode && _live(node) && _surfaceNodes[node] != true;

  static bool _fallen(FocusNode node) => !_isPlace(node) || !_usable(node);

  /// 초점을 받을 수 있는 자리 — 붙어 있고, 막히지 않았고(닫힌 트레이 단추는 ExcludeFocus), 닫히는 라우트 안이 아니고, 맨 위
  /// 라우트 안이다(닫힌 뒤 새 화면이 올라왔으면 가려진 화면의 줄로 초점을 끌어오지 않는다).
  static bool _usable(FocusNode? node) {
    if (node == null || !_isPlace(node) || !node.canRequestFocus) {
      return false;
    }
    final route = ModalRoute.of(node.context!);
    if (route != null && !route.isCurrent) return false;
    // 닫히는 라우트는 범위가 초점을 받지 않는다(Flutter 가 내려가는 동안 canRequestFocus 를 끈다)
    return node.ancestors.whereType<FocusScopeNode>().every(
      (s) => s.canRequestFocus,
    );
  }

  /// 줄 — 안의 보이는 첫 자리(건너뛰지 않는 노드 먼저 · 위에서 아래, 왼쪽에서 오른쪽).
  static FocusNode? _rowFocus(Element? row) {
    if (row == null || !row.mounted) return null;
    final inside = <FocusNode>[];
    for (final node in FocusManager.instance.rootScope.descendants) {
      // 줄 안인지 먼저 — 받을 수 있는지(라우트 조회)는 줄 안의 몇 개만 본다
      if (!_isPlace(node)) continue;
      var within = false;
      final ctx = node.context! as Element;
      if (identical(ctx, row)) {
        within = true;
      } else {
        ctx.visitAncestorElements((a) {
          if (identical(a, row)) within = true;
          return !within;
        });
      }
      if (within && _usable(node)) inside.add(node);
    }
    if (inside.isEmpty) return null;
    int order(FocusNode a, FocusNode b) {
      if (a.skipTraversal != b.skipTraversal) return a.skipTraversal ? 1 : -1;
      final dy = a.rect.top.compareTo(b.rect.top);
      return dy != 0 ? dy : a.rect.left.compareTo(b.rect.left);
    }

    inside.sort(order);
    return inside.first;
  }

  static FocusNode? _headFocus(Element? head) {
    if (head == null || !head.mounted) return null;
    FocusNode? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is _PFocusPlaceState) {
        found = (e.state as _PFocusPlaceState)._node;
        return;
      }
      e.visitChildren(visit);
    }

    visit(head);
    return _usable(found) ? found : null;
  }
}

/// 초점을 둘 수 있는 자리(탭 차례에는 들지 않는다) — 목록 머리처럼 스스로는 누르지 않는 곳. 표면이 닫히고 연 자리 · 줄이 모두
/// 사라졌을 때 [PFocusReturn] 이 여기에 초점을 둔다(웹의 `tabindex="-1"`). 감싼 Semantics 노드의 플래그 · 동작은 바꾸지 않고,
/// 초점이 오면 그 노드로 focus 이벤트를 보낸다.
class PFocusPlace extends StatefulWidget {
  const PFocusPlace({super.key, required this.child});

  final Widget child;

  @override
  State<PFocusPlace> createState() => _PFocusPlaceState();
}

class _PFocusPlaceState extends State<PFocusPlace> {
  final FocusNode _node = FocusNode(
    debugLabel: 'PFocusPlace',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  // 읽기 트리에는 포커스 자리로 드러내지 않는다 — 머리는 누르거나 포커스를 받는 컨트롤이 아니다(받는 동안 본문에 포커스 받을 것이
  // 없어야 하고, 화면 낭독이 목록 머리마다 포커스 자리로 멈추지 않게). 키보드 초점은 여기 두고(웹 `tabindex="-1"` 과 같다), 초점이
  // 오면 화면 낭독에 그 머리 노드로 초점 알림(focus 이벤트 — 안드로이드 TYPE_VIEW_FOCUSED)을 보낸다.
  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    includeSemantics: false,
    onFocusChange: (focused) {
      if (focused) {
        context.findRenderObject()?.sendSemanticsEvent(
          const FocusSemanticEvent(),
        );
      }
    },
    child: widget.child,
  );
}
