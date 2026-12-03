import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/input/text_control.dart';

const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

/// 모양 — 상자(기본) · 밑줄(화면에 입력이 하나뿐일 때 — 금액을 먼저 받는 화면 · 목록 위 검색 · 초대 코드 · 잠금 해제).
enum PInputVariant { outline, underline }

/// 크기 — large(기본, 상자 52 · 밑줄 40) · medium(상자 40 · 밑줄 34). 앱은 늘 large 이고 medium 은 상단 바 검색칸(바 56 안 —
/// top-navigation.md "검색칸") 한 자리만 쓴다. responsive(1280 이상 데스크톱 웹)는 앱에 없다.
enum PInputSize { large, medium }

/// 모양마다의 값(input.yaml 모양 × 크기).
typedef _InputSize = ({
  double minHeight,
  double radius,
  double paddingX,
  double paddingY,
  double gap,
  TextStyle text,
  double icon,
  double clear,
});

const _InputSize _outlineLarge = (
  minHeight: 52,
  radius: PRounded.r3,
  paddingX: PSpacing.x4,
  paddingY: 0,
  gap: PSpacing.x2_5,
  text: PTypography.t5,
  icon: 20,
  clear: 22,
);

const _InputSize _outlineMedium = (
  minHeight: 40,
  radius: PRounded.r2,
  paddingX: PSpacing.x3_5,
  paddingY: 0,
  gap: PSpacing.x2,
  text: PTypography.t4,
  icon: 16,
  clear: 18,
);

// 밑줄 — 글자가 한 단계 크고(t6) 좌우 여백 · 모서리가 없다
const _InputSize _underlineLarge = (
  minHeight: 40,
  radius: 0,
  paddingX: 0,
  paddingY: PSpacing.x2,
  gap: PSpacing.x2_5,
  text: PTypography.t6,
  icon: 24,
  clear: 22,
);

const _InputSize _underlineMedium = (
  minHeight: 34,
  radius: 0,
  paddingX: 0,
  paddingY: PSpacing.x1_5,
  gap: PSpacing.x2,
  text: PTypography.t5,
  icon: 20,
  clear: 18,
);

/// Input(Text Input) — 한 줄 글 · 숫자를 직접 치는 입력칸. 구조는 SEED Text Input(2026-10-01), 수치 원본은
/// groo-design `specs/components/input.yaml`(값은 `test/fixtures/design_spec/input.json`). 웹(desk-front
/// `src/shared/ds/input`)과 같은 값이다. 옛 위젯(lib/shared/widgets/p_text_input.dart)과는 따로다.
///
/// 라벨 · 설명 · 오류 · 글자 수는 [PField] 가 둘레에서 그린다 — Field 안에 두면 이름 · 설명 · 상태를 받는다.
/// Field 밖(목록 위 검색칸)이면 [semanticLabel] 이 이름이다.
///
/// 크기 — 앱은 늘 large: 상자 52(모서리 12 · 좌우 16 · 사이 10 · 글자 t5) · 밑줄 40(위아래 8 · 글자 t6). 상단 바 검색칸만
///   [size] medium: 상자 40(모서리 8 · 좌우 14 · 사이 8 · 글자 t4 · 아이콘 16 · 지우기 18).
/// 상태 — 투명 바탕 · 안쪽 1px stroke-neutral-weak. 포커스는 안쪽 2px stroke-neutral-contrast(터치로 눌러도),
///   오류는 안쪽 2px stroke-critical-solid(포커스해도 그대로) — 굵어져도 내용이 밀리지 않고 색만 d2 로 나타난다.
///   비활성 · 읽기 전용은 bg-disabled 바탕(흐리게 하지 않는다), 비활성 글자 · 아이콘은 fg-disabled, 읽기 전용은
///   포커스 테두리가 없다. 밑줄형은 바탕 대신 읽기 전용 글자가 fg-neutral-muted 다.
/// 붙이개 — 글자([prefixText] · [suffixText] — 칸 글자와 같은 크기의 fg-neutral-subtle, 입력의 설명으로도 읽힌다)와
///   아이콘([prefixIcon] · [suffixIcon] — 20 · 밑줄 24, fg-neutral-muted, 읽지 않는다). 단위는 뒤 글자로 둔다.
/// 지우기([clearable]) — 값이 있고 막히지 않았을 때만 22 의 원 X(fg-neutral-subtle). 누르면 값을 비우고([onChanged]
///   에 빈 값) 입력에 포커스를 둔다. 누르는 영역은 44 까지 넓힌다. 키보드 이동 순서에는 없다.
/// 상자 어디를 눌러도 입력으로 포커스가 간다 — 입력이 상자 높이를 채우고 맨 앞 · 맨 뒤면 좌우 여백까지 차지해, 그
/// 여백을 누르면 가장 가까운 글자에 캐럿이 놓인다. 붙이개 · 그 사이를 누르면 포커스만 옮긴다.
/// 부호 단추([signToggle]) — 음수가 정상인 금액 칸(잔액 · 예수금 · 외화 예수금)에만 앞 붙이개 자리에 "+" · "−"(U+2212)를 둔다
///   (input.md 음수를 받는 금액). 제어형이다 — 부호는 [negative] 가 쥐고 바뀌면 [onNegativeChanged] 로 알린다. 칸에는 절댓값만 남는다.
class PInput extends PTextControl {
  const PInput({
    super.key,
    super.controller,
    super.initialValue,
    super.focusNode,
    super.placeholder,
    super.onChanged,
    super.disabled,
    super.readOnly,
    super.invalid,
    super.semanticLabel,
    super.autofocus,
    super.inputFormatters,
    this.variant = PInputVariant.outline,
    this.size = PInputSize.large,
    this.prefixText,
    this.prefixIcon,
    this.suffixText,
    this.suffixIcon,
    this.clearable = false,
    this.keyboardType,
    this.textAlign = TextAlign.start,
    this.textInputAction,
    this.onSubmitted,
    this.obscureText = false,
    this.secret = false,
    this.trailing,
    this.autofillHints,
    this.tabularFigures = false,
    this.placeholderKeepsColorWhenDisabled = false,
    this.signToggle = false,
    this.negative = false,
    this.onNegativeChanged,
  });

