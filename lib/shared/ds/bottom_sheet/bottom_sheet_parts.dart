import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        BoxParentData,
        ChildLayoutHelper,
        ContainerBoxParentData,
        ContainerRenderObjectMixin,
        RenderAbstractViewport,
        RenderBoxContainerDefaultsMixin,
        RenderShiftedBox,
        SemanticsRole;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_content.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart' show PFieldBox;
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/header_row/p_header_row.dart'
    show headerActionFitsInline;
import 'package:groo_damda_app/shared/ds/input/text_control.dart'
    show PTextFrameBox;
import 'package:groo_damda_app/shared/ds/button/p_responsive_pair.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart'
    show keepAllMinContent;
import 'package:groo_damda_app/shared/ds/text/keep_all_fit_text.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/sheet_overflow_paint_guard.dart';

/// 시트의 왼쪽 끝 — 좌우 안전 영역을 뺀 자리의 가운데에 선다(본문과 같은 세로 줄). 옆 상태 칸이 있는 폴더블처럼
/// 좌우 안전 영역이 다르면 화면 가운데와 어긋난다. 시트가 그 자리보다 넓으면 화면 안에서 가장 가까운 곳에 서고,
/// 겹친 안전 영역은 시트 안쪽이 비운다([PBottomSheetSurface]).
double bottomSheetLeft(
  double screenWidth,
  double sheetWidth,
  EdgeInsets padding,
) {
  final centered =
      padding.left +
      (screenWidth - padding.left - padding.right - sheetWidth) / 2;
  return centered.clamp(0.0, math.max(0.0, screenWidth - sheetWidth));
}

/// 시트 최대 폭 — 그보다 좁은 화면은 화면 폭 전체, 넓으면 가운데(bottom-sheet.yaml root.maxWidth).
const double kBottomSheetMaxWidth = 480;

/// 시트 최대 높이 — 화면 높이의 90%. 넘을 내용은 시트가 아니라 페이지로 둔다.
const double kBottomSheetMaxHeightFactor = 0.9;

/// 닫기 버튼 — 보이는 원 28 · 누르는 영역 44.
const double _closeCircle = 28;
const double _closeIcon = 14;
const double _handleWidth = 36;

/// 제목(t8) 줄 높이의 100% 값 — 머리 버튼은 지금 줄 높이와의 차이 ÷ 2 만큼 내려간다.
const double _titleLineBase = 30;

/// 위 글(eyebrow)이 [width] 안에서 차지하는 높이 — 큰 글자에서 줄을 바꾸면 여러 줄이다.
double _eyebrowHeight(BuildContext context, String text, double width) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: PTypography.t3),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: math.max(0, width));
  final h = painter.height;
  painter.dispose();
  return h;
}

/// 글 한 줄의 실제 높이 — 글자 배율(안드로이드 비선형 포함)을 글자 크기에 걸고 줄 비율을 곱한다(그려지는 줄과 같은 셈).
double _lineHeight(TextScaler scaler, TextStyle style) =>
    scaler.scale(style.fontSize!) * style.height!;

/// 머리 오른쪽 동작([PBottomSheetContent.headerAction]) — 보이는 단추 36, 닫기 원 왼쪽 사이 4.
const double kBottomSheetHeaderActionSize = 36;
const double kBottomSheetHeaderActionGap = 4;

/// 닫기 버튼이 있으면 제목 오른쪽을 비우는 폭 — 24 + 원 28 + 12 = 64 중 화면 여백 24 를 뺀 40(bottom-sheet.md).
const double _closeReserve = PSpacing.x10;

/// 한 줄일 때 제목 끝 ↔ 보이는 단추 12(bottom-sheet.yaml headerAction.titleGap).
const double _actionTitleGap = PSpacing.x3;

/// 동작이 내려갔을 때 제목 끝 ↔ 보이는 단추 8(bottom-sheet.yaml headerAction.wrapGap).
const double _actionWrapGap = PSpacing.x2;

/// 닫기 버튼이 있으면 동작이 닫기 몫으로 내어 거는 끝 블리드 — 닫기 원(28) 왼쪽 사이 4 에 선다(40 − 28 − 4 = 8).
const double _closeBleed =
    _closeReserve - _closeCircle - kBottomSheetHeaderActionGap;

/// 머리 오른쪽 동작이 제목 줄 오른쪽 끝 바깥으로 내어 거는 몫(끝 블리드)을 스스로 밝힌다 — 한 단계 시트의 [완료] 글 버튼은 Card 머리
/// 글 동작처럼 14 를 내어 글자 끝이 화면 여백 24 에 선다(bottom-sheet.yaml headerAction.gap — 웹은 부르는 쪽이 단추에 `-mr-x3_5`).
/// 밝히지 않은 동작(⋮)은 0 이다. 닫기 버튼이 있으면 늘 닫기 몫으로 8 을 내어 건다.
abstract interface class PHeaderActionBleed {
  double get headerActionBleed;
}

const double _handleHeight = 4;

/// 머리 왼쪽 뒤로 가기([PBottomSheetContent.onBack]) — 보이는 원 40 · 아이콘 24 · 누르는 영역 44. 아이콘이 화면 여백 24 에 오고
/// 제목은 원 오른쪽 사이 4 에서 시작한다(웹 `onBack` 과 같은 값).
const double kBottomSheetBackSize = 40;
const double kBottomSheetBackIcon = 24;
const double kBottomSheetBackGap = 4;

/// 시트 본문 스크롤 — 초점 · 드러내기(`Scrollable.ensureVisible`)로 칸을 옮길 때 위 · 아래 여유(scroll-padding)를 두고, 키보드
/// 순회로 옮긴 칸은 어느 쪽에 숨어 있든 드러낸다.
/// 여유 값은 본문이 정한다([PBottomSheetBodyScrollPadding] — 끝 흐림 없는 본문 위 4 · 아래 4, 끝 흐림 본문 위 20 · 아래 80,
/// bottom-sheet.yaml body.scrollPadding, groo-design #276 · #279). 끝 흐림 본문에서는 흐림 띠 밖이 "보이는 자리"다 — 위 20 아래 ·
/// 아래 80 위에 다 든 칸은 그대로, 띠에 걸치면 띠 밖까지만 옮긴다. 여유를 받지 않는 본문(Menu Sheet)은 여유 0 이다.
///
/// 키보드 순회(Tab · Shift+Tab)는 Flutter 가 가는 방향 쪽으로만 드러내라고 부른다 — Tab 은 `keepVisibleAtEnd`(아래로만),
/// Shift+Tab 은 `keepVisibleAtStart`(위로만). 시트는 모달이라 초점이 끝 ↔ 처음을 돌아가는데(바닥 단추 → 본문 첫 칸, Shift+Tab
/// 으로 바닥 단추 → 본문 마지막 칸), 그때 칸은 반대쪽에 숨어 있어 기본 셈으로는 본문이 움직이지 않고 초점 칸이 칸 밖 · 바닥 단추 뒤에 남는다. 그래서 두
/// 방침은 "가는 방향 쪽을 먼저, 반대쪽에 숨었으면 그쪽으로" 가장 가까운 자리까지만 옮긴다(웹 초점 이동의 `block: nearest` 와 같다).
/// 이미 보이는 칸은 그대로 · 가는 방향 쪽 셈도 그대로라 넘기지 않는 이동은 전과 같다.
///
/// 초점 요소가 Field 안이면 Field 한 벌([PFieldBox] — 라벨 · 필수 표시 · 보조 액션 → 입력 → 설명 · 오류 · 글자 수)을 드러낸다 —
/// 위로 옮겨도 칸 이름표가 칸 위에 가려지지 않는다(DESIGN.md 화면 키보드). Field 가 칸보다 크면 입력 기준이다.
///
/// 여유를 초점 정책([FocusTraversalPolicy.requestFocusCallback])이 아니라 스크롤 위치에 둔 까닭 — 칸을 옮기는 정책은 초점을
/// **떠나는** 노드의 묶음 것이라, 본문을 묶음 하나로 감싸도 줄 안 꺾쇠 묶음(`OrderedTraversalPolicy`)이나 바닥 버튼에서 옮기면
/// 기본 콜백이 돈다. 칸 쪽에 두면 누가 옮기든 한 자리에서 같다(웹 `scroll-padding-top` 이 스크롤 칸의 성질인 것과 같다).
class PBottomSheetBodyScrollController extends ScrollController {
  PBottomSheetBodyScrollController({super.debugLabel});

  // 시트 짜임이 바뀌어 본문 스크롤 상자가 새로 붙을 때 이어받을 위치([_SheetKeyboardLayout]) — 머리가 스크롤 안팎을 오가도 본문
  // 내용은 화면의 같은 자리에 남는다(머리 자리 · 본문 위 안쪽 여백이 두 짜임에서 같다). 한 번 쓰면 지운다
  double? _carryOffset;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    final position = _SheetBodyScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
    final carry = _carryOffset;
    _carryOffset = null;
    if (carry != null) position.correctPixels(carry);
    return position;
  }
}

/// 시트 본문의 스크롤 여유(bottom-sheet.yaml body.scrollPadding) — 끝 흐림 없는 본문은 위 4 · 아래 4, 끝 흐림 본문은 위 20 · 아래 80
/// (흐림 아래 멈추지 않게). 두 드러내기가 이 한 곳에서 읽는다 — 본문 스크롤 위치([PBottomSheetBodyScrollController])가 초점 칸
/// (Field 한 벌)을 드러낼 때(Tab · 넘김 · 키보드가 오르내린 뒤 · 터치 다시 드러내기), 본문 안의 글 입력 칸이 제 커서를 드러낼 때
/// (`EditableText.scrollPadding`, 입력칸 상자 끝에서 잰다). 커서 · 입력칸 상자는 Field 안이라 같은 여유로 Field 를 드러냈으면 커서
/// 드러내기는 움직이지 않는다 — 서로 다른 자리로 끌지 않는다. 키보드 위 여유는 더하지 않는다 — 시트가 키보드 위로 올라간다.
class PBottomSheetBodyScrollPadding extends InheritedWidget {
  const PBottomSheetBodyScrollPadding({
    super.key,
    required this.top,
    required this.bottom,
    required super.child,
  });

  final double top;
  final double bottom;

  /// 가장 가까운 시트 본문의 스크롤 여유 — 시트 본문 밖이면 null.
  static PBottomSheetBodyScrollPadding? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PBottomSheetBodyScrollPadding>();

  @override
  bool updateShouldNotify(PBottomSheetBodyScrollPadding oldWidget) =>
      top != oldWidget.top || bottom != oldWidget.bottom;
}

