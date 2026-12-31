import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:groo_damda_app/shared/forms/left_save_notice.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/amount_input_formatter.dart';
import 'package:groo_damda_app/core/format/amount_limit_guard.dart';
import 'package:groo_damda_app/core/format/amount_limits.dart';
import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/patch.dart';
import 'package:groo_damda_app/core/settings/hide_amounts_unlock_dialog.dart';
import 'package:groo_damda_app/core/settings/hide_amounts_unlock_step.dart';
import 'package:groo_damda_app/core/sync/keep_alive_refresh.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_krw.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_currency_fields.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_parts.dart';
import 'package:groo_damda_app/features/asset/presentation/holding_format.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/gold_add_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/institution_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/picker_sheet.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/stocks/application/live_prices.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/brand/bank_colors.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/scroll/reveal_below_fog.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';

export 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart'
    show showInvestmentAddDialog, showInvestmentEditDialog;

/// 투자에 노출되는 브랜드만 평탄화 (증권사 + 가상자산거래소).
List<BankEntry> get _investBrands => [
  for (final cat in investCategories) ...?bankEntriesByCategory[cat],
];

/// 편집 중 보유 1행 — 도메인 값 + 리스트가 바뀌어도 유지되는 위젯 key.
/// 이름 인라인 수정·행 삭제에도 입력 State 가 엉키지 않게 한다 (front `EditHolding.key` 미러).
typedef _EditRow = ({String key, AssetHolding holding});

/// 편집 중 외화 예수금 1줄(2-C) — 보유 줄과 같은 까닭으로 위젯 key 를 따로 든다.
typedef _FxEditRow = ({String key, FxCashLine line});

int _editRowSeq = 0;
String _nextRowKey() => 'eh-${++_editRowSeq}';

/// 투자 추가/수정 폼의 몸 — design `AssetEditDialog`(group='invest', tossapi5) 미러. 표면(시트 · 단계)은 `asset_form_sheet.dart` 가 쥔다.
/// 칸 차례: 증권사 · 거래소 → 별칭 → 보유 종목 → 예수금(늘) → 평가금액 합계(보유 있을 때 · 읽기 전용) → 통화(+ 환율) → 메모 →
/// 체크 줄 둘. 보유 종목은 연동(종목 검색 → 현재가 × 수량) · 직접(이름 + 평가액). 저장하면 보유 전체를 교체한다.
///
/// 저장 본문(payload) · 요청 · 무효화는 이 폼이 처음부터 해 온 그대로다.
class InvestmentAddBody extends ConsumerStatefulWidget {
  const InvestmentAddBody({
    super.key,
    required this.edit,
    required this.probe,
    this.onBack,
  });

  final Asset? edit;
  final AssetFormProbe probe;
  final VoidCallback? onBack;

  @override
  ConsumerState<InvestmentAddBody> createState() => _InvestmentAddBodyState();
}

