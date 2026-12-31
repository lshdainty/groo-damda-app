import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:groo_damda_app/core/format/amount_color.dart';
import 'package:groo_damda_app/core/format/change_rate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/env.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/chart_palette.dart';
import 'package:groo_damda_app/core/format/date.dart' show monthOnly;
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/format/percent.dart';
import 'package:groo_damda_app/core/settings/hide_amounts_cards.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_aggregates.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart';
import 'package:groo_damda_app/features/money/presentation/money_bundle_screen.dart';
import 'package:groo_damda_app/features/sms/presentation/sms_clipboard_banner.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart'
    show StatsNameAmount;
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/bottom_navigation/p_bottom_navigation.dart';
import 'package:groo_damda_app/shared/ds/card/p_card.dart';
import 'package:groo_damda_app/shared/ds/checkbox/p_checkbox.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/ds/chip/press_area.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/progress/p_progress.dart';
import 'package:groo_damda_app/shared/ds/pull_to_refresh/p_pull_to_refresh.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_band.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/message_spans.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_content.dart';

const _tabular = [FontFeature.tabularFigures()];

/// 홈 / 대시보드 — 폰 띠 화면. 구역마다 띠다(사용자 10-23) — 순자산 · 이번 달 가계부 · 카테고리 · 예산 · 다가오는 일정 ·
/// 최근 할 일 · 오늘 쓴 돈. 머리 바로 아래 첫 띠 · 마지막 띠 아래에는 틈을 두지 않고 8 은 띠 사이에만 둔다.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

/// 홈이 보는 "지금" — 시험이 시계를 고정해 월 경계를 재도록 바꿀 수 있다.
@visibleForTesting
DateTime Function() dashboardNow = DateTime.now;

/// 오늘(날짜만)
DateTime _today() {
  final n = dashboardNow();
  return DateTime(n.year, n.month, n.day);
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  // 이번 달 고정(고르기 없음) — 다만 앱이 다시 앞으로 올 때 날짜가 바뀌었으면 새로 잡는다(아래)
  DateTime _day = _today();
  DateTime get _month => DateTime(_day.year, _day.month, 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 홈을 켜 둔 채 날짜가 바뀌면 다시 앞으로 올 때 새로 잡는다 — 안 그러면 다시 켤 때까지 "오늘 쓴 돈" · 일정 "오늘" 이 어제
  /// 기준으로 남고, 달이 바뀐(말일 → 1일) 경우엔 홈 전체가 지난달로 남는다. 달이 같으면 질의는 그대로이고 오늘 기준만 다시 그린다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final today = _today();
    if (today != _day) setState(() => _day = today);
  }

  String get _ymdStart =>
      '${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}-01';
  String get _ymdEnd {
    final last = DateTime(_month.year, _month.month + 1, 0).day;
    return '${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}-${last.toString().padLeft(2, '0')}';
  }

  ({String start, String end}) _prevMonthRange() {
    final p = DateTime(_month.year, _month.month - 1, 1);
    final lastDay = DateTime(p.year, p.month + 1, 0).day;
    return (
      start:
          '${p.year.toString().padLeft(4, '0')}-${p.month.toString().padLeft(2, '0')}-01',
      end:
          '${p.year.toString().padLeft(4, '0')}-${p.month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthKey = (year: _month.year, month: _month.month);
    final summaryKey = (year: _month.year, month: _month.month);
    final rangeKey = (startDate: _ymdStart, endDate: _ymdEnd);
    final summaryAsync = ref.watch(assetSummaryProvider(summaryKey));
    final expensesAsync = ref.watch(monthExpensesProvider(monthKey));
    final categoriesAsync = ref.watch(categoriesProvider);
    final dashboardAsync = ref.watch(dashboardSummaryProvider);
    final summaryRangeAsync = ref.watch(rangeSummaryProvider(rangeKey));
    final prevRange = _prevMonthRange();
    final prevSummaryAsync = ref.watch(
      rangeSummaryProvider((
        startDate: prevRange.start,
        endDate: prevRange.end,
      )),
    );
    final budgetsAsync = ref.watch(monthBudgetsProvider(monthKey));
    final l = AppLocalizations.of(context);

    // 질의마다 그 질의만 다시 받는다(I-06 33) — 실패는 그 구역 안에서만 보인다.
    void retrySummary() => ref.invalidate(assetSummaryProvider(summaryKey));
    void retryRange() => ref.invalidate(rangeSummaryProvider(rangeKey));
    void retryBudgets() => ref.invalidate(monthBudgetsProvider(monthKey));
    void retryExpenses() => ref.invalidate(monthExpensesProvider(monthKey));
    void retryDashboard() => ref.invalidate(dashboardSummaryProvider);

    final dashFailed = dashboardAsync.hasError && !dashboardAsync.hasValue;
    final dashFirstLoading =
        dashboardAsync.isLoading && !dashboardAsync.hasValue && !dashFailed;
    final dash = dashboardAsync.value;
    final events = dash?.upcomingEvents.take(3).toList() ?? const [];
    final todos = dash?.recentTodos.take(3).toList() ?? const [];
    // 폰 홈은 구역마다 띠다(사용자 10-23) — 일곱 띠, 사이 8. 일정 · 할 일이 비면 그 띠는 없다.
    void goCalendar() => context.go('/calendar');
    void goTodos() => context.go('/todos');
    const upcomingKey = ValueKey('dash-band-upcoming');
    const todosKey = ValueKey('dash-band-todos');
    final bands = <Widget>[
      PFocusRegion(
        child: _NetWorthBand(
          summaryAsync: summaryAsync,
          masked: ref.watch(hideCardProvider('home.netWorth')),
          onToggleMask: () => context.push('/settings/hide-amounts'),
          onRetry: retrySummary,
        ),
      ),
      _band(
        _MonthSection(
          month: _month,
          rangeAsync: summaryRangeAsync,
          prevSummary: prevSummaryAsync.value,
          flags: ref.watch(maskFlagsProvider('home.monthExpense')),
          onRetry: retryRange,
        ),
      ),
      _band(
        _CategorySection(
          month: _month,
          rangeAsync: summaryRangeAsync,
          categoriesAsync: categoriesAsync,
          // 지출 분류 합이라 "지출 거래" 를 가려도 가린다 — 가운데 합계 · 범례 · 툴팁 금액(설정 안내 "지출을 가리면 합계 ·
          // 잔액도 함께", 웹과 같은 규칙). 조각 비율은 금액이 아니라 그대로 둔다
          masked: ref
              .watch(maskFlagsProvider('home.categoryDonut'))
              .of(MaskKind.expense),
          onRetry: retryRange,
        ),
      ),
      _band(
        _BudgetSection(
          budgetsAsync: budgetsAsync,
          rangeAsync: summaryRangeAsync,
          categoriesAsync: categoriesAsync,
          // 쓴 돈 · 한도 · 초과는 지출 금액이라 "지출 거래" 를 가려도 가린다(웹과 같은 규칙)
          masked: ref
              .watch(maskFlagsProvider('home.budget'))
              .of(MaskKind.expense),
          // 실패한 질의만 다시 받는다 — 예산 목록 · 기간 합계 중 실패한 쪽
          onRetry: () {
            if (budgetsAsync.hasError) retryBudgets();
            if (summaryRangeAsync.hasError) retryRange();
          },
        ),
      ),
      if (dashFirstLoading) ...[
        _band(_SchedulePlaceholder(title: l.dashUpcoming, onAll: goCalendar)),
        _band(_SchedulePlaceholder(title: l.dashRecentTodos, onAll: goTodos)),
      ] else if (dashFailed) ...[
        // 한 질의라 함께 실패해도 띠마다 하나씩 알린다
        _band(
          _TextSection(
            header: _head(context, l.dashUpcoming, onAll: goCalendar),
            body: _Failure(
              title: l.dashFailUpcoming,
              retrying: dashboardAsync.loadRetrying,
              onRetry: retryDashboard,
            ),
          ),
          key: upcomingKey,
        ),
        _band(
          _TextSection(
            header: _head(context, l.dashRecentTodos, onAll: goTodos),
            body: _Failure(
              title: l.dashFailTodos,
              retrying: dashboardAsync.loadRetrying,
              onRetry: retryDashboard,
            ),
          ),
          key: todosKey,
        ),
      ] else ...[
        if (events.isNotEmpty)
          _band(_UpcomingSection(events: events), key: upcomingKey),
        if (todos.isNotEmpty)
          _band(
            _TodosSection(
              todos: todos,
              overdue: dash?.todoSummary.overDueCount ?? 0,
            ),
            key: todosKey,
          ),
      ],
      _band(
        _TodaySection(
          expensesAsync: expensesAsync,
          categoriesAsync: categoriesAsync,
          flags: ref.watch(maskFlagsProvider('home.todaySpend')),
          onRetry: retryExpenses,
        ),
      ),
    ];

    return PPullToRefresh(
      onRefresh: () async {
        ref.invalidate(assetSummaryProvider(summaryKey));
        ref.invalidate(monthExpensesProvider(monthKey));
        ref.invalidate(dashboardSummaryProvider);
        ref.invalidate(rangeSummaryProvider(rangeKey));
        ref.invalidate(monthBudgetsProvider(monthKey));
        await Future.wait([
          ref.read(assetSummaryProvider(summaryKey).future),
          ref.read(monthExpensesProvider(monthKey).future),
          ref.read(dashboardSummaryProvider.future),
          ref.read(rangeSummaryProvider(rangeKey).future),
          ref.read(monthBudgetsProvider(monthKey).future),
        ]);
      },
      child: ListView(
        // 하단 — 떠 있는 하단 바 보상. 머리 바로 아래 첫 띠(순자산)에 틈이 없다.
        padding: EdgeInsets.only(bottom: bottomNavigationInset(context)),
        children: [
          // 개발 서버를 보는 빌드에만 붙인다.
          //
          // dev·prod 는 bundle ID 가 같아 한 번에 하나만 깔리고 서로 덮어쓴다. 아이콘도
          // 이름도 같아서 열기 전에는 어느 쪽인지 알 길이 없다 — 홈 첫 줄에 못을 박아 둔다.
          // 운영 빌드에서는 아무것도 그리지 않는다. 보일 때만 회색 바닥 위에 위 8 · 아래 8 이다.
          if (Env.appEnv != 'prod')
            PScreenContent(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PSpacing.x6,
                  vertical: PSpacing.x2,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PBadge(
                    label: Env.appEnv.toUpperCase(),
                    tone: PBadgeTone.warning,
                  ),
                ),
              ),
            ),
          // 문자를 복사해 놓고 앱을 연 경우에만 뜬다(iOS). 클립보드 내용은
          // 여기서 읽지 않는다 — 누르기 전까지는 OS 붙여넣기 배너도 뜨지 않는다.
          const SmsClipboardBanner(),
          ...PScreenBands.children(bands),
        ],
      ),
    );
  }
}

