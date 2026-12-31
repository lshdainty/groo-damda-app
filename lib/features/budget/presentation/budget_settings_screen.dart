import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/core/format/amount_color.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/hide_amounts_cards.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_edit_dialog.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_parts.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/month_picker/p_month_picker.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/card/p_card.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/progress/p_progress.dart';
import 'package:groo_damda_app/shared/ds/pull_to_refresh/p_pull_to_refresh.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_band.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

/// 예산 설정 화면 — 웹 `BudgetManager.tsx`(설정 > 예산 설정) 미러.
///
/// 예산 개요(`BudgetScreen`)의 설정 버튼·"예산 설정하러 가기"·설정 메뉴 '예산 설정'
/// 에서 push 진입한다. 월 선택 + 지난달 복사, 월 총 예산 카드(수정), 카테고리별
/// 예산 리스트(추가·수정·삭제)를 한 페이지에서 제공한다.
class BudgetSettingsScreen extends ConsumerStatefulWidget {
  const BudgetSettingsScreen({super.key});

  @override
  ConsumerState<BudgetSettingsScreen> createState() =>
      _BudgetSettingsScreenState();
}

class _BudgetSettingsScreenState extends ConsumerState<BudgetSettingsScreen> {
  late DateTime _month = monthStart(ref.read(clockProvider)());

  @override
  void initState() {
    super.initState();
    // 진입 시 갱신 — budgetCompliance 는 keepAlive 라 다른 클라이언트 변경 반영 위해 무효화.
    Future.microtask(() {
      if (mounted) ref.invalidate(budgetComplianceProvider(6));
    });
  }

  BudgetMonthKey get _key => (year: _month.year, month: _month.month);

  String get _monthStartStr => _ymd(_month.year, _month.month, 1);
  String get _monthEndStr => _ymd(
    _month.year,
    _month.month,
    DateTime(_month.year, _month.month + 1, 0).day,
  );

  /// 지난달 예산 복사 — 웹 BudgetManager `copyFromLastMonth` 정합.
  ///
  /// 이미 로드된 [prevBudgets] 를 쓴다(재조회 없음). 이번 달에 같은 key(전체 상한 | 카테고리)의 예산이
  /// 있어 **덮어써서 잃는** 경우만 ds 확인창으로 묻는다 — 잃는 확정이라 criticalSolid, 글은 "복사"
  /// (alert-dialog.md:99). 덮어쓸 것이 없으면 묻지 않고 바로 복사하고, 끝나면 스낵바의 "되돌리기"가
  /// 방금 만든 예산만 지운다(원래 비어 있던 자리라 되돌릴 수 있다 — snackbar.md).
  ///
  /// 항목마다 따로 성공 · 실패를 센다. 일부만 실패하면 이미 만든 것은 남기고 critical 스낵바
  /// "가져오지 못한 예산이 N개 있어요" + "다시 시도"가 뜨며, 다시 시도는 실패한 항목 가운데 그 뒤 바뀌지 않은 것만 다시 한다
  /// (이미 고른 복사의 나머지이므로 확인창을 다시 띄우지 않는다). 스낵바는 한 번에 하나 —
  /// 실패 알림이 먼저, 다시 시도가 다 끝난 뒤에 "가져왔어요 + 되돌리기"(덮어쓴 복사에는 되돌리기가 없다).
  ///
  /// 시작할 때 달 · 저장소 · 문구 · 스낵바를 [_BudgetCopyJob] 에 고정한다 — 그 뒤 달을 옮기거나 화면을 나가도
  /// 같은 달에 끝까지 쓰고, 띠(앱 뿌리 호스트)의 "되돌리기" · "다시 시도"도 화면 없이 돈다.
  Future<void> _confirmCopyFromPreviousMonth(
    List<Budget> prevBudgets,
    List<Budget> curBudgets,
  ) async {
    if (prevBudgets.isEmpty) return; // 버튼이 비활성이라 도달 불가 — 방어.
    // 이번 달 목록을 아직 못 읽었으면(로딩 · 실패) 겹침을 모른다 — 덮어쓰고 되돌리기가 원래 예산을 지울 수 있다.
    if (!ref.read(monthBudgetsProvider(_key)).hasValue) return;
    final l = AppLocalizations.of(context);
    final job = _BudgetCopyJob(
      container: ProviderScope.containerOf(context),
      l: l,
      snack: PSnackbar.of(context),
      key: _key,
      current: curBudgets,
    );
    final overwrite = prevBudgets
        .where((p) => job.existingByKey.containsKey(_budgetKey(p)))
        .length;
    if (overwrite == 0) {
      final failed = await job.copyItems(prevBudgets);
      job.afterCopy(failed, undoable: true);
      return;
    }
    var failed = <Budget>[];
    await PAlertDialog.show(
      context,
      title: l.budgetCopyLastMonth,
      description: l.budgetCopyOverwriteMessage(overwrite),
      cancelLabel: l.actionCancel,
      actionLabel: l.calCopy,
      destructive: true,
      // 항목별 실패는 던지지 않고 모아 둔다 — 창은 닫고, 알림은 닫힌 뒤 스낵바가 맡는다.
      onAction: () async {
        failed = await job.copyItems(prevBudgets);
      },
    );
    job.afterCopy(failed, undoable: false);
  }

