import 'package:flutter/material.dart';

import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/ledger_order.dart';
import 'package:groo_damda_app/features/expense/presentation/expense_actions.dart';
import 'package:groo_damda_app/features/expense/presentation/transfer_detail_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/transfer_row.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart';
import 'package:groo_damda_app/shared/widgets/p_day_group.dart';

/// 날짜 묶음 하나 — 머리 + 거래 · 이체 줄(최근 시각부터 섞는다, [ledgerItems]). 묶음 위 12 · 첫 묶음 4.
///
/// 거래 줄은 밀기(ds Swipe Actions)로 [수정, 삭제] 를 하고, 줄을 누르면 상세 시트가 열린다. 시스템이 만든 거래는 동작이 없어 밀기가 없다.
/// 이체 줄은 감싸지 않는다. 알림 · 검색에서 들어온 줄은 `bg-brand-weak` 로 강조한다.
class LedgerDayGroup extends ConsumerWidget {
  const LedgerDayGroup({
    super.key,
    required this.date,
    required this.items,
    required this.categoriesAsync,
    required this.flags,
    required this.first,
    this.transfers = const [],
    this.rowKeys,
    this.focusTxId,
  });

  final DateTime date;
  final List<Expense> items;
  final List<AssetTransfer> transfers;
  final AsyncValue<dynamic> categoriesAsync;
  final MaskFlags flags;
  final bool first;
  final Map<int, GlobalKey>? rowKeys;
  final int? focusTxId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    // 삭제 확인창이 결제가 끝난 회차인지 가르는 데 쓴다 — 카드의 cardClosedThrough.
    final assets = ref.watch(assetsProvider).value;

    return Padding(
      padding: EdgeInsets.only(top: first ? PSpacing.x1 : PSpacing.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PDayHeader(date: date, items: items, flags: flags),
          for (final item in ledgerItems(items, transfers))
            switch (item) {
              LedgerExpense(expense: final e) => Builder(
                key: ValueKey('e${e.rowId}'),
                builder: (_) {
                  final isFocus = focusTxId == e.rowId;
                  final k = isFocus
                      ? (rowKeys?.putIfAbsent(e.rowId, () => GlobalKey()))
                      : null;
                  final actions = expenseActions.dsSwipeActions(
                    context,
                    ref,
                    e,
                    asset: e.assetRowId == null
                        ? null
                        : assets?.byRowId(e.assetRowId!),
                  );
                  final name = expenseActions.displayNameOf(context, e);
                  // 거래 줄은 ds List 줄(제 좌우 24)이다 — 바깥 24 는 없다(I-07 4).
                  final row = ExpenseRow(
                    expense: e,
                    category: e.categoryRowId == null
                        ? null
                        : categories.byRowId(e.categoryRowId!),
                    flags: flags,
                    highlighted: isFocus,
                  );
                  final line = PSwipeActions(
                    actions: actions,
                    rowLabel: name,
                    child: row,
                  );
                  return KeyedSubtree(key: k, child: line);
                },
              ),
              LedgerTransfer(transfer: final tr) => TransferRow(
                key: ValueKey('t${tr.rowId}'),
                transfer: tr,
                flags: flags,
                // 금액 · 수수료는 보내는 계좌 통화, 받는 금액은 받는 계좌 통화(I-13) — 통화는 이미 받은 자산 목록에서 읽는다
                currencyOf: (id) => assets?.byRowId(id)?.currency,
                onTap: () => showTransferDetailSheet(context, tr),
              ),
            },
        ],
      ),
    );
  }
}

/// 가계부 목록 자리의 기다리는 영역 — 날짜 묶음 스켈레톤 둘(줄 3 · 2). 화면 여백 24 와 첫 묶음 머리 위 12(위 4 + 머리 줄 8)는
/// 기다리는 영역 밖에 둔다 — 5초 "오래 걸림" 글이 첫 스켈레톤 위에 왼쪽 맞춤으로 16 띄워 선다(skeleton.md "오래 걸림 글").
/// 여백이 스켈레톤 안에 있으면 글만 화면 왼쪽 끝에 붙는다. 5초 전 스켈레톤 자리는 예전과 같다.
///
/// [first] — 화면의 첫 영역인가. 보통은 위 합계 줄([LedgerTotalRow])이 같은 질의를 기다리는 첫 영역이라 목록은 부속 영역(글 없이
/// 알림만)이다. 필터가 걸려 합계 줄이 빠지면 목록이 화면을 대신해 기다리는 첫 영역이 된다(skeleton.md "오래 걸림 글").
Widget ledgerListLoading({bool first = false}) => Padding(
  padding: const EdgeInsets.fromLTRB(
    PSpacing.globalGutter,
    PSpacing.x1 + PSpacing.x2,
    PSpacing.globalGutter,
    0,
  ),
  child: loadingRegion(
    slowText: first,
    const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LedgerDaySkeleton(rows: 3, first: true, inset: false),
        LedgerDaySkeleton(rows: 2, inset: false),
      ],
    ),
  ),
);

/// 불러오는 동안의 날짜 묶음 — 머리 한 줄 + 거래 줄 [rows] 개(List 두 줄 줄 66 = 위아래 12 + 타일 40 · 글 42).
class LedgerDaySkeleton extends StatelessWidget {
  const LedgerDaySkeleton({
    super.key,
    required this.rows,
    this.first = false,
    this.inset = true,
  });

  final int rows;
  final bool first;

  /// 화면 여백 24 와 첫 묶음 머리 위 12 를 스켈레톤 안에 두는가. false 면 부르는 쪽이 기다리는 영역 밖에 둔다
  /// ([ledgerListLoading]).
  final bool inset;

  /// 줄 하나의 높이 — 위아래 12 + 제목 t5(22) + 설명 t3(18) + 사이 2.
  static const double rowHeight = 66;

  @override
  Widget build(BuildContext context) {
    final gutter = inset ? PSpacing.globalGutter : 0.0;
    // 여백을 밖에 두면 첫 묶음의 위 4 · 머리 줄 위 8 도 밖에 있다
    final edgeTop = first && !inset;
    return Padding(
      padding: EdgeInsets.only(
        top: edgeTop ? 0 : (first ? PSpacing.x1 : PSpacing.x3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              edgeTop ? 0 : PSpacing.x2,
              gutter,
              PSpacing.x2,
            ),
            child: Row(
              children: [
                PSkeleton.text(PTypography.t4, width: 96),
                const Spacer(),
                PSkeleton.text(PTypography.t4, width: 72),
              ],
            ),
          ),
          for (var i = 0; i < rows; i++)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                gutter,
                PSpacing.x3,
                gutter,
                PSpacing.x3,
              ),
              child: Row(
                children: [
                  const PSkeleton(
                    width: PSpacing.x10,
                    height: PSpacing.x10,
                    radius: PSkeletonRadius.r12,
                  ),
                  const SizedBox(width: PSpacing.x3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: PSpacing.x0_5,
                      children: [
                        PSkeleton.text(PTypography.t5, width: 120),
                        PSkeleton.text(PTypography.t3, width: 80),
                      ],
                    ),
                  ),
                  const SizedBox(width: PSpacing.x2),
                  PSkeleton.text(PTypography.t5, width: 80),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