  final PInputVariant variant;

  /// 크기 — 기본 large. medium 은 상단 바 검색칸만([PInputSize]).
  final PInputSize size;

  /// 앞 글자 — https:// · 만 · −.
  final String? prefixText;

  /// 앞 아이콘 — 검색 돋보기처럼 칸의 뜻을 돕는다(아이콘만으로 뜻을 알리지 않는다).
  final IconData? prefixIcon;

  /// 뒤 글자 — 단위(원 · % · 일 · 회). 라벨에 "(원)" 을 붙이지 않고 여기에 둔다.
  final String? suffixText;
  final IconData? suffixIcon;

  /// 지우기 버튼 — 검색칸 · 선택 사항인 칸에 둔다(필수 칸에는 두지 않는다).
  final bool clearable;

  /// 숫자 · 금액은 숫자 키보드(TextInputType.number) — 쉼표는 inputFormatters 로 넣는다.
  final TextInputType? keyboardType;

  /// 값 맞춤 — 기본은 시작. 줄 끝 몫 칸이 오른쪽 맞춤으로 쓴다.
  final TextAlign textAlign;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// 가린 칸(비밀번호) — 키보드 사전 · 추천 · 학습에 남기지 않는다.
  final bool obscureText;

  /// 자격증명 칸(API 키 · 시크릿) — 눈 Toggle 로 값을 벗겨 보는 동안([obscureText] false)에도 키보드 사전 · 추천 · 학습에
  /// 남기지 않는다. 가린 칸([obscureText])은 이미 그렇다.
  final bool secret;

  /// 칸 안 오른쪽 끝 단추 자리 — 지우기 버튼과 같은 자리 규칙(보이는 원 + 누르는 영역 44, 입력 글 오른쪽 끝을 비운다,
  /// input.md:84). 눈 Toggle("App Key 보기")이 쓴다. 단추의 누름은 단추가 받고 나머지 상자는 입력으로 간다.
  final Widget? trailing;
  final Iterable<String>? autofillHints;

  /// 고정폭 숫자 — 자리마다 폭이 같은 숫자(인증 코드 칸 · input-otp.yaml value.numerals). 글자 · 예시 글에 건다.
  final bool tabularFigures;