  void _editOverall(Budget? overallBudget) {
    if (overallBudget != null) {
      showBudgetEditDialog(
        context,
        year: _key.year,
        month: _key.month,
        edit: overallBudget,
      );
    } else {
      showBudgetEditDialog(
        context,
        year: _key.year,
        month: _key.month,
        overallNew: true,
      );
    }
  }

  void _addCategory(List<Budget> budgets) {
    showBudgetEditDialog(
      context,
      year: _key.year,
      month: _key.month,
      usedCategoryIds: budgets
          .map((b) => b.categoryRowId)
          .whereType<int>()
          .toSet(),
    );
  }

  /// 스와이프 삭제 — 확인창 · 실패 띠는 [confirmDeleteBudget] (수정 시트 바닥 [삭제] 와 같은 길).
  Future<void> _confirmDeleteCategory(Budget budget, String name) {
    final l = AppLocalizations.of(context);
    return confirmDeleteBudget(
      context,
      key: _key,
      budget: budget,
      title: l.budgetDeleteTitle(name),
      description: l.budgetDeleteConfirm,
    );
  }

  void _editCategory(Budget budget, List<Budget> budgets) {
    showBudgetEditDialog(
      context,
      year: _key.year,
      month: _key.month,
      edit: budget,
      usedCategoryIds: budgets
          .map((b) => b.categoryRowId)
          .whereType<int>()
          .toSet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final budgetsAsync = ref.watch(monthBudgetsProvider(_key));
    final summaryAsync = ref.watch(
      rangeSummaryProvider((startDate: _monthStartStr, endDate: _monthEndStr)),
    );
    final categoriesAsync = ref.watch(categoriesProvider);
    // 지난달 복사 버튼 사전 비활성 — 전월 예산이 없거나 로딩 중이면 끈다 (웹 정합).
    final prevMonth = DateTime(_month.year, _month.month - 1, 1);
    final prevKey = (year: prevMonth.year, month: prevMonth.month);
    final prevBudgetsAsync = ref.watch(monthBudgetsProvider(prevKey));
    final prevBudgets = prevBudgetsAsync.value ?? const <Budget>[];
    final curBudgets = budgetsAsync.value ?? const <Budget>[];
    // 겹침 판정은 이번 달 목록으로 한다 — 아직 못 읽었거나(로딩) 실패했거나 새로 읽는 중이면 켜지 않는다.
    // (값 없이 누르면 겹침 0 으로 보고 확인창 없이 덮어쓰고, 되돌리기가 원래 예산을 지운다.)
    final copyEnabled =
        prevBudgets.isNotEmpty &&
        budgetsAsync.hasValue &&
        !budgetsAsync.hasError &&
        !budgetsAsync.isLoading;
    final budgets = budgetsAsync.value;
    final summary = summaryAsync.value;
    // 한도 · 쓴 돈은 지출 금액이라 "지출 거래" 를 가려도 가린다(예산 화면과 같은 규칙)
    final masked = ref
        .watch(maskFlagsProvider('budget.manage'))
        .of(MaskKind.expense);

    void retry() {
      if (budgetsAsync.hasError) ref.invalidate(monthBudgetsProvider(_key));
      if (summaryAsync.hasError) {
        ref.invalidate(
          rangeSummaryProvider((
            startDate: _monthStartStr,
            endDate: _monthEndStr,
          )),
        );
      }
    }

    final failed =
        (budgetsAsync.hasError && budgets == null) ||
        (summaryAsync.hasError && summary == null);

    final children = <Widget>[
      // 달 줄 + 지난달 복사 — 흰 면 맨 위 4 + 한 줄(웹 BudgetManager 모바일 헤더 정합)
      BudgetMonthRow(
        month: _month,
        onPick: () async {
          final picked = await showPMonthPicker(context, initial: _month);
          if (picked != null) setState(() => _month = picked);
        },
        trailing: PButton(
          label: l.budgetCopyLastMonthBtn,
          prefixIcon: LucideIcons.copy,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.small,
          onPressed: copyEnabled
              ? () => _confirmCopyFromPreviousMonth(prevBudgets, curBudgets)
              : null,
        ),
      ),
    ];

    if (failed) {
      // 실패 한 벌은 아래 build 가 달 줄 아래 남은 본문의 세로 가운데에 둔다
    } else if (budgets == null || summary == null) {
      children.addAll([
        loadingRegionWithText(const _TotalSkeleton()),
        loadingRegion(const _ListSkeleton()),
      ]);
    } else {
      final categories = categoriesAsync.value ?? const <ExpenseCategory>[];
      final spentByCategory = _spentByCategoryFromSummary(summary);

      Budget? overallBudget;
      final categoryBudgets = <Budget>[];
      for (final b in budgets) {
        if (b.categoryRowId == null) {
          overallBudget = b;
        } else {
          categoryBudgets.add(b);
        }
      }
      final monthlyLimit = overallBudget?.budgetAmount ?? 0;
      final categoryLimitSum = categoryBudgets.fold<int>(
        0,
        (s, b) => s + b.budgetAmount,
      );
      // 할당 가능 = 월 총 예산 − 카테고리 한도 합 (음수면 초과 할당).
      final remaining = monthlyLimit - categoryLimitSum;

      // 예산 추가 가능 카테고리 = EXPENSE 최상위(부모)만 — 전부 보유 시 비활성화.
      final usedIds = categoryBudgets
          .map((b) => b.categoryRowId)
          .whereType<int>()
          .toSet();
      final selectable = categories
          .where((c) => c.expenseType == 'EXPENSE' && c.parentRowId == null)
          .toList();
      final allBudgeted =
          selectable.isNotEmpty &&
          selectable.every((c) => usedIds.contains(c.rowId));
      // 웹 정합: 카테고리 로딩 중에도 추가 비활성(빈 칩 다이얼로그 방지).
      final addDisabled = allBudgeted || categoriesAsync.isLoading;

      children.add(
        _TotalSection(
          month: _month.month,
          overallBudget: overallBudget,
          monthlyLimit: monthlyLimit,
          totalSpent: summary.totalExpense,
          categoryLimitSum: categoryLimitSum,
          remaining: remaining,
          masked: masked,
          onEdit: () => _editOverall(overallBudget),
        ),
      );
      // 목록 제목 위: 앞 구역 아래 24 + 8 + 제목 위 8 = 보이는 40
      children.add(const SizedBox(height: PSpacing.x2));
      children.add(
        PListHeader(
          title: l.budgetByCategoryCount(categoryBudgets.length),
          variant: PListHeaderVariant.boldSolid,
          action: PTextButton(
            label: l.budgetAdd,
            onPressed: addDisabled ? null : () => _addCategory(budgets),
          ),
        ),
      );
      children.add(
        categoryBudgets.isEmpty
            ? BudgetEmptyLine(l.budgetNoCategorySet)
            : PList(
                children: [
                  for (final b in categoryBudgets)
                    // 밀면 수정·삭제가 바로 나온다. 탭은 그대로 수정으로 — 스와이프는
                    // 지름길이지 유일한 경로가 아니다(spec swipe-actions.md · WCAG 2.1.1).
                    PSwipeActions(
                      key: ValueKey('budget-${b.rowId}'),
                      rowLabel: budgetRowName(
                        l,
                        categories.byRowId(b.categoryRowId!),
                        b,
                      ),
                      actions: [
                        PSwipeAction(
                          label: l.actionEdit,
                          icon: LucideIcons.pencil,
                          kind: PSwipeActionKind.primary,
                          onSelect: () => _editCategory(b, budgets),
                        ),
                        PSwipeAction(
                          label: l.actionDelete,
                          icon: LucideIcons.trash2,
                          kind: PSwipeActionKind.destructive,
                          // 확인은 ds 확인창이 받는다 — 트레이를 먼저 닫은 뒤 화면 context 로 띄운다.
                          onSelect: () => _confirmDeleteCategory(
                            b,
                            budgetRowName(
                              l,
                              categories.byRowId(b.categoryRowId!),
                              b,
                            ),
                          ),
                        ),
                      ],
                      child: BudgetCategoryRow(
                        budget: b,
                        category: categories.byRowId(b.categoryRowId!),
                        spent: spentByCategory[b.categoryRowId] ?? 0,
                        masked: masked,
                        onTap: () => _editCategory(b, budgets),
                        overText: l.budgetOverLimit,
                      ),
                    ),
                ],
              ),
      );
      children.add(const SizedBox(height: PSpacing.x3));
    }

    return Scaffold(
      backgroundColor: c.bgLayerBasement,
      // 머리 = ds 상단 바(← + 제목) — 높이 56, 스크롤해도 선이 없다(I-16 14)
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
        child: PTopNavigation(
          title: l.budgetSetup,
          leading: PTopNavigationIconButton.back(
            label: l.actionBack,
            onPressed: () => context.pop(),
          ),
        ),
      ),
      // 흰 면 하나 — 카드 · 줄 사이 선 없음. 구역과 줄이 제 좌우 24 를 갖는다(I-08 18)
      body: PSwipeActionsProvider(
        child: PScreenBandBody(
          child: PPullToRefresh(
            onRefresh: () async {
              // 지난달 예산도 — [지난달 복사] 를 켤지 이 값으로 정한다
              await Future.wait<Object?>([
                ref.refresh(categoriesProvider.future),
                ref.refresh(monthBudgetsProvider(_key).future),
                ref.refresh(monthBudgetsProvider(prevKey).future),
                ref.refresh(
                  rangeSummaryProvider((
                    startDate: _monthStartStr,
                    endDate: _monthEndStr,
                  )).future,
                ),
              ]);
            },
            child: failed
                // 실패 한 벌만 남는다(달 줄 아래) — 남은 본문의 세로 가운데(메모 화면 실패와 같다, result-section.md
                // "놓인 자리의 가운데"). 달 줄은 다른 달을 받는 길이라 남긴다
                ? CustomScrollView(
                    key: const ValueKey('budget-settings-failed-body'),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: PSpacing.globalGutter,
                            ),
                            child: BudgetFailure(
                              title: l.budgetManagerLoadFailed,
                              retrying: anyLoadRetrying([
                                budgetsAsync,
                                summaryAsync,
                              ]),
                              onRetry: retry,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView(padding: EdgeInsets.zero, children: children),
          ),
        ),
      ),
    );
  }
}

String _budgetKey(Budget b) => '${b.categoryRowId ?? 'overall'}';

/// 지난달 복사 한 번의 작업 — 시작할 때의 달 · 이번 달 목록 · 저장소 접근 · 문구 · 스낵바를 고정해 들고 있다.
///
/// 화면(State)을 안 쓴다: 달을 옮겨도 [key] 는 그대로고, 화면을 나가도(스낵바 호스트는 앱 뿌리라 띠는 남는다)
/// "다시 시도" · "되돌리기"가 살아 있는 [container] 로 돈다.
class _BudgetCopyJob {
  _BudgetCopyJob({
    required this.container,
    required this.l,
    required this.snack,
    required this.key,
    required List<Budget> current,
  }) : existingByKey = {for (final b in current) _budgetKey(b): b},
       _preexistingIds = {for (final b in current) b.rowId};

