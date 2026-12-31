import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_text_focus_ring.dart';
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
/// 둘레를 잡아 두었다가(다음에 누르거나 글을 칠 때까지), 열 때 초점이 연 자리가 아니면 그 둘레를 쓴다. 자리는 입력
/// 초점(FocusNode)으로 옮긴다 — 화면마다 따로 초점을 돌려주는 길을 두지 않는다(카테고리 관리도 이 길 하나).
abstract final class PFocusReturn {
  static bool _installed = false;

  /// 누름 · 키 기록을 건다 — 앱 뿌리가 한 번 부른다(겹침 표면도 열 때 부른다). 여러 번 불러도 한 번만 건다.
  static void ensureInstalled() {
    if (!_installed) {
      _installed = true;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    }
    // 키 기록은 다시 건다 — 키보드 상태를 비우면(시험 사이) 처리기가 빠질 수 있다. 빼고 다시 걸어 늘 하나만 걸린다
    HardwareKeyboard.instance
      ..removeHandler(_onKey)
      ..addHandler(_onKey);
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
    _keyedAt = null;
  }

  /// 시험이 시각을 옮긴다.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  // ── 누름 ─────────────────────────────────────────────────────

  /// 마지막으로 누른 자리 — 다음 누름이 갈아 끼우고, 입력 칸에 글을 치면 비운다. 누른 뒤 지난 시간은 보지 않는다: 응답을 받은 뒤에
  /// 여는 창 · 느린 기기에서는 누름과 창 사이가 얼마든지 길다. 그 사이 화면이 바뀌었으면 자리를 고를 때 [_usable] 이 거른다.
  static _Press? _lastPress;

  /// 지금 쓸 수 있는 마지막 누름 — 입력 칸을 눌렀는데 초점이 떠났으면 쓰지 않는다(돌려주면 닫은 키보드가 다시 오른다).
  static _Press? get _press {
    final press = _lastPress;
    if (press == null || !press.typing) return press;
    final primary = FocusManager.instance.primaryFocus;
    return identical(primary, press.anchor.opener) ? press : null;
  }

  // 누른 순간에 다 잡는다 — 나중에는 떼어진 요소라 물을 수 없다
  static _Press _pressOf(FocusNode node) =>
      (anchor: _anchorOf(node), sig: _sigOf(node), typing: _typesText(node));

  /// 키로 누른 것인지 보는 틈 — 키와 그 누름 동작은 한 흐름이다. 이보다 오래된 키는 화면 낭독기의 누름과 상관없다.
  static const Duration _keyFresh = Duration(seconds: 1);

  // 마지막으로 누른 것이 하드웨어 키보드였는가 · 그 시각
  static DateTime? _keyedAt;

  /// 지금 옮기는 초점이 키보드로 누른 뒤의 것인가 — 글(제목 · 이름)의 링은 이때만 그린다. 마우스 · 손가락 · 화면 낭독기로 눌렀으면 초점만
  /// 옮긴다(마우스도 [FocusHighlightMode.traditional] 이라 그것만으로는 가르지 못한다).
  static bool get byKeyboard => _keyedAt != null && keyboardHighlight();