// ─── 틀 ──────────────────────────────────────────────────

/// 띠 하나 — 화면 폭 흰 면에 구역 하나. 구역이 제 위아래 여백을 가진다(글 구역 24 · 24, 목록 구역 24 · 12 + 줄 12).
/// 앞 띠가 비면 사라지는 띠는 [key] 로 잇는다 — [다시 시도] 뒤 초점이 옆 띠로 새지 않는다.
Widget _band(Widget section, {Key? key, bool focusRegion = true}) =>
    PScreenSection(
      key: key,
      focusRegion: focusRegion,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [section],
      ),
    );

/// 구역 머리가 읽는 카드 값 — 글 구역은 머리 아래 8, 목록 구역은 위 24 · 좌우 24 · 아래 4. 머리 동작의 누르는 영역 44 도 준다.
class _SectionScope extends StatelessWidget {
  const _SectionScope({required this.body, required this.child});

  final PCardBody body;
  final Widget child;

  @override
  Widget build(BuildContext context) => PCardScope(
    variant: PCardVariant.standard,
    body: body,
    child: PTouchTargetScope(child: child),
  );
}

/// 글 · 숫자 · 차트 구역 — 사방 24, 머리 ↔ 본문 8.
class _TextSection extends StatelessWidget {
  const _TextSection({required this.header, required this.body});

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) => _SectionScope(
    body: PCardBody.content,
    child: Padding(
      padding: const EdgeInsets.all(PSpacing.x6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, body],
      ),
    ),
  );
}

/// 목록 구역 — 머리 위 24 · 좌우 24 · 아래 4, 줄이 제 좌우 24 · 위아래 12, 구역 아래 12(마지막 줄 12 와 합쳐 24).
class _ListSection extends StatelessWidget {
  const _ListSection({required this.header, required this.children});

