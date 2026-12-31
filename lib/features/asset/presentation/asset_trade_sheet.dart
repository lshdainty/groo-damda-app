import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/shared/forms/left_save_notice.dart';
import 'package:groo_damda_app/shared/forms/focus_release.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/amount_input_formatter.dart';
import 'package:groo_damda_app/core/format/amount_limit_guard.dart';
import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/date.dart'
    show joinDateTime, monthDayDow, timeOfDay12, toIsoLocal;
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/sync/keep_alive_refresh.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_krw.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_clock.dart';
import 'package:groo_damda_app/shared/ds/date_picker/date_picker_dates.dart'
    show formatDateValue;
import 'package:groo_damda_app/shared/ds/select/p_select.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';
import 'package:groo_damda_app/shared/forms/date_time_fields.dart';
import 'package:groo_damda_app/shared/forms/day_sheet.dart';
import 'package:groo_damda_app/shared/forms/time_sheet.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/forms/form_error_callout.dart';
import 'package:groo_damda_app/shared/scroll/reveal_below_fog.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 매수·매도 입력(I-17 56) — 보유 상세 시트 안의 다음 단계(머리 ← 로 상세에 돌아간다). web `AssetTradeDialog` 미러.
///
/// 예수금이 줄고 느는 진짜 사건을 여기서 기록한다. 보유 목록을 손으로 고치는 것과 다르다 —
/// 평가액 갱신을 보고 예수금을 추측하면 시세 변동·추가 매수·재등록이 구분되지 않는다.
///
/// 거래대금은 수수료를 뺀 순수 금액이다. 수수료는 매수면 취득원가에 들어가고
/// 매도면 대금에서 빠진다 — 어느 쪽이든 예수금에서 실제로 나간다.
///
/// 입력 단계라 바깥 · 끌기로 안 닫히고, 쓴 값이 있으면 닫기 · ← 전에 묻는다(시트가 [TradeFormProbe] 로 묻는다).
/// 저장하면 시트를 통째로 닫는다.
/// 거래 일시 — 날짜 칸 + 시각 칸 짝(groo-design #333 time-picker.md "날짜와 함께 — 고르는 칸이 상자인 폼", 웹 AssetTradeStep 과 같다).
/// 칸을 건드리지 않았으면 보내지 않는다(서버가 사용자 시계의 지금을 쓴다 — 기기 시간대와 갈라지지 않는다). 고르면 고른 날짜 ·
/// 시각을 미리보기 · 저장에 같이 싣는다. 자산을 만든 시각보다 이른 매매(AST_046)는 고르는 자리에서 막고, 서버가 거절하면 화면이
/// 쓴 글([tradeFloorErrorText])을 짝 아래 오류로 보인다.
class AssetTradeForm extends ConsumerStatefulWidget {
  const AssetTradeForm({
    super.key,
    required this.asset,
    required this.holding,
    required this.defaultType,
    required this.probe,
    required this.onBack,
  });
  final Asset asset;

  /// 어떤 종목인지 정해진 채로 들어온다 — 여기서 다시 고르게 하면 편집과 역할이 겹친다.
  final AssetHolding holding;
  final String defaultType;
  final TradeFormProbe probe;

  /// 머리 ← — 보유 상세로 한 단계 뒤. 바뀐 값이 있으면 묻는 건 부르는 쪽(단계의 주인)이 한다.
  final VoidCallback onBack;

  @override
  ConsumerState<AssetTradeForm> createState() => _TradeBodyState();
}

/// 매매 폼의 바뀐 값을 시트의 닫는 길에 알리는 자리 — 단계의 주인(보유 상세)이 시트 밖에서 이 줄로 묻는다.
class TradeFormProbe {
  bool Function() dirty = () => false;
}

/// 매매 시각이 자산을 만든 시각(INIT)보다 이르다 — 서버 400. 미리보기의 [AssetTradePreview.earliestTradeAt] 가 그 하한이다.
const String kTradeBeforeInitCode = 'AST_046';

/// 매매 시각이 서버의 지금보다 5분 넘게 늦다 — 서버 400. 폼은 지금 뒤를 고르지 못하게 하므로 기기 시계가 빠를 때만 온다.
const String kTradeFutureCode = 'AST_047';

/// 거래 일시 짝 아래에 설 오류인가 — 맨 위 Callout 은 띄우지 않는다(디자인시스템 판정 2026-12-22 · 12-30).
bool _isTradeDateCode(String? code) =>
    code == kTradeBeforeInitCode || code == kTradeFutureCode;

/// AST_046 의 짝 아래 오류 글 — 화면이 직접 쓴다(디자인시스템 판정 2026-12-22). 서버 글은 쓰지 않는다(시각이 "2026-12-22 14:00" 꼴이다).
/// 하한([floor], 사용자 벽시계)이 있으면 그 시각을 요일 · 시각 표기로 — ko "12월 22일 (화) 오후 2:00" · en "Tue, Dec 22 at 2:00 PM",
/// 다른 해면 연도가 붙는다([monthDayDow]). 하한이 없으면 고정 문구 — 서버 글로 되돌아가지 않는다. 웹 `tradeFloorErrorText` 와 같다.
String tradeFloorErrorText(AppLocalizations l, DateTime? floor) => floor == null
    ? l.tradeFloorErrorNoTime
    : l.tradeFloorError(joinDateTime(monthDayDow(floor), timeOfDay12(floor)));

/// 거래 일시 짝 아래 오류 글 — AST_046 은 하한 시각으로, AST_047 은 기기의 날짜와 시각을 보라고. 둘 다 화면이 직접 쓴다.
/// 둘 다 아니면 null. 웹 `tradeDateErrorText` 와 같다.
String? tradeDateErrorText(AppLocalizations l, String? code, DateTime? floor) =>
    switch (code) {
      kTradeBeforeInitCode => tradeFloorErrorText(l, floor),
      kTradeFutureCode => l.tradeFutureError,
      _ => null,
    };

/// 결제 · 받을 곳 고르기의 값 — 원화 예수금 · 달러 예수금. 그 밖의 값은 결제 계좌의 rowId 다.
const int _kPickCash = -1;
const int _kPickFx = -2;

class _TradeBodyState extends ConsumerState<AssetTradeForm> {
  final _qtyFocus = FocusNode(debugLabel: 'Trade quantity');
  final _qtyCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();