class _SheetBodyScrollPosition extends ScrollPositionWithSingleContext {
  _SheetBodyScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  }) {
    FocusManager.instance.addListener(_onFocusChanged);
  }

  PBottomSheetBodyScrollPadding? get _inset => context.storageContext
      .getInheritedWidgetOfExactType<PBottomSheetBodyScrollPadding>();

  // 마지막으로 드러낸 칸 — 칸 높이가 바뀐 뒤 그 칸에 아직 초점이 있으면 한 번 더 드러낸다(아래 applyViewportDimension).
  // 사용자가 직접 끌거나 굴리면 잊는다(손으로 옮긴 자리를 되돌리지 않는다)
  RenderObject? _revealed;
  bool _revealScheduled = false;
  bool _waitingIdle = false;
  bool _disposed = false;
  double? _keyboard;

  // 칸 높이가 바뀌면(키보드가 닫히며 시트가 다시 놓이는 동안) 드러낸 칸을 레이아웃 뒤 한 번 더 드러낸다. 키보드가 닫히는
  // 마지막 구간에 시트가 최대 높이(화면 90%)에 닿으면 아래 안전 영역(홈 표시줄)만큼 칸이 다시 줄어드는데([PBottomSheetSurface]
  // safeBottom = viewPadding − viewInsets), 스크롤 위치는 칸이 커질 때만 끝 너머로 깎이고 줄어들 때는 그대로다 — 키보드가
  // 떠 있던 자리에서 끝 칸을 드러낸 넘김(Shift+Tab, 이름 칸 → 끝 줄)이 그만큼 모자라 끝 줄이 바닥 단추 뒤에 남았다.
  //
  // 키보드가 올라오면 그때 초점이 있는 본문 안 글 입력 칸을 드러낼 칸으로 기억한다 — 손가락 탭으로 들어가 라벨이 가린 채인
  // 칸도 키보드가 올라올 때 · 닫힌 뒤(초점이 남아 있으면) Field 한 벌을 가까운 쪽으로 드러낸다(DESIGN.md 화면 키보드 첫 줄 —
  // 초점이 어떻게 왔는지 가리지 않는다). 키보드가 없는 마우스 초점은 칸 높이가 그대로라 지나지 않는다
  @override
  bool applyViewportDimension(double viewportDimension) {
    final changed =
        hasViewportDimension && viewportDimension != this.viewportDimension;
    final result = super.applyViewportDimension(viewportDimension);
    final keyboard = _keyboardInset();
    final rising = _keyboard != null && keyboard > _keyboard!;
    _keyboard = keyboard;
    if (changed) {
      if (rising) _rememberFocusedTextInput();
      _scheduleRevealAgain();
    }
    return result;
  }

  // 화면 키보드 높이(물리 픽셀) — 오르내림만 본다. 레이아웃 중이라 의존을 걸지 않고 뷰에서 읽는다
  double _keyboardInset() =>
      context.storageContext
          .findAncestorWidgetOfExactType<View>()
          ?.view
          .viewInsets
          .bottom ??
      0;

  // 초점이 이 본문 안의 글 입력 칸이면 드러낼 칸으로 기억한다(키보드 순회가 드러낸 칸과 같은 자리 — 초점 노드의 RenderObject).
  // 기억했으면 참
  bool _rememberFocusedTextInput() {
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !_isTextInput(focus)) return false;
    final body = context.storageContext;
    var inBody = false;
    focus.visitAncestorElements((e) {
      inBody = identical(e, body);
      return !inBody;
    });
    if (!inBody) return false;
    _revealed = focus.findRenderObject();
    return true;
  }

  // 키보드가 이미 떠 있는 채 본문 안 다른 글 입력 칸으로 초점이 옮겨 오면(손가락 탭 포함) 키보드 높이 · 칸 높이가 그대로라
  // 위 applyViewportDimension 을 지나지 않는다 — 초점이 바뀔 때 그 칸을 기억하고, 글 입력 칸이 제 커서를 움직인 뒤(_revealAgain 이
  // 그 움직임이 끝나길 기다린다) Field 한 벌을 가까운 쪽으로 맞춘다(DESIGN.md 화면 키보드 첫 줄 — groo-design #282 "초점 칸 전체
  // 보이기는 손가락 탭이든 Tab 이든 같다"). 키보드가 없으면(마우스 · 하드웨어 키보드) 지나지 않는다 — 마우스 누름은 그대로다.
  // 이미 보이는 칸은 그대로, 긴 여러 줄 입력은 커서 기준, 손으로 끌면 잊는 규칙은 _revealAgain · drag 가 그대로 맡는다
  void _onFocusChanged() {
    if (_disposed || _keyboardInset() <= 0) return;
    if (_rememberFocusedTextInput()) _scheduleRevealAgain();
  }

  static bool _isTextInput(BuildContext focus) =>
      focus.findAncestorStateOfType<EditableTextState>() != null;

  void _scheduleRevealAgain() {
    if (_revealed == null || _revealScheduled) return;
    _revealScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      _revealAgain();
    });
  }

  void _revealAgain() {
    final object = _revealed;
    if (_disposed || object == null || !object.attached || !hasPixels) {
      return;
    }
    // 초점이 다른 칸으로 갔으면 잊는다
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || focus.findRenderObject() != object) {
      _revealed = null;
      return;
    }
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (_isTextInput(focus)) {
      // 글 입력 칸은 키보드가 오를 때 제 커서를 짧게 움직여 드러낸다(EditableText) — 그 움직임이 끝난 뒤 Field 기준으로 맞춘다
      if (isScrollingNotifier.value) {
        _waitForIdle();
        return;
      }
      // Field 도 입력도 칸보다 크면(긴 여러 줄 입력) 커서 기준 그대로 — 커서는 글 입력 칸 몫이다
      if (viewport == null ||
          (_fieldBox(object, viewport) == null &&
              object is RenderBox &&
              object.hasSize &&
              object.size.height > viewportDimension)) {
        return;
      }
    }
    // 가까운 쪽으로만 — 이미 보이면 그대로다
    ensureVisible(
      object,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  void _waitForIdle() {
    if (_waitingIdle) return;
    _waitingIdle = true;
    isScrollingNotifier.addListener(_onScrollingChanged);
  }

  void _onScrollingChanged() {
    if (isScrollingNotifier.value) return;
    _stopWaitingIdle();
    _revealAgain();
  }

  void _stopWaitingIdle() {
    if (!_waitingIdle) return;
    _waitingIdle = false;
    isScrollingNotifier.removeListener(_onScrollingChanged);
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _revealed = null;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void pointerScroll(double delta) {
    _revealed = null;
    super.pointerScroll(delta);
  }

  @override
  void dispose() {
    _disposed = true;
    _revealed = null;
    FocusManager.instance.removeListener(_onFocusChanged);
    _stopWaitingIdle();
    super.dispose();
  }

  // 드러낼 상자를 위 · 아래 여유만큼 늘려 잰다 — 위에 맞출 때(Shift+Tab · 위로 옮기기 · 끝에서 처음으로 넘김 · alignment 0)는
  // 여유만큼 더 올려 멈추고, 아래에 맞출 때(Tab · 처음에서 끝으로 넘김)는 여유만큼 더 내려 멈춘다 — 컨트롤 아랫변이 칸 아랫변에서
  // 4 위라 바깥 4 고리가 칸 안에 든다. 오프셋은 0 아래 · 끝 너머로 가지 않는다(맨 위 · 맨 아래는 본문 위 · 아래 안쪽 4 가 고리
  // 자리). 순회 방침(keepVisibleAt*)은 반대쪽에 숨은 칸도 드러낸다(위 [PBottomSheetBodyScrollController]).
  // 그 밖은 [ScrollPosition.ensureVisible] 과 같은 셈이다
  @override
  Future<void> ensureVisible(
    RenderObject object, {
    double alignment = 0.0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
    RenderObject? targetRenderObject,
  }) {
    _revealed = object;
    final inset = _inset;
    final insetTop = inset?.top ?? 0;
    final insetBottom = inset?.bottom ?? 0;
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (viewport == null || axisDirection != AxisDirection.down) {
      return super.ensureVisible(
        object,
        alignment: alignment,
        duration: duration,
        curve: curve,
        alignmentPolicy: alignmentPolicy,
        targetRenderObject: targetRenderObject,
      );
    }
    // Field 안의 초점 요소는 Field 한 벌(라벨 · 필수 표시 · 보조 액션 → 입력 → 설명 · 오류 · 글자 수)을 드러낸다 — 칸 이름표가
    // 칸 위 · 바닥 단추 뒤에 가려지지 않게(DESIGN.md 화면 키보드 "초점 칸 전체가 … 보입니다"). 넘김 · 일반 Tab / Shift+Tab ·
    // 키보드가 닫힌 뒤 다시 드러내기가 모두 여기를 지난다. Field 가 칸보다 크면(긴 여러 줄 입력) 입력 기준 그대로다
    final field = _fieldBox(object, viewport);
    final revealed = field ?? object;
    final target = field == null ? targetRenderObject : null;
    var rect = revealed.paintBounds;
    if (target != null && target != revealed) {
      rect = MatrixUtils.transformRect(
        target.getTransformTo(revealed),
        revealed.paintBounds.intersect(target.paintBounds),
      );
    }
    if (insetTop > 0 || insetBottom > 0) {
      // 칸 + 여유가 보이는 자리보다 크면(큰 글자에 키보드가 떠 머리 · 바닥 사이가 좁을 때) 칸 전체를 먼저 보이고 — bottom-sheet.md
      // 키보드(폰) "초점 칸 전체가 바닥 위에 보이게" — 남는 자리를 위 여유부터 채운 뒤 아래 여유에 준다. 같은 비율로 줄이면 칸
      // 윗변이 위 흐림 띠 안에 놓이고(가로 폰 AX5 en 키보드 — 칸 113 에 칸 91, 위 4.4), 키보드가 닫혀 여유가 다 돌아오면 다시
      // 드러내기가 그만큼 위치를 옮겼다(QA 5차 13). 위 여유를 다 채우면 칸이 커져도 윗변은 띠 밖 그대로라 키보드를 내려도 칸은
      // 이미 보인다 — 위치를 이어받는다. 웹 `scroll-padding` 의 가까운 쪽 드러내기도 칸이 남는 자리보다 크면 윗변을 맞춘다
      var top = insetTop;
      var bottom = insetBottom;
      final room = viewportDimension - rect.height;
      if (hasViewportDimension && room < top + bottom) {
        top = clampDouble(room, 0, insetTop);
        bottom = clampDouble(room - top, 0, insetBottom);
      }
      rect = Rect.fromLTRB(
        rect.left,
        rect.top - top,
        rect.right,
        rect.bottom + bottom,
      );
    }
    double reveal(double a) => clampDouble(
      viewport.getOffsetToReveal(revealed, a, rect: rect, axis: axis).offset,
      minScrollExtent,
      maxScrollExtent,
    );
    // 아랫변이 칸 아래로 나갔으면 아랫변을 칸 아래에(Tab 쪽), 윗변이 칸 위로 나갔으면 윗변을 칸 위에(Shift+Tab 쪽) 맞춘다
    double? toEnd() {
      final t = reveal(1);
      return t > pixels ? t : null;
    }

    double? toStart() {
      final t = reveal(0);
      return t < pixels ? t : null;
    }

    final to = switch (alignmentPolicy) {
      ScrollPositionAlignmentPolicy.explicit => reveal(alignment),
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd =>
        toEnd() ?? toStart() ?? pixels,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart =>
        toStart() ?? toEnd() ?? pixels,
    };
    if (to == pixels) return Future<void>.value();
    if (duration == Duration.zero) {
      jumpTo(to);
      return Future<void>.value();
    }
    return animateTo(to, duration: duration, curve: curve);
  }

  // [object] 를 감싼 가장 가까운 Field 상자 — 본문 뷰포트 안에서만 찾고, 칸보다 크면 없는 셈이다(입력 기준)
  RenderBox? _fieldBox(RenderObject object, RenderAbstractViewport viewport) {
    for (
      RenderObject? node = object;
      node != null && !identical(node, viewport);
      node = node.parent
    ) {
      if (node is PFieldBox) {
        return node.hasSize &&
                hasViewportDimension &&
                node.size.height <= viewportDimension
            ? node
            : null;
      }
    }
    return null;
  }
}

/// 끝 흐림 없는 본문 — 시트 라우트의 본문 컨트롤러를 쓰고, 라우트 밖(카탈로그 · 테스트의 [PBottomSheetView])에서는 제 것을 둔다.
///
/// [fill] 이면 본문이 남는 높이(안쪽 여백을 뺀)를 그대로 받는다 — 고정 높이 시트(검색 시트)에서 검색칸이 위에 붙고 결과만
/// 그 안에서 스크롤하게(searchable-list.md 「끝 흐림은 결과에만」). 본문은 칸 높이와 같아 바깥은 스크롤할 거리가 없다.
class _PlainBodyScroll extends StatefulWidget {
  const _PlainBodyScroll({
    required this.controller,
    required this.padding,
    required this.fill,
    required this.child,
  });

  final ScrollController? controller;
  final EdgeInsets padding;
  final bool fill;
  final Widget child;

  @override
  State<_PlainBodyScroll> createState() => _PlainBodyScrollState();
}

class _PlainBodyScrollState extends State<_PlainBodyScroll> {
  PBottomSheetBodyScrollController? _own;

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget scroll(Widget child) => SingleChildScrollView(
      key: const ValueKey('p-bottom-sheet-body'),
      controller:
          widget.controller ?? (_own ??= PBottomSheetBodyScrollController()),
      padding: widget.padding,
      child: child,
    );
    if (!widget.fill) return scroll(widget.child);
    return LayoutBuilder(
      builder: (context, constraints) => !constraints.hasBoundedHeight
          ? scroll(widget.child)
          : scroll(
              SizedBox(
                height: math.max(
                  0.0,
                  constraints.maxHeight - widget.padding.vertical,
                ),
                child: widget.child,
              ),
            ),
    );
  }
}