  final Widget header;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => _SectionScope(
    body: PCardBody.list,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        PList(children: children),
        const SizedBox(height: PSpacing.x3),
      ],
    ),
  );
}

/// 구역 머리 — 제목 R4 · 오른쪽 글 버튼 "전체 보기"(이름 "{제목} 전체 보기").
PCardHeader _head(
  BuildContext context,
  String title, {
  VoidCallback? onAll,
  Widget? suffix,
}) => PCardHeader(
  title: title,
  actionLabel: onAll == null ? null : AppLocalizations.of(context).dashViewAll,
  onAction: onAll,
  titleSuffix: suffix,
);

/// 한 질의가 실패한 구역 — 그 안에서 Result Section 으로 알리고 그 질의만 다시 받는다(0원으로 보이지 않는다).
class _Failure extends StatelessWidget {
  const _Failure({
    required this.title,
    required this.onRetry,
    this.retrying = false,
  });

  final String title;
  final VoidCallback onRetry;

  /// 실패 뒤 다시 받는 중 — [다시 시도] 에 진행 원(skeleton.md:139).
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PResultSection(
      kind: PResultKind.failure,
      size: PResultSize.medium,
      title: title,
      description: l.dashFailDesc,
      headingLevel: 3,
      placement: PResultPlacement.card,
      primaryAction: PResultAction(
        label: l.actionRetry,
        loading: retrying,
        onPressed: onRetry,
      ),
    );
  }
}

/// 빈 구역 한 줄 — R9(t4 14/19 · 400 · fg-neutral-subtle) 가운데, 위아래 12(11-10 4B).
class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: PSpacing.x6,
      vertical: PSpacing.x3,
    ),
    child: Center(
      child: Text(
        keepAll(text),
        semanticsLabel: text,
        textAlign: TextAlign.center,
        style: PTypography.t4.copyWith(color: context.colors.fgNeutralSubtle),
      ),
    ),
  );
}

String _won(int n, bool masked, {String sign = ''}) =>
    krwSigned(n, masked, sign: sign, unit: true);

/// 금액 값 글 — R13(t5 · 700 · 고정폭), 쉼표 뒤에서만 줄을 바꾼다.
Widget _amount(String text, Color color, {TextStyle? base}) => Text(
  keepAllAmount(text),
  semanticsLabel: text,
  style: (base ?? PTypography.t5).copyWith(
    color: color,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabular,
  ),
);

// ─── 띠 ① 순자산 ─────────────────────────────────────────

class _NetWorthBand extends StatelessWidget {
  const _NetWorthBand({
    required this.summaryAsync,
    required this.masked,
    required this.onToggleMask,
    required this.onRetry,
  });

  final AsyncValue<AssetSummary> summaryAsync;
  final bool masked;
  final VoidCallback onToggleMask;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final loading = summaryAsync.isLoading && !summaryAsync.hasValue;
    if (summaryAsync.hasError && !summaryAsync.hasValue) {
      // 브랜드 채움 위에는 Result Section 색이 없다 — 이 구역만 흰 띠로 알린다(P 절)
      return _band(
        _TextSection(
          header: PCardHeader(title: l.assetNetWorth),
          body: _Failure(
            title: l.dashFailNetWorth,
            retrying: summaryAsync.loadRetrying,
            onRetry: onRetry,
          ),
        ),
        // 성공하면 흰 띠가 브랜드 채움으로 바뀐다 — 구역은 바깥(부르는 쪽)이 잡는다
        focusRegion: false,
      );
    }
    final s = summaryAsync.value;
    final netWorth = s?.netWorth ?? 0;
    final totalAssets = s?.totalAssets ?? 0;
    final totalDebt = s?.totalDebt ?? 0;
    final changePct = s?.changePercent ?? 0.0;
    final noLast = (s?.lastMonthNetWorth ?? 0) == 0;