  final ProviderContainer container;
  final AppLocalizations l;
  final PSnackbarApi snack;
  final BudgetMonthKey key;

  /// 복사 직전 이번 달 목록(key → 예산). 같은 key 는 덮어쓴다(update).
  final Map<String, Budget> existingByKey;
  final Set<int> _preexistingIds;

  /// 이번 복사가 **새로 만든** 예산(id → 넣은 금액) — 되돌리기 대상. 서버 create 는 upsert 라 이미 있던 행의 id 를 돌려줄 수
  /// 있다(스냅샷이 낡았을 때) — 복사 직전 목록에 있던 id 는 넣지 않는다(되돌리기가 원래 예산을 지우지 않게).
  final Map<int, int> created = {};

  /// 지난달 값이 하나라도 들어갔나 — [다시 시도] 가 모두 건너뛰어 가져온 것이 없으면 "가져왔어요" 라고 하지 않는다.
  bool _copiedAny = false;

  /// 이미 지난달 값인 예산을 만났나 — 응답만 못 받은 복사인지 직접 넣은 것인지 가릴 수 없어 지우지 못한다. 일부만 되돌리지
  /// 않게 "되돌리기" 를 달지 않는다.
  bool _foundSame = false;

  /// [items] 를 하나씩 복사한다 — 이번 달에 같은 key 가 있으면 **덮어쓰기**(update), 없으면 생성(create).
  /// 실패한 항목을 돌려준다(던지지 않는다). 실패는 [afterCopy] 의 스낵바가 알리므로 요청은 silent 표식을 싣는다.
  Future<List<Budget>> copyItems(List<Budget> items) async {
    final failed = <Budget>[];
    try {
      final repo = await container.read(budgetRepositoryProvider.future);
      for (final p in items) {
        try {
          final existing = existingByKey[_budgetKey(p)];
          if (existing != null) {
            await repo.update(
              id: existing.rowId,
              budgetAmount: p.budgetAmount,
              silent: true,
            );
          } else {
            final id = await repo.create(
              categoryRowId: p.categoryRowId,
              budgetAmount: p.budgetAmount,
              budgetYear: key.year,
              budgetMonth: key.month,
              silent: true,
            );
            if (id != null && !_preexistingIds.contains(id)) {
              created[id] = p.budgetAmount;
            }
          }
          _copiedAny = true;
        } catch (_) {
          failed.add(p);
        }
      }
    } catch (_) {
      return [...items]; // 저장소를 못 얻었다 — 전부 실패.
    } finally {
      // 일부만 됐어도 화면은 서버 값을 다시 읽는다.
      _refresh();
    }
    return failed;
  }

