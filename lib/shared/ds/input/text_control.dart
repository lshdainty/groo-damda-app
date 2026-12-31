import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show GestureBinding, computeHitSlop;
import 'package:flutter/material.dart' show Material, MaterialType, TextField;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/bottom_sheet_parts.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 입력(PInput) · 여러 줄 입력(PTextarea)이 함께 받는 값 — 상태는 [PTextControlState].
///
/// [PField] 안이면 이름 · 설명 · 오류 · 필수 · 막힘 · 최대 글자 수를 Field 에서 받는다 — 여기 직접 준 값이 이긴다.
abstract class PTextControl extends StatefulWidget {
  const PTextControl({
    super.key,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.placeholder,
    this.onChanged,
    this.disabled,
    this.readOnly,
    this.invalid,
    this.semanticLabel,
    this.autofocus = false,
    this.inputFormatters,
  }) : assert(
         controller == null || initialValue == null,
         'controller 와 initialValue 는 함께 주지 않는다',
       );

  /// 값 — 없으면 안에서 만든다([initialValue] 로 시작한다).
  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;

  /// 빈 칸의 예시 글 — 칸 이름 대신 쓰지 않는다("예: 개인 사유").
  final String? placeholder;

  /// 값이 바뀔 때 — 쓰기 · 지우기 버튼. 최대 글자 수가 있으면 자른 값이 온다(한글은 조합이 끝난 뒤).
  final ValueChanged<String>? onChanged;

  /// 비활성 — 값을 바꿀 수 없고 포커스도 받지 않는다. null 이면 Field 의 값.
  final bool? disabled;

  /// 읽기 전용 — 포커스 · 복사는 되고 값은 못 바꾼다. null 이면 Field 의 값.
  final bool? readOnly;

  /// 오류 — 안쪽 2px 빨강(포커스해도 그대로). null 이면 Field 의 값.
  final bool? invalid;

  /// 이름 — Field 밖에서 쓸 때(목록 위 검색칸). Field 안이면 Field 의 라벨이 이름이다.
  final String? semanticLabel;
  final bool autofocus;
  final List<TextInputFormatter>? inputFormatters;
}

/// 입력 · 여러 줄 입력의 공통 상태 — 값 · 포커스 · Field 잇기 · 글자 수 · 의미 노드.
///
/// 글자 수는 자소로 센다(국기 이모지도 한 글자). 최대가 있으면 그 수에서 멈춘다 — 한글을 조합하는 동안에는 자르지
/// 않고, 조합이 끝나면 잘라 [PTextControl.onChanged] 로 보낸다(웹과 같다 — MaxLengthEnforcement
/// .truncateAfterCompositionEnds, 플랫폼마다 다르던 기본값을 하나로 둔다).
abstract class PTextControlState<W extends PTextControl> extends State<W> {
  /// 입력(예시 글 + TextField) — 상자의 여백을 누르면 이리로 넘긴다([editableHitArea]).
  final GlobalKey _editableKey = GlobalKey();
  TextEditingController? _ownController;
  FocusNode? _ownFocusNode;
  PFieldScope? _scope;
  bool _focused = false;

  /// 한 줄 입력의 가로 스크롤 — 여러 줄 입력에는 달지 않는다([buildEditable]).
  final ScrollController _lineScroll = ScrollController();
  String _text = '';
  bool _empty = true;
  int _count = 0;

  TextEditingController get controller =>
      widget.controller ??
      (_ownController ??= TextEditingController(text: widget.initialValue));

  FocusNode get focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  /// 둘레의 Field — 없으면 null.
  PFieldControlData? get field => _scope?.data;

  bool get disabled => widget.disabled ?? field?.disabled ?? false;
  bool get readOnly => widget.readOnly ?? field?.readOnly ?? false;
  bool get invalid => widget.invalid ?? field?.invalid ?? false;
  bool get focused => _focused;
  bool get isEmpty => _empty;
  int? get maxGraphemeCount => field?.maxGraphemeCount;

  /// 덧그리는 2px 의 색 — 오류면 빨강(포커스해도 그대로), 포커스면 짙은 선(읽기 전용이면 없다).
  Color? emphasisColor(PColors c) => invalid
      ? c.strokeCriticalSolid
      : focused && !readOnly
      ? c.strokeNeutralContrast
      : null;