  /// 막혀도 빈 칸의 글을 fg-placeholder 그대로 둔다 — Input 은 fg-disabled 로 바꾸지만 Input OTP 는
  /// 그대로다(input-otp.yaml disabled placeholder.foreground, 2026-10-17 사용자 결정 01T-013).
  final bool placeholderKeepsColorWhenDisabled;

  /// 부호 단추 — 음수가 정상인 금액 칸에만. 앞 붙이개 자리에 지금 부호(기본 "+")를 두고, 누르면 부호만 바뀐다(초점은 칸에 남아
  /// 화면 키보드가 내려가지 않는다). 칸에 친 · 붙여 넣은 '-' · '−' 는 "−" 로, '+' 는 "+" 로 옮기고 칸에는 숫자만 남긴다.
  final bool signToggle;

  /// 부호 단추가 켜졌나(음수) — 제어형. 값이 비었거나 0 이어도 그대로 둔다. 저장할 때 0 은 부호 없이 0 이다(부르는 쪽 몫).
  final bool negative;

  /// 부호가 바뀔 때 — 단추를 누르거나 칸에 부호를 치거나 붙여 넣었을 때.
  final ValueChanged<bool>? onNegativeChanged;

  @override
  State<PInput> createState() => _PInputState();
}

class _PInputState extends PTextControlState<PInput> {
  final GlobalKey _clearKey = GlobalKey();
  final GlobalKey _signKey = GlobalKey();

  /// 칸 상자(바탕 · 선을 그리는 자리) — 밑줄형 단추의 넓힌 자리가 상자 밖으로 나간 몫을 이 상자 끝에서 잰다.
  final GlobalKey _frameKey = GlobalKey();

  /// 밑줄형 단추의 넓힌 자리 중 상자 밖 몫의 누름 — 상자 · 부모가 그 자리의 hitTest 를 자르므로 앱 전체 누름 길에서 받는다.
  late final _OverflowTapRecognizer _overflowTap = _OverflowTapRecognizer(
    debugOwner: this,
  );
  bool _overflowRouted = false;

  @override
  void initState() {
    super.initState();
    _syncOverflowRoute();
  }

  @override
  void didUpdateWidget(PInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncOverflowRoute();
  }