  /// [다시 시도] — 그 달 예산을 새로 읽어, 복사를 누를 때 본 것([existingByKey])과 같은 것만 다시 복사한다. 그 뒤 직접
  /// 넣었거나 바꿨거나 지운 것은 건너뛴다(create 는 upsert 라 그대로 보내면 넣은 금액을 덮는다). 못 읽으면 아무것도 쓰지 않는다.
  Future<List<Budget>> _retryItems(List<Budget> items) async {
    final Map<String, Budget> now;
    try {
      final repo = await container.read(budgetRepositoryProvider.future);
      await repo.writesSettled();
      final list = await repo.list(year: key.year, month: key.month);
      now = {for (final b in list) _budgetKey(b): b};
    } catch (_) {
      return items;
    }
    final untouched = <Budget>[];
    for (final p in items) {
      final seen = existingByKey[_budgetKey(p)];
      final cur = now[_budgetKey(p)];
      if (cur?.rowId == seen?.rowId &&
          cur?.budgetAmount == seen?.budgetAmount) {
        untouched.add(p);
      } else if (cur?.budgetAmount == p.budgetAmount) {
        _copiedAny = _foundSame = true;
      }
    }
    return copyItems(untouched);
  }

  void _refresh() {
    container.invalidate(monthBudgetsProvider(key));
    container.invalidate(budgetComplianceProvider);
  }