  @override
  void initState() {
    super.initState();
    controller.addListener(_handleValue);
    focusNode.addListener(_handleFocus);
    _focused = focusNode.hasFocus;
    _text = controller.text;
    _empty = _text.isEmpty;
    _count = countGraphemes(_text);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = PFieldScope.maybeOf(context);
    if (scope?.link != _scope?.link) {
      _scope?.link.detach(focusNode);
      if (scope != null) {
        scope.link.attach(focusNode);
        scope.link.reportGraphemeCount(_count);
      }
    }
    _scope = scope;
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final old = oldWidget.controller ?? _ownController!;
      old.removeListener(_handleValue);
      if (widget.controller == null && _ownController == null) {
        _ownController = TextEditingController(text: old.text);
      }
      controller.addListener(_handleValue);
      _text = controller.text;
      _empty = _text.isEmpty;
      _count = countGraphemes(_text);
      _scope?.link.reportGraphemeCount(_count);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      final old = oldWidget.focusNode ?? _ownFocusNode!;
      old.removeListener(_handleFocus);
      _scope?.link.detach(old);
      focusNode.addListener(_handleFocus);
      _scope?.link.attach(focusNode);
      _focused = focusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    controller.removeListener(_handleValue);
    focusNode.removeListener(_handleFocus);
    _stopTrackingOutside();
    _scope?.link.detach(focusNode);
    _ownController?.dispose();
    _ownFocusNode?.dispose();
    _resyncTimer?.cancel();
    _correctionWindow?.cancel();
    _lineScroll.dispose();
    super.dispose();
  }

  // ── 플랫폼 칸의 사본 맞추기 ──────────────────────────────────────────────
  //
  // 플랫폼(iOS UITextInput · Android Editable)은 칸 글의 사본을 따로 들고, 편집할 때마다 그 사본을 보낸다. 포매터가 글을 고치면
  // (쉼표 · 부호 · 상한) 프레임워크가 고친 값을 다시 보내는데, 플랫폼이 그 고침을 받기 전에 다음 편집을 먼저 처리하면 — iOS
  // 하드웨어 delete 를 잇달아 누르거나 길게 누를 때다 — 늦게 닿은 옛 고침이 플랫폼 사본을 덮는다. 프레임워크는 플랫폼이 마지막에
  // 보낸 값을 "플랫폼의 값" 으로 기억하므로 다시 보내지 않고, 사본만 옛 글("1")로 남는다. 그 뒤 시스템 메뉴로 붙여 넣으면 플랫폼이
  // 그 사본에 붙여 "1−1,234" 를 보내 "11,234" 가 된다(QA 3123 iOS). 고친 값이 아직 닿지 않았을 수 있는 사이([_staleWindow])에
  // 편집이 또 오면 편집이 멎은 뒤([_resyncDelay]) 지금 값을 한 번 다시 보낸다([_resyncPlatform]).

  /// 고침을 보낸 뒤 이 안에 편집이 또 오면 플랫폼이 고침을 받기 전에 편집했을 수 있다.
  static const Duration _staleWindow = Duration(milliseconds: 50);

  /// 편집이 멎고 이만큼 지나 다시 보낸다 — 플랫폼이 밀린 편집 · 고침을 다 처리한 뒤다.
  static const Duration _resyncDelay = Duration(milliseconds: 120);

  late final TextInputFormatter _editProbe = _EditProbe(_handleRawEdit);

  /// 고친 값을 보낸 뒤 [_staleWindow] 동안 열려 있다 — 이 사이에 편집이 오면 플랫폼이 고침을 받기 전에 편집했을 수 있다.
  Timer? _correctionWindow;
  bool _maybeStale = false;
  Timer? _resyncTimer;

  /// 플랫폼이 보낸(또는 칸이 스스로 만든) 편집 하나 — 포매터를 거치기 전의 값이다.
  void _handleRawEdit(TextEditingValue raw) {
    if (_correctionWindow != null) _maybeStale = true;
    if (_maybeStale) {
      _resyncTimer?.cancel();
      _resyncTimer = Timer(_resyncDelay, _resyncPlatform);
    }
    // 포매터 · 값 넣기가 끝난 뒤 — 칸 값이 받은 값과 다르면 프레임워크가 고친 값을 플랫폼에 보냈다
    scheduleMicrotask(() {
      if (!mounted || controller.value == raw) return;
      _correctionWindow?.cancel();
      _correctionWindow = Timer(_staleWindow, () => _correctionWindow = null);
    });
  }