/// 시트 안에서 시트를 닫는 길 — 바닥 버튼 · 닫기 버튼이 부른다(`PBottomSheet.of(context)`).
abstract interface class PBottomSheetController {
  /// 닫기를 청한다 — 입력 폼에 바뀐 값이 있으면 먼저 "작성한 내용이 사라져요" 를 묻고, 계속 작성하면 그대로 둔다.
  /// 닫기 버튼 · 뒤로 가기 · `Esc` · 바깥 누르기 · 끌기가 모두 이 길이다. 시트 안에 한 단계가 열려 있으면(interceptClose) 청은
  /// 그 단계를 닫는 데 쓰인다 — [wholeSheet] 면 그 단계를 건너뛰고 시트 전체를 닫는다(닫기 원 · 바깥 누르기 · 끌기).
  Future<void> requestClose({bool wholeSheet = false});

  /// 묻지 않고 닫는다 — 저장을 마친 뒤처럼 바뀐 값이 이미 처리된 때. [result] 가 `PBottomSheet.show` 의 결과다.
  void close([Object? result]);

  /// 본문 스크롤 — 본문이 스크롤된 동안은 끌어서 닫지 않는다.
  ScrollController get bodyController;

  /// 저장 중 — 참인 동안은 닫는 길(닫기 버튼 · 뒤로 가기 · 예측형 뒤로 · `Esc` · 바깥 누르기 · 끌기 · 손잡이 · 머리 ←)을
  /// 받지 않고 시트 안 누름도 받지 않는다. 닫기 버튼은 흐리게 하지 않고 모양 그대로 둔다(바닥 단추의 로딩이 "기다려라" 를
  /// 말한다). 저장 핸들러가 시작할 때 `setBusy(true)`, `finally` 에서 `setBusy(false)` 를 부른다 — 실패 Callout 을 그릴
  /// 폼이 저장 중에 없어지지 않게 한다. [close] 는 막지 않는다(저장에 성공한 폼이 부른다).
  /// 켜기 · 끄기는 짝으로 센다 — 한 시트 안의 두 저장이 겹치면 둘 다 끝나야 풀린다.
  void setBusy(bool busy);

  /// 지금 저장 중인가([setBusy]).
  bool get busy;
}

/// 가장 가까운 시트의 닫는 길을 내려준다.
class PBottomSheetScope extends InheritedWidget {
  const PBottomSheetScope({
    super.key,
    required this.controller,
    this.fixedHeight = false,
    required super.child,
  });

  final PBottomSheetController controller;

  /// 처음부터 화면 높이의 90% 로 고정한 시트(`PBottomSheet.show(fixedHeight: true)` — 검색 시트)인가. 그러면
  /// [PBottomSheetContent] 의 본문(끝 흐림 없는 본문)이 남는 높이를 그대로 받는다.
  final bool fixedHeight;

  static PBottomSheetController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PBottomSheetScope>()
      ?.controller;

  /// 가장 가까운 시트가 고정 높이인가([fixedHeight]). 시트 밖이면 거짓.
  static bool fixedHeightOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PBottomSheetScope>()
          ?.fixedHeight ??
      false;

  @override
  bool updateShouldNotify(PBottomSheetScope oldWidget) =>
      controller != oldWidget.controller ||
      fixedHeight != oldWidget.fixedHeight;
}

/// 시트 표면 — 위 두 모서리만 둥근(24) 면. 그림자 없이 딤과 표면 색으로 뜬다. 최대 폭 480, 아래에 안전 영역을 더한다.
/// 손잡이는 스냅 높이를 둘 때만 단다.
///
/// 높이는 내용만큼이고 놓인 자리 높이의 [maxHeightFactor] 를 넘지 않는다(라우트는 화면 높이의 90% 를 직접 준다).
/// [fixedHeight] 면 그 높이로 고정한다(검색 시트 — 처음부터 90%, 스냅 높이가 있는 시트 — 아래를 화면 밖으로 내려 보이는
/// 만큼만 보인다).
class PBottomSheetSurface extends StatelessWidget {
  const PBottomSheetSurface({
    super.key,
    required this.child,
    this.showHandle = false,
    this.onHandleTap,
    this.maxHeightFactor = 1,
    this.fixedHeight = false,
    this.topRadius = PRounded.r6,
  });

  final Widget child;
  final bool showHandle;
  final VoidCallback? onHandleTap;