  /// 복사 뒤 알림 — 실패가 남았으면 그것만(다시 시도), 없으면 [undoable] 일 때 "가져왔어요 + 되돌리기".
  /// 덮어쓴 복사(!undoable)는 첫 시도가 다 됐으면 닫힌 확인창이 곧 결과라 말이 없지만, "다시 시도"([retried])로 끝났으면
  /// 실패 띠가 떠 있었으므로 되돌리기 없는 "가져왔어요"로 끝을 알린다(웹 BudgetManager 와 같은 글).
  void afterCopy(
    List<Budget> failed, {
    required bool undoable,
    bool retried = false,
  }) {
    if (failed.isNotEmpty) {
      snack.show(
        message: l.budgetCopyPartialFailed(failed.length),
        tone: PSnackbarTone.critical,
        action: PSnackbarAction(
          label: l.actionRetry,
          onPressed: () async {
            final still = await _retryItems(failed);
            afterCopy(still, undoable: undoable, retried: true);
          },
        ),
      );
      return;
    }
    if (!_copiedAny) return;
    if (!undoable || created.isEmpty || _foundSame) {
      if (retried) {
        snack.show(message: l.budgetCopiedDone, tone: PSnackbarTone.neutral);
      }
      return;
    }
    snack.show(
      message: l.budgetCopiedDone,
      // 되돌리기가 달린 결과 알림은 기본 톤(아이콘 없음) — 체크는 성공을 눈에 띄게 알릴 때만(snackbar.md:41 · :151-158)
      tone: PSnackbarTone.neutral,
      action: PSnackbarAction(
        label: l.budgetCopyUndo,
        onPressed: () => undo({...created}),
      ),
    );
  }