  /// 지금 값을 플랫폼에 다시 보낸다. EditableText 는 "플랫폼의 값" 과 같으면 보내지 않으므로, 캐럿의 기울기(affinity — 한 줄
  /// 칸에서는 보이지 않는다)만 잠깐 바꿨다 되돌려 두 번 보낸다. 마지막에 보낸 것이 지금 값 그대로다.
  void _resyncPlatform() {
    _resyncTimer = null;
    if (!_maybeStale) return;
    _maybeStale = false;
    if (!mounted || !focusNode.hasFocus || disabled || readOnly) return;
    final value = controller.value;
    final selection = value.selection;
    if (!selection.isValid) return;
    controller.value = value.copyWith(
      selection: selection.copyWith(
        affinity: selection.affinity == TextAffinity.upstream
            ? TextAffinity.downstream
            : TextAffinity.upstream,
      ),
    );
    controller.value = value;
  }

  void _handleValue() {
    final text = controller.text;
    // 캐럿 · 선택만 바뀐 알림은 건너뛴다
    if (text == _text) return;
    _text = text;
    final count = countGraphemes(text);
    _scope?.link.reportGraphemeCount(count);
    // 빈 칸 ↔ 값(예시 글 · 지우기 버튼) · 글자 수(설명으로 읽는다)가 바뀔 때만 다시 그린다
    final changed =
        text.isEmpty != _empty || (maxGraphemeCount != null && count != _count);
    _empty = text.isEmpty;
    _count = count;
    if (changed) _markNeedsBuild();
  }

  void _handleFocus() {
    if (_focused == focusNode.hasFocus) return;
    _focused = focusNode.hasFocus;
    if (!_focused) _scrollLineToStart();
    _markNeedsBuild();
  }

  /// 값이 칸보다 길 때 — 초점이 있는 동안은 캐럿을 따라 밀리고(EditableText), 초점이 빠지면 값의 처음으로 돌아가 앞자리가
  /// 보이고 끝이 잘린다(input.md Behavior "값이 칸보다 길 때", groo-design #331 — 웹 input 의 blur 와 같다). 채워진 채 열린
  /// 칸은 초점을 받기 전까지 처음(0)에 있다.
  ///
  /// 초점이 빠지기 직전에 잡힌 캐럿 드러내기(EditableText 가 다음 프레임 뒤에 부른다)가 다시 끝으로 밀 수 있어, 그 프레임 뒤에
  /// 한 번 더 옮긴다. 자리가 아직 0 이어도 옮긴다 — 막 시작한 드러내기 움직임(0 에서 출발)을 멈춘다.
  void _scrollLineToStart() {
    void toStart() {
      if (!mounted || focusNode.hasFocus || !_lineScroll.hasClients) return;
      _lineScroll.jumpTo(0);
    }

    toStart();
    SchedulerBinding.instance.addPostFrameCallback((_) => toStart());
  }

