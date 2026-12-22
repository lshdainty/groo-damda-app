import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_trade_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart'
    show PLeaveConfirmCopy;
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';

/// 매매 폼([AssetTradeForm])만 입력 폼 시트에 띄운다 — 폼 자체(머리 글 · 저장 본문 · 실패 Callout)를 보는 시험용.
/// 제품에서는 보유 상세 시트 안 다음 단계로만 열린다 — 그 길(상세 → 폼 → ← 상세)은 holding_detail_sheet_test 가 본다.
Future<void> showTradeFormSheet(
  BuildContext context, {
  required Asset asset,
  required AssetHolding holding,
  String defaultType = 'BUY',
}) {
  final l = AppLocalizations.of(context);
  final probe = TradeFormProbe();
  return PBottomSheet.show<void>(
    context,
    form: true,
    isDirty: () => probe.dirty(),
    leaveCopy: PLeaveConfirmCopy(
      title: l.sheetLeaveTitle,
      description: l.sheetLeaveDescription,
      stayLabel: l.sheetLeaveStay,
      leaveLabel: l.sheetLeaveLeave,
    ),
    builder: (sheetContext) => AssetTradeForm(
      asset: asset,
      holding: holding,
      defaultType: defaultType,
      probe: probe,
      onBack: () => PBottomSheet.of(sheetContext).requestClose(),
    ),
  );
}
