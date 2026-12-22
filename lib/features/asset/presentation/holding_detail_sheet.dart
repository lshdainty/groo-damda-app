import 'package:flutter/material.dart';

import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart'
    show KvRow;
import 'package:groo_damda_app/features/asset/presentation/asset_trade_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';

/// 보유 상세에 보일 값 — 보유 줄이 이미 셈한 것(평가액 · 등락 · 설명 줄)을 그대로 넘긴다. 줄과 상세가 다른 값을 보이지 않게.
class HoldingDetailSummary {
  const HoldingDetailSummary({
    required this.name,
    required this.detail,
    required this.valueText,
    required this.pctText,
    required this.pct,
    required this.qtyText,
    required this.costText,
  });

  /// 종목 이름 — 시트 제목.
  final String name;

  /// 줄과 같은 설명 줄(메타 줄 "3주 · 직접 입력") — 시트 설명 자리.
  final String detail;
  final String valueText;

  /// 오늘 등락% — 시세를 받는 종목(연동 + 전일 종가)에만 있다. 없으면 "오늘" 줄째 그리지 않는다(0% 로 채우지 않는다).
  final double? pct;

  /// 등락률 글(가리기면 가린 글) — [pct] 가 있을 때만 쓴다.
  final String? pctText;

  /// 수량 — 0 인 종목은 null(줄을 뺀다).
  final String? qtyText;

  /// 매수원가 — 적지 않은 종목은 null(줄을 뺀다).
  final String? costText;
}

/// 보유 상세(groo-design #328 bottom-sheet.md "보유 상세 — 바닥 [매도] · [매수]") — 보유 종목 줄을 누르면 연다.
///
/// - 상세(조회): 머리 = 종목 이름 + 줄의 메타 줄 · 닫기. 본문 = 키-값 줄 평가액 · 오늘(시세를 받을 때) · 수량 · 매수원가(값이
///   없는 줄은 뺀다). 바닥 = [매도] brandSolid 왼쪽 · [매수] criticalSolid 오른쪽, large 반씩 · 사이 8(button.md 증권 매매 단추).
/// - [매도] · [매수] 는 시트를 닫지 않고 같은 시트 안 다음 단계로 매매 폼을 연다(누른 쪽을 고른 채). 폼 머리 ← · 뒤로 가기 ·
///   `Esc` 는 상세로 한 단계 뒤, 닫기 원은 시트 전체다(bottom-sheet.md "두 단계 시트의 머리 ←").
/// - 상세는 조회라 바깥 · 끌기로 닫히고, 매매 단계는 입력 폼이라 닫히지 않는다. 쓴 값이 있으면 ← · 닫기 전에 먼저
///   "작성한 내용이 사라져요" 를 묻는다. 매매를 저장하면 시트를 통째로 닫는다(폼이 닫는다).
Future<void> showHoldingDetailSheet(
  BuildContext context, {
  required Asset asset,
  required AssetHolding holding,
  required HoldingDetailSummary summary,
}) {
  final l = AppLocalizations.of(context);
  final hooks = _HoldingFlowHooks();
  return PBottomSheet.show<void>(
    context,
    isForm: () => hooks.isForm(),
    isDirty: () => hooks.isDirty(),
    interceptClose: () => hooks.interceptClose(),
    leaveCopy: _leaveCopy(l),
    builder: (_) => _HoldingDetailFlow(
      asset: asset,
      holding: holding,
      summary: summary,
      hooks: hooks,
    ),
  );
}

PLeaveConfirmCopy _leaveCopy(AppLocalizations l) => PLeaveConfirmCopy(
  title: l.sheetLeaveTitle,
  description: l.sheetLeaveDescription,
  stayLabel: l.sheetLeaveStay,
  leaveLabel: l.sheetLeaveLeave,
);