  /// 그리는 중(부모의 build 에서 값을 바꿨다)이면 그 프레임이 끝난 뒤에 다시 그린다.
  void _markNeedsBuild() {
    if (!mounted) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  /// 입력이 상자를 채운다(웹 — 입력이 상자 높이를 채우고, 맨 앞 · 맨 뒤면 상자의 좌우 여백까지 차지한다).
  /// [child](상자 안 전체) 의 위아래 여백 · 바깥쪽 좌우 여백을 누르면 입력을 누른 것으로 넘긴다 — 캐럿이 누른 자리에
  /// 가장 가까운 곳에 놓이고 길게 누르기 · 끌기도 입력이 받는다. 앞 · 뒤에 붙이개가 있으면 그쪽 여백은 붙이개의
  /// 것이라 넘기지 않는다([extendStart] · [extendEnd] — 그 자리는 상자가 받아 포커스만 옮긴다).
  ///
  /// [leadingTargetKey] 는 앞 붙이개 자리의 단추(부호 단추)다 — 그 단추의 보이는 상자 둘레 44(상자 밖은 자른다)를 누르면 입력보다
  /// 먼저 그 단추가 받는다. 넓힌 자리가 입력 글의 왼쪽 끝을 덮어도 캐럿을 옮기지 않고 단추를 누른다(input.md 음수를 받는 금액).
  ///
  /// [clipX] 는 상자가 단추(부호 · 지우기)의 넓힌 자리를 좌우로도 자르나다 — 상자형은 사방을 자르고, 밑줄형은 위아래만 자른다
  /// (input.md Clear Button "밑줄형은 상자가 위아래만 자르므로 … 누르는 영역이 좌우로 상자 밖까지 나갈 수 있습니다"). 여기서는
  /// 보조 기술의 자리만 정한다 — 상자 밖 누름은 상자가 받지 못하니 부르는 쪽이 따로 받는다(PInput).
  @protected
  Widget editableHitArea({
    required bool extendStart,
    required bool extendEnd,
    GlobalKey? leadingTargetKey,
    bool clipX = true,
    required Widget child,
  }) => _EditableHitArea(
    editableKey: _editableKey,
    extendStart: extendStart,
    extendEnd: extendEnd,
    leadingTargetKey: leadingTargetKey,
    clipX: clipX,
    child: child,
  );

  /// 칸 밖 누름이지만 이 칸의 단추가 받는 자리인가 — 밑줄형의 넓힌 자리가 상자 밖으로 나간 몫(PInput). 그 자리를 눌러도
  /// 칸 밖 탭으로 보지 않는다(초점 · 키보드를 놓지 않는다 — 상자 안 단추를 누를 때와 같다).
  @protected
  bool ownsPointerOutside(Offset globalPosition) => false;

  /// 커서를 드러낼 때 위 · 아래 여유 — 시트 본문 안이면 그 본문의 스크롤 여유(끝 흐림 없음 4 · 4, 끝 흐림 20 · 80 —
  /// [PBottomSheetBodyScrollPadding]), 밖이면 사방 20(Flutter 기본, 그대로). 키보드 위 여유는 더하지 않는다 — 시트가 키보드 위로
  /// 올라간다.
  ///
  /// 본문의 여유는 웹 scroll-padding 처럼 보이는 입력칸 상자 끝에서 잰다 — Flutter 는 커서 둘레에 여유를 두므로, 글 줄과 상자 끝
  /// 사이(상자 안쪽 여백 · 선)를 더한다. 그래야 끝 흐림 없는 본문에서 상자 바깥 4 고리가 칸 안에 들고, 끝 흐림 본문에서 상자가
  /// 흐림 아래 멈추지 않는다. 사이는 지난 배치에서 잰다(첫 배치 전이면 0 — 여백은 크기 · 줄 수가 바뀌어도 그대로다)
  EdgeInsets _scrollPadding(BuildContext context) {
    final body = PBottomSheetBodyScrollPadding.maybeOf(context);
    if (body == null) return const EdgeInsets.all(20);
    var above = 0.0;
    var below = 0.0;
    final line = _editableKey.currentContext?.findRenderObject();
    if (line is RenderBox && line.attached && line.hasSize) {
      RenderObject? frame = line.parent;
      while (frame != null && frame is! _RenderTextFrameBox) {
        frame = frame.parent;
      }
      if (frame is _RenderTextFrameBox && frame.hasSize) {
        final top = line.localToGlobal(Offset.zero, ancestor: frame).dy;
        above = math.max(0, top);
        below = math.max(0, frame.size.height - top - line.size.height);
      }
    }
    return EdgeInsets.fromLTRB(20, body.top + above, 20, body.bottom + below);
  }

  // 칸 밖 누름 하나 — 누른 손가락 · 자리 · 끌었는지. 뗄 때 끌지 않았으면 탭이다([_handleTapUpOutside])
  int? _outsidePointer;
  Offset _outsideDown = Offset.zero;
  double _outsideSlop = 0;
  bool _outsideDragged = false;

  /// 칸 밖을 눌렀다 — 초점이 이 칸에 있고 누른 자리가 다른 입력 칸이 아니면 손가락을 따라간다. 판정은 뗄 때 한다
  /// ([_handleTapUpOutside]) — 본문을 끄는 손짓(스크롤)은 초점 · 키보드를 그대로 둔다(DESIGN.md 화면 키보드, groo-design #282).
  /// 누른 자리가 다른 입력 칸이면 건드리지 않는다(그 칸이 초점을 가져가 키보드가 내렸다 올라오지 않는다).
  void _handleTapOutside(PointerDownEvent down) {
    _stopTrackingOutside();
    if (!focusNode.hasFocus) return;
    if (ownsPointerOutside(down.position)) return;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, down.position, down.viewId);
    if (result.path.any((e) => e.target is RenderEditable)) return;
    _outsidePointer = down.pointer;
    _outsideDown = down.position;
    _outsideSlop = computeHitSlop(
      down.kind,
      MediaQuery.maybeGestureSettingsOf(context),
    );
    _outsideDragged = false;
    GestureBinding.instance.pointerRouter.addRoute(down.pointer, _trackOutside);
  }

