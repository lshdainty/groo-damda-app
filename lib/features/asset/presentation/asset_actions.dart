import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_edit_dialog.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_format.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/actions/item_actions.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart'
    as ds;

/// 자산 하나에 할 수 있는 일 — 상세 시트와 목록 행이 같은 것을 부른다.
///
/// 삭제는 원래 편집 폼 세 곳(계좌·카드·투자)의 State 안에 각각 있었다. 셋이 거의
/// 같은 코드였는데 투자만 평가액 무효화가 한 줄 더 있어서, 나머지 둘에 같은 줄이
/// 필요해지는 날 한 곳만 고쳐질 수밖에 없는 모양이었다. 삭제가 상세로 올라오면서
/// 그 코드를 옮겨야 했고, 옮기는 김에 셋을 하나로 합쳤다.
const assetActions = AssetActions();

/// 자산 종류 — l10n 키와 무효화 범위가 이걸로 갈린다.
enum _AssetKind { account, card, invest }

class AssetActions implements ItemActions<Asset> {
  const AssetActions();

  @override
  bool canDelete(Asset a) => true;

  @override
  bool canEdit(Asset a) => true;

  @override
  String deleteConfirmTitle(BuildContext context, Asset a) {
    final l = AppLocalizations.of(context);
    return switch (_kindOf(a)) {
      _AssetKind.account => l.assetAccountDelete,
      _AssetKind.card => l.assetCardDelete,
      _AssetKind.invest => l.assetInvestDelete,
    };
  }

  @override
  String deleteConfirmMessage(BuildContext context, Asset a) {
    final l = AppLocalizations.of(context);
    return switch (_kindOf(a)) {
      _AssetKind.account => l.assetAccountDeleteConfirm(a.assetName),
      _AssetKind.card => l.assetCardDeleteConfirm(a.assetName),
      _AssetKind.invest => l.assetInvestDeleteConfirm(a.assetName),
    };
  }