    // 면 — 순자산 카드(hero)의 그라디언트 · 장식 빛은 ds 값이다. 폰에서는 띠라 화면 폭 · 모서리 0.
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(
        PSpacing.x6,
        PSpacing.x4,
        PSpacing.x6,
        PSpacing.x6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 이 띠의 이름 — [다시 시도] 가 성공하면 초점이 여기로 온다. 링은 아이콘까지, 눈 단추와 같은 흰색
              Expanded(
                child: PFocusPlace(
                  ringColor: c.staticWhite,
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          LucideIcons.wallet,
                          size: 16,
                          color: c.staticWhite,
                        ),
                      ),
                      const SizedBox(width: PSpacing.x1_5),
                      Expanded(child: PCardHeroLabel(l.assetNetWorth)),
                    ],
                  ),
                ),
              ),
              // 눈 보이는 40 · 아이콘 20 — 아이콘 오른쪽 끝이 글 가장자리 24 에 서게 10 만큼 바깥으로
              Transform.translate(
                offset: const Offset(PSpacing.x2_5, 0),
                child: _HeroEyeButton(
                  masked: masked,
                  label: l.dashHideAmountsSettings,
                  onTap: onToggleMask,
                ),
              ),
            ],
          ),
          if (loading)
            Padding(
              padding: const EdgeInsets.only(top: PSpacing.x1_5),
              child: _heroSkelBar(
                c,
                width: 200,
                height: _lineHeight(PTypography.t12),
              ),
            )
          else
            PCardHeroAmount(krwSigned(netWorth, masked, unit: true)),
          // 지난달 기록이 없으면 증감 대신 글(웹 QA #20 — 앱에도)
          if (loading)
            Padding(
              padding: const EdgeInsets.only(top: PSpacing.x1),
              child: _heroSkelBar(
                c,
                width: 120,
                height: _lineHeight(PTypography.t3),
              ),
            )
          else if (noLast)
            PCardHeroDetail(text: l.dashNoLastMonth)
          else
            // 브랜드 채움 위 증감 — 흰 ▲ · ▼ + 흰 기준 글(하나뿐인 예외)
            PCardScope(
              variant: PCardVariant.hero,
              body: PCardBody.content,
              child: PCardHeroDetail(
                child: PDelta(
                  direction: deltaDirection(changePct),
                  value: formatChangeRateAbs(changePct),
                  text: l.dashVsLastMonth,
                  basis: l.deltaBasisLastMonth,
                ),
              ),
            ),
          const SizedBox(height: PSpacing.x5),
          Container(
            padding: const EdgeInsets.only(top: PSpacing.x4),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: c.staticWhite.withValues(alpha: 0.14)),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: PSpacing.x4),
                      child: _HeroSplitCol(
                        label: l.navAsset,
                        value: _won(totalAssets, masked),
                        loading: loading,
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    color: c.staticWhite.withValues(alpha: 0.14),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: PSpacing.x4),
                      child: _HeroSplitCol(
                        label: l.dashLiabilities,
                        value: _won(
                          totalDebt.abs(),
                          masked,
                          sign: minusOf(totalDebt),
                        ),
                        loading: loading,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return SizedBox(
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              key: const ValueKey('home-hero-face'),
              decoration: BoxDecoration(
                gradient: PCardHeroGradient.of(c, Theme.brightnessOf(context)),
              ),
            ),
          ),
          const PCardHeroGlow(),
          // 그라데이션 바탕은 화면 끝까지, 글 · 단추는 안전 영역 안 · 넓은 화면에서 720 가운데
          PScreenContent(
            child: PCardScope(
              variant: PCardVariant.hero,
              body: PCardBody.content,
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

/// 글줄 높이 — 불러오는 자리가 실제 글과 같은 높이가 되게(ds `PSkeleton.text` 와 같은 셈).
double _lineHeight(TextStyle style) => style.fontSize! * (style.height ?? 1);

/// 글자 크기(배율)를 따라 늘어난 글줄 높이 — 앞 붙이개를 제목 첫 줄 가운데에 둘 때 쓴다(웹 `PREFIX_LINE` 은 `--text-t5--line-height` 가 배율을 따른다).
double _scaledLineHeight(BuildContext context, TextStyle style) =>
    MediaQuery.textScalerOf(context).scale(_lineHeight(style));

/// 앞 붙이개 자리 — 높이가 제목 한 줄(t5 줄 높이, 글자 배율을 따른다)이고 붙이개는 그 안 가운데에 선다. 줄이 좁아 위 맞춤이 되든
/// 가운데 맞춤이든 제목 첫 줄 가운데에 선다(웹 `PREFIX_LINE` 과 같다).
Widget _prefixLine(BuildContext context, Widget child) => SizedBox(
  height: _scaledLineHeight(context, PTypography.t5),
  child: Align(alignment: AlignmentDirectional.centerStart, child: child),
);

/// 브랜드 채움 위 불러오는 자리 — 채움 위 Skeleton 짝이 ds 에 없어 흰 18% 막대를 쓴다(ds 짝 없음 — 결과표).
///
/// 숫자 자리 하나(값 조각)라 다른 카드와 같은 시간표를 탄다(skeleton.md "값 조각" — 0 ~ 1초 틀만) — 0 ~ 1초는 크기만
/// 지키고 보이지 않다가 1초부터 보인다. 띠 바탕 · 라벨 · 눈 단추 같은 틀은 처음부터 그린다. 5초 글은 두지 않는다 —
/// 브랜드 채움 위라 흰 면 글색(fg-neutral-muted)이 맞지 않고, 알림은 앱 맨 위 상태 글이 맡는다.
Widget _heroSkelBar(
  PColors c, {
  required double width,
  required double height,
}) => loadingInline(
  Container(
    key: const ValueKey('home-hero-skeleton'),
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: c.staticWhite.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(PRounded.r1_5),
    ),
  ),
);

/// 금액 가리기 설정 단추 — 보이는 40 · 누르는 44 · 아이콘 20, 흰 아이콘만(둘레 원 · 바탕 없음). 누르면 축소만. 이름은 고정이고
/// 토글이 아니다(`toggled` 없음) — 아이콘이 그 카드의 지금 상태(가렸으면 눈 꺼짐)를 그린다. 누르면 금액 가리기 설정으로 간다.
class _HeroEyeButton extends StatelessWidget {
  const _HeroEyeButton({
    required this.masked,
    required this.label,
    required this.onTap,
  });

  final bool masked;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PressArea(
      // 브랜드 채움 위 흰 아이콘 단추 — 링도 흰색 원
      focusRing: const PFocusRingStyle(circle: true, color: Color(0xFFFFFFFF)),
      enabled: true,
      onTap: onTap,
      semantics: (child, enabled, tap) => Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: label,
        onTap: tap,
        child: child,
      ),
      builder: (context, pressed, size) => PressScale(
        pressed: pressed,
        size: const Size.square(PSpacing.x10),
        child: SizedBox.square(
          key: const ValueKey('home-hero-eye'),
          dimension: PSpacing.x10,
          child: Center(
            child: ExcludeSemantics(
              child: Icon(
                masked ? LucideIcons.eyeOff : LucideIcons.eye,
                size: 20,
                color: c.staticWhite,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroSplitCol extends StatelessWidget {
  const _HeroSplitCol({
    required this.label,
    required this.value,
    this.loading = false,
  });

  final String label;
  final String value;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          keepAll(label),
          semanticsLabel: label,
          style: PTypography.t3.copyWith(
            color: c.staticWhite,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: PSpacing.x1),
        if (loading)
          _heroSkelBar(c, width: 96, height: _lineHeight(PTypography.t5))
        else
          _amount(value, c.staticWhite),
      ],
    );
  }
}

// ─── 띠 ② 이번 달 돈 ──────────────────────────────────────

/// 이번 달 가계부 — 머리 + 수입 · 지출 키-값 두 줄 + 안내 한 줄.
class _MonthSection extends StatelessWidget {
  const _MonthSection({
    required this.month,
    required this.rangeAsync,
    required this.prevSummary,
    required this.flags,
    required this.onRetry,
  });

  final DateTime month;
  final AsyncValue<RangeSummary> rangeAsync;
  final RangeSummary? prevSummary;

  /// 수입·지출이 각자 종류를 갖는다. 하루평균은 `지출/일수` 라 지출 파생이다.
  final MaskFlags flags;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final head = _head(
      context,
      l.dashMonthLedger(month.month, monthOnly(month)),
    );
    final summary = rangeAsync.value;
    if (summary == null) {
      if (rangeAsync.hasError) {
        return _TextSection(
          header: head,
          body: _Failure(
            title: l.dashFailMonth,
            retrying: rangeAsync.isLoading,
            onRetry: onRetry,
          ),
        );
      }
      // 불러오는 중 — 머리는 그대로, 줄 둘 자리만 Skeleton
      return _ListSection(
        header: head,
        children: [
          loadingRegionWithText(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SkeletonRow(_SkeletonKind.plain),
                _SkeletonRow(_SkeletonKind.plain),
              ],
            ),
            bleed: true,
          ),
        ],
      );
    }
    final income = summary.totalIncome;
    final expense = summary.totalExpense;
    final prevExpense = prevSummary?.totalExpense ?? 0;

    final today = dashboardNow();
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // 하루 평균 — 통계 · 예산과 같은 함수(오늘을 품은 달이면 오늘까지 지난 날수, 지난 달은 그 달 전체 · half-up)
    final dailyAvg = dailyAverageWon(
      expense,
      DateTime(month.year, month.month),
      DateTime(month.year, month.month, daysInMonth),
      today,
    );
    final savingsPct = prevExpense > 0
        ? ((prevExpense - expense) / prevExpense) * 100
        : 0.0;
    // 둘째 자리까지 반올림해 0 이면 "같음" — "0.00% 더 썼어요" 처럼 %를 붙이지 않는다(등락률 표기와 같은 반올림)
    final rate = formatChangeRateAbs(savingsPct);
    final same = rate == formatChangeRateAbs(0);
    final expenseMasked = flags.of(MaskKind.expense);

    final strong = TextStyle(
      color: c.fgNeutral,
      fontWeight: FontWeight.w700,
      fontFeatures: _tabular,
    );
    return _SectionScope(
      body: PCardBody.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          PList(
            children: [
              PListItem(
                title: l.expTypeIncome,
                suffix: PListValue.amount(
                  _won(
                    income,
                    flags.of(MaskKind.income),
                    sign: flags.of(MaskKind.income) ? '' : '+',
                  ),
                  // 0 은 부호 없이 "0원" · fg-neutral — "+" 와 fg-brand 는 짝이다(DESIGN.desk.md 금액 색)
                  style: TextStyle(
                    color: amountColor(
                      c,
                      income: true,
                      amount: income,
                      masked: flags.of(MaskKind.income),
                    ),
                    fontWeight: FontWeight.w700,
                    fontFeatures: _tabular,
                  ),
                ),
              ),
              PListItem(
                title: l.expTypeExpense,
                suffix: PListValue.amount(
                  _won(expense.abs(), expenseMasked, sign: minusOf(expense)),
                  style: TextStyle(
                    color: c.fgNeutral,
                    fontWeight: FontWeight.w700,
                    fontFeatures: _tabular,
                  ),
                ),
              ),
            ],
          ),
          // 안내 한 줄 — R9, 금액만 700 · fg-neutral. 좋은지 나쁜지는 글이 말한다(% 색 없음).
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PSpacing.x6,
              0,
              PSpacing.x6,
              PSpacing.x6,
            ),
            // 문장은 둘 — 하루 평균 · 전월 대비. 값 자리만 굵게 나눠 그린다(조각을 이어 붙이면 영어 어순이 깨진다).
            // 금액은 낱말째 다음 줄로 가고, 한 줄보다 길 때만 쉼표 뒤에서 바뀐다(웹 `NoteAmount`)
            child: KeepAllFit(
              child: Text.rich(
                TextSpan(
                  style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
                  children: [
                    ...messageSpans(l.dashDailyAvg(messageMark(0)), [
                      // 단위는 금액에 붙인다(ko "1,548원" · en "₩1,548") — 글은 뒤 말만 든다
                      TextSpan(
                        text: keepAll(
                          krwSigned(dailyAvg, expenseMasked, unit: true),
                        ),
                        semanticsLabel: krwSigned(
                          dailyAvg,
                          expenseMasked,
                          unit: true,
                        ),
                        style: strong,
                      ),
                    ]),
                    if (prevExpense > 0) ...[
                      const TextSpan(text: ' '),
                      if (same)
                        TextSpan(
                          text: keepAll(l.dashVsPrevSame),
                          semanticsLabel: l.dashVsPrevSame,
                        )
                      else
                        ...messageSpans(
                          savingsPct > 0
                              ? l.dashVsPrevLess(messageMark(0))
                              : l.dashVsPrevMore(messageMark(0)),
                          [TextSpan(text: rate, style: strong)],
                        ),
                    ],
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

typedef _Seg = ({int? rowId, String name, int amount, String? hex});

/// 카테고리 — 도넛(폰은 가운데 글 없음) + 합계 줄 + 목록 범례.
class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.month,
    required this.rangeAsync,
    required this.categoriesAsync,
    required this.masked,
    required this.onRetry,
  });

  final DateTime month;
  final AsyncValue<RangeSummary> rangeAsync;
  final AsyncValue<List<ExpenseCategory>> categoriesAsync;
  final bool masked;
  final VoidCallback onRetry;

  static const double diameter = 120;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final head = _head(
      context,
      l.expCategory,
      onAll: () => context.go(MoneyTab.stats.location),
    );
    final summary = rangeAsync.value;
    if (summary == null) {
      if (rangeAsync.hasError) {
        return _TextSection(
          header: head,
          body: _Failure(
            title: l.dashFailCategory,
            retrying: rangeAsync.isLoading,
            onRetry: onRetry,
          ),
        );
      }
      // 첫 불러오기 — 도넛 지름 그대로 + 범례 줄 높이(44) 그대로
      return _TextSection(
        header: head,
        body: loadingRegion(
          Column(
            children: [
              const PSkeleton(
                width: diameter,
                height: diameter,
                radius: PSkeletonRadius.full,
              ),
              const SizedBox(height: PSpacing.x4),
              for (var i = 0; i < 4; i++)
                ConstrainedBox(
                  // 범례 줄처럼 최소 높이 — 큰 글자에서 글 자리가 커지면 줄도 따라 커진다
                  constraints: const BoxConstraints(
                    minHeight: kChartDonutRowHeight,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PSkeleton.text(PTypography.t4),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // 부모 카테고리로 롤업: 부모가 있으면 부모 ID/이름으로, 없으면 자기 자신.
    final rolled = <int, ({String name, int total})>{};
    for (final b in summary.categoryBreakdown) {
      if (b.expenseType != 'EXPENSE') continue;
      final id = b.parentCategoryRowId ?? b.categoryRowId;
      final name = b.parentCategoryName ?? (b.categoryName ?? '-');
      if (id == null) continue;
      final cur = rolled[id];
      rolled[id] = (
        name: cur?.name ?? name,
        total: (cur?.total ?? 0) + b.totalAmount,
      );
    }
    final cats = categoriesAsync.value;
    final segs = <_Seg>[
      for (final e in rolled.entries)
        (
          rowId: e.key,
          name: e.value.name,
          amount: e.value.total,
          hex: cats?.byRowId(e.key)?.color,
        ),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final total = segs.fold<int>(0, (s, e) => s + e.amount);
    if (segs.isEmpty) {
      return _TextSection(header: head, body: _EmptyLine(l.dashNoCategoryData));
    }

    // 색 — 저장된 색(이름표) 먼저, 나머지는 안 쓴 색. 10개를 넘으면 상위 9 + 회색 "기타".
    final colored = assignChartColors<_Seg>(
      segs,
      colorOf: (s) {
        final key = chartKeyOfHex(s.hex);
        return key == null ? null : PChartColor.values.asNameMap()[key];
      },
      groupOthers: (rest) => (
        rowId: null,
        name: l.dashCategoryOthers,
        amount: rest.fold<int>(0, (s, e) => s + e.amount),
        hex: null,
      ),
    );
    String pct(int v) => formatShareOf(v, total, underOne: l.percentUnderTenth);
    String money(int v) => masked ? kHideMask : formatWon(v);
    final totalText = masked ? kHideMask : formatWon(total);
    final label = l.dashCategoryChartLabel(
      month.month,
      totalText,
      monthOnly(month),
    );

    return _TextSection(
      header: head,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 차트 상자는 띠 폭 그대로 — 도넛은 상자 가운데에 지름으로 그려지고, 툴팁은 상자 안(가장자리 8)에 뜬다. 상자를 지름으로
          // 좁히면 툴팁이 최소 폭 128(chart.yaml tooltip)보다 좁아져 금액이 쉼표 뒤에서 쪼개졌다(QA 12-25 A3 — 통계 도넛과 같은 꼴)
          PDonutChart(
            label: label,
            diameter: diameter,
            slices: [
              for (var i = 0; i < colored.length; i++)
                PDonutSlice(
                  key: '${colored[i].item.rowId ?? 'others'}-$i',
                  label: colored[i].item.name,
                  amount: colored[i].item.amount.toDouble(),
                  color: colored[i].color,
                ),
            ],
            valueFormatter: masked ? (_) => kHideMask : null,
          ),
          const SizedBox(height: PSpacing.x4),
          // 합계 줄 — 폰은 값과 상관없이 늘 목록 위 한 줄(가운데 글 없음). 라벨 옆에 금액이 한 줄로 들지 않으면 금액을
          // 통째로 아래 줄 오른쪽 끝으로 내린다 — 쉼표 뒤 꺾기는 금액 하나가 줄보다 길 때만(Typography v114, 통계 합계 줄과 같은 부품)
          StatsNameAmount(
            name: l.dashThisMonthExpense,
            nameStyle: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
            amount: totalText,
          ),
          const SizedBox(height: PSpacing.x1),
          PChartDonutLegend(
            items: [
              for (var i = 0; i < colored.length; i++)
                PChartDonutLegendItem(
                  key: '${colored[i].item.rowId ?? 'others'}-$i',
                  label: colored[i].item.name,
                  color: colored[i].color,
                  percent: pct(colored[i].item.amount),
                  amount: money(colored[i].item.amount),
                ),
            ],
          ),
          PChartDataTable(
            caption: label,
            columns: [
              PChartDataColumn(l.expCategory),
              PChartDataColumn(l.dashTableShare),
              PChartDataColumn(l.dashTableAmount),
            ],
            rows: [
              for (final s in colored)
                [s.item.name, pct(s.item.amount), money(s.item.amount)],
            ],
          ),
        ],
      ),
    );
  }
}

/// 예산 — 줄마다 ds Progress(한도). 카테고리 타일 · 주의 구간 색 없음.
class _BudgetSection extends StatelessWidget {
  const _BudgetSection({
    required this.budgetsAsync,
    required this.rangeAsync,
    required this.categoriesAsync,
    required this.masked,
    required this.onRetry,
  });

  final AsyncValue<List<Budget>> budgetsAsync;
  final AsyncValue<RangeSummary> rangeAsync;
  final AsyncValue<List<ExpenseCategory>> categoriesAsync;
  final bool masked;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final head = _head(
      context,
      l.navBudget,
      // 셸 브랜치 라우트 — push 가 아닌 go 로 브랜치 전환 (가계부 nav 활성).
      onAll: () => context.go(MoneyTab.budget.location),
    );
    final budgets = budgetsAsync.value;
    final summary = rangeAsync.value;
    // 쓴 돈은 기간 합계에서 온다 — 기간 합계가 없으면 전부 0 으로 그리지 않고 실패로 알린다
    if (budgets == null || summary == null) {
      if (budgetsAsync.hasError || rangeAsync.hasError) {
        return _TextSection(
          header: head,
          body: _Failure(
            title: l.dashFailBudget,
            retrying: anyLoadRetrying([budgetsAsync, rangeAsync]),
            onRetry: onRetry,
          ),
        );
      }
      return _TextSection(
        header: head,
        body: loadingRegion(
          Column(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(height: PSpacing.x5),
                const _ProgressSkeleton(),
              ],
            ],
          ),
        ),
      );
    }
    if (budgets.isEmpty) {
      return _TextSection(header: head, body: _EmptyLine(l.dashNoBudget));
    }
    final categories = categoriesAsync.value ?? const <ExpenseCategory>[];
    final spentByCat = <int, int>{};
    for (final b in summary.categoryBreakdown) {
      if (b.expenseType != 'EXPENSE') continue;
      final cid = b.categoryRowId;
      if (cid != null) {
        spentByCat.update(
          cid,
          (v) => v + b.totalAmount,
          ifAbsent: () => b.totalAmount,
        );
      }
      final pid = b.parentCategoryRowId;
      if (pid != null) {
        spentByCat.update(
          pid,
          (v) => v + b.totalAmount,
          ifAbsent: () => b.totalAmount,
        );
      }
    }
    final totalEx = summary.totalExpense;
    String fmt(double v) => masked ? kHideMask : _won(v.round(), false);
    return _TextSection(
      header: head,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < budgets.length; i++) ...[
            if (i > 0) const SizedBox(height: PSpacing.x5),
            () {
              final b = budgets[i];
              final cat = b.categoryRowId == null
                  ? null
                  : categories.byRowId(b.categoryRowId!);
              final name = b.categoryRowId == null
                  ? l.dashBudgetTotal
                  : l.dashBudgetOf(
                      cat?.categoryName ?? b.categoryName ?? l.expCategory,
                    );
              final spent = b.categoryRowId == null
                  ? totalEx
                  : (spentByCat[b.categoryRowId!] ?? 0);
              return PProgress(
                label: name,
                value: spent.toDouble(),
                max: b.budgetAmount.toDouble(),
                formatValue: fmt,
              );
            }(),
          ],
        ],
      ),
    );
  }
}

class _ProgressSkeleton extends StatelessWidget {
  const _ProgressSkeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: PSpacing.x1_5,
    children: [
      PSkeleton.text(PTypography.t4, width: 140),
      const PSkeleton(
        height: PProgressBar.height,
        radius: PSkeletonRadius.full,
      ),
      PSkeleton.text(PTypography.t2, width: 180),
    ],
  );
}

// ─── 띠 ③ 일정 · 할 일 ────────────────────────────────────

/// 줄 Skeleton 의 종류(웹 `RowsSkeleton` 과 한 벌) — plain: 글 한 줄(이번 달 가계부 키-값) · dot: 앞 원 + 제목 + 값(일정 · 할 일) ·
/// tx: 앞 타일 40(모서리 12) + 제목 · 설명 두 줄 + 금액(오늘 쓴 돈).
enum _SkeletonKind { plain, dot, tx }

/// 실제 줄과 같은 높이의 줄 Skeleton — List 한 줄 46 · 두 줄 66.
class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow(this.kind);

  final _SkeletonKind kind;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: PSpacing.x6,
      vertical: PSpacing.x3,
    ),
    child: Row(
      spacing: PSpacing.x3,
      children: [
        if (kind == _SkeletonKind.dot)
          const PSkeleton(
            width: PSpacing.x5,
            height: PSpacing.x5,
            radius: PSkeletonRadius.full,
          ),
        if (kind == _SkeletonKind.tx)
          const PSkeleton(
            width: PSpacing.x10,
            height: PSpacing.x10,
            radius: PSkeletonRadius.r12,
          ),
        Expanded(
          child: kind == _SkeletonKind.tx
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: PSpacing.x0_5,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.75,
                      child: PSkeleton.text(PTypography.t5),
                    ),
                    FractionallySizedBox(
                      widthFactor: 0.5,
                      child: PSkeleton.text(PTypography.t3),
                    ),
                  ],
                )
              : FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: kind == _SkeletonKind.plain ? 0.75 : 1,
                  child: PSkeleton.text(PTypography.t5),
                ),
        ),
        if (kind != _SkeletonKind.plain)
          PSkeleton.text(PTypography.t5, width: PSpacing.x10),
      ],
    ),
  );
}