  // 누른 뒤 움직임 — 누른 자리에서 끌기 문턱(터치 18)을 넘으면 끌기다. 떼거나 취소되면 그만 따라간다
  void _trackOutside(PointerEvent event) {
    if (event.pointer != _outsidePointer) return;
    if (event is PointerMoveEvent) {
      if ((event.position - _outsideDown).distance > _outsideSlop) {
        _outsideDragged = true;
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _stopTrackingOutside();
    }
  }

  void _stopTrackingOutside() {
    final pointer = _outsidePointer;
    if (pointer == null) return;
    _outsidePointer = null;
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _trackOutside);
  }

  /// 칸 밖에서 손을 뗐다 — 끌지 않았으면(탭) 초점을 놓는다. 뗀 순간은 누름 판정(단추 onTap)보다 앞이라, 단추가 일 끝에
  /// 칸으로 초점을 다시 보내는 경우(검증 실패 → 별칭 칸)도 단추 쪽이 이긴다. 끈 손짓 · 취소는 아무것도 하지 않는다.
  void _handleTapUpOutside(PointerUpEvent up) {
    if (up.pointer != _outsidePointer) return;
    final dragged =
        _outsideDragged || (up.position - _outsideDown).distance > _outsideSlop;
    _stopTrackingOutside();
    if (dragged || !focusNode.hasFocus) return;
    _releaseFocusOnOutsideTap();
  }

  /// 빈 곳 탭의 초점 처리 — 입력 칸의 초점을 놓고 키보드를 내린다. 다른 칸으로 옮기지 않는다(groo-design #282, DESIGN.md
  /// 화면 키보드). 초점은 범위(라우트)로 가고, 시트 안이면 시트 몸통이 받아 Esc 가 계속 닿는다(PBottomSheet 라우트).
  void _releaseFocusOnOutsideTap() {
    focusNode.unfocus(disposition: UnfocusDisposition.scope);
  }

  /// 상자를 눌렀다 — 붙이개 · 사이를 눌러도 입력으로 포커스가 간다.
  void focusFromBox() {
    if (disabled || focusNode.hasFocus) return;
    focusNode.requestFocus();
  }

  /// 값을 비우고 입력에 포커스를 둔다 — [PTextControl.onChanged] 로 빈 값을 보낸다.
  void clear() {
    controller.clear();
    widget.onChanged?.call('');
    if (!focusNode.hasFocus) focusNode.requestFocus();
  }

  /// 입력의 설명 — 웹 aria-describedby 처럼 예시 글(빈 칸일 때) · 붙이개 글 · Field 의 설명 또는 오류 · 글자 수를 잇는다.
  String? semanticsHint(
    AppLocalizations l10n, {
    List<String?> affixes = const [],
  }) {
    final max = maxGraphemeCount;
    final placeholder = widget.placeholder;
    final message = field?.message;
    final name = widget.semanticLabel ?? field?.label;
    final parts = <String>[
      // 예시 글이 이름과 같으면 다시 싣지 않는다 — "거래 검색, 편집 상자, 거래 검색" 처럼 두 번 읽히지 않게
      if (_empty &&
          placeholder != null &&
          placeholder.isNotEmpty &&
          placeholder != name)
        placeholder,
      for (final affix in affixes)
        if (affix != null && affix.isNotEmpty) affix,
      if (message != null && message.isNotEmpty) message,
      if (max != null)
        l10n.dsFieldCountSemantics(_count, field?.counterMax ?? max),
    ];
    return parts.isEmpty ? null : parts.join('\n');
  }