  /// 확인창 → 삭제. 실패하면 확인창이 닫힌 뒤 critical 스낵바 + [다시 시도](묻지 않고 바로 요청).
  /// 요청은 silent 로 보내고 실패는 화면이 말한다. 성공은 true — 바로 성공했을 때만 돌려받고,
  /// [다시 시도] 로 성공하면 [onRetried] 가 불린다(둘 다 같은 뒷정리를 해야 한다).
  ///
  /// 확인창을 열기 전에 이 자산을 쓰는 켜 둔 반복을 받아 개수 · 이름을 설명 뒤에 붙인다 — 지우면 함께 일시정지된다
  /// (그냥 지우면 반복이 지운 계좌를 가리킨 채 남는다). 못 받으면 "있으면 함께 일시정지돼요" 로 알리고 그대로 지운다.
  ///
  /// [다시 시도] 는 지금 켜 둔 반복이 모두 확인창이 보인 것일 때만 바로 지운다. 확인창에 없던 반복이 생겼으면 지우지 않고
  /// 확인창을 새 내용으로 다시 연다(취소하면 그대로 둔다). 화면을 떠나 열 자리가 없으면 지우지 못했다고만 알린다. 지금 반복을
  /// 못 받으면 지우지 않고 실패 띠가 다시 뜬다. 웹 `use-asset-delete-failed.ts` 와 같다.
  Future<bool> confirmAndDelete(
    BuildContext context,
    Asset a, {
    VoidCallback? onRetried,
  }) async {
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context);
    final recurrings = await _activeRecurrings(container, a);
    if (!context.mounted) return false;
    final stopping = recurrings != null && recurrings.isNotEmpty;
    final notice = recurrings == null
        ? l.assetDeleteRecurringUnknown
        : stopping
        ? l.assetDeleteRecurringStop(
            recurrings.length,
            _recurringNames(l, recurrings),
          )
        : null;
    final base = deleteConfirmMessage(context, a);
    final shown = {for (final r in recurrings ?? const []) r.rowId};
    return askConfirmThenRequest(
      context,
      title: deleteConfirmTitle(context, a),
      description: notice == null ? base : '$base $notice',
      cancelLabel: l.actionCancel,
      actionLabel: stopping ? l.assetDeleteConfirmStop : l.actionDelete,
      request: () => _request(container, a),
      failedMessage: l.assetDetailDeleteFailed,
      retryLabel: l.actionRetry,
      rows: [(RowKind.asset, a.rowId)],
      recheck: RetryRecheck(
        context: context,
        grew: () async {
          final repo = await container.read(recurringRepositoryProvider.future);
          await repo.writesSettled();
          final now = await repo.listActiveUsingAsset(a.rowId, silent: true);
          return now.any((r) => !shown.contains(r.rowId));
        },
        askAgain: () => confirmAndDelete(context, a, onRetried: onRetried),
        leftMessage: l.assetDeleteFailedNoRetry,
      ),
      onRetried: onRetried,
      // 응답을 못 받았다 — 지워졌을 수 있다. 다시 받기만(검수 M3)
      kind: WriteKind.delete,
      onUnconfirmed: () => _refresh(container, a),
    );
  }

  /// 이 자산을 쓰는 켜 둔 반복 — 못 받으면(오류 · 5초 넘김) null.
  Future<List<RecurringTransaction>?> _activeRecurrings(
    ProviderContainer container,
    Asset a,
  ) async {
    try {
      return await () async {
        final repo = await container.read(recurringRepositoryProvider.future);
        return repo.listActiveUsingAsset(a.rowId, silent: true);
      }().timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
  }

  /// 반복 이름 — 큰따옴표로 감싸 셋까지, 넘으면 "외 N개".
  String _recurringNames(AppLocalizations l, List<RecurringTransaction> items) {
    final shown = [
      for (final r in items.take(3)) '"${recDisplayTitle(l, r)}"',
    ].join(', ');
    return items.length > 3
        ? l.assetDeleteRecurringMore(shown, items.length - 3)
        : shown;
  }

  /// 서버에 지우고 뒷정리까지 — 던지면 호출처가 실패로 본다. 위젯 수명과 무관하게 container 로만 한다.
  /// 확인창이 반복을 알린 뒤라 늘 함께 멈춘다(없으면 서버가 할 일이 없다).
  Future<void> _request(ProviderContainer container, Asset a) async {
    final repo = await container.read(assetRepositoryProvider.future);
    await repo.delete(a.rowId, stopRecurrings: true, silent: true);
    _refresh(container, a);
  }

  void _refresh(ProviderContainer container, Asset a) {
    final kind = _kindOf(a);
    // 자산이 하나 늘거나 줄면 순자산·추이·청구·실적이 함께 달라진다 —
    // 전부 별도 조회라 목록만 비우면 옛 값이 남는다.
    for (final p in <ProviderOrFamily>[
      assetsProvider,
      assetSummaryProvider,
      netWorthTrendProvider,
      assetByIdProvider,
      cardBillingProvider,
      cardPerformanceProvider,
      // 이 자산을 쓰던 반복이 함께 멈췄다 — 반복 목록 · 상세가 옛 "켜짐" 을 들고 있지 않게
      recurringListProvider,
      // 투자는 잔액이 보유수량 × 시세라, 자산만 무효화하면 지워진 종목의 평가액이
      // 캐시에 남아 합계가 어긋난다.
      if (kind == _AssetKind.invest) investmentValuationMapProvider,
    ]) {
      container.invalidate(p);
    }
  }

  /// 밀면 나오는 [수정, 삭제](I-17 28) — 줄을 누르면 상세로 간다(밀기는 지름길이다). 삭제는 상세에서 지울 때와 같은 확인 글을 먼저 묻는다.
  List<ds.PSwipeAction> dsSwipeActions(
    BuildContext context,
    WidgetRef ref,
    Asset a,
  ) {
    final l = AppLocalizations.of(context);
    return [
      if (canEdit(a))
        ds.PSwipeAction(
          label: l.actionEdit,
          icon: LucideIcons.pencil,
          kind: ds.PSwipeActionKind.primary,
          onSelect: () => edit(context, ref, a),
        ),
      if (canDelete(a))
        ds.PSwipeAction(
          label: l.actionDelete,
          icon: LucideIcons.trash2,
          kind: ds.PSwipeActionKind.destructive,
          onSelect: () => confirmAndDelete(context, a),
        ),
    ];
  }

  @override
  Future<void> edit(BuildContext context, WidgetRef ref, Asset a) async {
    showAssetEditForm(context, a);
  }

  /// [showAssetEditForm] 의 분기와 같은 기준 — 편집 폼이 갈리는 대로 삭제 문구도 갈린다.
  _AssetKind _kindOf(Asset a) => switch (a.assetType) {
    'INVESTMENT' => _AssetKind.invest,
    'CREDIT_CARD' || 'CHECK_CARD' => _AssetKind.card,
    _ => _AssetKind.account,
  };
}