  /// 되돌리기 — 방금 만든 이번 달 예산([targets] id → 넣은 금액)을 지운다(덮어쓴 것 · 원래 있던 것은 대상이 아니다).
  /// 누를 때 그 달 예산을 새로 읽어 복사가 넣은 금액 그대로인 것만 지운다 — 그 뒤 금액을 바꾼 것은 사용자가 넣은 값이라 남긴다.
  /// 못 읽으면 하나도 지우지 않는다. 일괄 삭제 API 는 없어 하나씩 부르고, 하나가 실패해도 나머지는 계속 지운다. 이미 없는
  /// 것(404 — 그 사이 밀어 지웠다)은 지운 것으로 친다. 지우지 못한 것이 남으면 critical 스낵바 + "다시 시도"(남은 것만, 같은 규칙).
  Future<void> undo(Map<int, int> targets) async {
    final remaining = <int, int>{};
    try {
      final repo = await container.read(budgetRepositoryProvider.future);
      await repo.writesSettled();
      final now = {
        for (final b in await repo.list(year: key.year, month: key.month))
          b.rowId: b.budgetAmount,
      };
      for (final MapEntry(key: id, value: amount) in targets.entries) {
        if (now[id] != amount) continue;
        try {
          await repo.delete(id, silent: true);
        } on ApiException catch (e) {
          if (e.statusCode != 404) remaining[id] = amount;
        } catch (_) {
          remaining[id] = amount;
        }
      }
    } catch (_) {
      remaining
        ..clear()
        ..addAll(targets); // 저장소나 지금 목록을 못 얻었다 — 전부 못 지웠다.
    }
    _refresh();
    if (remaining.isNotEmpty) {
      snack.show(
        message: l.budgetCopyUndoPartial(remaining.length),
        tone: PSnackbarTone.critical,
        action: PSnackbarAction(
          label: l.actionRetry,
          onPressed: () => undo(remaining),
        ),
      );
    }
  }
}

Map<int, int> _spentByCategoryFromSummary(RangeSummary? summary) {
  final map = <int, int>{};
  if (summary == null) return map;
  for (final c in summary.categoryBreakdown) {
    final cid = c.categoryRowId;
    if (cid != null) {
      map.update(cid, (v) => v + c.totalAmount, ifAbsent: () => c.totalAmount);
    }
    final pid = c.parentCategoryRowId;
    if (pid != null) {
      map.update(pid, (v) => v + c.totalAmount, ifAbsent: () => c.totalAmount);
    }
  }
  return map;
}

String _ymd(int y, int m, int d) =>
    '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

class _Gap extends StatelessWidget {
  const _Gap(this.height);