  static void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _keyedAt = null;
    // 사용자가 다른 곳을 눌렀다 — 둔 자리를 더 지켜보지 않는다
    _watch = null;
    final node = _pressedNode(event);
    _clearStepBack(node);
    // 누른 순간의 표지도 잡는다 — 단계가 바뀌면 같은 자리의 단추가 다른 글로 고쳐 쓰일 수 있다(두 단계 시트)
    _lastPress = node == null ? null : _pressOf(node);
  }

  /// ds 단추 · 줄이 눌렸다 — 누른 동작(포인터 · 키 · 화면 낭독기의 두 번 탭)마다 그 자리의 초점 노드를 알린다. 화면 낭독기의 누름은
  /// semantics 동작이라 포인터도 키도 지나지 않고 입력 초점도 옮기지 않는다 — 그래서 누른 자리를 누름 동작에서 적는다(두 단계 시트의
  /// ← 가 돌아올 자리 · 겹침 표면이 닫힌 뒤 돌아올 자리). 단추의 동작(onPressed)보다 먼저 불러야 다음 단계가 그리기 전 표지를 잡는다.
  static void notePress(FocusNode node) {
    ensureInstalled();
    if (!_live(node)) return;
    // 화면 낭독기의 누름은 포인터도 키도 지나지 않는다 — 한참 전의 키를 이번 누름으로 보지 않는다
    final keyed = _keyedAt;
    if (keyed != null && now().difference(keyed) > _keyFresh) _keyedAt = null;
    _watch = null;
    _clearStepBack(node);
    _lastPress = _pressOf(node);
  }

  static bool _onKey(KeyEvent event) {
    // 확정을 누른 키를 떼는 것(KeyUp)은 새 동작이 아니다 — 누를 때만
    if (event is KeyDownEvent) {
      _keyedAt = now();
      _watch = null;
      // 키보드로 누른 단추(Enter · Space) — 누르는 순간 그 자리의 표지를 잡는다. 단계가 바뀌며 다음 단계가 같은 자리를 다른
      // 단추로 고쳐 쓰기 전이다(두 단계 시트)
      final primary = FocusManager.instance.primaryFocus;
      if (_activates(event.logicalKey)) _clearStepBack(primary);
      if (_activates(event.logicalKey) &&
          primary != null &&
          _isPlace(primary) &&
          !primary.skipTraversal &&
          !_typesText(primary)) {
        _lastPress = _pressOf(primary);
      }
      // 입력 칸에 글을 치는 중이다 — 앞서 누른 자리는 지난 일이다(화면 키보드의 [완료] 는 입력 칸이 [notePress] 로 알린다)
      if (primary != null && _typesText(primary)) _lastPress = null;
    }
    return false;
  }

  /// 시트 안을 다시 눌렀다 — 앞서 누른 ← 는 지난 일이다(← 자체를 누르면 [noteStepBack] 이 곧 다시 건다).
  static void _clearStepBack(FocusNode? node) {
    final ctx = node?.context;
    if (ctx == null || !ctx.mounted) return;
    final route = ModalRoute.of(ctx);
    if (route != null) _stepBack[route] = null;
  }

  static bool _activates(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.space ||
      key == LogicalKeyboardKey.select;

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
    final press = _press;
    // 입력 칸에 초점이 남은 채 다른 줄을 손가락으로 눌러 열었다 — 누름은 초점을 옮기지 않으니 입력 칸은 연 자리가 아니다(닫힌 뒤
    // 입력 칸으로 돌아가면 키보드가 다시 오른다). 입력 칸 자신을 누른 것이면 그 칸이 연 자리다.
    if (press != null &&
        primary != null &&
        _typesText(primary) &&
        !identical(press.anchor.opener, primary)) {
      return press.anchor;
    }
    if (primary != null && _isPlace(primary) && !primary.skipTraversal) {
      _forgetPassed(primary);
      return _anchorOf(primary);
    }
    if (press != null) return press.anchor;
    if (primary != null && _isPlace(primary)) return _anchorOf(primary);
    return PFocusAnchor.empty;
  }

  /// 연 자리만 남기고 그 범위의 앞 초점 기록(Tab 으로 지나온 단추)을 비운다 — 연 자리가 줄째 지워지면 Flutter 가 바로 앞 단추(윗줄의
  /// ⋮)를 되살려, 부른 쪽이 옮긴 초점과 가를 수 없고 이어 누른 Enter 가 그 줄을 연다. 비워 두면 범위로 떨어져 그 줄 → 목록 머리로
  /// 옮긴다. 내려놓고 곧바로 다시 청하므로 초점은 바뀌지 않는다(알림도 가지 않는다).
  static void _forgetPassed(FocusNode opener) {
    if (!identical(opener.enclosingScope?.focusedChild, opener)) return;
    opener
      ..unfocus()
      ..requestFocus();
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
    _climb(from, (a) {
      if (a.widget is PList) return false;
      if (_rowish(a.widget)) row = a;
      return true;
    });
    return row;
  }

  /// [from] 의 위를 [visit] 이 참인 동안 거슬러 오른다 — 그 라우트 안까지만. 라우트 밖(Overlay)에는 뒤에 가려진 화면이 앞 형제로 있어,
  /// 넘어가면 가려진 화면의 제목 · 줄을 이 화면의 것으로 집는다(QA 2026-12-31 — 할 일에서 뒤의 "전체" 화면 "계정 · 시스템" 으로 갔다).
  static void _climb(Element from, bool Function(Element a) visit) {
    final root = ModalRoute.of(from)?.subtreeContext;
    if (identical(from, root)) return;
    from.visitAncestorElements(
      (a) =>
          visit(a) &&
          !identical(a, root) &&
          a.widget is! Navigator &&
          a.widget is! Overlay,
    );
  }

  /// 이 라우트가 지금 맨 위에 보이는가 — 품은 길잡이의 라우트까지 모두 본다. 탭 셸 안의 화면은 제 길잡이에서는 늘 맨 위라, 셸 위에
  /// 다른 화면이 올라와 가려졌는지는 셸의 라우트를 봐야 안다.
  static bool _onTop(ModalRoute<dynamic>? route) {
    for (var r = route; r != null;) {
      final navigator = r.navigator;
      if (!r.isCurrent || navigator == null) return false;
      r = ModalRoute.of(navigator.context);
    }
    return true;
  }

  /// 줄에서 목록 머리 — 줄을 품은 상자들을 거슬러 오르며 앞 형제(가까운 것부터)의 [PListHeader].
  static Element? _headOf(Element row) {
    final chain = <Element>[row];
    _climb(row, (a) {
      chain.add(a);
      return true;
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
      if (surface is ModalRoute && surface.isActive && _onTop(surface)) {
        return _screenBody(a.opener, surface);
      }
    }
    return null;
  }

  /// 줄 · 목록 머리도 없으면 화면 본문 — 앱은 화면 제목 자리(상단 바)다(alert-dialog.md 닫힌 뒤 "→ `main`"). 연 자리가 사라졌을 때만이다
  /// (잠깐 막힌 단추면 그대로). 시트 · 대화상자 안이거나 제목 자리가 없으면 범위에 맡긴다.
  static FocusNode? _screenBody(FocusNode? opener, Route<dynamic> surface) {
    if (opener == null || _live(opener)) return null;
    if (surface is! ModalRoute || surface is PopupRoute) return null;
    final root = surface.subtreeContext;
    return root is Element && root.mounted
        ? _placeIn(root, screenTitle: true)
        : null;
  }

  // ── 사라진 [다시 시도] 뒤 ───────────────────────────────────

  /// 결과 자리([PResultSection])의 단추 묶음이 사라진다(다시 시도에 성공해 내용으로 바뀜). 그때 초점이 그 안의 [held] 에 있었으면,
  /// 사라진 뒤 초점이 떨어졌을 때(라우트 범위 · 시트 몸통 · 떨어져 나간 노드) [to] — **그 영역의 제목** → 없으면 **화면 제목**
  /// (main), 시트 · 대화상자 안이면 화면 제목 대신 **그 표면**([landingFor]) — 으로 옮긴다. 그사이 초점이 다른 자리로 갔으면
  /// 건드리지 않는다(result-section.md Behavior "다시 시도에 성공해 결과가 내용으로 바뀜", groo-design#351 — 웹
  /// `keepFocusWhenGone` 과 같다).
  ///
  /// 떼어지기 직전(단추 노드가 아직 붙어 있을 때) 부른다. 그대로 두면 Flutter 가 노드를 떼며 그 범위의 바로 앞 초점(Tab 으로 지나온
  /// 단추)을 되살려, 사용자가 옮긴 초점과 가를 수 없고 이어 누른 Enter 가 그 단추를 누른다. 그래서 먼저 범위로 초점을 내려놓는다 —
  /// 앞 초점 기록이 비어 되살릴 것이 없고, 그 뒤에 다른 자리에 있는 초점은 누군가(새 내용의 autofocus 등) 일부러 둔 것이다.
  ///
  /// [held] 는 초점이 들어온 순간 [focusedIn] 으로 적어 둔 노드다 — 떼어지는 중에는 초점이 든 다른 자리(함께 떼어진 검색칸)의 위를
  /// 거슬러 오를 수 없어 안인지 다시 묻지 않는다.
  static void keepFocusWhenGone(FocusNode? held, PFocusLanding? to) {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || !identical(primary, held)) return;
    // 같은 그림에서 이미 다른 자리에 초점을 청했으면(범위의 마지막 초점이 이 단추가 아니다) 그 청을 지우지 않는다
    final scope = primary.enclosingScope;
    if (identical(scope?.focusedChild, primary)) primary.unfocus();
    void land() {
      final now = FocusManager.instance.primaryFocus;
      // 그사이 다른 자리로 갔다 — 사라진 단추가 아직 초점으로 남아 있는 것과 떨어진 것만 옮긴다
      if (now != null && !identical(now, primary) && !_fallen(now)) return;
      final row = _landRow(to);
      final target = row ?? _landIn(to);
      if (target != null) {
        if (!identical(now, target)) target.requestFocus();
        if (row != null) _reveal(row);
        return;
      }
      // 성공하며 화면이 상단 바째 새로 그려져 잡아 둔 제목도 사라졌다(증권 연동 문) — 새 화면 제목으로. 그것도 없으면(표면 노드 없는
      // 대화상자 · 제목 없는 화면) 그 라우트의 범위에 둔다 — 범위째 새로 그려져 초점이 라우트 밖으로 떨어졌으면 다시 들인다
      final route = to?.route;
      final root = route?.subtreeContext;
      if (root is! Element || !root.mounted || !_onTop(route)) return;
      final title = _placeIn(root, screenTitle: true);
      final body = FocusScope.of(root);
      if (title != null) {
        title.requestFocus();
      } else if (now == null ||
          (!identical(now, body) && !now.ancestors.contains(body))) {
        body.requestFocus();
      }
    }

    // 사라진 단추의 노드는 프레임 끝에 떼어지고, 초점은 그 뒤 microtask 에서 떨어진다 — 그 다음에 본다
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(() => scheduleMicrotask(land)),
    );
  }

  /// [from] 안에 있는 지금 초점(밖이면 null) — 결과 자리가 초점이 들어온 순간 그 노드와 갈 곳을 잡아 둘 때 쓴다.
  static FocusNode? focusedIn(Element from) {
    final primary = FocusManager.instance.primaryFocus;
    return primary != null && _isPlace(primary) && _inside(primary, from)
        ? primary
        : null;
  }

  static bool _inside(FocusNode node, Element root) {
    final ctx = node.context;
    if (ctx is! Element) return false;
    if (identical(ctx, root)) return true;
    var within = false;
    ctx.visitAncestorElements((a) {
      if (identical(a, root)) within = true;
      return !within && a.widget is! Navigator && a.widget is! Overlay;
    });
    return within;
  }

  /// 줄로 가는 자리([PFocusGoneTo.nextRow] · [PFocusGoneTo.ownRow]) — 갈 줄이 없으면(줄이 초점을 받지 않는 목록) null 이고, 그 목록의
  /// 제목([_landIn])으로 간다.
  static FocusNode? _landRow(PFocusLanding? to) {
    // 되살아난 줄 — 누른 줄이 남아 있으면 그 줄만 본다(다른 줄이 함께 돌아와도 같다). 누른 줄이 사라졌을 때만 함께 실패했던 줄 가운데
    // 돌아온 앞의 줄이다
    final own = to?.ownRow;
    for (final row
        in own != null && own.mounted
            ? [own]
            : to?.failedRows ?? const <Element>[]) {
      if (!row.mounted || _hasRetryIn(row)) continue;
      final node = _rowFocus(row);
      if (node != null) return node;
    }
    final end = to?.listEnd;
    if (end == null || !end.last.mounted || !end.box.mounted) return null;
    // 받아 둔 마지막 줄 뒤에 새로 붙은 첫 줄 — 없으면 그 마지막 줄
    final rows = _rowsIn(end.box);
    for (final row in rows.skip(rows.indexOf(end.last) + 1)) {
      final node = _rowFocus(row);
      if (node != null) return node;
    }
    return _rowFocus(end.last);
  }

  /// 옮긴 줄이 화면 끝에 잘렸으면 다 보일 만큼만 민다 — 다 보이면 스크롤은 그대로다.
  static void _reveal(FocusNode node) {
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      unawaited(
        Scrollable.ensureVisible(node.context!, alignmentPolicy: policy),
      );
    }
  }

  /// [root] 안의 목록 줄 — 위에서 아래, 가장 바깥 줄(밀기 줄째)만.
  static List<Element> _rowsIn(Element root) {
    final rows = <Element>[];
    void visit(Element e) {
      if (_rowish(e.widget)) {
        rows.add(e);
      } else {
        e.visitChildren(visit);
      }
    }

    visit(root);
    return rows;
  }

  static bool _hasRetryIn(Element root) {
    var found = false;
    void visit(Element e) {
      final w = e.widget;
      if (w is PKeepFocusWhenGone && w.to == PFocusGoneTo.ownRow) found = true;
      if (!found) e.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  /// 목록 끝 자리 앞의 마지막 줄 — 품은 상자들을 거슬러 오르며 앞 형제(가까운 것부터)에서 찾고, 그 줄이 든 목록을 함께 적는다. 새
  /// 줄은 그 목록에서 그 줄 뒤에 붙은 줄이다(목록 끝 아래의 다른 목록은 새 줄이 아니다).
  static PFocusListEnd? _listEndOf(Element from) {
    PFocusListEnd? found;
    var child = from;
    _climb(from, (box) {
      final kids = <Element>[];
      box.visitChildren(kids.add);
      for (final kid in kids.take(kids.indexOf(child)).toList().reversed) {
        final rows = _rowsIn(kid);
        if (rows.isEmpty) continue;
        var list = box;
        rows.last.visitAncestorElements((a) {
          if (a.widget is PList) list = a;
          return a.widget is! PList && !identical(a, box);
        });
        found = PFocusListEnd(list, rows.last);
        break;
      }
      child = box;
      return found == null;
    });
    return found;
  }

  /// [from] 이 든 줄([PFocusRow]).
  static Element? _ownRowOf(Element from) {
    Element? row;
    _climb(from, (a) {
      if (a.widget is PFocusRow) row = a;
      return row == null;
    });
    return row;
  }

  /// [from] 이 든 줄과 같은 목록에서 지금 함께 실패한 줄들([PFocusRow]) — 위에서 아래.
  static List<Element> _failedRowsOf(Element from) {
    Element? list;
    _climb(from, (a) {
      if (a.widget is PList) list = a;
      return list == null;
    });
    final rows = <Element>[];
    void visit(Element e) {
      if (e.widget is PFocusRow) {
        if (_hasRetryIn(e)) rows.add(e);
      } else {
        e.visitChildren(visit);
      }
    }

    if (list != null) visit(list!);
    return rows;
  }

  /// 갈 곳 — 구역 제목 → 성공하며 구역에 새로 나타난 제목 → 그 밖(창 제목 · 표면 · 화면 제목).
  static FocusNode? _landIn(PFocusLanding? to) {
    if (to == null) return null;
    if (_usable(to.heading)) return to.heading;
    final region = to.region;
    if (region != null &&
        region.mounted &&
        (region.widget as PFocusRegion).named) {
      final heading = _placeIn(region, screenTitle: false, last: false);
      if (heading != null) return heading;
    }
    final node = to.fallback;
    if (node == null) return null;
    final ok = _surfaceNodes[node] == true
        ? _live(node) && node.canRequestFocus
        : _usable(node);
    return ok ? node : null;
  }

  /// [from] 이 사라진 뒤 갈 곳 — 세 갈래다(웹과 같다). 붙어 있는 동안 부른다(떼어지는 중에는 위로 거슬러 오를 수 없다).
  ///
  /// 1. 그 구역의 제목 — 결과 자리 앞의 제목, 실패 동안 제목이 함께 사라지는 구역([PFocusRegion])이면 성공 뒤 새로 나타난 제목.
  ///    시트 내용 전체가 실패면 시트 제목이 그 구역의 제목이다(일부 구역만 실패면 아니다).
  /// 2. 제목이 없으면 시트 · 대화상자는 그 표면.
  /// 3. 그 밖은 화면 본문 — 앱은 화면 제목 자리(상단 바)가 그 몫이다.
  ///
  /// [to] 가 줄이면 그 줄이 먼저고, 갈 줄이 없을 때 위 차례다.
  static PFocusLanding landingFor(
    Element from, {
    PFocusGoneTo to = PFocusGoneTo.heading,
  }) {
    Element? region;
    _climb(from, (a) {
      if (a.widget is PFocusRegion) region = a;
      return region == null;
    });
    return PFocusLanding(
      route: ModalRoute.of(from),
      heading: _precedingPlace(from, region),
      region: region,
      fallback: _fallbackFor(from),
      listEnd: to == PFocusGoneTo.nextRow ? _listEndOf(from) : null,
      ownRow: to == PFocusGoneTo.ownRow ? _ownRowOf(from) : null,
      failedRows: to == PFocusGoneTo.ownRow ? _failedRowsOf(from) : const [],
    );
  }

  static FocusNode? _fallbackFor(Element from) {
    // 시트 · 대화상자 — 몸통 초점 노드(시트), 없으면 라우트 범위에 그대로 둔다(뒤 화면은 가려져 있다)
    final near = Focus.maybeOf(from);
    if (near != null) {
      for (final n in [near, ...near.ancestors]) {
        if (_surfaceNodes[n] == true) return _wholeSheetTitle(from) ?? n;
      }
    }
    if (ModalRoute.of(from) is PopupRoute) return null;
    return _screenTitleIn(from);
  }

  /// [from] 이 시트 내용의 전부면 그 시트의 제목 자리([PStepFocus]) — 거슬러 오르며 시트 머리를 만날 때까지 다른 내용(글 · 단추 ·
  /// 입력)이 하나도 없을 때만이다.
  static FocusNode? _wholeSheetTitle(Element from) {
    // 결과 자리 자신의 글(제목 · 설명)은 다른 내용이 아니다 — 부르는 쪽 단추 묶음에서 그 결과 자리까지 올라가 센다
    var at = from;
    _climb(from, (a) {
      if (a.widget is PFocusContent) {
        at = a;
        return false;
      }
      return true;
    });
    FocusNode? title;
    var child = at;
    _climb(at, (a) {
      var other = false;
      a.visitChildren((kid) {
        if (identical(kid, child)) return;
        final step = _stepTitleIn(kid);
        if (step != null) {
          title = step;
        } else if (_hasContent(kid)) {
          other = true;
        }
      });
      child = a;
      return title == null && !other;
    });
    return title;
  }

  static FocusNode? _stepTitleIn(Element root) {
    FocusNode? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is _PStepFocusState) {
        final node = (e.state as _PStepFocusState)._node;
        if (_usable(node)) found = node;
        return;
      }
      e.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  static bool _hasContent(Element root) {
    var found = false;
    void visit(Element e) {
      if (found) return;
      final w = e.widget;
      if (w is RichText || w is EditableText || w is Focus) {
        found = true;
        return;
      }
      e.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  /// 결과 자리 앞의 제목 자리 — 품은 상자들을 거슬러 오르며 앞 형제(가까운 것부터)의 마지막 [PFocusPlace]. [region] 이 있으면 그
  /// 안에서만 찾는다(앞 구역의 제목을 집지 않는다). 라우트 밖으로는 나가지 않는다.
  static FocusNode? _precedingPlace(Element from, Element? region) {
    final chain = <Element>[from];
    _climb(from, (a) {
      chain.add(a);
      return !identical(a, region);
    });
    for (var i = 0; i + 1 < chain.length; i++) {
      final kids = <Element>[];
      chain[i + 1].visitChildren(kids.add);
      final at = kids.indexOf(chain[i]);
      for (var j = at - 1; j >= 0; j--) {
        final place = _placeIn(kids[j], screenTitle: false);
        if (place != null) return place;
      }
    }
    return null;
  }

  /// 같은 라우트의 화면 제목 자리([PFocusPlace.screenTitle]) — 상단 바 제목.
  static FocusNode? _screenTitleIn(Element from) {
    Element root = from;
    _climb(from, (a) {
      root = a;
      return true;
    });
    return _placeIn(root, screenTitle: true);
  }

  /// [root] 안의 제목 자리 — 마지막 것([last]) 또는 첫 것.
  static FocusNode? _placeIn(
    Element root, {
    required bool screenTitle,
    bool last = true,
  }) {
    FocusNode? found;
    void visit(Element e) {
      if (!last && found != null) return;
      if (e is StatefulElement && e.state is _PFocusPlaceState) {
        final place = e.state as _PFocusPlaceState;
        if (place.widget.screenTitle == screenTitle && _usable(place._node)) {
          found = place._node;
        }
      }
      e.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  // ── 두 단계 시트 ──────────────────────────────────────────────

  static final Expando<_StepTrail> _stepTrails = Expando('PSheetSteps');
  static final Expando<bool> _stepBack = Expando('PSheetStepBack');

  /// 라우트마다 그 시트 내용의 초점 범위 — 노드가 이 시트 안인지 범위로 본다(같은 그림에서 떨어져 나가는 노드의 요소에 라우트를
  /// 묻지 않는다).
  static final Expando<FocusScopeNode> _stepScopes = Expando('PSheetStepScope');

  static bool _inRoute(FocusNode node, ModalRoute<dynamic> route) {
    final scope = _stepScopes[route];
    return scope != null && node.ancestors.contains(scope);
  }

  /// 시트 머리 ← 를 눌렀다 — 다음 단계 바뀜은 "돌아오기" 다. 같은 깊이의 단계끼리(나눈 내역 목록 → 한 줄) 오가는 흐름은 깊이로
  /// 방향을 알 수 없어 ← 를 누른 것으로 가른다. 묻는 창([나가기])을 거쳐 늦게 바뀌어도 그대로 남고, 그 시트 안을 다시 누르면 지운다.
  static void noteStepBack(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null) _stepBack[route] = true;
  }

  /// 시트 안 단계가 바뀌었다 — [PStepFocus](시트 머리 제목 자리)가 단계 깊이 · 열쇠를 알린다(bottom-sheet.md "초점 · 뒤로 가기").
  ///
  /// - 다음 단계로 들어가면 앞 단계에서 누른 자리를 그 단계에 맡겨 두고, 초점을 새 단계의 제목([title])으로 옮긴다. 새 단계가 제 첫
  ///   자리를 정했으면(본인 확인의 비밀번호 칸 · 거래 추가 2단계의 거래처 칸) 그대로 둔다.
  /// - 지나온 단계로 돌아오면(← · [완료] · 저장 뒤 상세) 그 단계에서 누른 자리 — 다시 그려져 노드가 바뀌었으면 같은 글 · 열쇠를 단
  ///   자리 — 로, 없으면 돌아온 단계의 제목으로. 지나온 적 없는 단계라도 깊이가 작아졌거나 ← 를 누르고 바뀌었으면 돌아오기다.
  ///
  /// 시트가 처음 열릴 때는 건드리지 않는다 — 여는 초점은 시트의 몫이다. 제목 자리는 초점을 받으면 화면 낭독에 focus 이벤트를
  /// 보낸다([PFocusPlace] 와 같은 길).
  static void stepChanged(
    ModalRoute<dynamic> route,
    FocusScopeNode scope,
    int step,
    Object? key,
    FocusNode title,
  ) {
    ensureInstalled();
    _stepScopes[route] = scope;
    final id = (step, key);
    final trail = _stepTrails[route];
    if (trail == null) {
      _stepTrails[route] = _StepTrail(id);
      return;
    }
    final top = trail.stack.last;
    if (top.id == id) return;
    final backPressed = _stepBack[route] == true;
    _stepBack[route] = null;
    final pressed = _pressedIn(route);
    // 지나온 단계로 돌아왔다(← · [완료] · 저장 뒤 상세) — 그 단계에서 누른 자리로. 쌓인 적 없는 단계인데 깊이가 작아졌거나 ← 를
    // 눌렀으면 바로 앞 단계로 본다
    final earlier = trail.stack.lastIndexWhere((e) => e.id == id);
    final back =
        earlier >= 0 && earlier < trail.stack.length - 1 ||
        step < top.id.$1 ||
        (step == top.id.$1 && backPressed);
    _StepMark? mark;
    if (back) {
      final at = earlier >= 0
          ? earlier
          : (trail.stack.length >= 2 ? trail.stack.length - 2 : -1);
      if (at >= 0) {
        mark = trail.stack[at].mark;
        trail.stack.removeRange(at + 1, trail.stack.length);
        trail.stack[at] = _StepEntry(id);
      } else {
        trail.stack
          ..clear()
          ..add(_StepEntry(id));
      }
    } else {
      top.mark = pressed;
      trail.stack.add(_StepEntry(id));
    }
    // 새 단계가 다 그려지고, 그 단계가 첫 프레임 뒤에 옮긴 초점까지 본 뒤에 정한다 — 내용의 프레임 뒤 콜백(requestFocus)은 이
    // 제목 자리보다 늦게 걸릴 수 있고, 옮긴 초점은 microtask 에서 반영된다. 그래서 microtask 를 한 번 더 미룬다
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(
        () => scheduleMicrotask(() {
          if (!route.isActive) return;
          if (back) {
            final target = mark == null ? null : _markTarget(route, mark);
            final to = target ?? title;
            if (to.context != null) to.requestFocus();
            return;
          }
          if (_placedByContent(route, pressed?.node, title)) return;
          if (title.context != null) title.requestFocus();
        }),
      );
    });
  }

  /// 이 라우트에서 방금 누른 자리 — 손가락 · 키보드(Enter · Space)로 누른 그 자리와 누른 순간의 표지, 없으면 지금 초점(그 밖의
  /// 길로 누른 단추).
  static _StepMark? _pressedIn(ModalRoute<dynamic> route) {
    final press = _press;
    if (press != null &&
        identical(press.anchor.surface, route) &&
        press.anchor.opener != null) {
      return _StepMark(press.anchor.opener!, press.sig);
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null &&
        _isPlace(primary) &&
        !primary.skipTraversal &&
        _inRoute(primary, route)) {
      return _StepMark(primary, _sigOf(primary));
    }
    return null;
  }

  /// 돌아온 단계에서 맡겨 둔 자리 — 그 노드가 그대로 같은 표지면 그 노드, 아니면 같은 표지의 첫 자리(건너뛰지 않는 노드, 위에서
  /// 아래).
  static FocusNode? _markTarget(ModalRoute<dynamic> route, _StepMark mark) {
    bool inRoute(FocusNode n) => _inRoute(n, route);
    // 누른 노드가 그대로 남아 같은 자리(값만 바뀐 줄도 — 첫 글이 같다)면 그 노드
    if (_usable(mark.node) &&
        inRoute(mark.node) &&
        mark.sig.sameHead(_sigOf(mark.node))) {
      return mark.node;
    }
    // 다시 그려졌으면 표지가 같은 자리, 없으면 첫 글이 같은 자리가 하나뿐일 때 그 자리
    final places = [
      for (final n in FocusManager.instance.rootScope.descendants)
        if (_usable(n) && !n.skipTraversal && inRoute(n)) (n, _sigOf(n)),
    ];
    var found = [
      for (final (n, sig) in places)
        if (mark.sig.same(sig)) n,
    ];
    if (found.isEmpty && mark.sig.head.isNotEmpty) {
      final heads = [
        for (final (n, sig) in places)
          if (mark.sig.sameHead(sig)) n,
      ];
      if (heads.length == 1) found = heads;
    }
    if (found.isEmpty) return null;
    found.sort((a, b) {
      final dy = a.rect.top.compareTo(b.rect.top);
      return dy != 0 ? dy : a.rect.left.compareTo(b.rect.left);
    });
    return found.first;
  }

  /// 새 단계의 내용이 초점을 이미 제 자리에 두었다 — 이 라우트 안의 쓸 수 있는 자리이고, 누른 단추 · 제목 자리가 아니다.
  static bool _placedByContent(
    ModalRoute<dynamic> route,
    FocusNode? pressed,
    FocusNode title,
  ) {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null ||
        identical(primary, pressed) ||
        identical(primary, title)) {
      return false;
    }
    return _usable(primary) &&
        !primary.skipTraversal &&
        _inRoute(primary, route);
  }

  /// 누른 자리의 표지 — 자리 안의 글 · 읽는 이름(`text`)과 자리 안의 가장 바깥 열쇠(ValueKey, `key`). 다시 그려진 단계에서 같은
  /// 자리를 찾는다. 값만 바뀐 줄(안 단계의 [완료])은 첫 글(줄 제목)이 같아 같은 자리로 본다.
  static _StepSig _sigOf(FocusNode node) {
    final ctx = node.context;
    if (ctx is! Element) return const _StepSig('', '');
    final texts = <String>[];
    var key = '';
    void visit(Element e) {
      final w = e.widget;
      // 자리 안의 가장 바깥 열쇠(단추 · 줄 안쪽에 단 ValueKey) — 위로는 오르지 않는다(같은 그림에서 떨어져 나가는 요소일 수 있다)
      final k = w.key;
      if (key.isEmpty && k is ValueKey) key = '${k.value}';
      if (w is Text) {
        texts.add(w.data ?? w.textSpan?.toPlainText() ?? '');
      } else if (w is Semantics && w.properties.label != null) {
        texts.add(w.properties.label!);
      } else if (w is Icon && w.semanticLabel != null) {
        texts.add(w.semanticLabel!);
      }
      e.visitChildren(visit);
    }

    visit(ctx);
    return _StepSig(key, texts.join('|'));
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
    if (!_onTop(ModalRoute.of(node.context!))) return false;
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

/// [다시 시도] 가 성공해 사라진 뒤 초점이 갈 곳 — [PFocusReturn.landingFor] 가 잡는다.
@immutable
class PFocusLanding {
  const PFocusLanding({
    this.route,
    this.heading,
    this.region,
    this.fallback,
    this.listEnd,
    this.ownRow,
    this.failedRows = const [],
  });

  /// [다시 시도] 가 있던 라우트 — 갈 곳이 없어도 초점은 이 밖으로 나가지 않는다.
  final ModalRoute<dynamic>? route;

  /// 실패 동안에도 서 있는 그 구역의 제목.
  final FocusNode? heading;

  /// 실패 동안 제목이 없는 구역([PFocusRegion]) — 성공 뒤 이 안에 새로 나타난 첫 제목으로 간다.
  final Element? region;

  /// 구역에 제목이 없을 때 — 창 전체면 창 제목 · 시트 표면 · 화면 제목.
  final FocusNode? fallback;

  /// 목록 끝 자리 — 새로 붙은 첫 줄 · 받아 둔 마지막 줄로 간다.
  final PFocusListEnd? listEnd;

  /// 누른 줄 — 돌아왔으면 이 줄로 간다.
  final Element? ownRow;

  /// 함께 실패한 줄들 — 누른 줄이 사라졌을 때만 돌아온 앞의 줄로 간다.
  final List<Element> failedRows;
}

/// 목록 끝의 [다시 시도] 앞 목록 — 그 목록([box]) · 받아 둔 마지막 줄([last]).
@immutable
class PFocusListEnd {
  const PFocusListEnd(this.box, this.last);

  final Element box;
  final Element last;
}

/// [다시 시도] 가 성공해 사라진 뒤 초점이 갈 곳의 갈래.
enum PFocusGoneTo {
  /// 영역의 제목 → 시트 · 대화상자의 표면 → 화면 본문.
  heading,

  /// 목록 끝 — 새로 받은 첫 줄. 새 줄이 없으면 받아 둔 마지막 줄, 줄이 초점을 받지 않는 목록이면 목록의 제목([heading] 의 차례).
  nextRow,

  /// 실패 자리가 줄 하나 — 그 자리에 되살아난 줄([PFocusRow]). 다른 줄이 함께 돌아와도 누른 줄이다. 그 줄이 사라졌을 때만 돌아온 앞의 줄.
  ownRow,
}

/// 실패하면 제 자리에 [다시 시도] 를 다는 줄 하나 — 성공 · 실패 어느 쪽을 그리든 늘 이 위젯이 남도록 갈림 바깥에 둔다.
class PFocusRow extends StatelessWidget {
  const PFocusRow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// 한 구역 — 실패하면 제목까지 함께 [PResultSection] 으로 바뀌는 자리를 감싼다(거래 상세의 나눈 내역 · 이 가맹점 이번 달). 결과 자리
/// 앞의 제목은 앞 구역의 것이므로, [다시 시도] 가 성공하면 이 안에 새로 나타난 제목으로 간다. 0개라 아무것도 그리지 않으면 표면 · 화면으로
/// 간다. 성공 · 실패 어느 쪽을 그리든 늘 이 위젯이 남도록 갈림 바깥에 둔다.
class PFocusRegion extends StatelessWidget {
  const PFocusRegion({super.key, this.named = true, required this.child});

  /// 이 구역에 이름 글이 있는가 — 거짓이면 안의 제목을 찾지 않고 표면 · 화면 본문으로 간다. 맨 위가 누르는 단추인 구역(회차가 있는 카드
  /// 결제)은 아래쪽 다른 목록의 제목이 이 구역의 이름이 아니다.
  final bool named;

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// 결과 자리 하나의 바깥 — 시트 내용이 이것뿐인지 셀 때 그 안의 글은 세지 않는다.
class PFocusContent extends StatelessWidget {
  const PFocusContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// 초점을 둘 수 있는 자리(탭 차례에는 들지 않는다) — 목록 머리처럼 스스로는 누르지 않는 곳. 표면이 닫히고 연 자리 · 줄이 모두
/// 사라졌을 때, 결과 자리의 [다시 시도] 가 성공해 사라졌을 때 [PFocusReturn] 이 여기에 초점을 둔다(웹의 `tabindex="-1"`). 감싼 Semantics 노드의 플래그 · 동작은 바꾸지 않고,
/// 초점이 오면 그 노드로 focus 이벤트를 보낸다.
class PFocusPlace extends StatefulWidget {
  const PFocusPlace({
    super.key,
    this.screenTitle = false,
    this.ringColor,
    required this.child,
  });

  /// 화면 제목(상단 바) — 영역 제목이 없을 때 가는 자리(웹의 `main`). 영역 제목 찾기에는 들지 않는다.
  final bool screenTitle;

  /// 초점 링의 색 — 비우면 `stroke-focus-ring`. 브랜드 채움 위(홈 순자산)는 흰색.
  final Color? ringColor;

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
  Widget build(BuildContext context) =>
      _FocusText(node: _node, ringColor: widget.ringColor, child: widget.child);
}

/// [다시 시도] 단추를 감싼다 — 성공해 단추째 사라질 때 초점이 그 안에 있었으면 [PFocusReturn.keepFocusWhenGone]. 영역 제목 → 시트 ·
/// 대화상자의 표면 → 화면 본문으로 옮긴다(result-section.md Behavior). 결과 자리(PResultSection)는 스스로 감싸고, 그 밖의 [다시 시도]
/// (Callout · 줄 · 글 단추)는 놓는 쪽이 감싼다.
class PKeepFocusWhenGone extends StatefulWidget {
  const PKeepFocusWhenGone({
    super.key,
    this.to = PFocusGoneTo.heading,
    required this.child,
  });

  final PFocusGoneTo to;

  final Widget child;

  @override
  State<PKeepFocusWhenGone> createState() => _PKeepFocusWhenGoneState();
}

class _PKeepFocusWhenGoneState extends State<PKeepFocusWhenGone>
    with AutomaticKeepAliveClientMixin {
  // 갈 곳 — 초점이 단추에 들어온 순간 잡는다(떼어지는 중에는 위로 거슬러 올라 앞 제목을 찾을 수 없다)
  PFocusLanding? _target;

  // 지금 초점이 든 안의 단추 — 초점이 밖에 있으면 null
  FocusNode? _held;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  void _onFocus() {
    if (!mounted) return;
    final element = context as Element;
    _held = PFocusReturn.focusedIn(element);
    updateKeepAlive();
    if (_held != null) {
      _target = PFocusReturn.landingFor(element, to: widget.to);
    }
  }

  // 초점이 안에 있는 동안은 게으른 목록이 화면 밖의 이 단추를 떼지 않는다 — 다시 받는 동안 스크롤해도 초점을 잃지 않고, 사라진 것(성공)과
  // 밀려난 것이 갈린다
  @override
  bool get wantKeepAlive => _held != null;

  // 떼어지기 직전 — 초점이 아직 안의 단추에 있다(안의 단추 노드보다 먼저 불린다)
  @override
  void deactivate() {
    PFocusReturn.keepFocusWhenGone(_held, _target);
    super.deactivate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// 초점을 받는 글 — 초점이 오면 화면 낭독에 focus 이벤트를 보내고, 키보드로 왔으면 링을 두른다([PTextFocusRing]). 제목 · 이름 글 자리
/// ([PFocusPlace])와 시트 제목([PStepFocus])이 같은 모양이다.
class _FocusText extends StatefulWidget {
  const _FocusText({required this.node, this.ringColor, required this.child});

  final FocusNode node;
  final Color? ringColor;
  final Widget child;

  @override
  State<_FocusText> createState() => _FocusTextState();
}

class _FocusTextState extends State<_FocusText> {
  bool _ring = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onMode);
    super.dispose();
  }

  // 손가락으로 만지기 시작하면 링을 걷는다 — 단추의 링과 같다
  void _onMode(FocusHighlightMode mode) {
    if (_ring && mode == FocusHighlightMode.touch) {
      setState(() => _ring = false);
    }
  }

  void _onFocus(bool focused) {
    final ring = focused && PFocusReturn.byKeyboard;
    if (ring != _ring) setState(() => _ring = ring);
    if (!focused) return;
    // 링은 읽기 노드가 없다 — 그 안(머리 제목)에서 보내야 그 제목의 노드로 간다. 안에 노드가 없으면 위로 거슬러 오른다
    final box = context.findRenderObject();
    (box is RenderPTextFocusRing ? box.child : box)?.sendSemanticsEvent(
      const FocusSemanticEvent(),
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.node,
    includeSemantics: false,
    onFocusChange: _onFocus,
    child: PTextFocusRing(
      visible: _ring,
      color: widget.ringColor,
      child: widget.child,
    ),
  );
}

/// 누른 자리 — 둘레 · 누른 순간의 표지 · 글을 치는 입력 칸인가.
typedef _Press = ({PFocusAnchor anchor, _StepSig sig, bool typing});

class _StepSig {
  const _StepSig(this.key, this.text);

  final String key;
  final String text;

  /// 같은 자리 — 열쇠 · 글이 모두 같다(줄 제목 열쇠처럼 여러 자리에 같은 열쇠가 있어 열쇠만으로는 가르지 않는다).
  bool same(_StepSig other) => key == other.key && text == other.text;

  /// 첫 글(줄 제목 · 단추 글) — 안 단계에서 [완료] 로 값만 바뀐 줄은 첫 글이 그대로다.
  String get head => text.split('|').first;

  /// 같은 이름의 자리 — 열쇠와 첫 글이 같다(값만 바뀐 줄).
  bool sameHead(_StepSig other) => key == other.key && head == other.head;
}

class _StepMark {
  _StepMark(this.node, this.sig);

  final FocusNode node;
  final _StepSig sig;
}

/// 시트 안 단계의 길 — 들어간 차례대로 쌓는다. 단계마다 그 단계를 떠날 때 누른 자리를 맡는다.
class _StepTrail {
  _StepTrail((int, Object?) first) : stack = [_StepEntry(first)];

  final List<_StepEntry> stack;
}

class _StepEntry {
  _StepEntry(this.id);

  /// 단계 깊이 · 열쇠
  final (int, Object?) id;

  /// 이 단계를 떠날 때(다음 단계로 들어갈 때) 누른 자리
  _StepMark? mark;
}

/// 두 단계 시트의 제목 자리 — [PBottomSheetContent] 가 머리 제목을 감싼다. 단계 깊이([step]) · 열쇠([stepKey])를
/// [PFocusReturn.stepChanged] 에 알리고, 단계가 바뀌면 초점을 받는다(탭 차례에는 들지 않는다 — 웹 제목의 `tabindex="-1"`).
/// 초점이 오면 화면 낭독에 focus 이벤트를 보낸다 — 제목은 시트 이름이 읽으므로 그 이름 노드로 간다.
class PStepFocus extends StatefulWidget {
  const PStepFocus({
    super.key,
    required this.step,
    this.stepKey,
    required this.child,
  });

  final int step;
  final Object? stepKey;
  final Widget child;

  @override
  State<PStepFocus> createState() => _PStepFocusState();
}

class _PStepFocusState extends State<PStepFocus> {
  final FocusNode _node = FocusNode(
    debugLabel: 'PStepTitle',
    skipTraversal: true,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _report();
  }

  @override
  void didUpdateWidget(PStepFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    _report();
  }

  void _report() {
    final route = ModalRoute.of(context);
    if (route != null) {
      PFocusReturn.stepChanged(
        route,
        FocusScope.of(context),
        widget.step,
        widget.stepKey,
        _node,
      );
    }
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _FocusText(node: _node, child: widget.child);
}