  /// 위 두 모서리 — 기본 24(Bottom Sheet). Menu Sheet 는 20(r5).
  final double topRadius;
  final double maxHeightFactor;
  final bool fixedHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    // 홈 표시줄 만큼 — 키보드가 올라와 있으면 시트가 그 위에 서므로 더하지 않는다
    final safeBottom = math.max(
      0.0,
      media.viewPadding.bottom - media.viewInsets.bottom,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight * maxHeightFactor
            : double.infinity;
        // 좌우 안전 영역 — 시트는 가운데에 서므로 화면 끝과의 틈을 빼고 겹친 만큼만 비운다(접힌 폴더블 ·
        // 가로로 돌린 폰에서 시트가 화면 폭을 다 쓰면 머리의 닫기가 옆 상태 칸에 들어가지 않게)
        final screenWidth = MediaQuery.sizeOf(context).width;
        final sheetWidth = math.min(constraints.maxWidth, kBottomSheetMaxWidth);
        final left = bottomSheetLeft(screenWidth, sheetWidth, media.padding);
        final safeLeft = math.max(0.0, media.padding.left - left);
        final safeRight = math.max(
          0.0,
          media.padding.right - (screenWidth - left - sheetWidth),
        );
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: kBottomSheetMaxWidth,
            minHeight: fixedHeight && maxHeight.isFinite ? maxHeight : 0,
            maxHeight: maxHeight,
          ),
          child: DecoratedBox(
            key: const ValueKey('p-bottom-sheet-root'),
            decoration: BoxDecoration(
              color: c.bgLayerFloating,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(topRadius),
              ),
            ),
            // 고정 높이(스냅 높이)면 그 높이를 내용에 그대로 넘긴다 — 느슨하게 넘기면 내용이 제 높이로 줄어
            // 본문이 남는 자리를 채우지 못하고 바닥이 내용 바로 아래에 붙는다([PBottomSheetContent] 의 "채운다")
            child: Stack(
              fit: fixedHeight && maxHeight.isFinite
                  ? StackFit.expand
                  : StackFit.loose,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: safeLeft,
                    right: safeRight,
                    bottom: safeBottom,
                  ),
                  // 시트 안의 띠 · 본문은 다시 들이지 않는다 — 폭과 안전 영역은 시트가 정했다
                  child: PScreenContent.handled(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeLeft: true,
                      removeRight: true,
                      child: child,
                    ),
                  ),
                ),
                if (showHandle)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ExcludeSemantics(
                      child: Center(
                        child: GestureDetector(
                          key: const ValueKey('p-bottom-sheet-handle'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onHandleTap,
                          // 누르는 영역 44 × 44 — 막대는 시트 위 6
                          child: SizedBox(
                            width: PTouch.min,
                            height: PTouch.min,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  top: PSpacing.x1_5,
                                ),
                                child: DecoratedBox(
                                  key: const ValueKey(
                                    'p-bottom-sheet-handle-bar',
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.strokeNeutralWeak,
                                    borderRadius: BorderRadius.circular(
                                      PRounded.full,
                                    ),
                                  ),
                                  child: const SizedBox(
                                    width: _handleWidth,
                                    height: _handleHeight,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 시트의 머리 · 본문 · 바닥. 라우트 안(`PBottomSheet.show` 의 builder)에서 쓴다.
///
/// 머리 — 위 24 · 아래 16(끝 흐림 없는 본문이면 머리 12 + 본문 위 안쪽 4) · 좌우 화면 여백 24, 제목 22 / 30 · 700(늘 있다), 설명 16 / 22 · `fg-neutral-muted`(덧붙일 말이
/// 있을 때만 한 문장), 제목 ↔ 설명 8. 닫기 버튼이 있으면 제목 오른쪽 64 를 비운다. 닫기 버튼은 오른쪽 위 원 28 +
/// 누르는 영역 44 — 조회 · 고르기 · 시트의 입력 폼에 둔다.
/// 본문 — 좌우 24, 넘치면 이 안에서 스크롤. [scrollFog] 면 끝 흐림(위 20 · 아래 80, 늘 켜짐)과 본문 안 여백 위 20 ·
/// 아래 80 을 둔다 — 넘칠 수 있는 본문(목록 · 긴 폼)에만. 바닥이 없으면 본문 아래 16. 목록([PList])을 바로 두면
/// 줄이 제 좌우 여백(24)을 가지므로 [flushBody] 로 본문 좌우를 뺀다.
/// 바닥 — 위 12(끝 흐림 없는 본문이면 본문 아래 안쪽 4 + 바닥 8) · 좌우 24 · 아래 16, 버튼 하나면 폭 전체 · 둘이면 반씩(사이 8).
/// Button large 48 만 둔다.
class PBottomSheetContent extends StatelessWidget {
  PBottomSheetContent({
    super.key,
    required this.title,
    this.description,
    this.eyebrow,
    this.showCloseButton = true,
    this.closeLabel,
    this.onClose,
    required this.body,
    this.footer = const [],
    this.footerRow,
    this.scrollFog = false,
    this.flushBody = false,
    this.closePressed = false,
    this.headerAction,
    this.onBack,
    this.backLabel,
    this.step,
    this.stepKey,
  }) : assert(
         !showCloseButton || closeLabel != null,
         '닫기 버튼의 이름(closeLabel)이 필요하다',
       ),
       assert(
         onBack == null || backLabel != null,
         '뒤로 가기 버튼의 이름(backLabel)이 필요하다',
       ),
       assert(footer.length <= 2, '바닥 버튼은 하나 또는 둘이다'),
       assert(
         footerRow == null || footer.isEmpty,
         '바닥 줄(footerRow)을 직접 주면 바닥 버튼(footer)은 비운다',
       ),
       assert(
         footer.every((b) => b.size == PButtonSize.large),
         '바닥 버튼은 Button large 48 이다',
       );

  /// 무엇을 하는 시트인지("거래 추가" · "기간"). 늘 둔다.
  final String title;

  /// 덧붙일 말이 있을 때만 한 문장(해요체 · 마침표).
  final String? description;

  /// 제목 위 작은 글("1 / 2단계") — t3 13/18 · fg-neutral-subtle, 제목과 사이 2. 단계가 있는 폼 시트에만 둔다.
  final String? eyebrow;

  /// 오른쪽 위 닫기 버튼(기본 켬).
  final bool showCloseButton;

  /// 닫기 버튼의 이름("닫기") — 앱이 지역화해 넘긴다.
  final String? closeLabel;

  /// 닫기 버튼을 누르면 — 비우면 시트의 닫는 길([PBottomSheetController.requestClose]).
  final VoidCallback? onClose;

  final Widget body;

  /// 바닥 버튼 — 입력 폼은 저장 하나, 고르기는 초기화(왼쪽) + 적용(오른쪽).
  final List<PButton> footer;

  /// 바닥 줄을 직접 그린다 — 스펙의 바닥(버튼 하나 · 둘)에 없는 짜임(수정 폼 왼쪽 [삭제] + [저장], I-10 태그 · 챗봇 입력 줄)에만.
  /// [footer] 와 같은 여백(위 12 · 좌우 24 · 아래 16 — 끝 흐림 없는 본문 바로 아래면 위 12 를 본문 아래 안쪽 4 + 8 로 나눈다)
  /// 안에 놓인다.
  final Widget? footerRow;

  /// 끝 흐림 — 넘칠 수 있는 본문에만.
  final bool scrollFog;

  /// 본문 좌우 여백을 뺀다 — [PList] 처럼 줄이 제 여백을 가진 본문.
  final bool flushBody;

  /// 닫기 버튼을 눌린 모습으로 그린다 — 카탈로그의 정지한 견본.
  final bool closePressed;

  /// 머리 오른쪽 동작 자리 — 닫기 원 왼쪽 사이 4 에 서는 단추 하나(Button ghost 아이콘만 36 · "{항목 이름} 더보기").
  /// 들어간 시트 안에서 동작이 여럿일 때 ⋮ 를 둔다(줄 끝 ⋮ 를 두지 않는 원칙, 2026-10-25). 초점 차례는 제목 → 동작 → 닫기다.
  /// 닫기 버튼이 없으면 오른쪽 끝(화면 여백 24)에 선다. 한 단계 시트의 글 단추([완료] — `StepDoneButton`)도 이 자리이고, 끝 블리드
  /// 14 로 글자 끝이 화면 여백 24 에 선다([PHeaderActionBleed]). 제목과 한 줄이고 카드 머리와 같은 판정으로 큰 글자에서 제목 아래
  /// 줄 오른쪽 끝으로 내려간다([_SheetHeaderLayout], bottom-sheet.yaml headerAction · groo-design #311).
  final Widget? headerAction;

  /// 머리 왼쪽 뒤로 가기 — 같은 시트 안에서 한 단계 되돌아갈 때(← 아이콘 단추, 보이는 40 · 누르는 44 · 아이콘 24). 제목은 그
  /// 오른쪽 사이 4 에서 시작한다. 초점 차례는 뒤로 → 제목 → 동작 → 닫기다. 웹 `onBack` 과 같은 이름 · 같은 값이다.
  final VoidCallback? onBack;

  /// 뒤로 가기 버튼의 이름("뒤로") — 앱이 지역화해 넘긴다. [onBack] 이 있으면 필요하다.
  final String? backLabel;

  /// 두 단계 시트의 단계 깊이 — 비우면 ← 가 있으면 1, 없으면 0. 깊이가 커지면 초점은 새 단계 제목으로, 작아지면 앞 단계에서 누른
  /// 자리(없으면 그 단계 제목)로 간다([PStepFocus] · bottom-sheet.md "초점 · 뒤로 가기"). 웹 `step` 과 같은 이름 · 같은 값이다.
  final int? step;

  /// 단계 열쇠 — ← 가 있는 단계끼리 오가는 흐름(나눈 내역 목록 → 한 줄 · 거래 추가 2단계 → 안 단계)은 단계마다 다른 열쇠를 준다.
  /// 바뀌면 새 단계로 보고, ← 를 누르고 바뀌었으면 돌아오기로 본다(웹 `stepKey`). 비우면 이 내용의 [key] 를 쓴다.
  final Object? stepKey;

  /// 제목의 가장 긴 낱말 폭(keepAll 낱말 · 실제 글자 배율) — 머리 동작을 제목 옆에 둘지 가르는 값([headerActionFitsInline]). 같은
  /// 글 · 모양으로 따로 잰다. 웹 min-content 와 같은 값이다 — 하이픈 뒤도 끊는 자리다([keepAllMinContent]).
  double _longestWord(
    BuildContext context,
    TextStyle style,
  ) => keepAllMinContent(
    TextSpan(
      text: keepAll(title),
      // 재기만 하는 글 — 그리지 않지만 읽는 이름 가드(keep_all_semantics_guard_test)에 맞춰 원래 글을 단다
      semanticsLabel: title,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    scaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  )!;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final controller = PBottomSheetScope.maybeOf(context);

    // ← 가 있으면 위 글 · 제목이 원 오른쪽 사이 4 에서 시작한다
    const backInset =
        kBottomSheetBackSize +
        kBottomSheetBackGap -
        (kBottomSheetBackSize - kBottomSheetBackIcon) / 2;

    // 머리 아래 16 — 끝 흐림 없는 본문이면 머리 12 + 본문 위 안쪽 4 로 나눈다. 첫 줄 컨트롤(높이 36 이상)의 초점 고리
    // (바깥 4)가 본문 스크롤 칸에 잘리지 않고, 보이는 거리는 그대로 16 이다(bottom-sheet.yaml header.paddingBottom ·
    // body.paddingTop, DESIGN.md "스크롤 칸 가장자리"). 끝 흐림을 건 본문은 위 20 이 그 자리라 나누지 않는다. 앱의 시트는
    // 머리 바로 아래가 늘 본문이다(사이 칸을 받는 자리가 없다 — 머리 동작 · 닫기는 머리 안에 겹쳐 선다)
    final bodyInsetTop = scrollFog ? 0.0 : PSpacing.x1;

    // 바닥 위 12 — 끝 흐림 없는 본문이면 본문 아래 안쪽 4 + 바닥 8 로 나눈다. 마지막 줄 컨트롤(높이 36 이상)의 초점 고리(바깥
    // 4)가 본문 스크롤 칸에 잘리지 않고, 가만히 있을 때 보이는 거리는 그대로 12 다(bottom-sheet.yaml body.paddingBottomAboveFooter
    // · footer.paddingTop, groo-design #279). 바닥을 직접 짜는 자리([footerRow])도 같다. 끝 흐림을 건 본문은 아래 80 이 그
    // 자리라 나누지 않는다. 바닥이 없으면 본문 아래 16(바닥의 아래 여백)
    final hasFooter = footer.isNotEmpty || footerRow != null;
    final bodyInsetBottom = scrollFog
        ? 0.0
        : hasFooter
        ? PSpacing.x1
        : PSpacing.x4;
    // 제목은 시트의 이름이 읽는다 — 다시 읽지 않는다. 칸 폭을 보고 줄을 고른다 — 한 줄보다 긴 낱말은 새 줄 맨 앞에서
    // 시작해 칸 끝에서 끊긴다(groo-design #307 — AX5 en "Add tran / saction" 이 아니라 낱말 사이에서)
    final titleStyle = PTypography.t8.copyWith(
      color: c.fgNeutral,
      fontWeight: FontWeight.w700,
    );
    // 두 단계 — 들어가면 새 단계 제목, ← 로 돌아오면 앞 단계에서 누른 자리(PFocusReturn.stepChanged)
    final titleText = PStepFocus(
      step: step ?? (onBack == null ? 0 : 1),
      // 열쇠가 없으면 내용의 key(단계마다 다른 key — 'split-step' · 'split-item-step-0')로 단계를 가른다
      stepKey: stepKey ?? key,
      child: ExcludeSemantics(
        child: KeepAllFitText(
          title,
          textKey: const ValueKey('p-bottom-sheet-title'),
          style: titleStyle,
        ),
      ),
    );
    final eyebrowText = eyebrow == null
        ? null
        : Text(
            eyebrow!,
            key: const ValueKey('p-bottom-sheet-eyebrow'),
            style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
          );
    final descriptionText = description == null
        ? null
        : Text(
            keepAll(description!),
            semanticsLabel: description,
            key: const ValueKey('p-bottom-sheet-description'),
            style: PTypography.t5.copyWith(color: c.fgNeutralMuted),
          );
    final headerPadding = EdgeInsets.fromLTRB(
      PSpacing.globalGutter,
      PSpacing.x6,
      PSpacing.globalGutter,
      PSpacing.x4 - bodyInsetTop,
    );

    // 머리 버튼(닫기 원 · ⋮ · ←)은 px 그대로이고, 자리만 제목 첫 줄 가운데를 따른다 — 제목(t8 22 / 30) · 위 글(t3 13 / 18)의 실제
    // 줄 높이(글자 배율 × 줄 비율)로 잰다. 100% 에서 줄 높이 30 이라 닫기 원 위 24 · ⋮ 위 20 그대로다(bottom-sheet 레시피,
    // groo-design #263 — top = x6 + 줄 높이 ÷ 2 − 15)
    final scaler = MediaQuery.textScalerOf(context);
    final titleLine = _lineHeight(scaler, PTypography.t8);
    final titleShift = (titleLine - _titleLineBase) / 2;

    final Widget header = headerAction == null
        ? Padding(
            key: const ValueKey('p-bottom-sheet-header'),
            padding: headerPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: PSpacing.x2,
              children: [
                if (eyebrowText != null)
                  Padding(
                    padding: EdgeInsets.only(
                      left: onBack == null ? 0 : backInset,
                    ),
                    child: eyebrowText,
                  ),
                Padding(
                  // 닫기 버튼 자리 — 24 + 원 28 + 12 = 64 중 화면 여백 24 를 뺀 40
                  padding: EdgeInsets.only(
                    left: onBack == null ? 0 : backInset,
                    right: showCloseButton ? _closeReserve : 0,
                  ),
                  child: titleText,
                ),
                ?descriptionText,
              ],
            ),
          )
        // 머리 오른쪽 동작이 있으면 제목 줄이 동작의 실제 폭을 비우고, 반 폭을 넘으면 동작을 제목 아래 줄 오른쪽 끝으로 내린다
        // ([_SheetHeaderLayout])
        : _SheetHeaderLayout(
            key: const ValueKey('p-bottom-sheet-header'),
            padding: headerPadding,
            titleInset: onBack == null ? 0 : backInset,
            closeReserve: showCloseButton ? _closeReserve : 0,
            titleLongestWord: _longestWord(context, titleStyle),
            // 보이는 단추 오른쪽 끝이 제목 줄(닫기 몫을 비운 폭) 끝에서 바깥으로 내어 거는 몫 — 닫기가 있으면 8(닫기 원 왼쪽 사이 4),
            // 없으면 동작이 밝힌 값([PHeaderActionBleed] — [완료] 14, ⋮ 0)
            bleed: showCloseButton
                ? _closeBleed
                : switch (headerAction) {
                    final PHeaderActionBleed b => b.headerActionBleed,
                    _ => 0.0,
                  },
            // 세로는 닫기 원(위 24 · 높이 28, 제목 첫 줄을 따라 내려간다)과 가운데를 맞춘다
            inlineTop:
                PSpacing.x6 + titleShift + (_closeCircle - PTouch.min) / 2,
            eyebrow: eyebrowText,
            title: titleText,
            description: descriptionText,
            // 누르는 영역은 사방 4 넓은 44 — 닫기의 누르는 영역과 겹치는 자리는 닫기가 이긴다(뒤에 그려진다).
            // 글 단추([Done])는 제 폭 그대로다
            action: _HeaderActionSlot(
              key: const ValueKey('p-bottom-sheet-header-action'),
              child: headerAction!,
            ),
          );

    final headerBox = LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          // 읽는 차례: 뒤로 → 제목 → 동작 → 닫기
          if (onBack != null)
            Positioned(
              key: const ValueKey('p-bottom-sheet-back-slot'),
              // 보이는 원 40 의 왼쪽은 화면 여백 24 보다 8 안쪽(아이콘 24 가 여백 24 에 온다), 세로는 제목 첫 줄 가운데에 맞춘다.
              // 누르는 영역은 사방 2 넓은 44 — 제목 첫 줄은 글자 배율을 따라 커지므로 가운데도 따라간다
              // 위 글이 있으면 그 높이(큰 글자에서 줄을 바꾸면 여러 줄) + 사이 8 아래가 제목이다
              top:
                  PSpacing.x6 +
                  (eyebrow == null
                      ? 0
                      : _eyebrowHeight(
                              context,
                              eyebrow!,
                              constraints.maxWidth -
                                  2 * PSpacing.globalGutter -
                                  backInset,
                            ) +
                            PSpacing.x2) +
                  titleLine / 2 -
                  PTouch.min / 2,
              left:
                  PSpacing.globalGutter -
                  (kBottomSheetBackSize - kBottomSheetBackIcon) / 2 -
                  (PTouch.min - kBottomSheetBackSize) / 2,
              width: PTouch.min,
              height: PTouch.min,
              // 저장 중에는 누름을 삼킨다 — 앞 단계로 가면 실패 Callout 을 그릴 폼이 없어진다(모양은 그대로)
              child: _BackButton(
                label: backLabel!,
                onTap: () {
                  if (controller?.busy ?? false) return;
                  // 다음 단계 바뀜은 돌아오기다 — 초점을 이 단계로 들어갈 때 누른 자리로(PStepFocus)
                  PFocusReturn.noteStepBack(context);
                  onBack!();
                },
              ),
            ),
          header,
          if (showCloseButton)
            Positioned(
              // 원 28 의 자리는 위 24 · 오른쪽 24(큰 글자에서는 제목 첫 줄을 따라 내려간다) — 누르는 영역 44 는 사방 8 넓다
              top: PSpacing.x6 + titleShift - (PTouch.min - _closeCircle) / 2,
              right: PSpacing.globalGutter - (PTouch.min - _closeCircle) / 2,
              child: _CloseButton(
                label: closeLabel!,
                pressed: closePressed,
                // 저장 중에는 아무 일도 없다 — 덮어쓴 onClose 도 같다
                onTap: () {
                  if (controller?.busy ?? false) return;
                  (onClose ?? () => controller?.requestClose())();
                },
              ),
            ),
        ],
      ),
    );

    // 본문 — 넘치면 이 안에서 스크롤. 끝에서 더 끌어도 뒤로 번지지 않는다(clamping)
    final padded = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: flushBody ? 0 : PSpacing.globalGutter,
      ),
      child: body,
    );
    // 본문 스크롤 여유(bottom-sheet.yaml body.scrollPadding) — 본문 스크롤 위치의 초점 칸 드러내기와 글 입력 칸의 커서 드러내기가
    // 같이 읽는다. 끝 흐림 본문은 위 20 · 아래 80(흐림 끝과 같은 값 — 키보드로 옮긴 칸이 흐림 아래 멈추지 않는다). 끝 흐림 없는
    // 본문은 위 4 · 아래 4 — 위는 본문 위 안쪽 4(맨 위에서 첫 줄 고리가 드는 자리)와 같은 값이라 내려간 칸에서 초점이 돌아와도
    // 고리가 든다. 아래는 바닥이 있든 없든 4 — 키보드로 내려간 칸이 칸 아래 끝에서 4 띄우고 멈춘다
    final fog = scrollFogMetrics(PScrollFogUse.overlayBody);
    final fills = PBottomSheetScope.fixedHeightOf(context);
    // 초점 차례는 보이는 차례 머리 → 본문 → 바닥이고 거꾸로도 같다(WCAG 2.4.3 — 웹은 DOM 차례). 셋을 각각 초점 묶음으로 두고
    // 바깥이 그 차례를 못 박는다(아래 [_SheetPart]). 읽는 차례(화면 위치)로 한 줄에 세우면 키보드로 칸이 작아져 본문 아래쪽
    // 칸이 바닥 단추 아래로 밀려났을 때 바닥 단추가 그 칸들보다 앞에 섰다(목표 금액에서 Tab → 저축액 · 목표일 · 아이콘 ·
    // 색을 건너뛰고 [추가]). 본문 안은 칸끼리 같이 움직이므로 읽는 차례가 보이는 차례 그대로다
    Widget bodyBoxOf(Widget content) => FocusTraversalGroup(
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(physics: const ClampingScrollPhysics(), scrollbars: false),
        child: PBottomSheetBodyScrollPadding(
          top: scrollFog ? fog.fogStart : PSpacing.x1,
          bottom: scrollFog ? fog.fogEnd : PSpacing.x1,
          child: scrollFog
              ? PScrollFog(
                  use: PScrollFogUse.overlayBody,
                  controller: controller?.bodyController,
                  child: content,
                )
              : _PlainBodyScroll(
                  controller: controller?.bodyController,
                  padding: EdgeInsets.only(
                    top: bodyInsetTop,
                    bottom: bodyInsetBottom,
                  ),
                  // 고정 높이 시트(검색 시트)는 본문이 남는 높이를 그대로 받는다 — 검색칸이 위에 붙고 결과만 스크롤한다
                  fill: fills,
                  child: content,
                ),
        ),
      ),
    );

    final Widget? footerBox = !hasFooter
        ? null
        : Padding(
            key: const ValueKey('p-bottom-sheet-footer'),
            // 위 — 끝 흐림 없는 본문이면 8(본문 아래 안쪽 4 와 합쳐 12), 끝 흐림 본문이면 12
            padding: EdgeInsets.fromLTRB(
              PSpacing.globalGutter,
              scrollFog ? PSpacing.x3 : PSpacing.x2,
              PSpacing.globalGutter,
              PSpacing.x4,
            ),
            // 둘이면 짝 버튼 — 라벨이 반 폭을 넘으면 세로로 쌓는다(주 버튼이 위, 03A-013)
            // 바닥 버튼은 스낵바가 피할 자리다(snackbar.md — 바닥 버튼 위 8). 여백이 아니라 버튼 줄을 감싸 띠가 [삭제] ·
            // [수정] 을 덮지 않고 버튼 윗변 위 8 에 선다
            child: PSnackbarAvoidOverlap(
              child: footerRow != null
                  ? footerRow!
                  : footer.length == 2
                  ? PResponsivePair(
                      secondary: footer.first,
                      primary: footer.last,
                    )
                  : Row(
                      spacing: PSpacing.x2,
                      children: [for (final b in footer) Expanded(child: b)],
                    ),
            ),
          );

    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: title,
      child: _SheetKeyboardLayout(
        header: headerBox,
        body: padded,
        bodyBox: bodyBoxOf,
        footer: footerBox,
        scrollFog: scrollFog,
        fills: fills,
        bodyInsetTop: bodyInsetTop,
        bodyInsetBottom: bodyInsetBottom,
        controller: controller?.bodyController,
      ),
    );
  }
}