class _InvestmentAddBodyState extends ConsumerState<InvestmentAddBody> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _memoCtrl;
  late final TextEditingController _cashCtrl;

  /// 예수금 칸을 연 때의 글 — 보유가 있는 자산은 칸을 고쳤을 때만 `cashBalance` 를 싣는다(아래 [_save]).
  late final String _initialCashText;

  /// 예수금 부호(부호 단추) — 예수금은 마이너스가 정상이다(미수 · 매수 대금). 칸에는 절댓값만 든다(input.md 음수를 받는 금액).
  late bool _cashNegative;
  late final bool _initialCashNegative;
  late final TextEditingController _fxRateCtrl;

  /// 평가금액 합계 칸(읽기 전용) — 보유 · 시세가 바뀔 때마다 build 가 글을 바꾼다(QA D1).
  final TextEditingController _totalCtrl = TextEditingController();

  /// 사용자가 고른 통화. `null` 이면 아직 아무것도 안 골랐다.
  String? _currencyPick;

  /// 이 폼이 지금 쓰는 통화 — **고른 값 > 이 자산의 값 > 설정의 기본 통화**(D7).
  ///
  /// 기본 통화를 `initState` 에서 굳히면 안 된다. `/me/preferences` 는 설정 화면을
  /// 안 들른 세션에서 이 폼보다 늦게 도착해서, 초기값으로 받으면 첫 렌더의 원화에
  /// 잠긴 채 열린다. `build` 가 구독해 두고 저장할 때까지 매번 여기서 읽는다.
  ///
  /// 기본 통화는 **새 자산에만** 흘린다. 기존 자산에까지 쓰면 기본 통화를 USD 로
  /// 바꾼 순간 원화 자산이 전부 USD 로 열리고, 그대로 저장만 해도 통화가 바뀐다 —
  /// 고치라고 만든 칸이 고장을 내는 쪽이다. 통화가 안 적힌 옛 자산도 원화로 연다
  /// (웹 `Asset.currency` 는 non-null 이라 그쪽엔 없는 갈래다).
  String get _currency =>
      _currencyPick ??
      (widget.edit != null
          ? (widget.edit!.currency ?? kDefaultCurrency)
          : ref.read(defaultCurrencyProvider));
  late String _brand;
  late bool _includeInTotal;
  late bool _hideAmount;
  late List<_EditRow> _rows;

  /// 외화 예수금 줄(2-C) — 보유와 따로 저장한다(`fxCash`). 이 화면이 그 칸의 주인이라 수정 때 늘 싣는다.
  late List<_FxEditRow> _fxRows;
  bool _submitting = false;
  bool _failed = false;

  /// 마지막 저장 실패의 서버 코드 — Callout 고정 글을 가르는 데만 쓴다(서버 원문은 내지 않는다).
  String? _failCode;
  final _errorKey = GlobalKey();

  /// [추가] · [저장] 을 한 번이라도 눌렀나 — 필수 칸(별칭)의 안내는 이때부터 보인다.
  bool _showErrors = false;
  final _nameFocus = FocusNode();

  /// 같은 시트가 "금액 보기 인증" 단계인가 — 칸에 쓴 값은 이 State 가 그대로 쥐고 있다.
  bool _unlocking = false;

  late final String _initialSignature;
  late final bool Function() _dirtyProbe;

  bool get _isEdit => widget.edit != null;

  Iterable<AssetHolding> get _holdings => _rows.map((r) => r.holding);

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    // 새 자산은 2단계 첫 칸에 초점(웹 focusFirstField) — 시트 컨테이너가 처음 초점을 가져가므로 그려진 뒤 직접 준다.
    // 수정은 키보드 없이 표면
    if (widget.edit == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
    }
    // 기관이 없는 자산은 비워 둔다 — 첫 기관으로 채우면 고치기만 해도 엉뚱한 기관이 저장된다. 새 자산만 첫 항목이 기본이다.
    // 저장된 기관 이름은 목록에 없어도 그대로 둔다(웹과 같다) — 첫 기관으로 바꾸면 고치기만 해도 기관이 바뀐다.
    // 기관이 없는 자산은 빈 칸이다. 새 자산만 첫 항목이 기본이다.
    _brand = e == null ? _investBrands.first.name : (e.institution ?? '');
    // 별칭 — 사용자가 지은 이름을 보존한다. 저장 때 기관명으로 덮으면
    // "금 현물" 같은 이름이 "NH투자" 로 사라진다(웹 AssetEditDialog 미러).
    _nameCtrl = TextEditingController(text: e?.assetName ?? '');
    _memoCtrl = TextEditingController(text: e?.memo ?? '');
    // 예수금 — 보유가 있어도 칸을 보인다(2026-12-03 사용자 결정). 서버가 예수금을 따로 내린다(`cashBalance`).
    // 옛 서버라 없으면, 보유 없는 자산만 balance(= 예수금)로 채운다 — 보유가 있으면 balance 는 평가액을 더한 총액이다.
    // 새 자산은 빈 칸이다.
    // 부호는 단추가 들고 칸에는 절댓값만 — 저장된 음수를 한 글자 고쳐도 부호가 남는다.
    final initialCash = e == null
        ? null
        : (e.cashBalance ??
              (e.holdings.isEmpty && (e.tossSymbol?.isEmpty ?? true)
                  ? e.balance
                  : null) ??
              0);
    _cashCtrl = TextEditingController(
      text: initialCash == null ? '' : initialAmountText(initialCash.abs()),
    );
    _initialCashText = _cashCtrl.text;
    _cashNegative = (initialCash ?? 0) < 0;
    _initialCashNegative = _cashNegative;
    _fxRateCtrl = TextEditingController(
      text: e?.exchangeRate != null
          ? groupDecimal(trimExchangeRate(e!.exchangeRate!))
          : '',
    );
    _includeInTotal = e == null ? true : e.isIncludedInTotal == 'Y';
    // 새 자산은 가리지 않는다 — 만들자마자 금액이 안 보이면 잘못 만든 줄 안다.
    _hideAmount = e != null && e.isAmountHidden == 'Y';
    // 기존 보유 복사. 레거시 단일 연동(tossSymbol/tossQuantity)은 보유 1건으로 이관.
    _rows = e == null
        ? []
        : e.holdings.isNotEmpty
        ? [
            for (final h in e.holdings)
              (key: _nextRowKey(), holding: _withBookValue(h)),
          ]
        : (e.tossSymbol?.isNotEmpty ?? false) && e.tossQuantity != null
        ? [
            (
              key: _nextRowKey(),
              holding: AssetHolding(
                linked: true,
                marketCode: e.marketCode,
                tossSymbol: e.tossSymbol,
                quantity: e.tossQuantity?.toString(),
              ),
            ),
          ]
        : [];
    _fxRows = [
      for (final f in e?.fxCash ?? const <FxCashLine>[])
        (key: _nextRowKey(), line: f),
    ];
    _initialSignature = _signature();
    _dirtyProbe = () => _signature() != _initialSignature;
    widget.probe.dirty = _dirtyProbe;
  }

  /// 수동 줄의 평가 칸을 서버 평가와 같은 장부 값([manualHoldingKrw] — holdingValue ?? totalCost)으로 채운다.
  ///
  /// 되살린 줄 · 매매로 생긴 수동 줄은 holdingValue 가 비어 온다. 비운 채 두면 저장이 0 을 실어(서버는 수동 줄에 값을
  /// 반드시 요구한다) 편집만 해도 평가에서 원가만큼 빠졌다. 연 때 채워 두므로 첫 서명에도 들어가 "고쳤음" 으로 잡히지 않는다.
  static AssetHolding _withBookValue(AssetHolding h) =>
      h.linked || h.holdingValue != null
      ? h
      : h.copyWith(holdingValue: manualHoldingKrw(h));

  /// 쓴 값 — 닫기 · 뒤로 가기 전에 "작성한 내용이 사라져요" 를 묻는다. 보유 줄의 위젯 key 는 뺀다.
  String _signature() => [
    _brand,
    _nameCtrl.text,
    _memoCtrl.text,
    _cashCtrl.text,
    _cashNegative,
    _fxRateCtrl.text,
    _currencyPick ?? '',
    _includeInTotal,
    _hideAmount,
    for (final h in _holdings)
      [
        h.linked,
        h.holdingType.name,
        h.holdingName ?? '',
        h.holdingAlias ?? '',
        h.tossSymbol ?? '',
        h.marketCode ?? '',
        h.quantity ?? '',
        h.holdingValue ?? '',
        h.totalCost ?? '',
      ].join('|'),
    for (final f in _fxRows)
      [
        f.line.currency,
        f.line.amount ?? '',
        f.line.exchangeRate ?? '',
      ].join('|'),
  ].join('\u0001');

  @override
  void dispose() {
    if (widget.probe.dirty == _dirtyProbe) widget.probe.dirty = () => false;
    _nameCtrl.dispose();
    _nameFocus.dispose();
    _memoCtrl.dispose();
    _cashCtrl.dispose();
    _fxRateCtrl.dispose();
    _totalCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBrand() async {
    final picked = await showInstitutionPicker(
      context,
      invest: true,
      current: _brand,
    );
    if (picked != null && mounted) setState(() => _brand = picked);
  }

  // ── 보유 종목 상태 조작 ────────────────────────────────────────
  Future<void> _openStockSheet() async {
    final live = _liveEnabled;
    final picked = await showStockAddPicker(
      context,
      // 이미 담은 종목은 숨긴다 — 연동 줄, 그리고 시세가 꺼져 있으면 검색으로 고른 수동 줄도(또 고르면 같은 종목 수동 줄이
      // 둘이 된다). 시세가 켜져 있으면 수동 줄의 종목은 남긴다 — 연동으로 다시 고르면 서버가 한 줄로 합친다(승격).
      excludeSymbols: {
        for (final h in _holdings)
          if ((h.linked || !live) && h.hasStockCode) h.tossSymbol!,
      },
    );
    if (picked == null || !mounted) return;
    final found = picked.found;
    if (found != null) {
      _addLinked(found);
    } else {
      _addManual(picked.manualName ?? '');
    }
  }

  void _addLinked(StockMasterItem s) {
    // 시세 게이트 OFF(비구독·토스 미연결)면 연동해도 평가액을 못 구하므로 수동 항목으로 추가
    // — 사용자가 평가액을 직접 입력해 합계에 반영(사용자 결정).
    if (!_liveEnabled) {
      _addSearchedManual(s);
      return;
    }
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            linked: true,
            // 검색 결과가 시장을 알고 있다 — 여기서 안 담으면 서버는 심볼로 되짚어야 하고,
            // 여러 시장에 걸리는 티커(SPY·IVV 등)는 확정하지 못한다.
            marketCode: s.marketCode,
            exchangeCode: s.exchangeCode,
            tossSymbol: s.symbol,
            quantity: '1',
            // 표시용 마스터 이름 — 서버 응답과 같은 칸이라 저장 전에도 같은 함수(displayName)로 읽는다.
            // 직렬화 시 linked 는 심볼·수량만 전송.
            nameKr: s.nameKr,
            nameEn: s.nameEn,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  /// 검색으로 고른 종목을 수동 줄로 담는다(시세가 꺼져 있을 때). 종목 코드 · 시장코드를 함께 실어 서버가 마스터 이름을
  /// 붙이게 한다(D) — 예전엔 이름만 남기고 코드를 버렸다. 검색은 주식 마스터라 유형은 늘 주식이다(금만 든 자산에서도).
  /// holdingName 은 이 줄의 매매 키라 고른 때의 이름으로 굳히고, 사용자가 이름을 고치면 별칭으로 간다.
  void _addSearchedManual(StockMasterItem s) {
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            holdingType: AssetHoldingType.stock,
            holdingName: pickStockName(
              nameKr: s.nameKr,
              nameEn: s.nameEn,
              symbol: s.symbol,
            ),
            marketCode: s.marketCode,
            exchangeCode: s.exchangeCode,
            tossSymbol: s.symbol,
            nameKr: s.nameKr,
            nameEn: s.nameEn,
            holdingValue: 0,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  void _addManual(String name) {
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            holdingType: _manualHoldingType,
            holdingName: name,
            holdingValue: 0,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  /// 금 추가 — KRX 금시장 상품을 고르면 연동 줄(시세 × g), "직접 입력" 이면 종전 수동 금 줄([_addTyped]).
  /// 이미 연동 줄로 담은 상품은 시트에서 뺀다(종목 추가와 같다).
  Future<void> _openGoldSheet() async {
    final linkable = _goldLiveEnabled;
    final picked = await showGoldAddPicker(
      context,
      excludeSymbols: {
        for (final h in _holdings)
          if (h.linked &&
              h.holdingType == AssetHoldingType.gold &&
              h.hasStockCode)
            h.tossSymbol!,
      },
      linkable: linkable,
    );
    if (picked == null || !mounted) return;
    final product = picked.product;
    if (product == null) {
      _addTyped(AssetHoldingType.gold);
    } else if (linkable) {
      _addLinkedGold(product);
    } else {
      _addGoldByName(product);
    }
  }

  /// 금현물 연동 줄 — 서버 계약 `{holdingType: GOLD, linked: true, marketCode: KRX_GOLD, tossSymbol, quantity(g)}`.
  /// 이름 · 평가액은 싣지 않는다(서버가 마스터 이름 · g 당 시세 × g 로 정한다). 수량은 주식처럼 1 로 열고 g 로 고친다.
  void _addLinkedGold(StockMasterItem s) {
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            holdingType: AssetHoldingType.gold,
            linked: true,
            marketCode: s.marketCode,
            exchangeCode: s.exchangeCode,
            tossSymbol: s.symbol,
            quantity: '1',
            // 표시용 마스터 이름 — 저장 요청에는 싣지 않는다(연동 줄은 코드 · 수량만)
            nameKr: s.nameKr,
            nameEn: s.nameEn,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  /// 금 시세 연결이 없을 때 고른 상품 — 연동 줄로 담으면 평가액이 영영 "—" 라 수동 금 줄로 담는다(주식의
  /// [_addSearchedManual] 과 같은 결정). 수동 금 줄에는 종목 코드를 실을 수 없어(서버 400) 고른 때의 이름만 남긴다.
  void _addGoldByName(StockMasterItem s) {
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            holdingType: AssetHoldingType.gold,
            holdingName: pickStockName(
              nameKr: s.nameKr,
              nameEn: s.nameEn,
              symbol: s.symbol,
            ),
            holdingValue: 0,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  /// 코인은 검색 대상이 아니다(토스·마스터 모두 미제공) — 빈 행으로만 담는다. 금은 [_openGoldSheet] 가 상품을 고르게 한다.
  /// 기관이 보유 유형을 정한다 — 증권사에서 코인을, 금거래소에서 주식을 담을 일은 없다(증권사의 금은 [_manualAddTypes]).
  /// 모르는 기관(구버전 데이터·직접 입력)이면 종전대로 셋 다 열어 둔다.
  String? get _brandHoldingType {
    for (final e in bankEntries) {
      if (e.name == _brand) return categoryHoldingType[e.category];
    }
    return null;
  }

  bool get _allowStock =>
      _brandHoldingType == null || _brandHoldingType == 'STOCK';

  /// 손으로 추가하는 보유의 유형.
  ///
  /// 기관이 정해져 있으면 그 카테고리를 따른다(상품거래소=금, 코인거래소=코인).
  /// 기관을 안 골랐으면 **이미 담아 둔 보유**를 본다 — 금만 있는 자산에 항목을
  /// 추가했는데 주식으로 저장되면 단위가 "주" 로 나오고 유형 분리가 무의미해진다.
  /// 둘 다 단서가 없을 때만 주식이다.
  AssetHoldingType get _manualHoldingType {
    switch (_brandHoldingType) {
      case 'GOLD':
        return AssetHoldingType.gold;
      case 'CRYPTO':
        return AssetHoldingType.crypto;
      case 'STOCK':
        return AssetHoldingType.stock;
      default:
        final types = _rows.map((r) => r.holding.holdingType).toSet();
        return types.length == 1 ? types.first : AssetHoldingType.stock;
    }
  }

  /// 종목 추가 옆에 두는 유형 단추(금 · 코인). 상품거래소 = 금, 코인거래소 = 코인, 기관 없음 = 금 · 코인.
  /// 증권사도 금은 연다 — KRX 금시장은 증권사 계좌(주식 앱)에서 사는 상품이다. 코인은 증권사에서 담지 않는다.
  /// 이 단추는 [_manualHoldingType](검색 시트 "직접 추가" 줄의 유형 — 증권사면 늘 주식)과 따로다.
  List<AssetHoldingType> get _manualAddTypes {
    switch (_brandHoldingType) {
      case 'GOLD':
        return const [AssetHoldingType.gold];
      case 'CRYPTO':
        return const [AssetHoldingType.crypto];
      case 'STOCK':
        return const [AssetHoldingType.gold];
      default:
        return const [AssetHoldingType.gold, AssetHoldingType.crypto];
    }
  }

  void _addTyped(AssetHoldingType type) {
    setState(() {
      _rows = [
        ..._rows,
        (
          key: _nextRowKey(),
          holding: AssetHolding(
            holdingType: type,
            holdingName: '',
            holdingValue: 0,
            sortOrder: _rows.length,
          ),
        ),
      ];
    });
  }

  /// 달러 예수금 추가 — 원화 투자 자산이고 그 통화 줄이 아직 없을 때만 단추가 보인다(통화당 한 줄, 서버 AST_042).
  bool get _canAddFx =>
      !isForeignCurrency(_currency) &&
      kFxCashCurrencies.any((c) => _fxRows.every((r) => r.line.currency != c));

  void _addFx() {
    final currency = kFxCashCurrencies.firstWhere(
      (c) => _fxRows.every((r) => r.line.currency != c),
    );
    setState(() {
      _fxRows = [
        ..._fxRows,
        (key: _nextRowKey(), line: FxCashLine(currency: currency)),
      ];
    });
  }

  void _updateFx(String key, FxCashLine next) {
    setState(() {
      _fxRows = [
        for (final r in _fxRows)
          if (r.key == key) (key: r.key, line: next) else r,
      ];
    });
  }

  void _removeFx(String key) {
    setState(() {
      _fxRows = [
        for (final r in _fxRows)
          if (r.key != key) r,
      ];
    });
  }

  /// 외화 예수금 줄 중 환율이 비었거나 0 이하인 줄이 있나 — 저장을 막는다(서버 AST_040 과 같은 규칙).
  bool get _fxRateMissing =>
      _fxRows.any((r) => !decimalPositive(r.line.exchangeRate));

  void _updateRow(String key, AssetHolding next) {
    setState(() {
      _rows = [
        for (final r in _rows)
          if (r.key == key) (key: r.key, holding: next) else r,
      ];
    });
  }

  void _removeRow(String key) {
    setState(() {
      _rows = [
        for (final r in _rows)
          if (r.key != key) r,
      ];
    });
  }

  /// 시세 연동 가능 여부 — 증권 구독 + 토스 연결 둘 다여야 실시간 평가가 가능하다.
  bool get _liveEnabled {
    final features = ref.read(myFeaturesProvider).asData?.value;
    return (features?.hasSecurities ?? false) &&
        (features?.hasBrokerConnection ?? false);
  }

  /// 금현물 시세를 받을 수 있나 — 증권 구독 + 금을 주는 증권사 연결(`MyFeatures.hasGoldQuotes`).
  bool get _goldLiveEnabled =>
      ref.read(myFeaturesProvider).asData?.value.hasGoldQuotes ?? false;

  /// 연동 심볼 1주 KRW 환산가 맵 — 게이트 OFF·시세 미확보 심볼은 null.
  ///
  /// 환산 규칙은 [livePricesProvider] 한 곳에 있다 — 자산 목록·상세와 같은 걸 써야
  /// 한 화면에서 총액과 종목별 금액이 어긋나지 않는다(실제로 어긋난 적이 있다).
  Map<String, double?> _unitKrwMap() {
    final symbols = _linkedSymbols();
    // 다시 받는 동안·실패한 동안에도 앞 시세를 쓴다 — 자산 목록·상세와 같은 값을 보여야 한다.
    final live = _livePrices()?.value;
    if (live == null) return const {};
    return {for (final s in symbols) s: live.unitKrw(s)};
  }

  /// 연동 보유의 심볼(정렬) — 게이트(증권 구독 + 연결)가 꺼져 있으면 비어 있다.
  List<String> _linkedSymbols() {
    final features = ref.watch(myFeaturesProvider).asData?.value;
    final gate =
        (features?.hasSecurities ?? false) &&
        (features?.hasBrokerConnection ?? false);
    if (!gate) return const [];
    return {
      for (final h in _holdings)
        if (h.linked && (h.tossSymbol?.isNotEmpty ?? false)) h.tossSymbol!,
    }.toList()..sort();
  }

  /// 보유 미리보기의 시세 조회 — 시세를 쓰지 않으면 null.
  AsyncValue<LivePrices>? _livePrices() {
    final symbols = _linkedSymbols();
    if (symbols.isEmpty) return null;
    return ref.watch(livePricesProvider(livePricesKey(symbols)));
  }

  /// 보유 합계(KRW) — manual 합 + 시세 확보된 linked 합.
  /// **미리보기 표시 전용** — 저장되는 평가액은 서버가 BigDecimal 로 산정한다.
  int _totalOf(Map<String, double?> unitMap, Iterable<AssetHolding> holdings) {
    var total = 0.0;
    for (final h in holdings) {
      if (h.linked) {
        final unit = unitMap[h.tossSymbol];
        if (unit != null) total += unit * h.quantityValue;
      } else {
        total += manualHoldingKrw(h).toDouble();
      }
    }
    return total.round();
  }

  /// [저장] — 숨김을 푸는 저장은 본인 확인을 거친다(QA 22차 #2). 앱은 생체인증이 먼저고, 안 되면 같은 시트의 "금액 보기 인증"
  /// 단계로 바뀐다(I-17 21) — 확인하기 전에는 요청이 나가지 않고, ←(취소)면 저장도 안 한다.
  Future<void> _submit() async {
    if (_submitting) return;
    // 예수금 · 직접 입력한 보유 평가액이 1,000억 위(상한 전에 저장된 옛 값)면 저장하지 않는다 — 칸 아래 오류가 보인다(웹과 같다)
    if (amountTextExceeds(_cashCtrl.text, kBalanceMax) ||
        _holdings.any((h) => !h.linked && manualHoldingKrw(h) > kBalanceMax)) {
      return;
    }
    final nameMissing = _nameCtrl.text.trim().isEmpty;
    // 외화면 환율이 필수다(서버 AST_036, I-13) — 비우면 칸 오류로 막는다.
    if (nameMissing ||
        exchangeRateMissing(_currency, _fxRateCtrl) ||
        _fxRateMissing) {
      setState(() => _showErrors = true);
      if (nameMissing) _nameFocus.requestFocus();
      return;
    }
    if (assetUnhideNeedsConfirm(
      wasHidden: widget.edit?.isAmountHidden == 'Y',
      nowHidden: _hideAmount,
    )) {
      final ok = await tryHideAmountsBiometric(context, ref);
      if (!mounted) return;
      if (!ok) {
        setState(() => _unlocking = true);
        return;
      }
    }
    await _save();
  }

  /// 저장 본문 · 요청 · 무효화 — 이 폼이 처음부터 해 온 그대로다.
  Future<void> _save() async {
    if (_submitting) return;
    final brand = _brand;
    // 별칭은 필수다 — 비어 있으면 _submit 이 막는다.
    final resolvedName = _nameCtrl.text.trim();
    final institution = brand.isEmpty ? null : brand;
    final memo = _memoCtrl.text.trim();
    // 추가만 하고 이름을 안 채운 미연동 행은 버린다 — 이름 빈 미연동은 서버가 400 으로 막는다.
    // 순서는 이 목록의 순서 그대로다 — 서버가 배열 인덱스로 sortOrder 를 매긴다(QA #91).
    // 예전엔 여기서 번호를 다시 매겨 실어 보냈는데, 서버가 그 필드를 안 받아 버려졌다.
    final holdings = [
      for (final h in _holdings)
        if (h.linked || (h.holdingName?.trim().isNotEmpty ?? false)) h,
    ];
    // 평가액은 **서버가** 시세×수량을 BigDecimal 로 산정한다 — 클라이언트 계산값은 보내지 않는다.
    // 예수금은 둘 중 한 키로만 싣는다 — 같은 돈을 두 번 세지 않게(2026-12-03 계약).
    // - 보유가 없으면 `balance`(옛 뜻 총액 = 예수금) — 0 으로 밀면 전량 매도 대금이 사라진다.
    // - 보유가 있으면 `cashBalance`(예수금 기준값). 수정은 칸을 고쳤을 때만 싣는다 — 폼을 연 뒤 매수 · 매도로
    //   움직인 예수금을 연 때의 값으로 되돌리지 않게.
    // 부호는 단추가 정한다 — 0 은 부호 없이 0
    final cash = signedAmountField(_cashCtrl, negative: _cashNegative) ?? 0;
    final cashEdited =
        _cashCtrl.text != _initialCashText ||
        _cashNegative != _initialCashNegative;
    final int? balance = holdings.isEmpty ? cash : null;
    final int? cashBalance = holdings.isNotEmpty && (!_isEdit || cashEdited)
        ? cash
        : null;
    // 외화 예수금 줄 — 금액 · 환율은 문자열 그대로(double 을 거치지 않는다). 금액을 비웠으면 0 이다(음수 허용).
    final fxCash = [
      for (final r in _fxRows)
        FxCashLine(
          rowId: r.line.rowId,
          currency: r.line.currency,
          amount: r.line.amount ?? '0',
          exchangeRate: r.line.exchangeRate,
        ),
    ];
    // 환율은 외화일 때만 보낸다 — 원화로 되돌리면 명시적 null 로 지운다.
    final fxRate = isForeignCurrency(_currency)
        ? double.tryParse(_fxRateCtrl.text.replaceAll(',', ''))
        : null;

    setState(() {
      _failed = false;
      _submitting = true;
    });
    final l = AppLocalizations.of(context);
    final notice = LeftSaveNotice.of(
      context,
      reason: (code) => assetSaveReason(l, code),
    );
    final sheet = PBottomSheet.maybeOf(context)?..setBusy(true);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final repo = await container.read(assetRepositoryProvider.future);
      if (_isEdit) {
        // 메모·통화·환율은 이 화면이 소유한 칸이라 비운 상태 그대로 실어야 지워진다 —
        // 키를 빼면 서버가 옛 값을 지킨다(QA #99).
        //
        // 통화는 이제 이 화면의 칸이다(D1). 종전엔 고르는 자리가 없어 일부러 안 실었다
        // — 안 그러면 웹에서 USD 로 만든 해외 증권계좌가 앱 편집 한 번에 원화가 되고
        // 서버가 환산율까지 1 로 정규화했다(`Asset.normalizeRate`). 이제 화면이
        // 지금 통화를 읽어 와 보여 주므로 그대로 실어도 값이 바뀌지 않는다.
        await repo.update(
          id: widget.edit!.rowId,
          assetName: resolvedName,
          assetType: 'INVESTMENT',
          balance: balance,
          cashBalance: cashBalance,
          currency: _currency,
          exchangeRate: Patch.set(fxRate),
          institution: institution,
          memo: Patch.set(memo.isEmpty ? null : memo),
          isIncludedInTotal: _includeInTotal ? 'Y' : 'N',
          isAmountHidden: _hideAmount ? 'Y' : 'N',
          holdings: holdings,
          // 이 화면이 외화 예수금 칸의 주인이다 — 늘 지금 목록을 싣는다(빈 목록 = 전부 지움)
          fxCash: Patch.set(fxCash),
          silent: true,
        );
      } else {
        // 메모는 생성 화면에도 칸이 있다 — 종전엔 안 실어서, 적어 넣고 저장하면
        // 그대로 사라졌다. 비었으면 키를 빼 서버 기본값(없음)에 맡긴다.
        await repo.create(
          assetName: resolvedName,
          assetType: 'INVESTMENT',
          balance: balance,
          cashBalance: cashBalance,
          currency: _currency,
          exchangeRate: fxRate,
          institution: institution,
          memo: memo.isEmpty ? null : memo,
          isIncludedInTotal: _includeInTotal ? 'Y' : 'N',
          isAmountHidden: _hideAmount ? 'Y' : 'N',
          holdings: holdings,
          fxCash: fxCash.isEmpty ? null : fxCash,
          silent: true,
        );
      }
      // 자산이 하나 늘거나 줄면 순자산·추이·청구·실적이 함께 달라진다 —
      // 전부 별도 조회라 목록만 비우면 옛 값이 남는다.
      invalidateAfterAssetChangeIn(container);
      container.invalidate(investmentValuationMapProvider);
      if (!mounted) return;
      PBottomSheet.of(context).close();
    } on ApiException catch (e) {
      // 폼은 열린 채 쓴 값 · 단계가 남는다 — 실패는 폼 맨 위 Callout 한 문장(우리 글, 서버 글 아님)이 말한다.
      // 고쳐 다시 할 수 있는 코드(AST_036 · AST_037)만 다른 고정 글로 가른다(I-13).
      // 응답만 못 읽었다(서버는 저장했다) — 성공 때와 같은 목록을 비운다(검수 M3)
      if (isUnconfirmedSave(e)) {
        invalidateAfterAssetChangeIn(container);
        container.invalidate(investmentValuationMapProvider);
      }
      if (notice.left(e, mounted: mounted)) {
        notice.show(e, l.assetSaveFailed);
        return;
      }
      setState(() {
        _failed = true;
        _failCode = e.code;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _errorKey.currentContext;
        if (ctx != null && ctx.mounted) revealBelowFog(ctx);
      });
    } finally {
      sheet?.setBusy(false);
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_unlocking) {
      return HideAmountsUnlockStep(
        onBack: () => setState(() => _unlocking = false),
        onVerified: () {
          setState(() => _unlocking = false);
          _save();
        },
      );
    }
    // 설정의 기본 통화가 늦게 도착하면 이 폼을 다시 그린다 — 값은 `_currency` 가
    // 읽는다(고른 값 > 이 자산의 값 > 기본 통화).
    ref.watch(defaultCurrencyProvider);
    final unitMap = _unitKrwMap();
    final total = _totalOf(unitMap, _holdings);
    // 시세를 모르는 연동 줄이 있다(시세를 못 받았거나 · 받는 중이거나 · 시세가 꺼져 있거나 · 그 종목만 시세가 없거나) —
    // 그 줄 평가액을 모르니 합계도 모른다. 0 · 수동 줄만의 부분합이라 하지 않고 "—"(디자인시스템 지시, 웹
    // `holdingsTotalUnknown` 과 같다). 부분합을 보이면 상세의 평가금액과 어긋난다(QA C).
    // 합계는 표시 전용이다 — 저장 본문에 싣지 않는다(보유가 있으면 balance 는 null, 연동 줄은 심볼 · 수량만, 서버가 시세로 셈)
    final totalUnknown = _holdings.any(
      (h) => h.linked && unitMap[h.tossSymbol] == null,
    );
    // 평가금액 합계 칸 — 값이 바뀔 때마다 글을 바꾼다(QA D1). initialValue 는 처음 한 번만 읽혀 칸이 첫 값에 굳었다.
    final totalText = totalUnknown ? '—' : formatAmountInput(total);
    if (_totalCtrl.text != totalText) _totalCtrl.text = totalText;
    final unit = currencyUnit(_currency);
    return AssetFormFrame(
      title: _isEdit
          ? l.assetFormTitleEdit(lowerFirst(l.assetTypeInvestment))
          : l.assetFormTitleAdd(lowerFirst(l.assetTypeInvestment)),
      submitLabel: _isEdit ? l.actionSave : l.calAdd,
      onBack: widget.onBack,
      submitting: _submitting,
      errorMessage: _failed ? assetSaveFailedText(l, _failCode) : null,
      errorKey: _errorKey,
      onSubmit: _submit,
      fields: [
        PickerField(
          label: l.assetBrokerExchange,
          placeholder: l.assetInstitutionPlaceholder,
          value: _brand.isEmpty ? null : _brand,
          onOpen: _pickBrand,
        ),
        AssetNameField(
          controller: _nameCtrl,
          placeholder: l.assetProductPlaceholder,
          errorMessage: _showErrors && _nameCtrl.text.trim().isEmpty
              ? l.assetNicknameRequired
              : null,
          focusNode: _nameFocus,
        ),
        _HoldingsEditor(
          rows: _rows,
          total: total,
          totalUnknown: totalUnknown,
          // 시세를 처음부터 못 받았다 — 연동 보유의 평가액 · 합계가 비어 "평가 0" 처럼 읽히면 안 된다. 그 자리 실패 +
          // [다시 시도](B2a 분할 실패와 같은 꼴, 디자인시스템 판단 5)
          pricesFailure: () {
            final prices = _livePrices();
            if (prices == null || !prices.loadFailed) return null;
            final key = livePricesKey(_linkedSymbols());
            return PResultSection(
              key: const ValueKey('holdings-price-failure'),
              kind: PResultKind.failure,
              size: PResultSize.medium,
              title: l.stocksFailPrice,
              description: l.stocksFailDesc,
              headingLevel: 3,
              placement: PResultPlacement.card,
              primaryAction: PResultAction(
                label: l.actionRetry,
                loading: prices.loadRetrying,
                onPressed: () => ref.invalidate(livePricesProvider(key)),
              ),
            );
          }(),
          unitMap: unitMap,
          allowStock: _allowStock,
          manualAddTypes: _manualAddTypes,
          onAddStock: _openStockSheet,
          onAddGold: _openGoldSheet,
          onAddTyped: _addTyped,
          onChanged: _updateRow,
          onRemove: _removeRow,
          fxRows: _fxRows,
          showFxAdd: _canAddFx,
          onAddFx: _addFx,
          onFxChanged: _updateFx,
          onFxRemove: _removeFx,
          showErrors: _showErrors,
          // 보유 평가 · 매수원가는 외화 계좌에서도 원화다(I-13 길 A) — 칸은 "원" 그대로, 외화 계좌에만 칸 아래 안내
          krwHint: isForeignCurrency(_currency)
              ? l.assetHoldingKrwInputHint
              : null,
        ),
        // 예수금 — 보유가 있어도 늘 보인다(2026-12-03 사용자 결정). 이 칸은 예수금만이다 — 평가금액은 서버가 시세로 따로 셈한다.
        // 보유가 있으면 그 아래 평가금액 합계를 읽기 전용으로 둔다(연동 합계는 원화로 환산한 값이라 단위가 원이다).
        AssetAmountField(
          label: l.assetCashBalance,
          controller: _cashCtrl,
          unit: unit,
          inputKey: const ValueKey('investment-cash'),
          description: _rows.isEmpty ? null : l.assetCashBalanceSeparateHelp,
          onChanged: (_) => setState(() {}),
          signToggle: true,
          negative: _cashNegative,
          onNegativeChanged: (v) => setState(() => _cashNegative = v),
        ),
        if (_rows.isNotEmpty)
          PField(
            label: l.assetHoldingsTotalLabel,
            description: l.assetBalanceAutoHelp,
            child: PInput(
              key: const ValueKey('holdings-total'),
              controller: _totalCtrl,
              readOnly: true,
              suffixText: totalUnknown ? null : wonUnit(),
              tabularFigures: true,
            ),
          ),
        AssetCurrencyFields(
          currency: _currency,
          rateController: _fxRateCtrl,
          onCurrencyChanged: (v) => setState(() => _currencyPick = v),
          showErrors: _showErrors,
        ),
        AssetMemoField(controller: _memoCtrl),
      ],
      checks: AssetCheckRows(
        includeInTotal: _includeInTotal,
        onIncludeInTotal: (v) => setState(() => _includeInTotal = v),
        hideAmount: _hideAmount,
        onHideAmount: (v) => setState(() => _hideAmount = v),
      ),
    );
  }
}

/// 투자의 "보유 종목" 칸(I-17 16) — 머리(칸 이름 + 오른쪽 요약), 종목 추가 줄, 유형 묶음(주식 · 금 · 코인)별 보유 줄.
/// 보유 줄은 이름(연동 = 글 + "연동" 배지 · 직접 = 입력) · 수량 · 평가액(연동 = 읽기 전용 · 직접 = 금액 칸) · 매수원가 · 지우기.
class _HoldingsEditor extends StatelessWidget {
  const _HoldingsEditor({
    required this.rows,
    required this.total,
    this.totalUnknown = false,
    required this.unitMap,
    required this.allowStock,
    required this.manualAddTypes,
    required this.onAddStock,
    required this.onAddGold,
    required this.onAddTyped,
    required this.onChanged,
    required this.onRemove,
    this.krwHint,
    this.pricesFailure,
    this.fxRows = const [],
    this.showFxAdd = false,
    this.onAddFx,
    this.onFxChanged,
    this.onFxRemove,
    this.showErrors = false,
  });

  final List<_EditRow> rows;

  /// 외화 예수금 줄(2-C) — 금 · 코인처럼 제 섹션으로 보유 묶음 아래에 둔다.
  final List<_FxEditRow> fxRows;

  /// [달러 예수금 추가] 단추를 보이나 — 원화 투자 자산이고 그 통화 줄이 없을 때만.
  final bool showFxAdd;
  final VoidCallback? onAddFx;
  final void Function(String key, FxCashLine next)? onFxChanged;
  final ValueChanged<String>? onFxRemove;

  /// [저장] 을 한 번이라도 눌렀나 — 외화 줄 환율 칸 오류를 이때부터 보인다.
  final bool showErrors;

  /// 연동 시세를 처음부터 못 받았을 때 보유 줄 위에 두는 실패 자리(없으면 null).
  final Widget? pricesFailure;

  /// 외화 계좌의 수동 평가액 · 매수원가 칸 아래 안내 "원화로 입력해요"(I-13). 원화 계좌는 null.
  final String? krwHint;
  final int total;

  /// 연동 시세를 못 받아 합계를 모른다 — 머리 요약을 "—" 로.
  final bool totalUnknown;
  final Map<String, double?> unitMap;
  final bool allowStock;
  final List<AssetHoldingType> manualAddTypes;
  final VoidCallback onAddStock;

  /// [금 추가] — 금현물 상품 · 직접 입력을 고르는 시트를 연다.
  final VoidCallback onAddGold;
  final ValueChanged<AssetHoldingType> onAddTyped;
  final void Function(String key, AssetHolding next) onChanged;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    // 외화 예수금의 원화 평가도 같은 칸 안이라 머리 합계에 든다(서버 holdingBalance 범위, 웹 HoldingsEditor 와 같다).
    // 칸이 덜 찬 줄(금액 · 환율 중 하나가 비었다)은 0 으로 센다 — 줄 아래 "약 …원" 도 그때는 없다
    final fxKrw = fxRows.fold<int>(
      0,
      (s, r) => s + (fxKrwEstimate(r.line.amount, r.line.exchangeRate) ?? 0),
    );
    return PField(
      label: l.assetHoldings,
      headerTrailing: Text(
        keepAll(
          totalUnknown
              ? l.assetHoldingsSummaryUnknown(rows.length)
              : l.assetHoldingsSummary(rows.length, krwWithUnit(total + fxKrw)),
        ),
        semanticsLabel: totalUnknown
            ? l.assetHoldingsSummaryUnknown(rows.length)
            : l.assetHoldingsSummary(rows.length, krwWithUnit(total + fxKrw)),
        textAlign: TextAlign.end,
        // 머리 값 글 — slider.yaml headerValue(t5 · 700 · fg-neutral · 고른 숫자 모양)
        style: PTypography.t5.copyWith(
          color: c.fgNeutral,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x2,
        children: [
          // 종목 추가 — 주식은 검색 시트, 금은 금현물 상품 · 직접 입력을 고르는 시트, 코인은 검색 대상이 아니라 직접 추가로만
          // 담는다(토스 · 마스터 모두 미제공).
          // 기관이 유형을 정한다 — 증권사면 종목 · 금(KRX 금시장은 증권사 계좌에서 산다), 코인 단추는 없다.
          if (allowStock || manualAddTypes.isNotEmpty || showFxAdd)
            Wrap(
              spacing: PSpacing.x2,
              runSpacing: PSpacing.x2,
              children: [
                if (allowStock)
                  PButton(
                    label: l.assetAddStock,
                    variant: PButtonVariant.neutralOutline,
                    size: PButtonSize.small,
                    prefixIcon: LucideIcons.plus,
                    onPressed: onAddStock,
                  ),
                for (final type in manualAddTypes)
                  PButton(
                    label: type == AssetHoldingType.gold
                        ? l.assetHoldingAddGold
                        : l.assetHoldingAddCrypto,
                    variant: PButtonVariant.neutralOutline,
                    size: PButtonSize.small,
                    prefixIcon: LucideIcons.plus,
                    onPressed: type == AssetHoldingType.gold
                        ? onAddGold
                        : () => onAddTyped(type),
                  ),
                // 달러 예수금(2-C) — 금 · 코인 단추와 같은 모양. 종목이 아니라 예수금이라 기관 유형과 무관하다.
                if (showFxAdd)
                  PButton(
                    label: l.assetFxCashAddUsd,
                    variant: PButtonVariant.neutralOutline,
                    size: PButtonSize.small,
                    prefixIcon: LucideIcons.plus,
                    onPressed: onAddFx,
                  ),
              ],
            ),
          ?pricesFailure,
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PSpacing.x0_5),
              child: Text(
                keepAll(
                  allowStock
                      ? l.assetHoldingsEmptyEdit
                      // 금만 담는 기관(상품거래소) — 금은 상품을 고르면 시세로 평가한다
                      : manualAddTypes.length == 1 &&
                            manualAddTypes.single == AssetHoldingType.gold
                      ? l.assetHoldingsEmptyGold
                      : l.assetHoldingsEmptyManual,
                ),
                semanticsLabel: allowStock
                    ? l.assetHoldingsEmptyEdit
                    // 금만 담는 기관(상품거래소) — 금은 상품을 고르면 시세로 평가한다
                    : manualAddTypes.length == 1 &&
                          manualAddTypes.single == AssetHoldingType.gold
                    ? l.assetHoldingsEmptyGold
                    : l.assetHoldingsEmptyManual,
                style: PTypography.t4.copyWith(color: c.fgNeutralSubtle),
              ),
            )
          else
            // 유형별 섹션 — 해당 유형이 없으면 섹션 자체를 그리지 않는다. 라벨과 목록은 한 묶음이라 유형이 하나뿐이어도 어떤 단위인지 드러난다.
            for (final type in AssetHoldingType.values)
              if (rows.any((r) => r.holding.holdingType == type))
                Column(
                  // 다른 유형 섹션이 사라져도 이 섹션의 행 State(입력 중 값)가 유지되도록.
                  key: ValueKey(type),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PListHeader(
                      title: holdingTypeLabel(l, type),
                      headingLevel: 3,
                      inset: 0,
                    ),
                    for (final r in rows)
                      if (r.holding.holdingType == type)
                        _HoldingEditRow(
                          key: ValueKey(r.key),
                          holding: r.holding,
                          unitKrw: r.holding.linked
                              ? unitMap[r.holding.tossSymbol]
                              : null,
                          onChanged: (next) => onChanged(r.key, next),
                          onRemove: () => onRemove(r.key),
                          krwHint: krwHint,
                        ),
                  ],
                ),
          // 외화 예수금 섹션(2-C) — 금 · 코인 섹션과 같은 머리(PListHeader h3 · inset 0) + 줄. 보유가 없어도 줄이 있으면 보인다.
          if (fxRows.isNotEmpty)
            Column(
              key: const ValueKey('fx-cash-section'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PListHeader(
                  title: fxCashLabel(l, fxRows.first.line.currency),
                  headingLevel: 3,
                  inset: 0,
                ),
                for (final r in fxRows)
                  _FxCashEditRow(
                    key: ValueKey(r.key),
                    line: r.line,
                    showErrors: showErrors,
                    onChanged: (next) => onFxChanged?.call(r.key, next),
                    onRemove: () => onFxRemove?.call(r.key),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 외화 예수금 편집 1줄(2-C) — 머리(통화 "$ USD" + 지우기) · 금액(통화 단위, 음수 허용, 아래 "약 …원") · 환율.
/// 보유 줄([_HoldingEditRow])과 같은 간격 · 같은 칸(Field + Input)이다. 평가손익 · 매수원가는 없다 — 돈이 그 줄에 있을 뿐이다.
class _FxCashEditRow extends StatefulWidget {
  const _FxCashEditRow({
    super.key,
    required this.line,
    required this.onChanged,
    required this.onRemove,
    this.showErrors = false,
  });
  final FxCashLine line;
  final ValueChanged<FxCashLine> onChanged;
  final VoidCallback onRemove;
  final bool showErrors;

  @override
  State<_FxCashEditRow> createState() => _FxCashEditRowState();
}

class _FxCashEditRowState extends State<_FxCashEditRow> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _rateCtrl;

  /// 금액 부호(부호 단추) — 외화 예수금은 마이너스가 정상이다. 칸에는 절댓값만 든다(input.md 음수를 받는 금액).
  late bool _negative;

  @override
  void initState() {
    super.initState();
    // 서버 값은 이미 뒤 0 을 뗀 문자열이다(decimalStringFromJson) — 부호는 단추로 떼어 두고 쉼표만 찍어 띄운다(쓰는 동안과 같은 모양)
    final amount = (widget.line.amount ?? '').trim();
    _negative = amount.startsWith('-') || amount.startsWith(kMinus);
    _amountCtrl = TextEditingController(
      text: groupDecimal(_negative ? amount.substring(1) : amount),
    );
    _rateCtrl = TextEditingController(
      text: groupDecimal(widget.line.exchangeRate ?? ''),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  int get _digits => fxCurrencyDigits(widget.line.currency);

  /// 칸의 절댓값에 부호를 씌운 요청 글 — 0 은 부호 없이 0, 비었으면 null.
  String? _signedAmount(String text, bool negative) {
    final abs = signedDecimalText(text, maxDecimals: _digits);
    if (abs == null) return null;
    final zero = !abs.contains(RegExp('[1-9]'));
    return negative && !zero ? '-$abs' : abs;
  }

  void _setNegative(bool negative) {
    setState(() => _negative = negative);
    widget.onChanged(
      widget.line.copyWith(amount: _signedAmount(_amountCtrl.text, negative)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final line = widget.line;
    final unit = currencySymbol(line.currency);
    final label = fxCashLabel(l, line.currency);
    final krw = fxKrwEstimate(line.amount, line.exchangeRate);
    final rateInvalid =
        widget.showErrors && !decimalPositive(line.exchangeRate);

    final amountField = PField(
      label: l.assetFxCashAmount(unit),
      // 원화 어림 — 서버와 같은 식 round(금액 × 환율) HALF_UP(정수 십진 셈). 저장된 값은 서버 krwValue 다
      description: krw == null
          ? null
          : l.fxApproxKrw(krwSigned(krw, false, unit: true)),
      // 음수가 정상이다 — iOS 숫자 · 소수 자판엔 빼기 키가 없어 부호는 앞의 부호 단추가 든다(칸에는 절댓값만)
      child: PInput(
        controller: _amountCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          SignedDecimalInputFormatter(maxDecimals: _digits, signed: false),
        ],
        placeholder: '0',
        tabularFigures: true,
        signToggle: true,
        negative: _negative,
        onNegativeChanged: _setNegative,
        onChanged: (v) => widget.onChanged(
          line.copyWith(amount: _signedAmount(v, _negative)),
        ),
      ),
    );
    final rateField = PField(
      label: l.assetExchangeRate,
      invalid: rateInvalid,
      errorMessage: rateInvalid ? l.assetExchangeRateRequired : null,
      child: PInput(
        controller: _rateCtrl,
        invalid: rateInvalid,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [
          SignedDecimalInputFormatter(maxDecimals: 6, signed: false),
        ],
        placeholder: l.assetExchangeRateHint(line.currency),
        tabularFigures: true,
        onChanged: (v) => widget.onChanged(
          line.copyWith(exchangeRate: signedDecimalText(v, maxDecimals: 6)),
        ),
      ),
    );
    // 글자가 커지면 두 칸을 아래 위로 쌓는다(보유 줄과 같다)
    final wide = MediaQuery.textScalerOf(context).scale(16) <= 24;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PSpacing.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x3,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: PSpacing.x2,
            children: [
              Expanded(
                child: Text(
                  '$unit ${line.currency}',
                  style: PTypography.t5.copyWith(
                    color: c.fgNeutral,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              PButton.icon(
                icon: LucideIcons.trash2,
                semanticLabel: l.assetHoldingRemoveOf(label),
                variant: PButtonVariant.ghost,
                ghostColor: PButtonGhostColor.neutralSubtle,
                size: PButtonSize.small,
                onPressed: widget.onRemove,
              ),
            ],
          ),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: PSpacing.x3,
              children: [
                Expanded(flex: 3, child: amountField),
                Expanded(flex: 2, child: rateField),
              ],
            )
          else ...[
            amountField,
            rateField,
          ],
        ],
      ),
    );
  }
}

/// 보유 종목 편집 1행 — 연동: 이름·배지 + 수량 + 평가액(시세 계산, 읽기 전용) /
/// 미연동: 이름 입력 + 수량(선택) + 평가액 입력. 매수원가(실현손익의 기준)와 지우기.
class _HoldingEditRow extends StatefulWidget {
  const _HoldingEditRow({
    super.key,
    required this.holding,
    required this.unitKrw,
    required this.onChanged,
    required this.onRemove,
    this.krwHint,
  });
  final AssetHolding holding;

  /// 외화 계좌에서만 — 수동 평가액 · 매수원가 칸 아래 "원화로 입력해요".
  final String? krwHint;
  final double? unitKrw; // 연동 1주 KRW 환산가 (미확보 시 null)
  final ValueChanged<AssetHolding> onChanged;
  final VoidCallback onRemove;

  @override
  State<_HoldingEditRow> createState() => _HoldingEditRowState();
}

class _HoldingEditRowState extends State<_HoldingEditRow> {
  late final TextEditingController _qtyCtrl;
  // 미연동 전용 — 이름·평가액 직접 입력.
  late final TextEditingController _nameCtrl;
  late final TextEditingController _valueCtrl;
  late final TextEditingController _costCtrl;

  /// 연동 줄의 평가액(읽기 전용) — 시세가 바뀔 때마다 글만 바꾼다.
  final TextEditingController _linkedValueCtrl = TextEditingController();

  /// 1,000억을 넘겨 입력을 막았나(평가액 · 매수원가) — 칸 아래 오류를 띄우고 다음 유효한 입력에서 걷는다.
  late final _valueLimit = AmountLimitGuard(
    _valueCtrl,
    max: kBalanceMax,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
  late final _costLimit = AmountLimitGuard(
    _costCtrl,
    max: kBalanceMax,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  /// 이름 칸이 별칭을 고치나 — 종목 코드가 있는 수동 줄(검색으로 고른 주식)이거나, 이미 별칭이 붙은 줄. 이때 holdingName 은
  /// 매매 짝 키라 그대로 두고 고친 이름은 holdingAlias 로 간다(서버 계약). 코드 · 별칭이 없는 직접 입력 줄 · 금 · 코인은
  /// 종전대로 holdingName 을 고친다 — 그 이름이 곧 그 줄의 이름이자 키라 고칠 수 있어야 한다(오타 등). 연 때 한 번 정한다.
  late final bool _aliasMode;

  /// 연 때의 별칭 — 이름 칸을 비우거나 기본 이름으로 되돌리면 이것이 있을 때만 해제("")를 싣는다.
  late final String? _initialAlias;

  @override
  void initState() {
    super.initState();
    final h = widget.holding;
    // 입력 중 '3.' 같은 중간 상태는 controller 가 들고 있으므로 모델에서 되쓰지 않는다.
    // 수량은 이미 문자열이라 그대로 띄운다 — 숫자를 거치면 소수 표기가 흔들린다.
    _qtyCtrl = TextEditingController(text: groupDecimal(h.quantity ?? ''));
    _initialAlias = h.holdingAlias;
    _aliasMode =
        !h.linked &&
        (h.hasStockCode || (h.holdingAlias?.trim().isNotEmpty ?? false));
    _nameCtrl = TextEditingController(
      text: _aliasMode ? h.displayName : (h.holdingName ?? ''),
    );
    _valueCtrl = TextEditingController(
      text: initialAmountText(manualHoldingKrw(h)),
    );
    // 매수원가 — 비어 있으면 안 보내고 서버가 기존 값을 잇는다.
    _costCtrl = TextEditingController(
      text: h.totalCost != null && h.totalCost! > 0
          ? initialAmountText(h.totalCost)
          : '',
    );
  }

  @override
  void dispose() {
    _valueLimit.dispose();
    _costLimit.dispose();
    _qtyCtrl.dispose();
    _nameCtrl.dispose();
    _valueCtrl.dispose();
    _costCtrl.dispose();
    _linkedValueCtrl.dispose();
    super.dispose();
  }

  void _onQtyChanged(String v) =>
      widget.onChanged(widget.holding.copyWith(quantity: holdingQtyText(v)));

  void _onValueChanged(String v) {
    final n = int.tryParse(v.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    widget.onChanged(widget.holding.copyWith(holdingValue: n));
  }

  void _onCostChanged(String v) {
    final n = int.tryParse(v.replaceAll(RegExp(r'[^0-9]'), ''));
    widget.onChanged(widget.holding.copyWith(totalCost: n));
  }

  void _onNameChanged(String v) {
    if (!_aliasMode) {
      widget.onChanged(widget.holding.copyWith(holdingName: v));
      return;
    }
    // 별칭 — 비우거나 기본 이름(마스터 · 항목명)과 같으면 별칭이 없는 것이다. 연 때 별칭이 있었으면 해제(""), 없었으면 null(유지).
    final t = v.trim();
    final none = t.isEmpty || t == widget.holding.baseName;
    final hadAlias = _initialAlias?.trim().isNotEmpty ?? false;
    widget.onChanged(
      widget.holding.copyWith(holdingAlias: none ? (hadAlias ? '' : null) : t),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final h = widget.holding;
    final name = h.displayName;
    final value = widget.unitKrw != null
        ? (widget.unitKrw! * h.quantityValue).round()
        : null;
    final linkedText = value != null ? formatAmountInput(value) : '—';
    if (_linkedValueCtrl.text != linkedText) _linkedValueCtrl.text = linkedText;

    // 평단가 — 원가와 수량이 있을 때만(원가 ÷ 수량)
    final cost =
        int.tryParse(_costCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final avg = cost > 0 && h.quantityValue > 0
        ? (cost / h.quantityValue).round()
        : null;

    final quantityField = PField(
      label: l.assetHoldingQuantity,
      child: PInput(
        controller: _qtyCtrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [HoldingQtyInputFormatter()],
        suffixText: holdingUnitLabel(l, h.holdingType),
        tabularFigures: true,
        onChanged: _onQtyChanged,
      ),
    );
    // 평가액 — 연동은 시세로 계산(읽기 전용), 미연동은 직접 입력
    final valueField = PField(
      label: l.assetHoldingValueLabel,
      description: h.linked ? null : widget.krwHint,
      invalid: !h.linked && _valueLimit.over,
      errorMessage: !h.linked && _valueLimit.over
          ? l.amountTooLargeAt(l.amountLimitBalance)
          : null,
      child: h.linked
          ? PInput(
              controller: _linkedValueCtrl,
              readOnly: true,
              // 시세가 아직 없어 "—" 이면 단위를 붙이지 않는다("—원" 금지)
              suffixText: value != null ? wonUnit() : null,
              tabularFigures: true,
            )
          : PInput(
              controller: _valueCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: _valueLimit.formatters,
              suffixText: wonUnit(),
              tabularFigures: true,
              onChanged: _onValueChanged,
            ),
    );
    // 글자가 커지면 두 칸을 아래 위로 쌓아 값이 가려지지 않게 한다
    final wide = MediaQuery.textScalerOf(context).scale(16) <= 24;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PSpacing.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x3,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: PSpacing.x2,
            children: [
              Expanded(
                child: h.linked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: PSpacing.x0_5,
                        children: [
                          Wrap(
                            spacing: PSpacing.x2,
                            runSpacing: PSpacing.x1,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                keepAll(name),
                                semanticsLabel: name,
                                style: PTypography.t5.copyWith(
                                  color: c.fgNeutral,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              PBadge(
                                label: l.assetHoldingLinkedBadge,
                                tone: PBadgeTone.informative,
                              ),
                            ],
                          ),
                          // 보조 줄 — 이름이 코드와 다르면 "코드 · " 를 앞에
                          Text(
                            keepAll(
                              withStockCode(
                                h.codeSub,
                                widget.unitKrw != null
                                    ? l.assetHoldingLinkedSub(
                                        krwSigned(
                                          widget.unitKrw!.round(),
                                          false,
                                          unit: true,
                                        ),
                                      )
                                    : l.assetHoldingLinkedBadge,
                              ),
                            ),
                            semanticsLabel: withStockCode(
                              h.codeSub,
                              widget.unitKrw != null
                                  ? l.assetHoldingLinkedSub(
                                      krwSigned(
                                        widget.unitKrw!.round(),
                                        false,
                                        unit: true,
                                      ),
                                    )
                                  : l.assetHoldingLinkedBadge,
                            ),
                            style: PTypography.t3.copyWith(
                              color: c.fgNeutralSubtle,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      )
                    // 미연동은 이름도 고칠 수 있어야 한다 — 금·코인은 검색으로 이름을 받지 못한다.
                    // 코드가 있는 줄은 별칭을 고친다 — 비우면 자리 글로 기본 이름(별칭을 지우면 보일 이름)이 보인다.
                    // 이름 칸도 Field 한 벌로 감싼다 — 감싸지 않으면 초점 칸이 바깥 "보유 종목" Field 전체로 잡혀, 키보드가
                    // 오르면 시트가 그 큰 묶음을 드러내려고 머리를 밀어냈다(QA 12-25 F4 — bottom-sheet.md 키보드 "초점 칸")
                    : PField(
                        child: PInput(
                          controller: _nameCtrl,
                          semanticLabel: l.assetHoldingItemName,
                          placeholder: _aliasMode
                              ? h.baseName
                              : l.assetHoldingNamePlaceholder,
                          inputFormatters: _aliasMode
                              ? [
                                  LengthLimitingTextInputFormatter(
                                    kHoldingAliasMax,
                                  ),
                                ]
                              : null,
                          onChanged: _onNameChanged,
                        ),
                      ),
              ),
              PButton.icon(
                icon: LucideIcons.trash2,
                semanticLabel: l.assetHoldingRemoveOf(name),
                variant: PButtonVariant.ghost,
                ghostColor: PButtonGhostColor.neutralSubtle,
                size: PButtonSize.small,
                onPressed: widget.onRemove,
              ),
            ],
          ),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: PSpacing.x3,
              children: [
                Expanded(flex: 2, child: quantityField),
                Expanded(flex: 3, child: valueField),
              ],
            )
          else ...[
            quantityField,
            valueField,
          ],
          // 매수원가 — 실현손익의 기준. 매수·매도로 쌓이지만 앱을 쓰기 전부터 갖고 있던 보유는 여기서 적어 넣어야 손익이 맞는다.
          // 비워 두면 서버가 같은 종목의 기존 원가를 잇는다.
          PField(
            label: l.holdingTotalCost,
            // 외화 계좌면 "원화로 입력해요" — 평단가 안내가 있으면 두 줄
            description: avg == null
                ? widget.krwHint
                : [
                    ?widget.krwHint,
                    l.holdingAvgPriceInline(krwSigned(avg, false, unit: true)),
                  ].join('\n'),
            invalid: _costLimit.over,
            errorMessage: _costLimit.over
                ? l.amountTooLargeAt(l.amountLimitBalance)
                : null,
            child: PInput(
              controller: _costCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: _costLimit.formatters,
              placeholder: '0',
              suffixText: wonUnit(),
              tabularFigures: true,
              onChanged: (v) {
                _onCostChanged(v);
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
}