/// 시트의 닫는 길이 그 순간의 단계를 묻는 자리 — 단계의 주인은 [_HoldingDetailFlowState] 라 시트 밖에서 이 줄로 닿는다.
class _HoldingFlowHooks {
  final TradeFormProbe trade = TradeFormProbe();
  bool Function() isForm = () => false;
  bool Function() isDirty = () => false;
  bool Function() interceptClose = () => false;
}

class _HoldingDetailFlow extends StatefulWidget {
  const _HoldingDetailFlow({
    required this.asset,
    required this.holding,
    required this.summary,
    required this.hooks,
  });
  final Asset asset;
  final AssetHolding holding;
  final HoldingDetailSummary summary;
  final _HoldingFlowHooks hooks;

  @override
  State<_HoldingDetailFlow> createState() => _HoldingDetailFlowState();
}

class _HoldingDetailFlowState extends State<_HoldingDetailFlow> {
  /// 열린 매매 단계의 종류('BUY' · 'SELL') — null 이면 상세.
  String? _tradeType;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final h = widget.hooks;
    h.isForm = () => mounted && _tradeType != null;
    h.isDirty = () => mounted && _tradeType != null && h.trade.dirty();
    h.interceptClose = _intercept;
  }

  @override
  void dispose() {
    final h = widget.hooks;
    h.isForm = () => false;
    h.isDirty = () => false;
    h.interceptClose = () => false;
    super.dispose();
  }

  /// 뒤로 가기 · `Esc` 한 번 = 한 단계 뒤(매매 → 상세). 시트의 닫는 길이 먼저 묻는다.
  bool _intercept() {
    if (!mounted || _tradeType == null) return false;
    _leaveTrade();
    return true;
  }

  void _openTrade(String type) => setState(() => _tradeType = type);

  /// 매매 → 상세. 쓴 값이 있으면 먼저 "작성한 내용이 사라져요".
  Future<void> _leaveTrade() async {
    if (_leaving) return;
    if (!widget.hooks.trade.dirty()) {
      _goDetail();
      return;
    }
    _leaving = true;
    final leave = await PAlertDialog.confirmLeave(
      context,
      _leaveCopy(AppLocalizations.of(context)),
    );
    _leaving = false;
    if (leave && mounted) _goDetail();
  }

  void _goDetail() {
    if (!mounted) return;
    widget.hooks.trade.dirty = () => false;
    setState(() => _tradeType = null);
  }

  @override
  Widget build(BuildContext context) {
    final type = _tradeType;
    if (type != null) {
      return AssetTradeForm(
        // 누른 쪽마다 새 폼 — 앞서 쓰다 만 값이 다음 매매로 이어지지 않게
        key: ValueKey('holding-trade-$type'),
        asset: widget.asset,
        holding: widget.holding,
        defaultType: type,
        probe: widget.hooks.trade,
        onBack: _leaveTrade,
      );
    }
    final l = AppLocalizations.of(context);
    final s = widget.summary;
    final pct = s.pct;
    return PBottomSheetContent(
      title: s.name,
      description: s.detail,
      closeLabel: l.actionClose,
      flushBody: true,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KvRow(label: l.assetValuationShort, value: s.valueText),
          // 오늘 — 시세를 받는 종목에만 평가액 아래 증감 줄. 직접 입력 종목에는 줄째 두지 않는다
          if (pct != null)
            KvRow(
              label: l.holdingTodayChange,
              value: null,
              valueChild: PDelta(
                direction: deltaDirection(pct),
                value: s.pctText ?? '',
              ),
            ),
          KvRow(label: l.tradeQuantity, value: s.qtyText),
          KvRow(label: l.holdingTotalCost, value: s.costText),
        ],
      ),
      footer: [
        PButton(
          label: l.tradeSell,
          variant: PButtonVariant.brandSolid,
          size: PButtonSize.large,
          onPressed: () => _openTrade('SELL'),
        ),
        PButton(
          label: l.tradeBuy,
          variant: PButtonVariant.criticalSolid,
          size: PButtonSize.large,
          onPressed: () => _openTrade('BUY'),
        ),
      ],
    );
  }
}