/// 시트의 짜임 — 보통은 머리 · 본문(스크롤) · 바닥을 세로로 쌓는다(머리 · 바닥 고정). 본문 자리가 모자라면 머리가 본문과
/// 함께 스크롤되고 바닥은 시트 아래(키보드가 있으면 키보드 위)에 그대로 선다(bottom-sheet.md 키보드 규정 · 넘침 규정).
///
/// 본문의 보이는 자리는 보통 짜임에서 시트 높이 − 머리 − 바닥 − 스크롤 여유(끝 흐림 본문 위 20 + 아래 80 · 흐림 없는 본문
/// 위 4 + 아래 4)다. 둘 중 하나면 머리를 스크롤 안으로 넣는다.
/// - 넘침 — 보이는 자리가 0 이하다(머리 + 바닥 + 스크롤 여유가 시트를 넘는다). 키보드 · 초점과 상관없다. 가로 폰 큰 글자(874 ×
///   402 · AX5 en 거래 1단계 — 머리 292 + 바닥 127 > 시트 362)처럼 키보드 없이도 본문 자리가 없을 때다(groo-design #313 · #315).
/// - 키보드 — ① 화면 키보드가 떠 있다 ② 초점이 본문 안 글 입력 칸이다 ③ 보이는 자리가 초점 칸(Field 한 벌, Field 밖이면
///   입력칸 상자) 높이보다 작다. 큰 글자(AX5)에서 머리가 시트 절반을 넘게 차지해 본문이 칸 한 벌도 못 담을 때다.
/// 보통 글자 · 세로 폰에서는 둘 다 걸리지 않아 지금 짜임 그대로다. 둘 다 풀려야(자리가 넉넉해져야) 보통 짜임으로 돌아온다 —
/// 키보드를 내려도 여전히 넘치면 머리 스크롤이 그대로 이어진다(한 레이아웃 안에서 두 조건을 함께 세므로 풀렸다 다시 걸리는 프레임이
/// 없다). 셈은 짜임과 상관없는 값(시트 높이 · 머리 · 바닥 · 칸 높이)이라 두 짜임을 오가며 떨지 않는다.
///
/// 머리 · 본문 · 바닥은 짜임이 바뀌어도 [GlobalKey] 로 옮겨 붙어 입력값 · 초점 · 키보드가 그대로다. 머리는 숨기지 않고
/// 스크롤로 밀려날 뿐이라 낭독 트리 · 초점 차례(머리 → 본문 → 바닥)도 그대로다 — 맨 위로 올리면 다시 보인다.
class _SheetKeyboardLayout extends StatefulWidget {
  const _SheetKeyboardLayout({
    required this.header,
    required this.body,
    required this.bodyBox,
    required this.footer,
    required this.scrollFog,
    required this.fills,
    required this.bodyInsetTop,
    required this.bodyInsetBottom,
    required this.controller,
  });

