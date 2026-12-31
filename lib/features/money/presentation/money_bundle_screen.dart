import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';

/// 가계부 묶음의 탭 — 가계부 · 자산 · 통계 · 예산. 값은 `/expense?tab=` 쿼리 값이다.
enum MoneyTab {
  expense('expense', '/expense'),
  assets('assets', '/assets'),
  stats('stats', '/stats'),
  budget('budget', '/budget');

  const MoneyTab(this.query, this.legacyPath);

  /// `/expense?tab=<query>` 의 값 — 없으면 [expense].
  final String query;

  /// 묶음이 갈라지기 전 라우트 경로 — 화면 보임 판정(`activeShellRouteProvider`)과
  /// 진입 갱신(`tabQueries`)이 이 이름으로 키를 잡는다.
  final String legacyPath;

  static MoneyTab fromQuery(String? value) => MoneyTab.values.firstWhere(
    (t) => t.query == value,
    orElse: () => MoneyTab.expense,
  );

  /// 묶음으로 들어가는 주소 — 어디서든 이 주소로 탭을 고른다.
  String get location =>
      this == MoneyTab.expense ? '/expense' : '/expense?tab=$query';
}

/// 셸이 지금 보이는 라우트로 적을 이름 — 가계부 묶음(`/expense`)이면 고른 탭의 경로.
String shellActivePath(Uri uri, String matchedLocation) =>
    matchedLocation == '/expense'
    ? MoneyTab.fromQuery(uri.queryParameters['tab']).legacyPath
    : matchedLocation;

/// 가계부 묶음 — 한 화면 안 Tabs(가계부 · 자산 · 통계 · 예산).
///
/// 네 화면은 모두 계속 mount 되어 있다 — 탭을 옮겨도 앞 탭의 스크롤 · 입력이 남는다.
/// 좌우로 밀어도 옮겨진다. 고른 탭은 주소(`/expense?tab=`)가 쥔다: 탭을 누르거나
/// 밀면 같은 라우트의 쿼리만 바뀌어 페이지(와 그 안 상태)는 그대로다. 기존 경로
/// (`/assets` · `/stats` · `/budget`)는 router 가 이 주소로 보낸다.
class MoneyBundleScreen extends StatefulWidget {
  const MoneyBundleScreen({required this.tab, required this.pages, super.key})
    : assert(pages.length == 4, '가계부 · 자산 · 통계 · 예산 네 화면');

  final MoneyTab tab;

  /// [MoneyTab.values] 순서의 네 화면.
  final List<Widget> pages;

  @override
  State<MoneyBundleScreen> createState() => _MoneyBundleScreenState();
}