  @override
  void dispose() {
    if (_overflowRouted) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(
        _handleGlobalPointer,
      );
    }
    _overflowTap.dispose();
    super.dispose();
  }

  /// 밑줄형만 상자 밖 누름을 받는다 — 상자형은 상자가 사방을 자른다(input.md Clear Button).
  void _syncOverflowRoute() {
    final want = widget.variant == PInputVariant.underline;
    if (want == _overflowRouted) return;
    _overflowRouted = want;
    final router = GestureBinding.instance.pointerRouter;
    if (want) {
      router.addGlobalRoute(_handleGlobalPointer);
    } else {
      router.removeGlobalRoute(_handleGlobalPointer);
    }
  }

  /// 앱 전체 누름 길 — 밑줄형 단추(지우기 · 부호)의 넓힌 자리 중 상자 밖 몫을 눌렀으면 그 단추의 누름으로 받는다.
  /// 그 자리에 다른 것(옆 위젯 · 위에 뜬 시트 · 막)이 있으면 받지 않는다.
  void _handleGlobalPointer(PointerEvent event) {
    if (event is! PointerDownEvent || !mounted) return;
    final action = _overflowActionAt(event.position);
    if (action == null || !_reachableOutside(event)) return;
    _overflowTap.track(event, action);
  }

  /// 상자 밖에서 단추가 받는 자리면 그 단추의 동작 — 위아래는 상자가 자르고(상자 높이 안), 상자 안은 상자가 받는다.
  VoidCallback? _overflowActionAt(Offset global) {
    if (widget.variant != PInputVariant.underline || disabled) return null;
    final frame = _frameKey.currentContext?.findRenderObject();
    if (frame is! RenderBox || !frame.attached || !frame.hasSize) return null;
    final local = frame.globalToLocal(global);
    if (local.dy < 0 || local.dy > frame.size.height) return null;
    if (local.dx >= 0 && local.dx <= frame.size.width) return null;
    bool within(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return false;
      return _touchArea(box.size).contains(box.globalToLocal(global));
    }

    if (!readOnly) {
      if (widget.clearable && !isEmpty && within(_clearKey)) return clear;
      if (widget.signToggle && within(_signKey)) return _toggleSign;
    }
    return null;
  }

  /// 상자 밖 그 자리를 누르면 칸의 조상만 닿나 — 가장 깊이 닿은 것이 칸의 조상(또는 화면 뿌리)이어야 한다. 다른 위젯 · 위
  /// 라우트의 막이 먼저 닿으면 그쪽 몫이다. 덮인 라우트(지금 라우트가 아님)의 칸도 받지 않는다.
  bool _reachableOutside(PointerDownEvent down) {
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return false;
    final frame = _frameKey.currentContext?.findRenderObject();
    if (frame == null) return false;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, down.position, down.viewId);
    final deepest = result.path.isEmpty ? null : result.path.first.target;
    if (deepest is! RenderObject) return false;
    for (RenderObject? n = frame.parent; n != null; n = n.parent) {
      if (identical(n, deepest)) return true;
    }
    return false;
  }

  @override
  bool ownsPointerOutside(Offset globalPosition) =>
      _overflowActionAt(globalPosition) != null;

  /// 칸에 들어온 부호를 단추로 옮기는 포매터 — 다른 포매터(쉼표 · 상한)보다 먼저 돈다. 한 번만 만든다.
  late final _SignInputFormatter _signFormatter = _SignInputFormatter(
    _handleTypedSign,
  );

  void _handleTypedSign(bool negative) {
    if (negative != widget.negative) widget.onNegativeChanged?.call(negative);
  }

  void _toggleSign() => widget.onNegativeChanged?.call(!widget.negative);

  /// 상자를 눌렀다 — 지우기 버튼의 넓힌 영역(44)이면 지우고, 아니면 입력으로 포커스.
  void _handleBoxTap(TapUpDetails details) {
    final clearBox = _clearKey.currentContext?.findRenderObject();
    if (clearBox is RenderBox && clearBox.attached) {
      final local = clearBox.globalToLocal(details.globalPosition);
      if (_touchArea(clearBox.size).contains(local)) {
        clear();
        return;
      }
    }
    focusFromBox();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final underline = widget.variant == PInputVariant.underline;
    final medium = widget.size == PInputSize.medium;
    final s = underline
        ? (medium ? _underlineMedium : _underlineLarge)
        : (medium ? _outlineMedium : _outlineLarge);
    final disabled = this.disabled;
    final readOnly = this.readOnly;

    // 밑줄형은 바탕이 없어 읽기 전용을 글자로 가른다
    final valueColor = disabled
        ? c.fgDisabled
        : underline && readOnly
        ? c.fgNeutralMuted
        : c.fgNeutral;
    final placeholderColor =
        disabled && !widget.placeholderKeepsColorWhenDisabled
        ? c.fgDisabled
        : underline && readOnly
        ? c.fgNeutralMuted
        : c.fgPlaceholder;
    final affixStyle = s.text.copyWith(
      color: disabled ? c.fgDisabled : c.fgNeutralSubtle,
      fontWeight: FontWeight.w400,
    );
    final iconColor = disabled ? c.fgDisabled : c.fgNeutralMuted;
    final showClear = widget.clearable && !isEmpty && !disabled && !readOnly;
    final hasPrefix =
        widget.signToggle ||
        widget.prefixIcon != null ||
        widget.prefixText != null;

    Widget icon(IconData data) => ExcludeSemantics(
      child: Icon(data, size: s.icon, color: iconColor),
    );
    // 붙이개 글은 입력의 설명으로 읽는다 — 여기서는 따로 읽지 않는다
    Widget affix(String text) => ExcludeSemantics(
      child: Text(text, maxLines: 1, softWrap: false, style: affixStyle),
    );

    final row = Row(
      spacing: s.gap,
      children: [
        // 부호 단추 — 값과 같은 글자 · 색(부호도 값의 일부다), 막히면 fg-disabled(input.yaml signToggle)
        if (widget.signToggle)
          _SignToggle(
            key: _signKey,
            negative: widget.negative,
            enabled: !disabled && !readOnly,
            disabled: disabled,
            style: s.text.copyWith(
              color: disabled ? c.fgDisabled : c.fgNeutral,
              fontWeight: FontWeight.w400,
              fontFeatures: widget.tabularFigures ? _tabular : null,
            ),
            label: l10n.dsInputSignNegative,
            onToggle: _toggleSign,
          ),
        if (widget.prefixIcon != null) icon(widget.prefixIcon!),
        if (widget.prefixText != null) affix(widget.prefixText!),
        Expanded(
          child: buildEditable(
            style: s.text.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w400,
              fontFeatures: widget.tabularFigures ? _tabular : null,
            ),
            placeholderStyle: s.text.copyWith(
              color: placeholderColor,
              fontWeight: FontWeight.w400,
              fontFeatures: widget.tabularFigures ? _tabular : null,
            ),
            multiline: false,
            // 벗겨 보는 동안에도 추천을 무시하는 키보드가 있어 비밀번호 종류로 연다(secret 만 — 가린 칸은 이미 가려 둔다)
            keyboardType:
                widget.keyboardType ??
                (widget.secret && !widget.obscureText
                    ? TextInputType.visiblePassword
                    : null),
            textAlign: widget.textAlign,
            textInputAction: widget.textInputAction,
            obscureText: widget.obscureText,
            secret: widget.secret,
            onSubmitted: widget.onSubmitted,
            autofillHints: widget.autofillHints,
            describedAffixes: [widget.prefixText, widget.suffixText],
            inputFormatters: widget.signToggle
                ? [_signFormatter, ...?widget.inputFormatters]
                : null,
          ),
        ),
        if (widget.suffixText != null) affix(widget.suffixText!),
        if (widget.suffixIcon != null) icon(widget.suffixIcon!),
        if (showClear)
          _ClearButton(
            key: _clearKey,
            size: s.clear,
            color: c.fgNeutralSubtle,
            label: l10n.dsInputClear,
            onPressed: clear,
          ),
        if (widget.trailing != null) widget.trailing!,
      ],
    );

    return TextFieldTapRegion(
      key: _frameKey,
      child: MouseRegion(
        cursor: disabled
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.text,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: disabled ? null : _handleBoxTap,
          child: PTextFrame(
            underline: underline,
            radius: s.radius,
            background: !underline && (disabled || readOnly)
                ? c.bgDisabled
                : const Color(0x00000000),
            emphasis: emphasisColor(c),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: s.minHeight),
              // 입력이 상자 높이를 채우고, 맨 앞 · 맨 뒤면 좌우 여백까지 차지한다
              child: editableHitArea(
                extendStart: !hasPrefix,
                leadingTargetKey: widget.signToggle ? _signKey : null,
                // 밑줄형은 상자가 위아래만 자른다 — 단추의 넓힌 자리가 좌우로 상자 밖까지 나간다(input.md Clear Button)
                clipX: !underline,
                extendEnd:
                    widget.suffixText == null &&
                    widget.suffixIcon == null &&
                    !showClear &&
                    widget.trailing == null,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: s.paddingX,
                    vertical: s.paddingY,
                  ),
                  child: row,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 지우기 — lucide circle-x(fg-neutral-subtle). 누름은 상자가 받는다(보이는 22 를 44 까지 넓혀서).
/// 이름 "지우기" 로 읽고 누를 수 있다 — 보조 기술의 초점 영역도 같은 44 다([_TouchTargetSemantics]). 키보드 이동 순서에는
/// 없다(포커스 노드가 없다).
class _ClearButton extends StatelessWidget {
  const _ClearButton({
    super.key,
    required this.size,
    required this.color,
    required this.label,
    required this.onPressed,
  });

  final double size;
  final Color color;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // 읽는 자리도 누르는 영역(44)과 같다 — 초점 테두리가 보이는 22 가 아니라 44 를 둘러싼다
    return _TouchTargetSemantics(
      child: Semantics(
        button: true,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Icon(LucideIcons.circleX, size: size, color: color),
        ),
      ),
    );
  }
}