  /// 머리 — 위 글 · 제목 · 설명 · ← · 머리 동작 · 닫기.
  final Widget header;

  /// 본문 내용(좌우 여백까지) — 머리가 스크롤될 때 그 스크롤 안에 넣는다.
  final Widget body;

  /// 보통 짜임의 본문 칸 — 본문 내용을 스크롤 · 끝 흐림 · 스크롤 여유로 감싼다.
  final Widget Function(Widget body) bodyBox;
  final Widget? footer;
  final bool scrollFog;
  final bool fills;
  final double bodyInsetTop;
  final double bodyInsetBottom;
  final ScrollController? controller;

  @override
  State<_SheetKeyboardLayout> createState() => _SheetKeyboardLayoutState();
}

class _SheetKeyboardLayoutState extends State<_SheetKeyboardLayout> {
  // 짜임이 바뀌어도 머리 · 본문 · 바닥이 상태(입력값 · 초점 · 키보드)를 잃지 않게 옮겨 붙인다
  final _headerKey = GlobalKey(debugLabel: 'p-bottom-sheet-header-part');
  final _bodyKey = GlobalKey(debugLabel: 'p-bottom-sheet-body-part');
  final _footerKey = GlobalKey(debugLabel: 'p-bottom-sheet-footer-part');
  PBottomSheetBodyScrollController? _own;
  bool _headerScrolls = false;
  bool _measureScheduled = false;
  bool _relayoutPending = false;

  // 지난 레이아웃에서 잰 높이 — 짜임과 상관없는 값이다(머리 · 바닥은 같은 폭에 놓이고, 초점 칸은 본문 안 그대로다). 짜임은 이
  // 값과 지금 받은 시트 높이로 레이아웃 중에 바로 고른다 — 키보드가 오르는 프레임에 보통 짜임이 한 번 그려지고(머리 + 바닥이
  // 시트보다 크면 넘침) 다음 프레임에 바뀌지 않게
  double? _headerHeight;
  double _footerHeight = 0;

  /// 초점이 본문 안 글 입력 칸이면 그 칸(Field 한 벌, 없으면 입력칸 상자) 높이 — 아니면 null.
  double? _focusedFieldHeight;

  // 지난 레이아웃이 받은 키보드 · 시트 높이 — 잰 뒤 짜임이 바뀌어야 하는지(넘침) 다시 셀 때 쓴다
  double _lastKeyboard = 0;
  double _lastMaxHeight = double.infinity;

  ScrollController get _controller =>
      widget.controller ?? (_own ??= PBottomSheetBodyScrollController());

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    _own?.dispose();
    super.dispose();
  }

  // 초점이 옮겨 오면(손가락 탭 · Tab) 다음 레이아웃 뒤 칸 높이를 다시 재고 짜임을 다시 고른다
  void _onFocusChanged() {
    if (!mounted) return;
    _scheduleMeasure(relayout: true);
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _scheduleMeasure({bool relayout = false}) {
    // 이미 걸린 재기에 실어 보낸다 — 같은 프레임에 짜임을 다시 고르라는 요청을 잃지 않는다
    _relayoutPending |= relayout;
    if (_measureScheduled) return;
    _measureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      final relayoutNow = _relayoutPending;
      _relayoutPending = false;
      if (!mounted) return;
      final field = _focusedFieldHeight;
      _measure();
      // 초점 칸이 바뀌었거나, 잰 머리 · 바닥으로 다시 센 짜임이 지금과 다르면(처음 열린 시트가 넘치면) 짜임을 다시 고른다(레이아웃
      // 빌더를 다시 돌린다)
      if (relayoutNow ||
          field != _focusedFieldHeight ||
          _wantHeaderScroll(_lastKeyboard, _lastMaxHeight) != _headerScrolls) {
        setState(() {});
      }
    });
  }

  void _measure() {
    _headerHeight = _heightOf(_headerKey) ?? _headerHeight;
    _footerHeight = widget.footer == null
        ? 0
        : _heightOf(_footerKey) ?? _footerHeight;
    _focusedFieldHeight = _measureFocusedField();
  }

  double? _measureFocusedField() {
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !focus.mounted) return null;
    if (focus.findAncestorStateOfType<EditableTextState>() == null) {
      return null;
    }
    if (!_inBody(focus)) return null;
    return _fieldHeight(focus.findRenderObject());
  }

  // 보통 짜임이 이번 레이아웃에서 넘쳤는지 — 지난 레이아웃의 잰 값으로 고른 짜임이 틀린 프레임(처음 열림 · 화면 돌림)이다. 넘쳤으면
  // 짜임을 다시 고르게 하고 이 프레임은 그리지 않는다([SheetOverflowPaintGuard])
  bool _overflowingNow(double maxHeight) {
    if (_headerScrolls || !maxHeight.isFinite) return false;
    final header = _heightOf(_headerKey);
    if (header == null) return false;
    final footer = widget.footer == null ? 0.0 : _heightOf(_footerKey) ?? 0;
    if (_room(maxHeight, header, footer) > 0) return false;
    _scheduleMeasure(relayout: true);
    return true;
  }

  bool _inBody(BuildContext focus) {
    final body = _bodyKey.currentContext;
    if (body == null) return false;
    var inBody = false;
    focus.visitAncestorElements((e) {
      inBody = identical(e, body);
      return !inBody;
    });
    return inBody;
  }

  static double? _heightOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : null;
  }

  // 초점 칸 높이 — Field 한 벌이 있으면 그 상자, 없으면(목록 줄 끝 칸) 입력칸 상자, 그도 없으면 초점 요소
  static double? _fieldHeight(RenderObject? object) {
    RenderBox? frame;
    for (RenderObject? n = object; n != null; n = n.parent) {
      if (n is PFieldBox) return n.hasSize ? n.size.height : null;
      if (frame == null && n is PTextFrameBox) frame = n;
    }
    if (frame != null) return frame.hasSize ? frame.size.height : null;
    return object is RenderBox && object.hasSize ? object.size.height : null;
  }

  // 보통 짜임의 본문 보이는 자리 — 시트 높이 − 머리 − 바닥 − 스크롤 여유. 끝 흐림 본문은 흐림 띠 밖이 보이는 자리라(본문
  // 드러내기와 같은 셈) 띠에 덮인 칸은 다 보인 것이 아니다
  double _room(double maxHeight, double header, double footer) {
    final fog = scrollFogMetrics(PScrollFogUse.overlayBody);
    final scrollPadding = widget.scrollFog
        ? fog.fogStart + fog.fogEnd
        : PSpacing.x1 * 2;
    return maxHeight - header - footer - scrollPadding;
  }

  bool _wantHeaderScroll(double keyboard, double maxHeight) {
    final header = _headerHeight;
    if (!maxHeight.isFinite || header == null) return false;
    final room = _room(maxHeight, header, _footerHeight);
    // 넘침 — 본문 자리가 없다. 키보드 · 초점과 상관없다
    if (room <= 0) return true;
    // 키보드 — ① 화면 키보드 ② 본문 안 글 입력 칸 ③ 보이는 자리 < 초점 칸
    final field = _focusedFieldHeight;
    if (keyboard <= 0 || field == null) return false;
    return room < field;
  }

  // 짜임이 바뀐 뒤 초점 칸을 가까운 쪽으로 드러낸다 — 본문 스크롤 위치의 드러내기(Field 한 벌 · 스크롤 여유) 그대로다. 머리를
  // 밀어낸 뒤에도 칸이 스크롤 칸보다 크면(긴 여러 줄 입력) 이어받은 자리 그대로 둔다 — 커서는 글 입력 칸 몫이다(가장 가까운 대비책,
  // bottom-sheet.md 키보드 규정의 범위 밖)
  void _revealFocusAfterSwitch() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focus = FocusManager.instance.primaryFocus?.context;
      final object = focus?.findRenderObject();
      final c = _controller;
      if (focus == null ||
          object == null ||
          !object.attached ||
          c.positions.length != 1 ||
          !_inBody(focus)) {
        return;
      }
      final field = _fieldHeight(object);
      if (field == null ||
          !c.position.hasViewportDimension ||
          field > c.position.viewportDimension) {
        return;
      }
      c.position.ensureVisible(
        object,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // 레이아웃이 끝난 뒤 머리 · 바닥 · 초점 칸 높이를 적어 둔다
    _scheduleMeasure();
    final header = KeyedSubtree(key: _headerKey, child: widget.header);
    final body = KeyedSubtree(key: _bodyKey, child: widget.body);
    final footer = widget.footer == null
        ? null
        : KeyedSubtree(key: _footerKey, child: widget.footer!);
    return LayoutBuilder(
      builder: (context, constraints) {
        _lastKeyboard = keyboard;
        _lastMaxHeight = constraints.maxHeight;
        final scrolls = _wantHeaderScroll(keyboard, constraints.maxHeight);
        if (scrolls != _headerScrolls) {
          _headerScrolls = scrolls;
          // 새 스크롤 상자가 지금 위치를 이어받는다 — 본문 내용이 화면의 같은 자리에 남는다
          final c = _controller;
          if (c is PBottomSheetBodyScrollController &&
              c.positions.length == 1) {
            c._carryOffset = c.position.pixels;
          }
          _revealFocusAfterSwitch();
        }
        // 높이를 고정한 시트(검색 시트 · 스냅 높이)는 본문이 남는 자리를 채운다
        final fills =
            constraints.hasBoundedHeight &&
            constraints.minHeight >= constraints.maxHeight;
        return FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: SheetOverflowPaintGuard(
            overflowing: _overflowingNow,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 머리 안은 트리 차례 ← → 동작 → 닫기(bottom-sheet.yaml focusOrder)
                if (!scrolls) _headerPart(header),
                Flexible(
                  fit: fills ? FlexFit.tight : FlexFit.loose,
                  child: scrolls
                      ? _scrollingHeader(context, header, body)
                      : _SheetPart(order: 1, child: widget.bodyBox(body)),
                ),
                if (footer != null) _SheetPart(order: 2, child: footer),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _headerPart(Widget header) =>
      _SheetPart(order: 0, policy: WidgetOrderTraversalPolicy(), child: header);

  // 머리가 본문과 함께 스크롤되는 짜임 — 스크롤 상자 · 스크롤 여유 · 끝 흐림은 보통 짜임의 본문 칸과 같은 값이고, 머리가 그
  // 스크롤의 맨 앞(본문 위 안쪽 여백 위)에 선다. 바닥은 바깥에 남아 키보드 위에 선다
  Widget _scrollingHeader(BuildContext context, Widget header, Widget body) {
    final fog = scrollFogMetrics(PScrollFogUse.overlayBody);
    final fogged = widget.scrollFog;
    final topGap = fogged ? fog.padStart : widget.bodyInsetTop;
    final bottomGap = fogged ? fog.padEnd : widget.bodyInsetBottom;
    Widget content(double? bodyHeight) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerPart(header),
        SizedBox(height: topGap),
        _SheetPart(
          order: 1,
          child: bodyHeight == null
              ? body
              : SizedBox(height: bodyHeight, child: body),
        ),
        SizedBox(height: bottomGap),
      ],
    );
    Widget scroll(double? bodyHeight) => SingleChildScrollView(
      key: const ValueKey('p-bottom-sheet-body'),
      controller: _controller,
      child: content(bodyHeight),
    );
    // 고정 높이 시트(검색 시트)는 본문이 스크롤 칸 높이를 그대로 받는다 — 머리가 밀려 올라가면 본문이 칸을 채운다
    Widget box = widget.fills && !fogged
        ? LayoutBuilder(
            builder: (context, constraints) => scroll(
              constraints.hasBoundedHeight
                  ? math.max(0.0, constraints.maxHeight - topGap - bottomGap)
                  : null,
            ),
          )
        : scroll(null);
    if (fogged) {
      box = PScrollFogMask(
        start: fog.fogStart,
        end: fog.fogEnd,
        child: PScrollFogInset(top: fog.fogStart, child: box),
      );
    }
    return PBottomSheetBodyScrollPadding(
      top: fogged ? fog.fogStart : PSpacing.x1,
      bottom: fogged ? fog.fogEnd : PSpacing.x1,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(physics: const ClampingScrollPhysics(), scrollbars: false),
        child: box,
      ),
    );
  }
}