class _MoneyBundleScreenState extends State<MoneyBundleScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.tab.index,
  );

  /// 탭을 눌러 [_showPage] 가 쪽을 넘기는 중인지 — 넘기는 동안 지나가는 쪽(통계로 가며 지나는 자산)이
  /// [PageView.onPageChanged] 로 탭을 바꾸지 않게 막는다. 넘김이 끊기면(본문을 만지거나 끌면) 끝나지 않은 채
  /// 멈추므로, 탭은 [_syncTabToPage] 가 스크롤이 멎은 쪽에 맞춘다.
  bool _animating = false;

  /// 지금 넘김의 번호 — 넘김 중에 새 넘김이 오면 앞 넘김의 `finally` 가 [_animating] 을 풀지 않게 한다.
  int _animation = 0;

  /// 탭 목록 · 네 쪽을 감싼 노드 — 초점이 어느 쪽에 있는지 본다. 스스로는 초점을 받지 않는다.
  final _tabsFocus = FocusNode(
    debugLabel: 'MoneyBundle tabs',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final _pagesFocus = FocusNode(
    debugLabel: 'MoneyBundle pages',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void didUpdateWidget(MoneyBundleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 본문에 초점을 둔 채 탭이 바뀌었다(밀기 · 탭을 손가락으로) — 옛 쪽은 이제 초점을 받지 않는다. 고른 탭에 둔다(tabs.md
    // "탭을 바꿔도 초점은 고른 탭에 남습니다")
    if (widget.tab != oldWidget.tab && _pagesFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusTab());
    }
    final page = _controller.page?.round() ?? _controller.initialPage;
    if (widget.tab.index != page) _showPage(widget.tab.index);
  }

  Future<void> _showPage(int index) async {
    if (!_controller.hasClients) return;
    final id = ++_animation;
    _animating = true;
    try {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _controller.jumpToPage(index);
      } else {
        await _controller.animateToPage(
          index,
          duration: PDuration.d4,
          curve: PEasing.easing,
        );
      }
    } finally {
      if (id == _animation) _animating = false;
    }
  }

  /// 쪽 넘김이 멎으면(다 넘겼든, 본문을 만져 끊겼든, 끌어 놓았든) 탭을 멎은 쪽에 맞춘다 — 탭 표시와 보이는
  /// 쪽이 어긋난 채 남지 않는다. 사용자가 끊은 자리가 마지막 뜻이므로 쪽을 따른다.
  bool _syncTabToPage(ScrollEndNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.horizontal) return false;
    final page = _controller.hasClients ? _controller.page : null;
    if (page == null) return false;
    final tab = MoneyTab.values[page.round().clamp(0, 3)];
    if (tab != widget.tab) _select(tab);
    return false;
  }

  /// 고른 탭에 초점을 둔다 — 탭 목록에서 Tab 순서에 드는 것은 고른 탭 하나다.
  void _focusTab() {
    if (!mounted) return;
    for (final node in _tabsFocus.traversalDescendants) {
      node.requestFocus();
      return;
    }
  }

  @override
  void dispose() {
    _tabsFocus.dispose();
    _pagesFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 같은 라우트에서 탭만 바꾼다 — 다른 쿼리(month · txId · assetId)는 그대로 둔다.
  void _select(MoneyTab tab) {
    if (tab == widget.tab) {
      // 이미 고른 탭인데 쪽이 다른 데 있으면(넘김이 끊겨 멈춘 자리) 그 탭의 쪽으로 다시 넘긴다.
      final page = _controller.hasClients ? _controller.page : null;
      if (page != null && page != tab.index) _showPage(tab.index);
      return;
    }
    final uri = GoRouterState.of(context).uri;
    final query = {...uri.queryParameters};
    if (tab == MoneyTab.expense) {
      query.remove('tab');
    } else {
      query['tab'] = tab.query;
    }
    context.go(
      Uri(
        path: uri.path,
        queryParameters: query.isEmpty ? null : query,
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = [l.navExpense, l.navAsset, l.navStats, l.navBudget];
    return Column(
      children: [
        Focus(
          focusNode: _tabsFocus,
          includeSemantics: false,
          child: PTabs<MoneyTab>(
            semanticLabel: l.navExpense,
            size: PTabsSize.medium,
            value: widget.tab,
            onChanged: _select,
            items: [
              for (final t in MoneyTab.values)
                PTab(value: t, label: labels[t.index]),
            ],
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollEndNotification>(
            onNotification: _syncTabToPage,
            child: Focus(
              focusNode: _pagesFocus,
              includeSemantics: false,
              child: PageView(
                controller: _controller,
                onPageChanged: (i) {
                  if (!_animating) _select(MoneyTab.values[i]);
                },
                // 네 쪽을 모두 살려 두므로 고르지 않은 쪽은 초점에서 뺀다 — 빼지 않으면 Tab 이 안 보이는 쪽을 다 돈 뒤에야
                // 메뉴 막대에 닿고, Enter 가 가려진 단추를 누른다. 읽기 트리에서는 PageView 가 이미 뺀다
                children: [
                  for (final t in MoneyTab.values)
                    ExcludeFocus(
                      excluding: t != widget.tab,
                      child: _KeepAlive(child: widget.pages[t.index]),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