/// 칸에 들어온 부호를 단추로 옮긴다 — '-' · '−'(U+2212)가 하나라도 있으면 음수, '+' 만 있으면 양수로 알리고 칸에서는 부호를
/// 모두 지운다(붙여 넣은 "−1,234" · "-1234" 도). 캐럿 · 선택은 지운 부호만큼 당긴다(웹 레시피와 같은 셈).
class _SignInputFormatter extends TextInputFormatter {
  _SignInputFormatter(this.onSign);

  final ValueChanged<bool> onSign;

  static final RegExp _signs = RegExp('[-\u2212+]');
  static final RegExp _minus = RegExp('[-\u2212]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!_signs.hasMatch(text)) return newValue;
    int strip(int offset) => text
        .substring(0, offset.clamp(0, text.length))
        .replaceAll(_signs, '')
        .length;
    final digits = text.replaceAll(_signs, '');
    final sel = newValue.selection;
    onSign(_minus.hasMatch(text));
    return TextEditingValue(
      text: digits,
      selection: sel.isValid
          ? TextSelection(
              baseOffset: strip(sel.baseOffset),
              extentOffset: strip(sel.extentOffset),
            )
          : TextSelection.collapsed(offset: digits.length),
    );
  }
}

/// 부호 단추 — 앞 붙이개 자리의 "+" · "−". 바탕 상자 · 누름 바탕이 없고 켬 · 끔은 글로만 보인다(input.yaml signToggle).
///
/// 폭은 두 글자 중 넓은 쪽을 재어 고정한다 — 부호를 바꿔도 숫자가 밀리지 않는다. 누르는 영역 44 는 상자가 넓혀 받는다
/// ([PTextControlState.editableHitArea] 의 leadingTargetKey). 손가락 · 마우스로 누르면 초점을 가져가지 않아 칸의 초점 · 화면
/// 키보드가 그대로다. 키보드로는 칸 바로 앞에서 초점을 받고 Space · Enter 로 바꾸며, 그때만 Button 과 같은 링을 보이는 글 상자
/// 둘레에 그린다. 읽는 이름은 "음수" 로 고정하고 켜지면 음수다(toggled) — 부호 글은 읽지 않는다.
class _SignToggle extends StatefulWidget {
  const _SignToggle({
    super.key,
    required this.negative,
    required this.enabled,
    required this.disabled,
    required this.style,
    required this.label,
    required this.onToggle,
  });