  /// 100억을 넘겨 입력을 막았나(거래 금액 · 수수료) — 칸 아래 오류를 띄우고 다음 유효한 입력에서 걷는다.
  late final _amountLimit = AmountLimitGuard(
    _amountCtrl,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
  late final _feeLimit = AmountLimitGuard(
    _feeCtrl,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
  final _memoCtrl = TextEditingController();

  /// 달러 예수금 결제(2-C) 칸 — 외화 거래대금 · 외화 수수료 · 적용 환율. 문자열 그대로 보낸다(double 을 거치지 않는다).
  final _fxAmountCtrl = TextEditingController();
  final _fxFeeCtrl = TextEditingController();
  final _fxRateCtrl = TextEditingController();

  late String _type;
  bool _submitting = false;
  bool _failed = false;
  String? _failCode;
  final _errorKey = GlobalKey();

  /// 날짜 · 시각 짝 — AST_046 · AST_047 오류 글이 서면 그 자리로 보인다.
  final _dateErrorKey = GlobalKey();
  bool _tried = false;

  /// 결제 계좌 — null 이면 증권계좌 예수금에서. 예수금을 따로 관리하지 않으면 통장을 고른다.
  int? _settlementAssetRowId;

  /// 달러 예수금으로 결제 · 수령한다(2-C) — 원화 예수금은 그대로고 달러 예수금 줄이 움직인다.
  bool _viaFx = false;

  /// 결제 통화 — 지금 연 통화는 USD 하나다.
  String get _fxCurrency => kFxCashCurrencies.first;

  /// 그 통화의 달러 예수금 줄 — 없으면 저장할 때 서버가 새로 만든다(미리보기 `fxLineCreated`).
  FxCashLine? get _fxLine =>
      widget.asset.fxCash.where((f) => f.currency == _fxCurrency).firstOrNull;

  /// 달러 예수금 결제를 고를 수 있나 — 원화 투자 자산에서만(서버 AST_038).
  bool get _fxAvailable => !isForeignCurrency(widget.asset.currency);

  /// 원화 예수금으로 결제 · 수령한다 — 결제 계좌도 달러 예수금도 아니다.
  bool get _viaCash => !_viaFx && _sendSettlementId == null;

  /// 보내는 결제 계좌 — 매도 · 달러 결제에는 싣지 않는다(달러 결제와 같이 오면 서버 AST_044).
  int? get _sendSettlementId =>
      _isSell || _viaFx ? null : _settlementAssetRowId;

  int get _fxDigits => fxCurrencyDigits(_fxCurrency);
  String? get _fxAmountText =>
      signedDecimalText(_fxAmountCtrl.text, maxDecimals: _fxDigits);
  String? get _fxFeeText =>
      signedDecimalText(_fxFeeCtrl.text, maxDecimals: _fxDigits);
  String? get _fxRateText =>
      signedDecimalText(_fxRateCtrl.text, maxDecimals: 6);

  /// 요청에 싣는 외화 결제 — 달러 예수금을 골랐을 때만.
  TradeFxSettlement? get _fx => _viaFx
      ? TradeFxSettlement(
          currency: _fxCurrency,
          amount: _fxAmountText ?? '0',
          fee: _fxFeeText,
          rate: _fxRateText,
        )
      : null;

  /// 금액 칸이 찼나 — 원화 결제는 거래대금, 달러 결제는 외화 거래대금(0 초과).
  bool get _amountFilled =>
      _viaFx ? decimalPositive(_fxAmountText) : _amount > 0;

  bool get _isSell => _type == 'SELL';

  /// 거래 일시 — 고르기 전에는 기기 시계의 지금(분까지)을 따라간다([_followNow]). [_tradeAtPicked] 가 거짓이면 요청에 싣지
  /// 않는다(서버가 사용자 시계의 지금).
  late DateTime _tradeAt = _minute(calendarNow());
  bool _tradeAtPicked = false;

  /// 고르는 시트를 연 동안 · [저장] 을 누른 뒤 — 칸의 시각을 멈춘다.
  bool _tradeAtHeld = false;
  Timer? _minuteTimer;
  late final AppLifecycleListener _lifecycle;

  /// 고르지 않은 거래 일시를 지금으로 맞춘다 — 저장될 때와 보이는 시각이 맞게(디자인시스템 판정 2026-12-31, 웹 `useMinuteKey` 와
  /// 같다). 분이 바뀌는 순간 · 앱으로 돌아온 순간 · 고르는 시트를 닫기만 했을 때 · 저장이 실패했을 때 부른다. 요청에 싣는 값은
  /// 비어 있는 그대로라 미리보기를 다시 묻지 않는다([_sync] 를 부르지 않는다).
  void _followNow() {
    if (!mounted || _tradeAtPicked || _tradeAtHeld) return;
    final now = _minute(calendarNow());
    if (now != _tradeAt) setState(() => _tradeAt = now);
  }

  /// 다음 분의 첫머리에 한 번 — 몇 초마다 보면 그만큼 늦게 바뀐다.
  void _armMinute() {
    _minuteTimer?.cancel();
    final now = calendarNow();
    _minuteTimer = Timer(
      const Duration(minutes: 1) - now.difference(_minute(now)),
      () {
        _followNow();
        _armMinute();
      },
    );
  }

  /// 고르는 시트를 여는 동안 칸을 멈춘다 — "완료" 면 고른 값이고(바꾸지 않아도), 닫기만 했으면 다시 지금을 따라간다.
  Future<T?> _pickHeld<T>(Future<T?> Function() open) async {
    _tradeAtHeld = true;
    try {
      return await open();
    } finally {
      _tradeAtHeld = false;
    }
  }

  static DateTime _minute(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);

  /// 요청 · 미리보기에 싣는 거래 일시(`yyyy-MM-ddTHH:mm:ss`, 사용자 벽시계) — 고른 적이 없으면 null.
  String? get _tradeDateText => _tradeAtPicked ? toIsoLocal(_tradeAt) : null;

  /// 폼을 열 때 하한만 물은 첫 미리보기의 `earliestTradeAt` — 입력을 다 채운 미리보기의 값이 먼저다.
  String? _probeEarliest;

  /// 매매 하한(자산을 만든 시각, 사용자 벽시계 · 분까지) — 없으면 제한 없음(기초 보유 · 옛 자산).
  DateTime? get _floor {
    final f = DateTime.tryParse(
      _preview?.earliestTradeAt ?? _probeEarliest ?? '',
    );
    return f == null ? null : _minute(f);
  }

  /// 하한보다 이른 거래 일시는 하한으로 올린다 — 같은 시각 · 이후는 그대로(같은 시각은 된다).
  DateTime _liftToFloor(DateTime t) {
    final floor = _floor;
    return floor != null && t.isBefore(floor) ? floor : t;
  }

  /// 지금(기기 시계, 분까지)보다 늦은 거래 일시는 지금으로 내린다 — 지금 · 이전은 그대로(QA 12-30 1번 — 매매 일시는 지금까지만).
  /// 아직 하지 않은 매매라 적을 일이 없고, 받으면 보유는 바로 바뀌는데 예수금은 그 시각에야 빠져 그 사이 순자산이 부푼다.
  /// 서버도 지금 뒤를 400(AST_047)으로 거절한다 — 기기 시계가 조금(5분 안) 빠른 몫은 서버가 지금으로 받는다.
  static DateTime _capToNow(DateTime t) {
    final now = _minute(calendarNow());
    return t.isAfter(now) ? now : t;
  }

  /// 입력을 다 채운 미리보기를 거절한 거래 일시 코드(AST_046 · AST_047) — 짝 아래 오류 글이 선다. 아니면 null.
  String? _previewDateCode;

  /// 폼을 열 때 하한만 묻는다(웹 AssetTradeStep floorQ 와 같다) — 거래일시 없이(서버의 지금은 하한보다 이를 수 없어 400 이
  /// 나지 않는다), 금액 없이. 매수 · 매도의 하한은 같아 종류를 바꿔도 다시 묻지 않는다. 실패하면 제한 없이 둔다.
  Future<void> _probeFloor() async {
    if (_holdingKey.isEmpty) return;
    try {
      final repo = await ref.read(assetRepositoryProvider.future);
      final p = await repo.previewTrade(
        assetRowId: widget.asset.rowId,
        tradeType: 'BUY',
        holdingType: _h.holdingType.wire,
        holdingKey: _holdingKey,
        linked: _h.linked,
        quantity: '0',
        amount: 0,
      );
      if (mounted) setState(() => _probeEarliest = p.earliestTradeAt);
    } catch (_) {
      // 하한을 못 물었다 — 막지 않고 둔다(저장 때 서버가 AST_046 으로 거절하면 짝 아래에 말한다)
    }
  }

  /// 거래 일시를 바꾼다 — 하한보다 이르면 하한으로 올리고, 지금보다 늦으면 지금으로 내린다(시각 시트에는 상 · 하한이 없어
  /// "완료" 때 맞춘다). 하한은 자산을 만든 시각이라 지금보다 늦을 수 없어 둘이 부딪히지 않는다. 저장 때 받은 AST_046 · AST_047 은 낡은
  /// 글이라 걷는다(미리보기가 새 값으로 다시 판단한다). 미리보기가 준 같은 오류도 값이 바뀌면 답을 기다리지 않고 걷는다(웹과 같다).
  void _setTradeAt(DateTime next) {
    final before = _tradeDateText;
    setState(() {
      _tradeAt = _capToNow(_liftToFloor(next));
      _tradeAtPicked = true;
      if (_tradeDateText != before) _previewDateCode = null;
      if (_isTradeDateCode(_failCode)) {
        _failed = false;
        _failCode = null;
      }
    });
    _sync();
  }

  Future<void> _pickTradeDay() async {
    final l = AppLocalizations.of(context);
    final floor = _floor;
    final now = calendarNow();
    releaseFocusForSheet(context);
    final picked = await _pickHeld(
      () => showDaySheet(
        context,
        title: l.tradeDateTime,
        value: _tradeAt,
        today: now,
        // 자산을 만든 날보다 이른 날은 막는다(그날은 된다 — 그날 이른 시각은 하한 시각으로 올린다)
        min: floor == null
            ? null
            : DateTime(floor.year, floor.month, floor.day),
        // 내일 이후는 막는다 — 매매는 일어난 일만 적는다(QA 12-25 결정 6 · 12-30 1번, 서버도 지금 뒤를 거절). 오늘을 고르면
        // 지금보다 늦은 시각은 지금으로 내린다(_setTradeAt)
        max: DateTime(now.year, now.month, now.day),
      ),
    );
    if (picked == null) return _followNow();
    if (!mounted) return;
    _setTradeAt(
      DateTime(
        picked.year,
        picked.month,
        picked.day,
        _tradeAt.hour,
        _tradeAt.minute,
      ),
    );
  }

  Future<void> _pickTradeTime() async {
    final l = AppLocalizations.of(context);
    releaseFocusForSheet(context);
    final picked = await _pickHeld(
      () => showTimeSheet(
        context,
        title: l.tradeTime,
        value: PTimeValue(_tradeAt.hour, _tradeAt.minute),
      ),
    );
    if (picked == null) return _followNow();
    if (!mounted) return;
    _setTradeAt(
      DateTime(
        _tradeAt.year,
        _tradeAt.month,
        _tradeAt.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  AssetHolding get _h => widget.holding;

  /// 종목 식별자 — 연동은 토스 종목코드, 미연동은 항목명.
  /// 보유 목록은 편집할 때마다 통째로 재생성돼서 rowId 로는 거래를 묶을 수 없다.
  String get _holdingKey => (_h.linked ? _h.tossSymbol : _h.holdingName) ?? '';

  /// 수량 칸의 글에서 쉼표를 뗀 값 — 요청 · 미리보기에 싣는 글이다(칸에는 천 단위 쉼표가 찍혀 있다).
  String get _qtyText => holdingQtyText(_qtyCtrl.text) ?? '';
  double get _qty => double.tryParse(_qtyText) ?? 0;
  int get _amount => int.tryParse(_amountCtrl.text.replaceAll(',', '')) ?? 0;
  int get _fee => int.tryParse(_feeCtrl.text.replaceAll(',', '')) ?? 0;

  double get _heldQty => double.tryParse(_h.quantity?.toString() ?? '') ?? 0;

  /// 실현손익·예수금 잔액은 서버가 계산한다 — 앱이 같은 규칙을 따로 들고 있으면 갈라진다.
  AssetTradePreview? _preview;
  Timer? _previewDebounce;

  /// [_preview] 가 답한 입력([_previewKey]) — 다른 입력을 물을 때만 앞의 금액을 비운다.
  String? _previewFor;

  /// 돈이 오가는 방향·크기 — 매수는 수수료까지 빠지고 매도는 떼고 들어온다.
  int? get _cashDelta => _preview?.cashDelta;

  /// 거래 후 예수금 (예수금 결제일 때만 의미 있다).
  int? get _cashAfter => _preview?.cashAfter;

  /// 실현손익 미리보기 — 매도일 때만.
  int? get _realizedPreview => _isSell ? _preview?.realizedPl : null;

  /// 예수금이 모자라 결제 계좌에서 끌어올 금액 — 0 이면 이체가 생기지 않는다.
  int get _fundingAmount => _preview?.fundingAmount ?? 0;

  /// 타이핑하는 중에는 묻지 않는다 — 손을 멈추면 그때 한 번 간다.
  void _schedulePreview() {
    _previewDebounce?.cancel();
    if (!(_holdingKey.isNotEmpty && _qty > 0 && _amountFilled)) {
      if (_preview != null || _previewDateCode != null) {
        setState(() {
          _preview = null;
          _previewDateCode = null;
        });
      }
      return;
    }
    _previewDebounce = Timer(const Duration(milliseconds: 350), _fetchPreview);
  }

  /// 다른 입력을 묻는 순간 앞의 금액을 비운다("—") — 느린 답을 기다리는 동안 앞 입력의 금액이 새 입력의 결과처럼 보이지 않게(웹과
  /// 같다). 칸을 눌러 커서만 옮겨도 다시 묻는데, 그때는 입력이 같아 그대로 둔다.
  Future<void> _fetchPreview() async {
    final asked = _previewKey();
    if (_preview != null && _previewFor != asked) {
      setState(() => _preview = null);
    }
    try {
      final repo = await ref.read(assetRepositoryProvider.future);
      final p = await repo.previewTrade(
        assetRowId: widget.asset.rowId,
        tradeType: _type,
        holdingType: _h.holdingType.wire,
        holdingKey: _holdingKey,
        linked: _h.linked,
        quantity: _qtyText,
        amount: _amount,
        fee: _fee,
        // 거래 일시 — 저장과 같은 값(고른 적이 있을 때만)이라야 미리보기가 그 시각의 예수금으로 맞는다(_submit 참조)
        tradeDate: _tradeDateText,
        settlementAssetRowId: _sendSettlementId,
        fx: _fx,
      );
      // 물어본 사이에 입력이 또 바뀌었으면 낡은 답이다 — 버린다.
      final now = _previewKey();
      if (!mounted || asked != now) return;
      setState(() {
        _preview = p;
        _previewFor = asked;
        _previewDateCode = null;
      });
    } on ApiException catch (e) {
      // 하한보다 이른 시각(AST_046) · 지금보다 늦은 시각(AST_047)은 미리보기 실패가 아니라 짝 아래 오류 글이다(글은 화면이 하한 시각으로 쓴다)
      if (!mounted || asked != _previewKey()) return;
      setState(() {
        _preview = null;
        _previewDateCode = _isTradeDateCode(e.code) ? e.code : null;
      });
    } catch (_) {
      // 미리보기가 실패해도 화면을 막지 않는다. 값을 안 보여 줄 뿐이다.
      if (mounted) {
        setState(() {
          _preview = null;
          _previewDateCode = null;
        });
      }
    }
  }

  /// 미리보기를 물은 입력 — 답이 오는 사이 바뀌었으면 낡은 답이다.
  String _previewKey() => [
    _type,
    _holdingKey,
    _qtyText,
    _amount,
    _fee,
    _sendSettlementId,
    _viaFx,
    _fxAmountText,
    _fxFeeText,
    _fxRateText,
    _tradeDateText,
  ].join('|');

  bool get _canSubmit =>
      !_submitting &&
      _holdingKey.isNotEmpty &&
      _qty > 0 &&
      _amountFilled &&
      // 달러 결제는 적용 환율이 있어야 한다 — 줄의 환율로 채워 열지만 지웠으면 막는다(서버 AST_040)
      (!_viaFx || decimalPositive(_fxRateText)) &&
      (!_isSell || _qty <= _heldQty) &&
      // 예수금으로 살 때만 잔액을 본다 — 결제 계좌는 마이너스를 막지 않는다(서버도 같은 규칙).
      // 예수금이 모자라도 막지 않는다 — 기록용 앱이라 마이너스로 쌓이는 게 정상이다.
      true;

  @override
  void initState() {
    super.initState();
    _type = widget.defaultType == 'SELL' ? 'SELL' : 'BUY';
    for (final c in [
      _qtyCtrl,
      _amountCtrl,
      _feeCtrl,
      _fxAmountCtrl,
      _fxFeeCtrl,
      _fxRateCtrl,
    ]) {
      c.addListener(_sync);
    }
    unawaited(_probeFloor());
    _armMinute();
    // 백그라운드에서는 타이머가 선다 — 돌아오면 바로 지금으로 맞춘다
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _followNow();
        _armMinute();
      },
    );
    // 적용 환율 칸은 달러 예수금 줄의 환율로 채워 연다 — 그 칸이 비어 있지 않은 건 쓴 값이 아니다
    _fxRateCtrl.text = groupDecimal(_fxLine?.exchangeRate ?? '');
    final initialRate = _fxRateCtrl.text;
    widget.probe.dirty = () =>
        _qtyCtrl.text.isNotEmpty ||
        _amountCtrl.text.isNotEmpty ||
        _feeCtrl.text.isNotEmpty ||
        _fxAmountCtrl.text.isNotEmpty ||
        _fxFeeCtrl.text.isNotEmpty ||
        _fxRateCtrl.text != initialRate ||
        _memoCtrl.text.isNotEmpty;
  }

  void _sync() {
    if (!mounted) return;
    setState(() {});
    _schedulePreview();
  }

  @override
  void dispose() {
    _amountLimit.dispose();
    _feeLimit.dispose();
    _previewDebounce?.cancel();
    _minuteTimer?.cancel();
    _lifecycle.dispose();
    for (final c in [
      _qtyCtrl,
      _amountCtrl,
      _feeCtrl,
      _memoCtrl,
      _fxAmountCtrl,
      _fxFeeCtrl,
      _fxRateCtrl,
    ]) {
      c.dispose();
    }
    _qtyFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    // 주 버튼을 막지 않고 누르면 칸 아래 오류(DESIGN.desk:4081)
    _amountLimit.dismiss();
    _feeLimit.dismiss();
    setState(() => _tried = true);
    if (!_canSubmit) {
      (_qty <= 0 || (_isSell && _qty > _heldQty) ? _qtyFocus : null)
          ?.requestFocus();
      return;
    }
    setState(() {
      _failed = false;
      _failCode = null;
      _submitting = true;
      _tradeAtHeld = true;
      // 저장 직전에 지금을 넘으면 지금으로 바꿔 보낸다(QA 12-30 1번) — 고를 때 이미 지금으로 내리므로 기기 시계가 뒤로 갔을
      // 때만 생긴다. 칸도 같은 값으로 바뀌어, 보이는 거래 일시와 저장되는 값이 같다
      _tradeAt = _capToNow(_tradeAt);
    });
    final l = AppLocalizations.of(context);
    final notice = LeftSaveNotice.of(
      context,
      reason: (code) => code == 'ASSET_012'
          ? l.tradeSaveInsufficientQty
          : tradeDateErrorText(l, code, _floor),
    );
    final sheet = PBottomSheet.maybeOf(context)?..setBusy(true);
    final container = ProviderScope.containerOf(context, listen: false);
    var saved = false;
    try {
      final repo = await container.read(assetRepositoryProvider.future);
      await repo.createTrade(
        assetRowId: widget.asset.rowId,
        tradeType: _type,
        holdingType: _h.holdingType.wire,
        holdingKey: _holdingKey,
        linked: _h.linked,
        quantity: _qtyText,
        amount: _amount,
        fee: _fee,
        // 거래 일시는 칸을 고쳤을 때만 보낸다. 안 고쳤으면 보내지 않는다 — 칸의 처음 값은 기기 시계라 시간대가 없어
        // 사용자 시계와 갈라질 수 있다(해외에서 켜면 하루 어긋난다). 서버는 `tradeDate` 가 없으면 사용자 시계의 지금을
        // 쓴다(`AssetTradeServiceImpl` 의 `userClock.now`). 미리보기도 같은 값을 싣는다(_fetchPreview).
        tradeDate: _tradeDateText,
        description: _memoCtrl.text.trim().isEmpty
            ? null
            : _memoCtrl.text.trim(),
        settlementAssetRowId: _sendSettlementId,
        // 달러 예수금 결제면 원화 amount · fee 는 싣지 않고 서버가 외화 × 환율로 정한다
        fx: _fx,
        silent: true,
      );
      saved = true;
      // 예수금·보유·실현손익이 한꺼번에 바뀐다 — 자산과 거래 목록을 모두 새로 받는다.
      // 순자산·상세의 잔액 추이·최근 내역도 같은 매매로 움직이므로 매매 묶음을 통째로 비운다.
      invalidateAfterTradeChangeIn(container);
      if (!mounted) return;
      PBottomSheet.of(context).close();
    } on ApiException catch (e) {
      // 폼은 열린 채 쓴 값이 남는다 — 실패는 폼 맨 위 Callout 한 문장(우리 글, 서버 글 아님)이 말한다.
      // 응답만 못 읽었다(서버는 저장했다) — 성공 때와 같은 목록을 비운다(검수 M3)
      if (isUnconfirmedSave(e)) {
        invalidateAfterTradeChangeIn(container);
      }
      if (notice.left(e, mounted: mounted)) {
        notice.show(e, l.tradeLeftSaveFailed);
        return;
      }
      setState(() {
        _failed = true;
        _failCode = e.code;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = (_isTradeDateCode(e.code) ? _dateErrorKey : _errorKey)
            .currentContext;
        if (ctx != null && ctx.mounted) revealBelowFog(ctx);
      });
    } finally {
      sheet?.setBusy(false);
      if (mounted) setState(() => _submitting = false);
      // 저장하지 못해 폼이 남으면 칸의 시각이 다시 지금을 따라간다
      if (!saved) {
        _tradeAtHeld = false;
        _followNow();
      }
    }
  }

  /// 결제 · 받을 곳을 고른다 — 원화 예수금(-1) · 달러 예수금(-2, 원화 투자 자산만) · 결제 계좌(매수만, rowId).
  void _chooseSettlement(int picked) {
    setState(() {
      _viaFx = picked == _kPickFx;
      _settlementAssetRowId = picked == _kPickCash || picked == _kPickFx
          ? null
          : picked;
      _preview = null;
    });
    _sync();
  }

  /// 결제 · 받을 곳 Select 의 선택지 — 웹 AssetTradeStep 의 Select 와 같은 묶음 · 순서 · 첫 항목.
  ///   첫 묶음: 원화 예수금 → 달러 예수금(원화 투자 자산만)
  ///   둘째 묶음(매수만): 결제 계좌 — 매도 대금은 예수금에 남기고 사용자가 이체로 관리한다(자동 이체 없음)
  List<PSelectGroup<int>> _settlementGroups(
    AppLocalizations l,
    List<Asset> options,
  ) => [
    PSelectGroup<int>(
      items: [
        PSelectItem<int>(value: _kPickCash, label: l.tradeSettlementCash),
        if (_fxAvailable)
          PSelectItem<int>(value: _kPickFx, label: fxCashLabel(l, _fxCurrency)),
      ],
    ),
    if (!_isSell && options.isNotEmpty)
      PSelectGroup<int>(
        items: [
          for (final a in options)
            PSelectItem<int>(value: a.rowId, label: _accountLabel(a)),
        ],
      ),
  ];

  String _accountLabel(Asset a) =>
      a.institution != null && a.institution!.isNotEmpty
      ? '${a.institution}$metaSeparator${a.assetName}'
      : a.assetName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final realized = _realizedPreview;
    // 결제 계좌 후보 — 이 증권계좌 자신과 카드는 뺀다.
    final settlementOptions =
        (ref.watch(assetsProvider).value ?? const <Asset>[])
            .where(
              (a) =>
                  a.rowId != widget.asset.rowId &&
                  a.assetType != 'CREDIT_CARD' &&
                  a.assetType != 'CHECK_CARD',
            )
            .toList(growable: false);
    final selected = _sendSettlementId == null
        ? null
        : settlementOptions
              .where((a) => a.rowId == _settlementAssetRowId)
              .firstOrNull;
    final fxName = fxCashLabel(l, _fxCurrency);
    final fxUnit = currencySymbol(_fxCurrency);
    // 결제(매수) · 받을 곳(매도) Select 의 값 — 달러 예수금 > 결제 계좌 > 원화 예수금
    final settlementValue = _viaFx
        ? _kPickFx
        : selected == null
        ? _kPickCash
        : selected.rowId;
    final dayText = formatDateValue(_tradeAt, calendarNow());
    final timeText = formatTimeValue(
      PTimeValue(_tradeAt.hour, _tradeAt.minute),
      labels: PTimePickerLabels.of(context),
    );
    // 자산을 만든 시각보다 이른 매매(AST_046) · 지금보다 늦은 매매(AST_047) — 미리보기(지금 입력) · 저장(마지막 누름) 어느 쪽이든 짝 아래 오류 글로.
    // 글은 화면이 하한 시각으로 쓴다(서버 글은 쓰지 않는다)
    final dateError = tradeDateErrorText(
      l,
      _previewDateCode ?? (_failed ? _failCode : null),
      _floor,
    );
    // 매도는 결제 계좌가 없다 — 받을 곳 줄은 달러 예수금을 고를 수 있을 때만 둔다
    final showSettlement = !_isSell || _fxAvailable;
    final qtyError = _tried && _qty <= 0
        ? l.tradeQtyRequired
        : _isSell && _qty > _heldQty
        ? l.tradeInsufficientQty
        : null;
    final amountError = _tried && !_amountFilled ? l.tradeAmountRequired : null;
    final fxRateError = _tried && _viaFx && !decimalPositive(_fxRateText)
        ? l.assetExchangeRateRequired
        : null;
    final fxAfter = _viaFx ? _preview?.fxAfter : null;
    final fxCritical = (fxAfter ?? '').startsWith('-');
    final critical = _viaFx ? fxCritical : _viaCash && (_cashAfter ?? 0) < 0;
    // 금액의 통화(I-13 L6) — 거래 후 예수금은 투자 계좌 통화(cashCurrency), 결제 계좌에서 옮기는 금액은 그 계좌 통화(fundingCurrency).
    // 옛 서버(칸 없음)면 계좌 통화로 읽는다. 원화가 아니면 "약 …원" 을 함께 쓴다(그 계좌 환율, HALF_UP). 웹 AssetTradeDialog 와 같다.
    final locale = Localizations.localeOf(context).toString();
    final cashCurrency = _preview?.cashCurrency ?? widget.asset.currency;
    final fundingCurrency =
        _preview?.fundingCurrency ?? selected?.currency ?? kDefaultCurrency;
    ({String main, String? approx}) moneyParts(
      int n,
      String? code,
      double? rate,
    ) {
      if (!isForeignCurrency(code)) {
        return (main: krwSigned(n, false, unit: true), approx: null);
      }
      final won = toKrw(n.abs(), code, rate);
      return (
        main: formatAssetAmount(n, code!, locale),
        approx: l.fxApproxKrw(krwSigned(n < 0 ? -won : won, false, unit: true)),
      );
    }

    final cashParts = moneyParts(
      _cashAfter ?? 0,
      cashCurrency,
      widget.asset.exchangeRate,
    );
    // 결제 계좌에서 나가는 금액 = 충당액(결제 계좌 통화, I-13 L6). 예수금이 넉넉하면 0
    final fundingRate = selected?.exchangeRate;
    final settlementParts = moneyParts(
      -_fundingAmount,
      fundingCurrency,
      fundingRate,
    );
    final fundingParts = moneyParts(
      _fundingAmount,
      fundingCurrency,
      fundingRate,
    );
    const gutter = EdgeInsets.symmetric(horizontal: PSpacing.globalGutter);
    TextStyle value(Color color) => PTypography.t5.copyWith(
      color: color,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final subStyle = PTypography.t3.copyWith(
      color: c.fgNeutralSubtle,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return PBottomSheetContent(
      title: l.tradeTitle,
      closeLabel: l.actionClose,
      onBack: widget.onBack,
      backLabel: l.actionBack,
      // 390 × 844 · 글자 100% · 보통 값에서 시트 90% 에 닿는 폼(칸 다섯 + 날짜 · 시각 + 메모) — 끝 흐림을 늘 건다
      // (bottom-sheet.md "본문 끝 흐림", 자산 추가 · 수정 폼과 같다). 걸지 않아 넘쳐 스크롤되는데 끝 흐림이 없었다(QA 12-25 F3)
      scrollFog: true,
      flushBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 자산을 만든 시각보다 이른 매매(AST_046) · 지금보다 늦은 매매(AST_047)는 맨 위 Callout 이 아니라 날짜 · 시각 짝 아래 오류 글이 말한다(웹과 같다)
          if (_failed && !_isTradeDateCode(_failCode))
            Padding(
              padding: gutter,
              child: FormErrorCallout(
                key: _errorKey,
                // 서버 글은 내지 않고 오류 코드로만 가른다(ASSET_012 = 보유 수량 부족).
                message: _failCode == 'ASSET_012'
                    ? l.tradeSaveInsufficientQty
                    // 달러 결제의 적용 환율이 0 이하 · 비었고 줄도 없다(2-C)
                    : _failCode == 'AST_040'
                    ? l.tradeSaveFxRate
                    : _failCode == kApiParseErrorCode ||
                          _failCode == kApiNoResponseCode
                    ? l.saveUnconfirmed
                    : l.tradeSaveFailed,
              ),
            ),
          // 매수 · 매도 — 2 ~ 4개 폼 값은 칩 하나 고르기
          Padding(
            padding: gutter,
            child: PChipRadioGroup<String>(
              semanticLabel: l.tradeTitle,
              value: _type,
              onChanged: (v) {
                setState(() => _type = v);
                _sync();
              },
              children: [
                PChipRadio<String>(
                  value: 'BUY',
                  label: l.tradeBuy,
                  variant: PChipVariant.outlineStrong,
                  size: PChipSize.medium,
                ),
                PChipRadio<String>(
                  value: 'SELL',
                  label: l.tradeSell,
                  variant: PChipVariant.outlineStrong,
                  size: PChipSize.medium,
                ),
              ],
            ),
          ),
          const SizedBox(height: PSpacing.x4),

          // 어떤 종목인지 — 여기서 고르는 게 아니라 이미 정해져서 들어온다. 종목 추가는 편집(토스 검색)에서 한다.
          PList(
            semanticLabel: l.tradeHolding,
            children: [
              PListItem(
                // 티커가 아니라 이름으로 보여 준다 — 편집 · 상세와 같은 함수(앱 언어 순서). 코드는 보조 줄 앞에
                title: _h.displayName,
                detail: withStockCode(
                  _h.codeSub,
                  l.tradeHeldSummary(
                    // 목록 · 상세와 같은 수량 표기(천 단위 쉼표 · 유형별 소수) — 1234.5 가 아니라 1,234.5
                    formatHoldingQty(_h.quantity, _h.holdingType),
                    // en 은 단위까지("Holding 1 share" · "0.5 units" · 금 g) — ko 는 수만("보유 1")
                    holdingQtyWithUnit(l, _h.quantity, _h.holdingType),
                    // 평단가는 원화 — 앱의 원화 표기(ko "545원" · en "₩545")로 단위를 붙인다
                    _h.avgPrice != null
                        ? krwWithUnit(
                            double.tryParse(_h.avgPrice!)?.round() ?? 0,
                          )
                        : '—',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: PSpacing.x4),

          Padding(
            padding: gutter,
            child: PField(
              label: l.tradeQuantity,
              invalid: qtyError != null,
              errorMessage: qtyError,
              child: PInput(
                controller: _qtyCtrl,
                focusNode: _qtyFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                // 쓰는 동안 천 단위 쉼표(input.md 숫자 · 금액) — 보낼 때는 [_qtyText] 로 뗀다
                inputFormatters: const [HoldingQtyInputFormatter()],
                tabularFigures: true,
                placeholder: '0',
              ),
            ),
          ),
          const SizedBox(height: PSpacing.x4),

          // 결제 계좌(매수) · 받을 곳(매도) — 금액의 단위를 정하므로 금액 칸 앞에 둔다. 매도 대금은 결제 계좌로 자동 이체되지
          // 않는다(예수금에 남기고 사용자가 이체로 관리) — 매도는 원화 · 달러 예수금 중에서만 고른다(2-C).
          if (showSettlement) ...[
            // 상자 폼이라 고르는 칸도 상자(ds Select) — groo-design #333 "한 폼의 고르는 칸은 한 모양으로"
            Padding(
              padding: gutter,
              child: PField(
                label: _isSell ? l.tradeReceiveTo : l.tradeSettlement,
                description: _viaFx
                    ? (_isSell ? l.tradeReceiveFxHelp : l.tradeSettlementFxHelp)
                    : _isSell
                    ? l.tradeReceiveCashHelp
                    : _viaCash
                    ? l.tradeSettlementCashHelp
                    : l.tradeSettlementAccountHelp,
                child: PSelect<int>(
                  key: const ValueKey('trade-settlement'),
                  groups: _settlementGroups(l, settlementOptions),
                  value: settlementValue,
                  placeholder: l.tradeSettlementCash,
                  onChanged: _chooseSettlement,
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),
          ],

          if (_viaFx) ...[
            // 달러 예수금 결제(2-C) — 외화 거래대금 · 수수료 · 적용 환율. 원화 금액은 서버가 계산해 미리보기로 돌려준다
            Padding(
              padding: gutter,
              child: PField(
                label: l.tradeFxAmount(fxUnit),
                description: l.tradeAmountHelp,
                invalid: amountError != null,
                errorMessage: amountError,
                child: PInput(
                  key: const ValueKey('trade-fx-amount'),
                  controller: _fxAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    SignedDecimalInputFormatter(
                      maxDecimals: _fxDigits,
                      signed: false,
                    ),
                  ],
                  // 원 칸(wonUnit)과 같이 단위 꼬리 — 라벨의 단위와 같은 기호(웹과 같다)
                  suffixText: fxUnit,
                  tabularFigures: true,
                  placeholder: '0',
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),
            Padding(
              padding: gutter,
              child: PField(
                label: l.tradeFxFee(fxUnit),
                indicator: PFieldIndicator.optional,
                child: PInput(
                  key: const ValueKey('trade-fx-fee'),
                  controller: _fxFeeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    SignedDecimalInputFormatter(
                      maxDecimals: _fxDigits,
                      signed: false,
                    ),
                  ],
                  // 원 칸(wonUnit)과 같이 단위 꼬리 — 라벨의 단위와 같은 기호(웹과 같다)
                  suffixText: fxUnit,
                  tabularFigures: true,
                  placeholder: '0',
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),
            Padding(
              padding: gutter,
              child: PField(
                label: l.tradeFxRate,
                // 처음 값이 줄의 환율이면 그렇게 알린다 — 줄이 없으면 칸이 비어 열려 직접 넣는다(웹 AssetTradeStep 과 같은 두 벌)
                description: _fxLine != null
                    ? l.tradeFxRateHelpFromLine(_fxCurrency)
                    : l.tradeFxRateHelpNoLine(_fxCurrency),
                invalid: fxRateError != null,
                errorMessage: fxRateError,
                child: PInput(
                  key: const ValueKey('trade-fx-rate'),
                  controller: _fxRateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [
                    SignedDecimalInputFormatter(maxDecimals: 6, signed: false),
                  ],
                  tabularFigures: true,
                  placeholder: l.assetExchangeRateHint(_fxCurrency),
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),
          ] else ...[
            Padding(
              padding: gutter,
              child: PField(
                label: l.tradeAmount,
                description: l.tradeAmountHelp,
                invalid: amountError != null || _amountLimit.over,
                errorMessage: _amountLimit.over
                    ? l.amountTooLarge
                    : amountError,
                child: PInput(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: _amountLimit.formatters,
                  suffixText: wonUnit(),
                  tabularFigures: true,
                  placeholder: '0',
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),

            Padding(
              padding: gutter,
              child: PField(
                label: l.tradeFee,
                indicator: PFieldIndicator.optional,
                invalid: _feeLimit.over,
                errorMessage: _feeLimit.over ? l.amountTooLarge : null,
                child: PInput(
                  controller: _feeCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: _feeLimit.formatters,
                  suffixText: wonUnit(),
                  tabularFigures: true,
                  placeholder: '0',
                ),
              ),
            ),
            const SizedBox(height: PSpacing.x4),
          ],

          // 거래 일시 — 날짜 칸 + 시각 칸 짝(웹과 같은 자리: 금액 · 수수료 · 환율 뒤, 메모 앞). 한 줄에 안 들어가면 시각 칸이 다음 줄로
          Padding(
            padding: gutter,
            child: DateTimeFields(
              key: _dateErrorKey,
              label: l.tradeDateTime,
              dateName: l.tradeDateFieldName,
              timeName: l.tradeTimeFieldName,
              dateText: dayText,
              timeText: timeText,
              errorMessage: dateError,
              onDate: _pickTradeDay,
              onTime: _pickTradeTime,
            ),
          ),
          const SizedBox(height: PSpacing.x4),

          Padding(
            padding: gutter,
            child: PField(
              label: l.tradeMemo,
              indicator: PFieldIndicator.optional,
              child: PInput(
                controller: _memoCtrl,
                placeholder: l.tradeMemoPlaceholder,
              ),
            ),
          ),
          const SizedBox(height: PSpacing.x4),

          // 저장하고 놀라지 않게 예수금과 손익을 먼저 보여 준다 — 키-값 줄.
          PList(
            semanticLabel: l.tradePreview,
            children: [
              // 달러 예수금 결제(2-C) — 거래 후 달러 예수금(아래 작게 거래 전) · 원화 환산(서버 계산, 아래 작게 수수료)
              if (_viaFx) ...[
                PListItem(
                  title: l.tradeFxAfter(fxName),
                  suffix: fxAfter == null
                      ? Text(
                          '—',
                          textAlign: TextAlign.end,
                          style: value(c.fgNeutral),
                        )
                      : _moneyValue(
                          (
                            main: formatFxAmount(fxAfter, _fxCurrency),
                            approx: l.tradeFxBefore(
                              formatFxAmount(_preview?.fxBefore, _fxCurrency),
                            ),
                          ),
                          value(fxCritical ? c.fgCritical : c.fgNeutral),
                          subStyle,
                        ),
                ),
                PListItem(
                  title: l.tradeFxKrw,
                  suffix: _preview?.amountKrw == null
                      ? Text(
                          '—',
                          textAlign: TextAlign.end,
                          style: value(c.fgNeutral),
                        )
                      : _moneyValue(
                          (
                            main: krwSigned(
                              _preview!.amountKrw!,
                              false,
                              unit: true,
                            ),
                            // 원화 거래대금은 수수료를 뺀 값이다(서버 amountKrw) — 수수료는 아래 작게 따로 둔다. "포함 · 뺌" 을
                            // 붙이면 위 숫자가 수수료를 품은 값처럼 읽혔다(QA D1, 웹 trade.feeKrwInline 과 같다)
                            approx: (_preview!.feeKrw ?? 0) > 0
                                ? l.tradeFxFeeKrw(
                                    krwSigned(
                                      _preview!.feeKrw!,
                                      false,
                                      unit: true,
                                    ),
                                  )
                                : null,
                          ),
                          value(c.fgNeutral),
                          subStyle,
                        ),
                ),
              ] else
                PListItem(
                  title: _viaCash ? l.tradeCashAfter : l.tradeSettlementDelta,
                  // 서버가 아직 답하기 전에는 자리만 잡아 둔다 — 틀린 값을 잠깐 보여 주느니 낫다.
                  suffix: (_cashAfter == null || _cashDelta == null)
                      ? Text(
                          '—',
                          textAlign: TextAlign.end,
                          style: value(c.fgNeutral),
                        )
                      : _moneyValue(
                          _viaCash ? cashParts : settlementParts,
                          value(critical ? c.fgCritical : c.fgNeutral),
                          subStyle,
                        ),
                ),
              if (realized != null)
                PListItem(
                  title: l.tradeRealizedPreview,
                  suffix: Text(
                    krwSigned(
                      realized.abs(),
                      false,
                      sign: realized > 0 ? '+' : kMinus,
                      unit: true,
                    ),
                    textAlign: TextAlign.end,
                    style: value(c.fgNeutral),
                  ),
                ),
            ],
          ),
          // 예수금이 모자라면 결제 계좌에서 그만큼 끌어온다 — 이체가 한 건 생긴다는 걸 미리 알린다.
          if (_fundingAmount > 0)
            Padding(
              padding: gutter.copyWith(top: PSpacing.x2),
              child: PText(
                // 문장 안 — "$900(약 1,170,000원)"
                l.tradeFundingNotice(
                  fundingParts.approx == null
                      ? fundingParts.main
                      : '${fundingParts.main}(${fundingParts.approx})',
                ),
                style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
              ),
            ),
          // 저장하면 달러 예수금 줄이 새로 생긴다(2-C) — 줄이 없던 계좌의 첫 달러 결제
          if (_viaFx && (_preview?.fxLineCreated ?? false))
            Padding(
              padding: gutter.copyWith(top: PSpacing.x2),
              child: PText(
                l.tradeFxLineCreated(fxName),
                style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
              ),
            ),
          if (!_isSell && critical)
            Padding(
              padding: gutter.copyWith(top: PSpacing.x2),
              child: PText(
                _viaFx ? l.tradeFxNegative(fxName) : l.tradeInsufficientCash,
                style: PTypography.t3.copyWith(color: c.fgCritical),
              ),
            ),
          const SizedBox(height: PSpacing.x2),
        ],
      ),
      footer: [
        // 고른 쪽을 따라 [매수 기록] / [매도 기록] — 무엇을 하는지 알게(button.md 206, 웹 trade.actionBuy · actionSell 과 같은 말)
        PButton(
          label: _isSell ? l.tradeRecordSell : l.tradeRecordBuy,
          size: PButtonSize.large,
          loading: _submitting,
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}

/// 미리보기 줄 값 — 외화면 아래 작게 "약 …원"(상세 예수금 줄과 같은 모양, I-13).
Widget _moneyValue(
  ({String main, String? approx}) parts,
  TextStyle mainStyle,
  TextStyle approxStyle,
) {
  final main = Text(parts.main, textAlign: TextAlign.end, style: mainStyle);
  if (parts.approx == null) return main;
  return PListValue(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        main,
        Text(parts.approx!, textAlign: TextAlign.end, style: approxStyle),
      ],
    ),
  );
}