  /// 입력(TextField) — 이름 · 설명 · 필수 · 오류를 입력의 의미 노드에 싣고, 빈 칸이면 예시 글을 아래에 깐다.
  /// 테두리 · 바탕은 [PTextFrame] 이 그린다(TextField 의 장식은 쓰지 않는다).
  @protected
  Widget buildEditable({
    required TextStyle style,
    required TextStyle placeholderStyle,
    required bool multiline,
    int? minLines,
    int? maxLines = 1,
    bool expands = false,
    TextInputType? keyboardType,
    TextAlign textAlign = TextAlign.start,
    TextInputAction? textInputAction,
    bool obscureText = false,
    bool secret = false,
    ValueChanged<String>? onSubmitted,
    Iterable<String>? autofillHints,
    List<String?> describedAffixes = const [],
    List<TextInputFormatter>? inputFormatters,
  }) {
    final l10n = AppLocalizations.of(context);
    final placeholder = widget.placeholder;
    final editable = Semantics(
      label: widget.semanticLabel ?? field?.label,
      hint: semanticsHint(l10n, affixes: describedAffixes),
      isRequired: (field?.required ?? false) ? true : null,
      validationResult: invalid
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: null,
          style: style,
          // 캐럿은 글자색(fg-neutral) — 고른 글은 기기 기본 하이라이트(input.yaml value.caretColor, 2026-10-08).
          // 막힌 칸은 포커스를 받지 않아 캐럿이 없다
          cursorColor: context.colors.fgNeutral,
          enabled: !disabled,
          readOnly: readOnly,
          autofocus: widget.autofocus,
          minLines: minLines,
          maxLines: maxLines,
          expands: expands,
          keyboardType: keyboardType,
          textAlign: textAlign,
          textInputAction: textInputAction,
          obscureText: obscureText,
          // 가린 칸(비밀번호)은 자격증명 — 키보드 사전 · 추천 · 학습에 남기지 않는다
          // [secret] 은 잠깐 벗겨 보는 동안에도 같다(눈 Toggle) — 가린 칸이 아니라 자격증명 칸이다
          autocorrect: (obscureText || secret) ? false : null,
          enableSuggestions: !(obscureText || secret),
          enableIMEPersonalizedLearning: !(obscureText || secret),
          maxLength: maxGraphemeCount,
          maxLengthEnforcement:
              MaxLengthEnforcement.truncateAfterCompositionEnds,
          // 맨 앞의 탐침은 포매터를 거치기 전 값을 본다 — 플랫폼 사본 맞추기([_handleRawEdit])
          inputFormatters: [
            _editProbe,
            ...?(inputFormatters ?? widget.inputFormatters),
          ],
          onChanged: widget.onChanged,
          // 화면 키보드의 [완료] 는 포인터도 키도 지나지 않는다 — 이 칸에서 누른 것으로 적어 앞서 누른 단추를 지난 일로 만든다
          onSubmitted: onSubmitted == null
              ? null
              : (value) {
                  PFocusReturn.notePress(focusNode);
                  onSubmitted(value);
                },
          onTapOutside: _handleTapOutside,
          onTapUpOutside: _handleTapUpOutside,
          scrollPadding: _scrollPadding(context),
          scrollController: multiline ? null : _lineScroll,
          autofillHints: autofillHints,
          mouseCursor: disabled
              ? SystemMouseCursors.forbidden
              : SystemMouseCursors.text,
        ),
      ),
    );
    final showPlaceholder =
        _empty && placeholder != null && placeholder.isNotEmpty;
    return Stack(
      key: _editableKey,
      children: [
        // 예시 글은 입력 아래에 — 캐럿이 글 위에 그려진다. 크기는 입력이 정한다(자리는 늘 두어 입력이 옮겨지지 않는다)
        Positioned.fill(
          child: showPlaceholder
              ? IgnorePointer(
                  child: ExcludeSemantics(
                    child: Align(
                      alignment: multiline
                          ? AlignmentDirectional.topStart
                          : AlignmentDirectional.centerStart,
                      child: Text(
                        // 예시 글은 편집 대상이 아니라 낱말 단위로 그린다(v114) — 입력 중인 글은 기본 줄바꿈
                        keepAll(placeholder),
                        semanticsLabel: placeholder,
                        maxLines: multiline ? null : 1,
                        softWrap: multiline,
                        overflow: multiline
                            ? TextOverflow.clip
                            : TextOverflow.ellipsis,
                        style: placeholderStyle,
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        editable,
      ],
    );
  }
}

/// 포매터 사슬 맨 앞에서 거치기 전 값을 알린다 — 값은 바꾸지 않는다.
class _EditProbe extends TextInputFormatter {
  _EditProbe(this.onEdit);

  final ValueChanged<TextEditingValue> onEdit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    onEdit(newValue);
    return newValue;
  }
}

/// 상자 안의 누름을 입력으로 넘기는 자리 — [PTextControlState.editableHitArea].
class _EditableHitArea extends SingleChildRenderObjectWidget {
  const _EditableHitArea({
    required this.editableKey,
    required this.extendStart,
    required this.extendEnd,
    this.leadingTargetKey,
    required this.clipX,
    required super.child,
  });

  final GlobalKey editableKey;
  final bool extendStart;
  final bool extendEnd;
  final GlobalKey? leadingTargetKey;
  final bool clipX;

  @override
  _RenderEditableHitArea createRenderObject(BuildContext context) =>
      _RenderEditableHitArea(
        editableKey: editableKey,
        extendStart: extendStart,
        extendEnd: extendEnd,
        leadingTargetKey: leadingTargetKey,
        clipX: clipX,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEditableHitArea renderObject,
  ) {
    renderObject
      ..editableKey = editableKey
      ..extendStart = extendStart
      ..extendEnd = extendEnd
      ..leadingTargetKey = leadingTargetKey
      ..clipX = clipX
      ..textDirection = Directionality.of(context);
  }
}

class _RenderEditableHitArea extends RenderProxyBox {
  _RenderEditableHitArea({
    required this.editableKey,
    required this.extendStart,
    required this.extendEnd,
    required this.leadingTargetKey,
    required bool clipX,
    required this.textDirection,
  }) : _clipX = clipX;

  GlobalKey editableKey;
  bool extendStart;
  bool extendEnd;
  GlobalKey? leadingTargetKey;
  TextDirection textDirection;

  bool get clipX => _clipX;
  bool _clipX;
  set clipX(bool value) {
    if (value == _clipX) return;
    _clipX = value;
    markNeedsSemanticsUpdate();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    // 앞 단추의 넓힌 영역(보이는 상자 둘레 44, 상자 밖은 이미 위에서 잘랐다)이 먼저다 — 입력 글 왼쪽 끝을 덮어도 단추가 받는다
    if (_hitLeadingTarget(result, position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    // 붙이개 · 지우기 · 입력을 바로 누른 것이 먼저다
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    final editable = editableKey.currentContext?.findRenderObject();
    if (editable is! RenderBox || !editable.attached || !editable.hasSize) {
      return false;
    }
    final offset = editable.localToGlobal(Offset.zero, ancestor: this);
    final box = offset & editable.size;
    final ltr = textDirection == TextDirection.ltr;
    final left = (ltr ? extendStart : extendEnd) ? 0.0 : box.left;
    final right = (ltr ? extendEnd : extendStart) ? size.width : box.right;
    if (position.dx < left || position.dx > right) return false;
    // 입력 안의 가장 가까운 점으로 — 사건의 자리는 그대로라 입력이 누른 자리에서 가장 가까운 글자를 고른다
    final hit = result.addWithPaintOffset(
      offset: offset,
      position: position,
      hitTest: (result, local) => editable.hitTest(
        result,
        position: Offset(
          local.dx.clamp(0, math.max(0, editable.size.width - 0.5)),
          local.dy.clamp(0, math.max(0, editable.size.height - 0.5)),
        ),
      ),
    );
    if (hit) result.add(BoxHitTestEntry(this, position));
    return hit;
  }

  /// 칸 상자 안의 의미 노드는 상자 안까지만 — 단추(부호 · 지우기)가 넓힌 읽는 자리(44)도 누르는 영역처럼 상자 밖은 자른다.
  /// 밑줄형([clipX] false)은 위아래만 자른다 — 좌우는 넓힌 자리(보이는 단추 둘레 44 의 절반 이하)가 상자 밖까지 나간다.
  @override
  Rect? describeSemanticsClip(RenderObject? child) => clipX
      ? Offset.zero & size
      : Rect.fromLTRB(
          -PTouch.min / 2,
          0,
          size.width + PTouch.min / 2,
          size.height,
        );

  bool _hitLeadingTarget(BoxHitTestResult result, Offset position) {
    final target = leadingTargetKey?.currentContext?.findRenderObject();
    if (target is! RenderBox || !target.attached || !target.hasSize) {
      return false;
    }
    final offset = target.localToGlobal(Offset.zero, ancestor: this);
    final box = offset & target.size;
    final dx = math.max(0.0, (PTouch.min - box.width) / 2);
    final dy = math.max(0.0, (PTouch.min - box.height) / 2);
    final area = Rect.fromLTRB(
      box.left - dx,
      box.top - dy,
      box.right + dx,
      box.bottom + dy,
    );
    if (!area.contains(position)) return false;
    // 단추 안의 가장 가까운 점으로 — 단추의 누름 · 의미 노드가 받는다
    return result.addWithPaintOffset(
      offset: offset,
      position: position,
      hitTest: (result, local) => target.hitTest(
        result,
        position: Offset(
          local.dx.clamp(0, math.max(0, target.size.width - 0.5)),
          local.dy.clamp(0, math.max(0, target.size.height - 0.5)),
        ),
      ),
    );
  }
}

/// 입력칸의 상자 — 바탕 · 안쪽 1px 선 · 포커스 · 오류의 안쪽 2px(input.yaml · textarea.yaml 의 root).
///
/// 1px 선(stroke-neutral-weak)은 늘 있고, 2px 는 그 위에 덧그린다 — 굵어져도 내용이 밀리지 않는다(웹 ::after).
/// 2px 의 색만 d2 · easing 으로 나타나고 사라진다(두께는 바로 — SEED). 모션 줄이기면 바로 바뀐다.
/// 밑줄형은 아래 선만, 모서리 없이. 그리는 차례는 바탕 → 내용 → 1px → 2px 다.
class PTextFrame extends StatelessWidget {
  const PTextFrame({
    super.key,
    required this.underline,
    required this.radius,
    required this.background,
    required this.emphasis,
    required this.child,
  });

  final bool underline;
  final double radius;
  final Color background;

  /// 덧그리는 2px 의 색 — null 이면 없다(투명으로 사라진다).
  final Color? emphasis;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shape = underline ? null : BorderRadius.circular(radius);
    BoxBorder line(double width, Color color) => underline
        ? Border(
            bottom: BorderSide(color: color, width: width),
          )
        : Border.all(color: color, width: width);

    return _TextFrameBox(
      child: DecoratedBox(
        decoration: BoxDecoration(color: background, borderRadius: shape),
        child: TweenAnimationBuilder<Color>(
          tween: _PremultipliedColorTween(
            end: emphasis ?? const Color(0x00000000),
          ),
          duration: reduceMotion ? Duration.zero : PDuration.d2,
          curve: PEasing.easing,
          builder: (context, color, child) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: line(2, color),
              borderRadius: shape,
            ),
            child: child,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: line(1, context.colors.strokeNeutralWeak),
              borderRadius: shape,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 입력칸 상자([PTextFrame])의 렌더 상자 — 글 입력 칸이 커서를 드러낼 때 여유를 이 상자 끝에서 잰다([PTextControlState]).
class _TextFrameBox extends SingleChildRenderObjectWidget {
  const _TextFrameBox({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTextFrameBox();
}

/// 입력칸 상자의 렌더 상자 — 시트가 화면 키보드에 짜임을 고를 때 Field 밖 입력칸(목록 줄 끝 칸)의 높이를 잰다
/// (`PBottomSheetContent` — bottom-sheet.md 키보드 규정).
abstract interface class PTextFrameBox implements RenderBox {}

class _RenderTextFrameBox extends RenderProxyBox implements PTextFrameBox {}

/// 색 사이 — 투명에서 나타날 때 그 색 그대로 진해진다(CSS 처럼 미리 곱한 알파로 섞는다 — 투명한 검정을 거치지 않는다).
class _PremultipliedColorTween extends Tween<Color> {
  _PremultipliedColorTween({super.end});

  @override
  Color lerp(double t) {
    final a = begin!;
    final b = end!;
    final alpha = (a.a + (b.a - a.a) * t).clamp(0.0, 1.0);
    if (alpha <= 0) return b.withValues(alpha: 0);
    double channel(double from, double to) =>
        (((from * a.a) + ((to * b.a) - (from * a.a)) * t) / alpha).clamp(
          0.0,
          1.0,
        );
    return Color.from(
      alpha: alpha,
      red: channel(a.r, b.r),
      green: channel(a.g, b.g),
      blue: channel(a.b, b.b),
    );
  }
}