  final double height;

  @override
  Widget build(BuildContext context) =>
      BudgetFull(child: SizedBox(height: height));
}

/// 월 총 예산 구역 — 눈썹 + 글 버튼, 큰 숫자, 막대(넘치면 fg-critical), 키-값 줄 셋, 초과 할당 안내.
class _TotalSection extends StatelessWidget {
  const _TotalSection({
    required this.month,
    required this.overallBudget,
    required this.monthlyLimit,
    required this.totalSpent,
    required this.categoryLimitSum,
    required this.remaining,
    required this.masked,
    required this.onEdit,
  });
  final int month;
  final Budget? overallBudget;
  final int monthlyLimit;
  final int totalSpent;
  final int categoryLimitSum;
  final int remaining;
  final bool masked;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    String won(int n, {String sign = ''}) => budgetWon(n, masked, sign: sign);
    final has = overallBudget != null;
    return BudgetSection(
      topPadding: 9 /* 12 − 3: 줄이 24 로 커진 몫 */,
      children: [
        // 첫 줄: 눈썹 + 오른쪽 글 버튼(수정 · 설정). 글 버튼(36)이 줄을 늘리지 않게 버튼은 위아래로 6 씩 내민다(웹 -my). 줄 높이는
        // 최소 24 — 부모 밖으로는 누르는 영역을 못 넓히므로 AA 24 를 줄이 지킨다(앞 위 여백이 6 을 가져간다). 글자가 커지면 눈썹 ·
        // 버튼 글을 따라 줄이 늘어난다(DESIGN.md 글자 크기 — 담은 상자는 높이를 최소값으로). 높이를 24 로 묶으면 큰 글자에서
        // 눈썹 · 버튼이 위로 넘쳐 [지난달 복사] 밑에 깔렸다(QA 12-25 F8)
        PTouchTargetScope(
          slack: 9,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 24),
            child: Row(
              children: [
                Expanded(
                  child: BudgetEyebrow(
                    l.budgetMonthTotal(month, monthNameOf(month)),
                  ),
                ),
                _VerticalBleed(
                  bleed: (kTextButtonHeight - 24) / 2,
                  child: PTextButton(
                    label: has ? l.actionEdit : l.budgetSetup,
                    onPressed: onEdit,
                    bleedEnd: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const _Gap(9 /* 12 − 3 */),
        if (has)
          BudgetBigAmount(amount: won(monthlyLimit))
        else
          PText(
            l.budgetNotSet,
            style: PTypography.t5.copyWith(color: c.fgNeutralSubtle),
          ),
        if (has) ...[
          const _Gap(PSpacing.x4),
          // 넘치면 fg-critical — 써서 넘쳐도 파랑이던 것을 고친다
          BudgetBar(
            value: totalSpent.toDouble(),
            max: monthlyLimit.toDouble(),
            label: l.budgetMonthTotal(month, monthNameOf(month)),
            meaning: PProgressMeaning.limit,
          ),
        ],
        const _Gap(PSpacing.x3),
        budgetKvList(context, [
          BudgetKv(l.budgetUsed, won(totalSpent)),
          BudgetKv(l.budgetAllocated, won(categoryLimitSum)),
          BudgetKv(
            l.budgetAllocatable,
            won(remaining.abs(), sign: remaining > 0 ? '+' : '−'),
            // 0 은 "0원" · fg-neutral(부호 · 수입 색 없음)
            color: remaining < 0
                ? c.fgCritical
                : amountColor(c, income: true, amount: remaining),
          ),
        ]),
        if (has && remaining < 0) ...[
          const _Gap(PSpacing.x3),
          PCallout(
            tone: PCalloutTone.critical,
            description: l.budgetOverAllocatedWarning(won(-remaining)),
          ),
        ],
      ],
    );
  }
}

/// 로딩 스켈레톤 — 총 예산 구역 + 목록 제목 + 줄 3.
class _TotalSkeleton extends StatelessWidget {
  const _TotalSkeleton();

  @override
  Widget build(BuildContext context) => BudgetSection(
    topPadding: PSpacing.x3,
    children: [
      PSkeleton.text(PTypography.t3, width: 96),
      const _Gap(PSpacing.x3),
      PSkeleton.text(PTypography.t9, width: 160),
      const _Gap(PSpacing.x4),
      const PSkeleton(
        height: PProgressBar.height,
        radius: PSkeletonRadius.full,
      ),
      const _Gap(PSpacing.x3),
      for (var i = 0; i < 3; i++)
        PSkeleton.text(PTypography.t5, width: double.infinity),
    ],
  );
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: PSpacing.x6),
    child: Column(
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PSpacing.x6,
              vertical: PSpacing.x3,
            ),
            child: Column(
              spacing: PSpacing.x4,
              children: [
                Row(
                  spacing: PSpacing.x3,
                  children: [
                    const PSkeleton(
                      width: 40,
                      height: 40,
                      radius: PSkeletonRadius.r12,
                    ),
                    Expanded(child: PSkeleton.text(PTypography.t5)),
                    PSkeleton.text(PTypography.t5, width: 72),
                  ],
                ),
                const PSkeleton(
                  height: PProgressBar.height,
                  radius: PSkeletonRadius.full,
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// 자식을 위아래로 [bleed] 만큼 내민다 — 자리는 자식 높이 − 2 × [bleed](웹 음수 세로 여백 `-my`). 글 버튼(36)이 눈썹 줄을 늘리지
/// 않게 두되, 큰 글자로 버튼이 커지면 그만큼 줄이 늘어난다. 누르는 영역은 줄 밖으로 [PTouchTargetScope] 가 넓힌다.
class _VerticalBleed extends SingleChildRenderObjectWidget {
  const _VerticalBleed({required this.bleed, required super.child});

  final double bleed;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVerticalBleed(bleed);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderVerticalBleed renderObject,
  ) {
    renderObject.bleed = bleed;
  }
}

class _RenderVerticalBleed extends RenderShiftedBox {
  _RenderVerticalBleed(this._bleed) : super(null);

  double _bleed;
  set bleed(double v) {
    if (v == _bleed) return;
    _bleed = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final c = child!;
    c.layout(
      BoxConstraints(maxWidth: constraints.maxWidth),
      parentUsesSize: true,
    );
    (c.parentData! as BoxParentData).offset = Offset(0, -_bleed);
    size = constraints.constrain(
      Size(c.size.width, math.max(0, c.size.height - 2 * _bleed)),
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);
}