  final bool negative;

  /// 누를 수 있나 — 막힘 · 읽기 전용이면 지금 부호만 보인다.
  final bool enabled;

  /// 막힌 칸인가 — 커서가 not-allowed 다(읽기 전용은 기본 커서).
  final bool disabled;
  final TextStyle style;
  final String label;
  final VoidCallback onToggle;

  @override
  State<_SignToggle> createState() => _SignToggleState();
}

/// 부호 글 — 더하기 · 빼기(U+2212).
const String _plus = '+';
const String _minusSign = '\u2212';

class _SignToggleState extends State<_SignToggle> {
  bool _focused = false;
  bool _ringVisible = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    final next = _focused && mode == FocusHighlightMode.traditional;
    if (mounted && next != _ringVisible) setState(() => _ringVisible = next);
  }

  /// 두 글자 중 넓은 폭 — 지금 글자 크기 설정 · 글꼴로 잰다.
  double _width(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String glyph) {
      final painter = TextPainter(
        text: TextSpan(text: glyph, style: widget.style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    return math.max(measure(_plus), measure(_minusSign));
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final toggle = enabled ? widget.onToggle : null;
    // 읽는 자리도 누르는 영역(44, 상자 밖은 자른다)과 같다 — 초점 테두리가 보이는 글 상자가 아니라 44 를 둘러싼다
    return _TouchTargetSemantics(
      child: Semantics(
        button: true,
        toggled: widget.negative,
        enabled: enabled,
        focusable: enabled,
        focused: enabled && _focused,
        label: widget.label,
        onTap: toggle,
        excludeSemantics: true,
        child: CallbackShortcuts(
          bindings: {
            if (enabled) ...{
              const SingleActivator(LogicalKeyboardKey.space): widget.onToggle,
              const SingleActivator(LogicalKeyboardKey.enter): widget.onToggle,
              const SingleActivator(LogicalKeyboardKey.numpadEnter):
                  widget.onToggle,
            },
          },
          child: Focus(
            canRequestFocus: enabled,
            skipTraversal: !enabled,
            onFocusChange: (focused) {
              _focused = focused;
              final next = focused && keyboardHighlight();
              if (next != _ringVisible) setState(() => _ringVisible = next);
            },
            child: MouseRegion(
              cursor: enabled
                  ? SystemMouseCursors.click
                  : widget.disabled
                  ? SystemMouseCursors.forbidden
                  : MouseCursor.defer,
              // 손가락 · 마우스 누름은 초점을 가져가지 않는다 — 칸의 초점 · 화면 키보드가 그대로다
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: toggle,
                child: PFocusRing(
                  visible: _ringVisible && enabled,
                  style: const PFocusRingStyle(),
                  child: SizedBox(
                    key: const ValueKey('input-sign-toggle'),
                    width: _width(context),
                    child: Text(
                      widget.negative ? _minusSign : _plus,
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: widget.style,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 보조 기술의 초점 영역을 누르는 영역과 같게 — 보이는 상자를 가운데 두고 사방을 [PTouch.min](44)까지 넓힌다(input.md 누르는
/// 영역 44 · WCAG 2.5.8 · 2.5.5, Apple accessibilityFrame). 누름은 칸 상자가 넓혀 받으므로([PTextControlState.editableHitArea] ·
/// 상자 탭) 그리는 자리 · 배치는 그대로 두고 의미 노드의 자리만 넓힌다. 칸 상자 밖은 상자가 자른다(그 안까지만 — medium 은 44 × 40).
///
/// 이 상자가 의미 노드 하나를 이루고, 아래 [Semantics](container 아님)의 이름 · 단추 · 토글 · 동작을 그대로 받는다. iOS ·
/// Android 가 같은 의미 트리를 읽으니 VoiceOver · TalkBack 의 초점 테두리가 같은 44 다.
class _TouchTargetSemantics extends SingleChildRenderObjectWidget {
  const _TouchTargetSemantics({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchTargetSemantics();
}

class _RenderTouchTargetSemantics extends RenderProxyBox {
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }

  @override
  Rect get semanticBounds => _touchArea(size);
}

/// 보이는 단추 상자를 가운데 두고 사방을 [PTouch.min](44)까지 넓힌 누르는 영역 — 단추의 좌표로.
Rect _touchArea(Size size) {
  final dx = math.max(0.0, (PTouch.min - size.width) / 2);
  final dy = math.max(0.0, (PTouch.min - size.height) / 2);
  return Rect.fromLTRB(-dx, -dy, size.width + dx, size.height + dy);
}

/// 밑줄형 단추의 넓힌 자리 중 상자 밖 몫의 누름 — 끌지 않고 떼면 탭이다(문턱은 기기 설정, 터치 18). 떼는 순간 이긴다고
/// 알린다 — 그 자리는 이 단추의 것이라 둘레 조상의 탭보다 먼저다(상자 안에서 단추가 조상보다 먼저 받는 것과 같다). 끌면
/// 물러나 스크롤 · 시트 끌기가 가져간다.
class _OverflowTapRecognizer extends OneSequenceGestureRecognizer {
  _OverflowTapRecognizer({super.debugOwner});

  VoidCallback? _onTap;
  int? _pointer;
  Offset _down = Offset.zero;
  double _slop = kTouchSlop;
  bool _accepted = false;

  /// 누름 하나를 따라간다 — 이미 따라가는 손가락이 있으면 둘째는 받지 않는다.
  void track(PointerDownEvent down, VoidCallback onTap) {
    if (_pointer != null) return;
    _onTap = onTap;
    addPointer(down);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointer = event.pointer;
    _down = event.position;
    _slop = computeHitSlop(event.kind, gestureSettings);
    _accepted = false;
    startTrackingPointer(event.pointer, event.transform);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      // 끌기 — 물러난다. 다른 이가 없어 이미 이겼어도(혼자면 누르는 순간 이긴다) 탭이 아니다
      if ((event.position - _down).distance > _slop) {
        resolve(GestureDisposition.rejected);
        stopTrackingPointer(event.pointer);
      }
    } else if (event is PointerUpEvent) {
      final onTap = _onTap;
      resolve(GestureDisposition.accepted);
      if (_accepted) onTap?.call();
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      resolve(GestureDisposition.rejected);
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer == _pointer) _accepted = true;
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer != _pointer) return;
    _accepted = false;
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    _onTap = null;
  }

  @override
  String get debugDescription => 'input overflow tap';
}