/// 첫 불러오기 — 구역 틀(제목 + 전체 보기) + 줄 Skeleton 둘.
class _SchedulePlaceholder extends StatelessWidget {
  const _SchedulePlaceholder({required this.title, required this.onAll});

  final String title;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) => _ListSection(
    // 틀은 먼저 — 머리와 "전체 보기" 는 실제와 같다
    header: _head(context, title, onAll: onAll),
    children: [
      loadingRegion(
        const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SkeletonRow(_SkeletonKind.dot),
            _SkeletonRow(_SkeletonKind.dot),
          ],
        ),
      ),
    ],
  );
}

/// 제목이 두 줄을 넘는 줄이 하나라도 있으면 그 목록은 위 맞춤(list.md — 한 목록 안 맞춤을 섞지 않는다).
PListAlign _alignFor(
  BuildContext context,
  double width, {
  required List<String> titles,
  required List<String> suffixes,
  required double prefixWidth,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  double measure(String text, {double? maxWidth}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: PTypography.t5),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    final w = tp.width;
    tp.dispose();
    return w;
  }

  final suffixW = suffixes.isEmpty
      ? 0.0
      : suffixes.map(measure).reduce(math.max);
  final avail =
      width -
      2 * PSpacing.x6 -
      prefixWidth -
      PSpacing.x3 -
      suffixW -
      PSpacing.x2_5;
  for (final t in titles) {
    final tp = TextPainter(
      text: TextSpan(text: keepAll(t), style: PTypography.t5),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: math.max(avail, 1));
    final lines = tp.computeLineMetrics().length;
    tp.dispose();
    if (lines > 2) return PListAlign.top;
  }
  return PListAlign.center;
}