/// 머리 동작의 누르는 자리 — 보이는 단추를 가운데에 두고 사방을 44 까지 넓힌다(글 단추는 제 폭 그대로). 보이는 단추 높이를
/// [_SheetHeaderLayout] 이 읽어 내려간 줄의 높이를 잰다.
class _HeaderActionSlot extends SingleChildRenderObjectWidget {
  const _HeaderActionSlot({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeaderActionSlot();
}

class _RenderHeaderActionSlot extends RenderShiftedBox {
  _RenderHeaderActionSlot() : super(null);

  /// 보이는 단추의 크기 — 마지막 레이아웃 기준(부모가 읽는다 — 손주 크기는 바로 읽을 수 없어 적어 둔다).
  Size get childSize => _childSize;
  Size _childSize = Size.zero;

  /// 마른 셈의 보이는 단추 크기.
  Size dryChildSize(BoxConstraints constraints) =>
      child?.getDryLayout(constraints.loosen()) ?? Size.zero;

  Size _sizeFor(Size child) => Size(
    math.max(PTouch.min, child.width),
    math.max(PTouch.min, child.height),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.constrain(const Size.square(PTouch.min));
    return constraints.constrain(
      _sizeFor(c.getDryLayout(constraints.loosen())),
    );
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      _childSize = Size.zero;
      size = constraints.constrain(const Size.square(PTouch.min));
      return;
    }
    c.layout(constraints.loosen(), parentUsesSize: true);
    _childSize = c.size;
    size = constraints.constrain(_sizeFor(c.size));
    (c.parentData! as BoxParentData).offset = Offset(
      (size.width - c.size.width) / 2,
      (size.height - c.size.height) / 2,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(PTouch.min, child?.getMinIntrinsicWidth(height) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(PTouch.min, child?.getMaxIntrinsicWidth(height) ?? 0);

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(PTouch.min, child?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(PTouch.min, child?.getMaxIntrinsicHeight(width) ?? 0);
}

/// 머리 오른쪽 동작([PBottomSheetContent.headerAction])이 있는 머리 — 위 글 · 제목 · 설명과 동작 자리를 한 상자에 놓는다.
///
/// 제목 줄 — 닫기 버튼이 있으면 닫기 몫(64 중 화면 여백 24 를 뺀 40)을 비운 폭. 보이는 단추의 오른쪽 끝은 제목 줄 끝 + 끝 블리드
/// ([bleed] — 닫기가 있으면 8 로 닫기 원 왼쪽 사이 4, 없으면 ⋮ 0 · [완료] 14 로 글자 끝이 화면 여백 24)에 선다.
///
/// 한 줄 — 세로는 닫기 원과 가운데를 맞춘다([inlineTop], 머리 위 끝에서). 제목은 보이는 폭 − 끝 블리드 + 12 를 비운 남은 폭에서
/// 줄을 바꾼다 — ⋮(36)든 글 단추([완료], 글자를 따라 넓어진다)든 겹치지 않는다.
///
/// 내려감 — 그 몫이 제목 줄 폭의 절반을 넘거나 제목의 가장 긴 낱말이 동작 옆 제목 칸에 들지 않으면 제목 아래 사이 8 · 한 줄일 때와
/// 같은 오른쪽 자리로 내려간다. 제목은 제목 줄 폭 전체를 쓰고, 머리는 사이 8 + 단추 한 줄만큼 높아진다. 카드 머리 · 목록 머리
/// ([PHeaderRow])와 같은 판정 함수다([headerActionFitsInline], groo-design #308 ~ #312). 평소 글자에서는 한 줄이다.
/// 닫기 원은 머리 Stack 이 제목 첫 줄에 따로 세운다(이 상자는 비우기만 한다).
///
/// 동작 자리를 이 상자 안에 두는 까닭 — 누르는 자리(44)가 제목 줄 위 · 오른쪽 화면 여백으로 나가는데, 그 자리가 이 상자 안(머리 여백
/// 안)이어야 부모 상자의 누름 판정에서 잘리지 않는다.
class _SheetHeaderLayout extends MultiChildRenderObjectWidget {
  _SheetHeaderLayout({
    super.key,
    required this.padding,
    required this.titleInset,
    required this.closeReserve,
    required this.titleLongestWord,
    required this.bleed,
    required this.inlineTop,
    Widget? eyebrow,
    required Widget title,
    Widget? description,
    required Widget action,
  }) : hasEyebrow = eyebrow != null,
       hasDescription = description != null,
       // 읽는 차례 — 위 글 → 제목 → 설명 → 동작(머리 Stack 에서 동작 뒤에 닫기)
       super(children: [?eyebrow, title, ?description, action]);

  final EdgeInsets padding;

  /// 위 글 · 제목의 왼쪽 들임 — ← 가 있으면 원 오른쪽 사이 4.
  final double titleInset;

  /// 제목 오른쪽에 늘 비우는 폭 — 닫기 자리(40) 또는 0.
  final double closeReserve;

  /// 제목의 가장 긴 낱말 폭 — 동작 옆 제목 칸에 들지 않으면 동작을 내린다.
  final double titleLongestWord;

  /// 보이는 단추 오른쪽 끝이 제목 줄(닫기 몫을 비운 폭) 오른쪽 끝에서 바깥으로 내어 거는 몫(끝 블리드).
  final double bleed;

  /// 한 줄일 때 동작 자리 위 끝 — 머리 위 끝에서.
  final double inlineTop;

  final bool hasEyebrow;
  final bool hasDescription;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSheetHeaderLayout(
        padding: padding,
        titleInset: titleInset,
        closeReserve: closeReserve,
        titleLongestWord: titleLongestWord,
        bleed: bleed,
        inlineTop: inlineTop,
        hasEyebrow: hasEyebrow,
        hasDescription: hasDescription,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetHeaderLayout renderObject,
  ) {
    renderObject
      ..padding = padding
      ..titleInset = titleInset
      ..closeReserve = closeReserve
      ..titleLongestWord = titleLongestWord
      ..bleed = bleed
      ..inlineTop = inlineTop
      ..hasEyebrow = hasEyebrow
      ..hasDescription = hasDescription;
  }
}

class _SheetHeaderParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSheetHeaderLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SheetHeaderParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SheetHeaderParentData> {
  _RenderSheetHeaderLayout({
    required EdgeInsets padding,
    required double titleInset,
    required double closeReserve,
    required double titleLongestWord,
    required double bleed,
    required double inlineTop,
    required bool hasEyebrow,
    required bool hasDescription,
  }) : _padding = padding,
       _titleInset = titleInset,
       _closeReserve = closeReserve,
       _titleLongestWord = titleLongestWord,
       _bleed = bleed,
       _inlineTop = inlineTop,
       _hasEyebrow = hasEyebrow,
       _hasDescription = hasDescription;

  EdgeInsets _padding;
  set padding(EdgeInsets v) {
    if (_padding == v) return;
    _padding = v;
    markNeedsLayout();
  }

  double _titleInset;
  set titleInset(double v) {
    if (_titleInset == v) return;
    _titleInset = v;
    markNeedsLayout();
  }

  double _closeReserve;
  set closeReserve(double v) {
    if (_closeReserve == v) return;
    _closeReserve = v;
    markNeedsLayout();
  }

  double _titleLongestWord;
  set titleLongestWord(double v) {
    if (_titleLongestWord == v) return;
    _titleLongestWord = v;
    markNeedsLayout();
  }

  double _bleed;
  set bleed(double v) {
    if (_bleed == v) return;
    _bleed = v;
    markNeedsLayout();
  }

  double _inlineTop;
  set inlineTop(double v) {
    if (_inlineTop == v) return;
    _inlineTop = v;
    markNeedsLayout();
  }

  bool _hasEyebrow;
  set hasEyebrow(bool v) {
    if (_hasEyebrow == v) return;
    _hasEyebrow = v;
    markNeedsLayout();
  }

  bool _hasDescription;
  set hasDescription(bool v) {
    if (_hasDescription == v) return;
    _hasDescription = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SheetHeaderParentData) {
      child.parentData = _SheetHeaderParentData();
    }
  }

  List<RenderBox> get _children {
    final out = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      out.add(child);
      child = childAfter(child);
    }
    return out;
  }

  RenderBox? get _eyebrow => _hasEyebrow ? _children.first : null;
  RenderBox get _title => _children[_hasEyebrow ? 1 : 0];
  RenderBox? get _description =>
      _hasDescription ? _children[_hasEyebrow ? 2 : 1] : null;
  RenderBox get _action => lastChild!;

  /// 한 줄일 때 제목 오른쪽에 비우는 폭 — 보이는 단추 폭 − 끝 블리드 + 사이 12(카드 머리 글 동작과 같은 셈).
  double _actionExtent(double visibleWidth) =>
      math.max(0.0, visibleWidth - _bleed + _actionTitleGap);

  @override
  void performLayout() {
    size = _layout(constraints, ChildLayoutHelper.layoutChild);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, ChildLayoutHelper.dryLayoutChild, dry: true);

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox, BoxConstraints) layoutChild, {
    bool dry = false,
  }) {
    final width = constraints.maxWidth;
    final inner = math.max(0.0, width - _padding.horizontal);
    final left = _padding.left;
    final rowWidth = math.max(0.0, inner - _titleInset);
    var y = _padding.top;

    void place(RenderBox child, double dx, double dy) {
      if (!dry) {
        (child.parentData! as _SheetHeaderParentData).offset = Offset(dx, dy);
      }
    }

    final eyebrow = _eyebrow;
    if (eyebrow != null) {
      final s = layoutChild(eyebrow, BoxConstraints.tightFor(width: rowWidth));
      place(eyebrow, left + _titleInset, y);
      y += s.height + PSpacing.x2;
    }

    final action = layoutChild(_action, BoxConstraints(maxWidth: rowWidth));
    final slot = _action as _RenderHeaderActionSlot;
    // 보이는 단추 — 누르는 자리(44 이상)의 가운데에 선다
    final visible = dry
        ? slot.dryChildSize(BoxConstraints(maxWidth: rowWidth))
        : slot.childSize;
    // 제목 줄 — 닫기가 있으면 닫기 몫(64 중 화면 여백 24 를 뺀 40)을 비운 폭. 반 폭 · 낱말 판정도 이 폭으로 한다
    final row = math.max(0.0, rowWidth - _closeReserve);
    final extent = _actionExtent(visible.width);
    // 한 줄에 두나 — 동작(보이는 폭 − 끝 블리드 + 12)이 제목 줄 폭의 절반을 넘지 않고, 제목의 가장 긴 낱말이 동작 옆 제목 칸에
    // 든다(카드 · 목록 머리와 같은 판정 [headerActionFitsInline])
    final inline = headerActionFitsInline(
      width: row,
      actionExtent: extent,
      titleLongestWord: _titleLongestWord,
    );

    final titleWidth = math.max(0.0, inline ? row - extent : row);
    final title = layoutChild(
      _title,
      BoxConstraints.tightFor(width: titleWidth),
    );
    place(_title, left + _titleInset, y);
    y += title.height;

    // 오른쪽 — 한 줄이든 내려갔든 같은 자리: 보이는 단추 오른쪽 끝이 제목 줄 끝 + 끝 블리드(닫기가 있으면 닫기 원 왼쪽 사이 4,
    // [완료] 는 글자 끝이 화면 여백 24, ⋮ 는 화면 여백 선). 누르는 자리는 보이는 단추를 가운데에 품는다
    final actionX =
        left +
        _titleInset +
        row +
        _bleed -
        visible.width -
        (action.width - visible.width) / 2;
    if (inline) {
      // 누르는 자리 44 의 가운데가 닫기 원 가운데 — 큰 글자로 단추가 44 보다 커져도 가운데는 그대로다
      place(_action, actionX, _inlineTop + (PTouch.min - action.height) / 2);
    } else {
      // 제목 아래 사이 8 — 보이는 단추가 사이 8 아래에 선다
      y += _actionWrapGap;
      place(_action, actionX, y - (action.height - visible.height) / 2);
      y += visible.height;
    }

    final description = _description;
    if (description != null) {
      y += PSpacing.x2;
      final s = layoutChild(description, BoxConstraints.tightFor(width: inner));
      place(description, left, y);
      y += s.height;
    }
    return constraints.constrain(Size(width, y + _padding.bottom));
  }

  // ── 고유 크기 — 폭은 자식 중 가장 넓은 것 + 여백, 높이는 레이아웃과 같은 셈 ──
  @override
  double computeMinIntrinsicWidth(double height) =>
      _padding.horizontal +
      _titleInset +
      _children.fold(
        0.0,
        (m, c) => math.max(m, c.getMinIntrinsicWidth(height)),
      );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _padding.horizontal +
      _titleInset +
      _children.fold(
        0.0,
        (m, c) => math.max(m, c.getMaxIntrinsicWidth(height)),
      );

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width);