String _dayLabel(AppLocalizations l, int daysUntil) => daysUntil == 0
    ? l.dashTodayLabel
    : (daysUntil == 1 ? l.dashTomorrowLabel : l.dashDaysLeft(daysUntil));

/// 다가오는 일정 — ds 누르는 줄. 제목은 줄을 바꾸고, 뒤는 값 글자("오늘" · "내일" · "D-n").
class _UpcomingSection extends StatelessWidget {
  const _UpcomingSection({required this.events});

  final List<UpcomingEvent> events;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    return _ListSection(
      header: _head(
        context,
        l.dashUpcoming,
        onAll: () => context.go('/calendar'),
      ),
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final align = _alignFor(
              context,
              box.maxWidth,
              titles: [for (final e in events) e.title],
              suffixes: [for (final e in events) _dayLabel(l, e.daysUntil)],
              prefixWidth: PSpacing.x2 + 2 * PSpacing.x1,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final e in events)
                  PListButtonItem(
                    title: e.title,
                    align: align,
                    onTap: () => context.go('/calendar'),
                    prefix: _prefixLine(
                      context,
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PSpacing.x1,
                        ),
                        child: Container(
                          width: PSpacing.x2,
                          height: PSpacing.x2,
                          decoration: BoxDecoration(
                            color: resolveChartColor(
                              context,
                              e.color,
                              fallback: c.fgBrand,
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    suffix: Text(
                      _dayLabel(l, e.daysUntil),
                      style: TextStyle(
                        color: e.daysUntil <= 3 ? c.fgWarning : null,
                        fontFeatures: _tabular,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 최근 할 일 — ds 누르는 줄. 앞 원은 표시용(누르면 줄 전체가 할 일로 간다 — 체크가 아니다).
class _TodosSection extends StatelessWidget {
  const _TodosSection({required this.todos, required this.overdue});

  final List<RecentTodo> todos;
  final int overdue;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final now = dashboardNow();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    bool isDone(RecentTodo t) => t.status == 'COMPLETED';
    bool isOver(RecentTodo t) =>
        !isDone(t) &&
        t.dueDate != null &&
        t.dueDate!.substring(0, 10).compareTo(todayStr) < 0;
    return _ListSection(
      header: _head(
        context,
        l.dashRecentTodos,
        onAll: () => context.go('/todos'),
        suffix: overdue > 0
            // 보이는 글 "연체 30", 읽는 글 "연체 30건"(I-06 home 21 — 웹 OverdueBadge 와 같다)
            ? Semantics(
                label: l.dashOverdueRead(overdue),
                excludeSemantics: true,
                child: PBadge(
                  label: l.dashOverdue(overdue),
                  tone: PBadgeTone.critical,
                ),
              )
            : null,
      ),
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final align = _alignFor(
              context,
              box.maxWidth,
              titles: [for (final t in todos) t.title],
              suffixes: [
                for (final t in todos)
                  if (t.dueDate != null) t.dueDate!.substring(5, 10),
              ],
              prefixWidth: PSpacing.x6,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in todos)
                  PListButtonItem(
                    title: t.title,
                    titleStrike: isDone(t),
                    align: align,
                    onTap: () => context.go('/todos'),
                    prefix: ExcludeSemantics(
                      // 할 일 화면(I-10)과 같은 square neutral Checkbox 칸 — 표시용(줄 전체가 할 일로 간다).
                      // 제목 한 줄 안 가운데 맞춤은 _prefixLine 이 맡는다
                      child: _prefixLine(
                        context,
                        // 칸 24 가 제목 한 줄(t5 22)보다 커서 _prefixLine 이 눌러 버리지 않게 높이를 24 로 고정해 넘쳐 그린다
                        SizedBox(
                          width: PSpacing.x6,
                          child: OverflowBox(
                            alignment: AlignmentDirectional.centerStart,
                            minWidth: PSpacing.x6,
                            maxWidth: PSpacing.x6,
                            minHeight: PSpacing.x6,
                            maxHeight: PSpacing.x6,
                            child: Stack(
                              children: [
                                PCheckmark(
                                  checked: isDone(t),
                                  size: PCheckboxSize.large,
                                ),
                                if (isOver(t))
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          PRounded.r1,
                                        ),
                                        border: Border.all(
                                          color: c.strokeCriticalSolid,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    suffix: t.dueDate == null
                        ? null
                        : Text(
                            t.dueDate!.substring(5, 10),
                            style: TextStyle(
                              color: isOver(t) ? c.fgCritical : null,
                              fontFeatures: _tabular,
                            ),
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ─── 띠 ④ 오늘 쓴 돈 ──────────────────────────────────────

class _TodaySection extends StatelessWidget {
  const _TodaySection({
    required this.expensesAsync,
    required this.categoriesAsync,
    required this.flags,
    required this.onRetry,
  });

  final AsyncValue<List<Expense>> expensesAsync;
  final AsyncValue<List<ExpenseCategory>> categoriesAsync;

  /// 홈 카드('home.todaySpend') + 거래 종류 카드 — 웹 TodayTotal · TodayRows(MaskAmount card + kind)와 같은 판정.
  final MaskFlags flags;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final list = expensesAsync.value;
    void onAll() => context.go('/expense');
    if (list == null) {
      if (expensesAsync.hasError) {
        return _TextSection(
          header: _head(context, l.dashTodaySpend, onAll: onAll),
          body: _Failure(
            title: l.dashFailToday,
            retrying: expensesAsync.isLoading,
            onRetry: onRetry,
          ),
        );
      }
      return _ListSection(
        header: _head(context, l.dashTodaySpend, onAll: onAll),
        children: [
          loadingRegion(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SkeletonRow(_SkeletonKind.tx),
                _SkeletonRow(_SkeletonKind.tx),
              ],
            ),
          ),
        ],
      );
    }
    final categories = categoriesAsync.value ?? const <ExpenseCategory>[];

    final today = dashboardNow();
    final todayStr =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    // 오늘 거래만
    final todayTx = [...list]
      ..removeWhere(
        (e) =>
            e.expenseDate == null ||
            e.expenseDate!.substring(0, 10) != todayStr,
      )
      ..sort((a, b) => (b.expenseDate ?? '').compareTo(a.expenseDate ?? ''));
    // 합계는 집계 규칙 하나(`expenseSum`)로 — 환불한 거래·카드 이월·아직 안 온 거래는
    // 행으로는 보이되(환불은 취소선) 오늘 쓴 돈에는 안 든다(23차 12).
    final todayTotal = expenseSum(todayTx);

    final head = _head(
      context,
      l.dashTodaySpend,
      onAll: onAll,
      suffix: todayTotal > 0
          // 합계는 지출만 더한 값이라 "지출 거래" 종류 카드도 본다 — 줄이 가려지는데 합계가 보이면 같은 값이 드러난다
          // (설정 안내 "지출을 가리면 합계 · 잔액도 함께", 웹 #830)
          ? _amount(
              _won(todayTotal, flags.of(MaskKind.expense), sign: '−'),
              c.fgNeutral,
            )
          : null,
    );
    if (todayTx.isEmpty) {
      return _SectionScope(
        body: PCardBody.list,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            _EmptyLine(l.dashNoTodaySpend),
            const SizedBox(height: PSpacing.x3),
          ],
        ),
      );
    }
    return _ListSection(
      header: head,
      children: [
        for (final e in todayTx)
          // 가계부·검색·거래상세와 **같은 행 위젯**이다(앱에 행 위젯은 이것 하나).
          ExpenseRow(
            expense: e,
            category: _findCategory(categories, e.categoryRowId),
            // 줄마다 자기 종류로 가린다 — 가계부 · 검색 줄과 같다(웹 ExpenseRow maskCard="home.todaySpend")
            flags: flags,
            onTap: () {
              final dateStr = e.expenseDate?.substring(0, 7);
              if (dateStr != null && dateStr.length == 7) {
                context.go('/expense?month=$dateStr&txId=${e.rowId}');
              } else {
                context.go('/expense?txId=${e.rowId}');
              }
            },
          ),
      ],
    );
  }

  ExpenseCategory? _findCategory(List<ExpenseCategory> categories, int? rowId) {
    if (rowId == null) return null;
    for (final c in categories) {
      if (c.rowId == rowId) return c;
    }
    return null;
  }
}