  double _intrinsicHeight(double width) {
    if (!width.isFinite) {
      return _layout(
        BoxConstraints(maxWidth: computeMaxIntrinsicWidth(double.infinity)),
        ChildLayoutHelper.dryLayoutChild,
        dry: true,
      ).height;
    }
    return _layout(
      BoxConstraints(maxWidth: width),
      ChildLayoutHelper.dryLayoutChild,
      dry: true,
    ).height;
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 시트의 한 부분(머리 · 본문 · 바닥) — 초점 묶음 하나로, 바깥([OrderedTraversalPolicy]) 차례 [order] 에 선다.
class _SheetPart extends StatelessWidget {
  const _SheetPart({required this.order, this.policy, required this.child});

  final double order;
  final FocusTraversalPolicy? policy;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(order),
    child: FocusTraversalGroup(policy: policy, child: child),
  );
}

/// 닫기 버튼 — 원 28 · 아이콘 14, 누르는 영역 44 × 44. 누르면 원 바탕이 눌림 색이 되고 2px 거리 줄어든다(기준 28 →
/// 0.929, 모션 줄이기면 줄지 않는다).
class _CloseButton extends StatefulWidget {
  const _CloseButton({
    required this.label,
    required this.onTap,
    required this.pressed,
  });

  final String label;
  final VoidCallback onTap;
  final bool pressed;

  @override
  State<_CloseButton> createState() => _CloseButtonState();
}

class _CloseButtonState extends State<_CloseButton> {
  bool _down = false;
  bool _ring = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  void _showRing(bool v) {
    if (_ring != v) setState(() => _ring = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pressed = _down || widget.pressed;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('p-bottom-sheet-close'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: _HeaderButtonFocus(
          onActivate: widget.onTap,
          onShowRing: _showRing,
          child: SizedBox(
            width: PTouch.min,
            height: PTouch.min,
            child: Center(
              // 키보드 초점 — 원 둘레에 링 2 · 띄움 2(bottom-sheet.yaml focused)
              child: PFocusRing(
                visible: _ring,
                style: const PFocusRingStyle(circle: true),
                child: AnimatedScale(
                  scale: pressed && !reduceMotion
                      ? (_closeCircle - 2) / _closeCircle
                      : 1,
                  duration: PDuration.pressedScale,
                  curve: PEasing.pressedScale,
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: pressed ? c.bgNeutralWeakPressed : c.bgNeutralWeak,
                    ),
                    duration: PDuration.colorTransition,
                    curve: PEasing.easing,
                    builder: (context, color, child) => DecoratedBox(
                      key: const ValueKey('p-bottom-sheet-close-circle'),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                      child: child,
                    ),
                    child: SizedBox(
                      width: _closeCircle,
                      height: _closeCircle,
                      child: Icon(
                        LucideIcons.x,
                        size: _closeIcon,
                        color: c.fgNeutral,
                      ),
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

/// 머리 단추(닫기 · ←)의 키보드 초점 — Tab 으로 닿고 Enter · Space 로 누른다(WCAG 2.1.1). 링은 키보드로 온 초점에만
/// 그린다([onShowRing]). 읽는 이름 · 누름은 바깥 Semantics 가 맡는다.
class _HeaderButtonFocus extends StatelessWidget {
  const _HeaderButtonFocus({
    required this.onActivate,
    required this.onShowRing,
    required this.child,
  });

  final VoidCallback onActivate;
  final ValueChanged<bool> onShowRing;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    includeFocusSemantics: false,
    onShowFocusHighlight: onShowRing,
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          onActivate();
          return null;
        },
      ),
    },
    child: child,
  );
}

/// 뒤로 가기 버튼 — 원 40 · 아이콘 24, 누르는 영역은 놓인 상자 44 × 44. 눌린 동안 원 바탕이 눌림 색이 된다(닫기 원과 같은 색).
class _BackButton extends StatefulWidget {
  const _BackButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_BackButton> createState() => _BackButtonState();
}

class _BackButtonState extends State<_BackButton> {
  bool _down = false;
  bool _ring = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  void _showRing(bool v) {
    if (_ring != v) setState(() => _ring = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('p-bottom-sheet-back'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: _HeaderButtonFocus(
          onActivate: widget.onTap,
          onShowRing: _showRing,
          child: Center(
            // 키보드 초점 — 원 둘레에 링 2 · 띄움 2(bottom-sheet.yaml focused)
            child: PFocusRing(
              visible: _ring,
              style: const PFocusRingStyle(circle: true),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(
                  end: _down ? c.bgNeutralWeakPressed : const Color(0x00000000),
                ),
                duration: PDuration.colorTransition,
                curve: PEasing.easing,
                builder: (context, color, child) => DecoratedBox(
                  key: const ValueKey('p-bottom-sheet-back-circle'),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: child,
                ),
                child: SizedBox(
                  width: kBottomSheetBackSize,
                  height: kBottomSheetBackSize,
                  child: Center(
                    child: Icon(
                      LucideIcons.chevronLeft,
                      size: kBottomSheetBackIcon,
                      color: c.fgNeutral,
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

/// Bottom Sheet 의 모습 — 라우트 없이 시트 표면만 그린다(카탈로그의 정지한 견본 · 테스트). 실제로는
/// `PBottomSheet.show` 가 시트를 라우트에 띄운다.
///
/// 놓인 자리 높이의 90% 를 넘지 않는다. [showHandle] 은 스냅 높이를 둘 때만.
class PBottomSheetView extends StatelessWidget {
  const PBottomSheetView({
    super.key,
    required this.content,
    this.showHandle = false,
  });

  final Widget content;
  final bool showHandle;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: PBottomSheetSurface(
        showHandle: showHandle,
        maxHeightFactor: kBottomSheetMaxHeightFactor,
        child: content,
      ),
    );
  }
}
