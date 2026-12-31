import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit_text.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';

// List 의 줄 틀 — 줄의 종류(보기만 · 누르는 · 링크 · 컨트롤 · 부모)가 함께 쓰는 짜임. 화면에서 직접 쓰지 않는다 —
// PListItem · PListButtonItem · PListLinkItem · PListSwitchItem · PListCheckItem · PListRadioItem · PListParentItem
// (p_list.dart · p_list_parent_item.dart)이 이 틀에 줄의 종류만 얹는다. 수치 원본은 groo-design
// `specs/components/list.yaml`(값은 `test/fixtures/design_spec/list.json`), 웹은 desk-front `src/shared/ds/list`.

/// 맞춤 — center(기본: 앞 · 뒤가 본문의 세로 가운데) · top(제목이 두 줄을 넘거나 설명이 길 때 — 위에 맞춘다). 한 목록
/// 안에서는 줄마다 섞지 않는다.
enum PListAlign { center, top }

/// 단계 — none(단계 없는 목록, 기본) · parent(맨 위 단계 줄 — 앞에 꺾쇠 자리 52) · child(하위 줄 — 부모의 제목
/// 자리 104).
enum PListNest { none, parent, child }

/// 하위 줄(nest=child)의 들임 — 부모의 제목 자리 = 4 + 꺾쇠 44 + 4 + 타일 40 + 12(사용자 결정 17B). 토큰에 없다(list.yaml
/// 이 104 로 적는다).
const double kPListChildStart = 104;

/// 앞 아이콘(설정 · 메뉴 줄)의 크기 — 간격 토큰에 22 가 없다(list.yaml icon.size 22).
const double kPListIconSize = 22;

/// 꺾쇠 단추 자리 — 보이는 상자 44 + 단추 뒤 4(부모 줄의 앞 붙이개가 52 에서 시작한다).
const double kPListExpandSlot = PTouch.min + PSpacing.x1;

/// 본문과 뒤 붙이개 사이 여백 — 본문 최소 폭에 더해진다(list.yaml body 뒤 여백 10).
const double kPListBodyTrailGap = PSpacing.x2_5;

/// 앞 붙이개가 있는 줄의 앞 자리 상수 — 가장 넓은 흔한 앞 붙이개(아바타 42) + 사이 12. 웹 `--list-lead` 와 같은 값이다.
/// 줄마다 앞 붙이개 폭을 재지 않는다(측정 콜백을 늘리지 않는다).
const double kPListLeadWithPrefix = 54;

/// 제목 낱말 상한을 정하는 앞 자리 — 앞 붙이개 있음 [kPListLeadWithPrefix] / 없음 0, 꺾쇠 자리(부모 줄)가 있으면 그 폭을 더한다.
@visibleForTesting
double listLead({required bool hasPrefix, required bool hasExpandSlot}) =>
    (hasPrefix ? kPListLeadWithPrefix : 0) +
    (hasExpandSlot ? kPListExpandSlot : 0);

/// 본문(제목)이 줄어드는 하한 — 제목의 가장 긴 낱말 폭(list.md Q-001 B, 2026-10-30 사용자 결정). 값이 남은 폭에서 줄을
/// 바꾸고 제목은 이 폭 아래로 줄지 않는다. 띄어쓰기 없는 긴 제목은 낱말 폭이 너무 커서 값이 쓸 자리가 없으므로
/// [cap](상한 = (줄 안 폭 − [listLead]) ÷ 2)에서 글자 사이로 끊는다.
/// [style] 은 제목 글자(글자 배율은 [scaler] 로 곱한다). 낱말은 공백으로 가른다 — 폭은 올림해 소수점 때문에 낱말이 한 글자
/// 짜리로 꺾이지 않게 한다.
// 낱말 폭 기억 — 같은 글 · 같은 글자 모양이면 다시 재지 않는다(긴 목록이 다시 그려질 때 줄마다 글 배치를 새로 하지 않게).
final Map<String, double> _wordWidthCache = <String, double>{};

double _longestWordWidth(
  String title,
  TextStyle style,
  TextScaler scaler,
  TextDirection direction,
) {
  final key =
      '${style.fontFamily}|${style.fontSize}|${style.fontWeight?.value}|'
      '${style.letterSpacing}|${scaler.scale(100)}|${direction.index}|$title';
  final hit = _wordWidthCache[key];
  if (hit != null) return hit;
  var longest = 0.0;
  for (final word in title.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    longest = math.max(longest, painter.width);
    painter.dispose();
  }
  if (_wordWidthCache.length >= 1024) _wordWidthCache.clear();
  return _wordWidthCache[key] = longest;
}

@visibleForTesting
double listTitleMinWidth({
  required String title,
  required TextStyle style,
  required TextScaler scaler,
  required TextDirection direction,
  required double cap,
}) {
  final longest = _longestWordWidth(title, style, scaler, direction);
  return math.min(longest.ceilToDouble(), math.max(0.0, cap));
}

/// 줄 단추 내리기의 본문 최소 폭(list.md "줄 단추가 넓으면 단추를 본문 아래로" · list.yaml suffix.controlsBelow,
/// groo-design #329) — min(max(제목의 가장 긴 낱말 폭, 설명의 가장 긴 낱말 폭(금액 낱말 포함)), [cap]) + 본문 뒤 여백 10.
/// 낱말은 공백으로 가르고, 금액의 쉼표 뒤 줄바꿈 기회(U+200B)는 빼고 잰다("₩12,000" 은 한 낱말). 제목은 제목 글자(t5), 설명은 설명 글자(t3)로 잰다 — 글자 배율은 [scaler].
/// [cap] 은 글 값과 같은 절반 상한((줄 안 폭 − [listLead]) ÷ 2).
@visibleForTesting
double listControlsMinBody({
  required String title,
  String? detail,
  required TextStyle titleStyle,
  required TextStyle detailStyle,
  required TextScaler scaler,
  required TextDirection direction,
  required double cap,
}) {
  var longest = _longestWordWidth(title, titleStyle, scaler, direction);
  if (detail != null && detail.trim().isNotEmpty) {
    longest = math.max(
      longest,
      _longestWordWidth(
        detail.replaceAll('\u200B', ''),
        detailStyle,
        scaler,
        direction,
      ),
    );
  }
  return math.min(longest.ceilToDouble(), math.max(0.0, cap)) +
      kPListBodyTrailGap;
}

/// 뒤 붙이개 조각이 단추 · 링크([PButton] · [PTextButton])뿐인가 — 줄 단추 내리기의 범위(groo-design #329, 웹
/// `controlsOnly` 와 같다). 한 아이만 감싸는 층([PListAction] · Flexible · Padding · Semantics 따위)은 안을 따라 들어가고,
/// 단추 묶음(Row · Wrap · OverflowBar)은 아이가 모두 단추일 때만 그렇다. 꺾쇠 · 스위치 · 체크 · 라디오는 늘 줄 끝이라 아니다.
@visibleForTesting
bool isListButtonControl(Widget w) {
  if (w is PButton || w is PTextButton) return true;
  if (w is PListAction) return isListButtonControl(w.child);
  if (w is KeyedSubtree) return isListButtonControl(w.child);
  if (w is ProxyWidget) return isListButtonControl(w.child);
  if (w is SingleChildRenderObjectWidget) {
    final child = w.child;
    return child != null && isListButtonControl(child);
  }
  if (w is MultiChildRenderObjectWidget &&
      (w is Flex || w is Wrap || w is OverflowBar)) {
    return w.children.isNotEmpty && w.children.every(isListButtonControl);
  }
  return false;
}

/// 뒤 붙이개가 단추 · 링크뿐인가 — 값이 섞이면 아니다
bool _controlsOnly(Widget? suffix) {
  if (suffix == null) return false;
  final parts = splitListSuffix(suffix);
  return parts.values.isEmpty &&
      parts.controls.isNotEmpty &&
      parts.controls.every(isListButtonControl);
}

/// 좁은 줄의 문턱 — 줄 안 폭이 제목 글자 16개(16em)보다 좁으면 값(글 값 · 금액)이 본문 아래로 내려간다
/// (list.yaml content.stackBelow, 03-D 결정 1 B). em 은 제목 글자(t5)의 **글자 배율을 곱한** 크기다.
const double kPListStackBelowEm = 16;

/// 줄 끝에 놓는 편집 칸의 폭 — 보통은 [width] 로 줄 끝에 서고, 줄 안 폭이 좁으면([kPListStackBelowEm]) 본문 아래 전폭으로
/// 내려간다(list.md "큰 글자에서 값을 본문 아래로"를 편집 칸 붙이개에도). [PListValue] 안에 둔다(mergeSemantics false —
/// 칸은 줄 이름에 합쳐지지 않고 따로 읽힌다). 내려갈 때 쓰는 모양은 줄이 [below] 로 바꿔 입힌다.
class PListEditWidth extends StatelessWidget {
  const PListEditWidth({super.key, required this.width, required this.child})
    : fill = false;

  const PListEditWidth._below({required this.child}) : width = 0, fill = true;

  final double width;
  final Widget child;
  final bool fill;

  /// 본문 아래로 내려온 모양 — 전폭.
  PListEditWidth get below => PListEditWidth._below(child: child);

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: fill ? double.infinity : width, child: child);
}

/// 뒤 붙이개 안 [PListEditWidth] 의 폭(없으면 null).
double? _editWidthOf(Widget? suffix) {
  final parts = suffix is PListSuffix ? suffix.children : [?suffix];
  for (final w in parts) {
    final inner = w is PListValue ? w.child : w;
    if (inner is PListEditWidth) return inner.width;
  }
  return null;
}

/// 금액처럼 위젯으로 만든 값 — 뒤 붙이개 자리에 두면 줄이 "값" 으로 읽는다. 줄 안 폭이 좁으면([kPListStackBelowEm])
/// 글 값과 함께 본문 아래로 내려가고, 화살표 · 스위치 · 체크 · 작은 버튼 같은 조작 요소는 줄 끝에 남는다.
/// 금액 글은 [keepAllAmount] 로 만든다(쉼표 뒤에서만 줄을 바꾼다).
///
/// [mergeSemantics] — 값은 본문과 한 이름으로 읽힌다(03-D 결정 4 A). 값 안에 따로 누르는 조각이 있으면(일정 폼 시작 · 종료의
/// 날짜 · 시각 조각) false 로 둔다 — 그 줄은 본문 · 조각이 각자 노드가 되어 보조 기술로 조각을 따로 누를 수 있다. 배치는 같다.
class PListValue extends StatelessWidget {
  const PListValue({
    super.key,
    required this.child,
    this.mergeSemantics = true,
  });

  /// 금액 글 — 보이는 글에는 쉼표 뒤에서만 줄이 바뀌는 [keepAllAmount], 읽는 이름은 원래 글이다. 목록 금액은 이 길로 만든다
  /// (웹 `list.tsx` 가 붙이개 글에 `withCommaBreaks` 를 스스로 거는 것과 같다).
  PListValue.amount(String amount, {Key? key, TextStyle? style})
    : this(
        key: key,
        child: Text(
          keepAllAmount(amount),
          semanticsLabel: amount,
          style: style,
        ),
      );

  /// 앞 말 + 금액이 한 문장인 값(거래 · 이체 상세 키-값 줄) — 칸 폭을 보고 **띄어쓰기에서 먼저 넘기고 쉼표 뒤는 낱말 하나가
  /// 칸보다 길 때만** 꺾는다([KeepAllFitText]). 줄 끝 오른쪽 맞춤이고, 본문 아래로 내려가면 [alignListValueStart] 가 왼쪽으로 돌린다.
  /// 줄 배치는 [PListValue.amount] 와 같다(값 노드라 본문 최소 폭만 남기고 줄고, 좁으면 본문 아래로 내려간다).
  PListValue.fit(String text, {Key? key, TextStyle? style})
    : this(
        key: key,
        child: KeepAllFitText(text, textAlign: TextAlign.end, style: style),
      );

  final Widget child;
  final bool mergeSemantics;

  @override
  Widget build(BuildContext context) => child;
}

/// 뒤 붙이개를 값(글 · [PListValue])과 조작 요소로 가른다 — 좁은 줄에서 값만 내리기 위해서다.
@visibleForTesting
({List<Widget> values, List<Widget> controls}) splitListSuffix(Widget? suffix) {
  // 배지는 누르지 않는 표시(값)라 좁은 줄에서 설명 아래로 내려간다(list.yaml stackBelow — 누르는 것만 줄 끝에 남는다)
  // 글은 맨 Text 든 낱말 단위 글(PText)이든 값이다 — PText 를 조작 요소로 보면 줄 끝에 남아 큰 글자에서 한 글자씩 세로로 쌓인다
  // (QA 12-25 F1 계정 "로그인된 기기" 줄)
  bool isValue(Widget w) =>
      w is Text || w is PText || w is PListValue || w is PBadge;
  if (suffix == null) return (values: const [], controls: const []);
  final parts = suffix is PListSuffix ? suffix.children : [suffix];
  return (
    values: [
      for (final w in parts)
        if (isValue(w)) w,
    ],
    controls: [
      for (final w in parts)
        if (!isValue(w)) w,
    ],
  );
}

/// 부모 줄의 최소 콘텐츠 높이 — 꺾쇠 단추(44)가 위아래 2 를 줄의 여백에 겹쳐 타일 40 줄의 높이(64)를 그대로 둔다.
const double kPListExpandSlotHeight = PTouch.min - 2 * PSpacing.x0_5;

/// 본문 아래로 내려온 값을 왼쪽 맞춤으로 바꾼다 — list.md "큰 글자에서 값을 본문 아래로": 값은 설명 아래 4, 본문 칸 안 왼쪽
/// 맞춤이다. 줄 끝에 서 있을 때 오른쪽 맞춤이던 글 · 금액([Text] textAlign end/right) · 세로 묶음([Column] crossAxisAlignment
/// end) · 배지 묶음([Wrap] alignment end)을 왼쪽으로 돌려, 금액도 Delta 도 같은 쪽에 선다. [PListValue] 는 안을 따라 들어간다.
@visibleForTesting
Widget alignListValueStart(Widget w) {
  bool isEnd(TextAlign? a) => a == TextAlign.end || a == TextAlign.right;
  if (w is PListEditWidth) return w.below;
  if (w is PListValue) {
    return PListValue(
      key: w.key,
      mergeSemantics: w.mergeSemantics,
      child: alignListValueStart(w.child),
    );
  }
  if (w is KeepAllFitText && isEnd(w.textAlign)) return w.alignedStart();
  if (w is PText && isEnd(w.textAlign)) return w.alignedStart();
  if (w is Text && isEnd(w.textAlign)) {
    final span = w.textSpan;
    return span != null
        ? Text.rich(
            span,
            key: w.key,
            style: w.style,
            strutStyle: w.strutStyle,
            textAlign: TextAlign.start,
            textDirection: w.textDirection,
            locale: w.locale,
            softWrap: w.softWrap,
            overflow: w.overflow,
            textScaler: w.textScaler,
            maxLines: w.maxLines,
            semanticsLabel: w.semanticsLabel,
            textWidthBasis: w.textWidthBasis,
            textHeightBehavior: w.textHeightBehavior,
            selectionColor: w.selectionColor,
          )
        : Text(
            w.data ?? '',
            key: w.key,
            style: w.style,
            strutStyle: w.strutStyle,
            textAlign: TextAlign.start,
            textDirection: w.textDirection,
            locale: w.locale,
            softWrap: w.softWrap,
            overflow: w.overflow,
            textScaler: w.textScaler,
            maxLines: w.maxLines,
            semanticsLabel: w.semanticsLabel,
            textWidthBasis: w.textWidthBasis,
            textHeightBehavior: w.textHeightBehavior,
            selectionColor: w.selectionColor,
          );
  }
  if (w is Column && w.crossAxisAlignment == CrossAxisAlignment.end) {
    return Column(
      key: w.key,
      mainAxisAlignment: w.mainAxisAlignment,
      mainAxisSize: w.mainAxisSize,
      crossAxisAlignment: CrossAxisAlignment.start,
      textDirection: w.textDirection,
      verticalDirection: w.verticalDirection,
      textBaseline: w.textBaseline,
      spacing: w.spacing,
      children: [for (final c in w.children) alignListValueStart(c)],
    );
  }
  if (w is Wrap && w.alignment == WrapAlignment.end) {
    return Wrap(
      key: w.key,
      direction: w.direction,
      alignment: WrapAlignment.start,
      spacing: w.spacing,
      runAlignment: w.runAlignment,
      runSpacing: w.runSpacing,
      crossAxisAlignment: w.crossAxisAlignment,
      textDirection: w.textDirection,
      verticalDirection: w.verticalDirection,
      children: w.children,
    );
  }
  return w;
}

/// 글 값을 낱말 단위로 줄바꿈하게 한다(DESIGN.md v114 — 웹 keep-all): 호출처가 넘긴 [Text] · [Text.rich] 의 글에 [keepAll] 을
/// 걸고 읽는 이름은 원래 글로 둔다. 한 줄보다 긴 낱말만 칸 끝에서 글자 사이로 끊긴다. 금액([PListValue] — 이미
/// [keepAllAmount])은 건드리지 않는다. [PListSuffix] 는 안의 글에 건다. [keepAll] 이 멱등이라 이미 이음 문자가 든 글
/// (호출처가 먼저 keepAll · keepAllAmount 를 건 글, 포매터가 부호 뒤에 이음 문자를 둔 금액 `−$12.50`)에도 다시 건다 —
/// 이음 문자 유무로 가려내면 부호 금액이 든 값 전체가 빠져 한국어 낱말 중간에서 줄이 꺾였다.
@visibleForTesting
Widget keepAllListValue(Widget w) {
  if (w is PListSuffix) {
    return PListSuffix(
      children: [for (final c in w.children) keepAllListValue(c)],
    );
  }
  if (w is! Text) return w;
  InlineSpan mapSpan(InlineSpan sp) {
    if (sp is TextSpan) {
      final t = sp.text;
      return TextSpan(
        text: t == null ? t : keepAll(t),
        children: sp.children?.map(mapSpan).toList(),
        style: sp.style,
        recognizer: sp.recognizer,
        mouseCursor: sp.mouseCursor,
        onEnter: sp.onEnter,
        onExit: sp.onExit,
        semanticsLabel: sp.semanticsLabel,
        locale: sp.locale,
        spellOut: sp.spellOut,
      );
    }
    return sp;
  }

  final span = w.textSpan;
  final data = w.data;
  if (data == null && span == null) return w;
  // 읽는 이름이 없으면 원래 글 — keepAll 을 건 글을 넘기는 호출처는 읽는 이름을 함께 준다(keep_all_semantics_guard_test)
  final label =
      w.semanticsLabel ?? data ?? span!.toPlainText(includePlaceholders: false);
  if (data != null) {
    return Text(
      keepAll(data),
      key: w.key,
      style: w.style,
      strutStyle: w.strutStyle,
      textAlign: w.textAlign,
      textDirection: w.textDirection,
      locale: w.locale,
      softWrap: w.softWrap,
      overflow: w.overflow,
      textScaler: w.textScaler,
      maxLines: w.maxLines,
      semanticsLabel: label,
      textWidthBasis: w.textWidthBasis,
      textHeightBehavior: w.textHeightBehavior,
      selectionColor: w.selectionColor,
    );
  }
  return Text.rich(
    mapSpan(span!),
    key: w.key,
    style: w.style,
    strutStyle: w.strutStyle,
    textAlign: w.textAlign,
    textDirection: w.textDirection,
    locale: w.locale,
    softWrap: w.softWrap,
    overflow: w.overflow,
    textScaler: w.textScaler,
    maxLines: w.maxLines,
    semanticsLabel: label,
    textWidthBasis: w.textWidthBasis,
    textHeightBehavior: w.textHeightBehavior,
    selectionColor: w.selectionColor,
  );
}

/// 목록(PList · 묶음)이 줄에 넘기는 값 — 누름 · 호버 바탕의 모서리(카드 안에서는 동심 모서리)와 단계.
class PListScope extends InheritedWidget {
  const PListScope({
    super.key,
    required this.itemRadius,
    required this.nest,
    required super.child,
  });

  /// 누름 바탕의 모서리 — 기본 10. 카드 안에서는 카드 모서리 − 카드 가장자리에서 바탕까지 거리.
  final double itemRadius;
  final PListNest nest;

  static ({double itemRadius, PListNest nest}) of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PListScope>();
    return (
      itemRadius: scope?.itemRadius ?? PRounded.r2_5,
      nest: scope?.nest ?? PListNest.none,
    );
  }

  @override
  bool updateShouldNotify(PListScope oldWidget) =>
      itemRadius != oldWidget.itemRadius || nest != oldWidget.nest;
}

/// 줄 안의 따로 눌리는 것(작은 버튼 · 꺾쇠 단추)이 눌리는 동안을 센다 — 그동안은 줄이 눌린 모습이 되지 않는다.
class PListActionTracker {
  final Set<int> _pointers = {};

  bool get active => _pointers.isNotEmpty;

  void down(int pointer) => _pointers.add(pointer);

  void up(int pointer) => _pointers.remove(pointer);
}

/// 줄이 아래 층(콘텐츠 · 마크)에 넘기는 상태 — 눌림 · 막힘.
class PListRowScope extends InheritedWidget {
  const PListRowScope({
    super.key,
    required this.pressed,
    required this.disabled,
    required this.tracker,
    required super.child,
  });

  final bool pressed;
  final bool disabled;
  final PListActionTracker tracker;

  static PListRowScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PListRowScope>();

  static bool pressedOf(BuildContext context) =>
      maybeOf(context)?.pressed ?? false;

  static bool disabledOf(BuildContext context) =>
      maybeOf(context)?.disabled ?? false;

  @override
  bool updateShouldNotify(PListRowScope oldWidget) =>
      pressed != oldWidget.pressed || disabled != oldWidget.disabled;
}

/// 카탈로그 전용 — 안의 줄(또는 꺾쇠 단추)을 눌린 모습으로 멈춰 그린다. 견본이 누름을 한 장으로 보여 줄 때만 쓴다(실제로는
/// 손가락이 누르는 동안만 눌린다).
class PListPressedPreview extends InheritedWidget {
  const PListPressedPreview({
    super.key,
    this.target = PListPreviewTarget.row,
    required super.child,
  });

  final PListPreviewTarget target;

  /// [target] 을 멈춰 그려야 하는가.
  static bool of(BuildContext context, PListPreviewTarget target) =>
      context
          .dependOnInheritedWidgetOfExactType<PListPressedPreview>()
          ?.target ==
      target;

  @override
  bool updateShouldNotify(PListPressedPreview oldWidget) =>
      target != oldWidget.target;
}

/// [PListPressedPreview] 가 멈춰 그리는 자리 — 줄 · 부모 줄의 꺾쇠 단추.
enum PListPreviewTarget { row, expandButton }

/// 줄이 읽히는 모습 — 보기만 하는 줄 · 누르는 줄(button) · 링크 줄(link)은 본문(제목 + 설명)이 하나의 노드이고, 컨트롤
/// 줄([wholeRow])은 줄 전체가 컨트롤 하나의 노드다(제목 + 설명이 이름, 마크는 읽지 않는다).
@immutable
class PListRowSemantics {
  const PListRowSemantics({
    this.button = false,
    this.link = false,
    this.wholeRow = false,
    this.checked,
    this.mixed,
    this.toggled,
    this.inMutuallyExclusiveGroup = false,
    this.selected,
    this.hint,
  });

  final bool button;
  final bool link;

  /// 줄 전체가 하나의 컨트롤 노드(웹의 label — 줄이 라벨이라 제목 + 설명이 컨트롤의 이름이다).
  final bool wholeRow;
  final bool? checked;
  final bool? mixed;
  final bool? toggled;
  final bool inMutuallyExclusiveGroup;
  final bool? selected;
  final String? hint;
}

class _ActivateRowIntent extends Intent {
  const _ActivateRowIntent();
}

/// 줄 — 바탕 층 + 콘텐츠 층(앞 · 본문 · 뒤). 누르는 줄만 눌림 · 막힘이 있다.
///
/// 바탕 층은 줄지 않는다 — 누르면 좌우 6 들어오며 모서리가 10(`itemRadius`)으로 둥글어지고 누름 색으로 바뀐다(150ms).
/// 콘텐츠 층만 세로 2px 거리 줄어든다(기준 길이 max(높이, 폭 ÷ 4, 24) — 줄은 폭 ÷ 4 가 커서 세로로는 2px 보다 덜
/// 준다. 누르는 순간 줄을 잰다). 모션 줄이기면 축소를 뺀다 — 바탕 색 전환은 그대로.
/// 줄 전체가 누르는 영역이다 — 가장자리를 눌러도 눌린다. 줄 안의 작은 버튼 · 꺾쇠 단추는 [PListAction] 으로 감싸
/// 따로 눌린다(그 버튼이 눌리는 동안 줄은 눌린 모습이 되지 않는다).
class PListRowFrame extends StatefulWidget {
  const PListRowFrame({
    super.key,
    required this.title,
    this.semanticTitle,
    this.detail,
    this.detailChild,
    this.titleColor,
    this.titleWeight,
    this.titleSuffix,
    this.titleStrike = false,
    this.gutter,
    this.verticalPadding,
    this.endInset,
    this.prefix,
    this.suffix,
    this.highlighted = false,
    this.align = PListAlign.center,
    this.nest,
    this.expandButton,
    this.interactive = false,
    this.onActivate,
    this.activateOnEnter = true,
    this.locked = false,
    this.focusNode,
    this.semantics = const PListRowSemantics(),
  }) : assert(
         detail == null || detailChild == null,
         '설명은 글(detail)이나 위젯(detailChild) 하나만 준다',
       );

  final String title;

  /// 제목의 읽는 글 — 없으면 [title].
  final String? semanticTitle;
  final String? detail;

  /// 설명 자리에 글 대신 두는 위젯(Tag Group · 배지 줄) — 글자 모양은 설명(13 · 옅은 색)을 따른다.
  final Widget? detailChild;

  /// 제목 색을 덮는다 — 합계에 안 드는 줄(예정 · 환불)의 `fg-neutral-subtle`. 막힌 줄은 비활성 색이 이긴다.
  final Color? titleColor;

  /// 제목 굵기를 덮는다 — 화면 값(합계 줄만 700). 기본 400.
  final FontWeight? titleWeight;

  /// 제목 글 바로 뒤에 이어 붙는 배지들 — 제목과 함께 줄을 바꾼다(거래 줄의 예정 · 환불 · 고정 배지). 읽는 이름은 제목 글 + 배지 글.
  final List<Widget>? titleSuffix;

  /// 제목에 취소선 — 완료한 할 일.
  final bool titleStrike;

  /// **임시 인자** — 줄 좌우 여백 기본 24(list.md). 호스트가 아직 좌우 24 를 쥐고 있을 때만 0 을 준다(글자 자리가 24 로 같게).
  /// 호스트가 바깥 24 를 걷을 때 함께 걷는다 — 가계부 I-07 4 · 검색 I-08 08-3 · 자산 상세 · 거래 상세(지시서 아직 없음).
  final double? gutter;

  /// 줄 위아래 여백 — 기본 12.
  final double? verticalPadding;

  /// 줄 오른쪽 끝 여백 — 줄 끝 조작 요소(⋮)를 화면 끝에서 16 에 세울 때. 기본은 [gutter](24). 웹의 음수 끝 여백(`-mr-x2`)의 Flutter 판이다.
  final double? endInset;

  final Widget? prefix;
  final Widget? suffix;
  final bool highlighted;
  final PListAlign align;

  /// null 이면 목록(PListScope)의 단계 — 부모 줄만 직접 준다.
  final PListNest? nest;

  /// 부모 줄 앞의 꺾쇠 단추(44) — 줄 위에 얹히고 줄과 따로 눌린다. 없으면 같은 폭의 빈 자리.
  final Widget? expandButton;

  /// 누르는 줄(누르는 · 링크 · 컨트롤 · 부모). false 면 보기만 하는 줄 — 눌림 · 포커스가 없다.
  final bool interactive;

  /// 누르면 하는 일 — interactive 인데 null 이면 막힌 줄이다.
  final VoidCallback? onActivate;

  /// 끌 수 없는 켬 — 줄은 누르지 못하고 포커스에서 빠지지만(막힌 줄과 같다) 제목 · 앞 붙이개 · 배지는 보통 색이다. 줄 전체를
  /// 막는 disabled 와 달리 "꺼진 것" 으로 읽히지 않는다(list.md "끌 수 없는 켬 — 칸만 막는다").
  final bool locked;

  /// Enter 로도 누른다(누르는 줄 · 스위치). 체크 · 라디오의 Enter 는 폼 제출에 둔다.
  final bool activateOnEnter;
  final FocusNode? focusNode;
  final PListRowSemantics semantics;

  @override
  State<PListRowFrame> createState() => _PListRowFrameState();
}

Color _lerpPremultiplied(Color a, Color b, double t) {
  final alpha = (a.a + (b.a - a.a) * t).clamp(0.0, 1.0);
  if (alpha <= 0) return b.withValues(alpha: 0);
  double channel(double from, double to) =>
      ((from * a.a + (to * b.a - from * a.a) * t) / alpha).clamp(0.0, 1.0);
  return Color.from(
    alpha: alpha,
    red: channel(a.r, b.r),
    green: channel(a.g, b.g),
    blue: channel(a.b, b.b),
  );
}

class _PListRowFrameState extends State<PListRowFrame> {
  @override
  void initState() {
    super.initState();
    // 입력 방식이 바뀌면(Tab 뒤 터치) 줄 안쪽 링도 따라간다
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _ownNode?.dispose();
    super.dispose();
  }

  /// 호출처가 노드를 주지 않으면 줄이 제 노드를 둔다 — 누른 자리로 알린다([PFocusReturn.notePress]).
  FocusNode? _ownNode;
  FocusNode get _node =>
      widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'PListRow'));

  /// 줄을 눌렀다 — 포인터 · Space/Enter · 화면 낭독기의 두 번 탭(semantics onTap) 모두 이 길로 온다. 누른 자리를 먼저 적고 동작한다.
  void _activate() {
    final onActivate = widget.onActivate;
    if (onActivate == null) return;
    if (widget.interactive) PFocusReturn.notePress(_node);
    onActivate();
  }

  void _onHighlightMode(FocusHighlightMode _) {
    if (mounted) setState(() {});
  }

  static const Map<ShortcutActivator, Intent> _spaceOnly = {
    SingleActivator(LogicalKeyboardKey.space): _ActivateRowIntent(),
  };
  static const Map<ShortcutActivator, Intent> _spaceOrEnter = {
    SingleActivator(LogicalKeyboardKey.space): _ActivateRowIntent(),
    SingleActivator(LogicalKeyboardKey.enter): _ActivateRowIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): _ActivateRowIntent(),
  };

  late final Map<Type, Action<Intent>> _actions = {
    _ActivateRowIntent: CallbackAction<_ActivateRowIntent>(
      onInvoke: (_) {
        _activate();
        return null;
      },
    ),
  };

  final PListActionTracker _tracker = PListActionTracker();
  bool _pressed = false;

  /// 견본이 누름을 멈춰 그리는 중 — 줄 크기를 한 번 잰 뒤에 배율이 정해진다.
  bool _preview = false;
  bool _previewMeasured = false;
  bool _previewReady = false;

  /// 누름 축소의 기준 길이 max(높이, 폭 ÷ 4, 24) — 누르는 순간 그려진 크기에서 잰다.
  double _basis = 24;

  bool get _disabled => widget.interactive && widget.onActivate == null;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    if (value) {
      final size = context.size;
      if (size != null) {
        _basis = math.max(size.height, math.max(size.width / 4, 24));
      }
    }
    setState(() => _pressed = value);
  }

  void _tapDown(TapDownDetails details) {
    // 안의 작은 버튼 · 꺾쇠 단추가 눌리는 중이면 줄은 눌린 모습이 되지 않는다
    if (_tracker.active) return;
    _setPressed(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preview = PListPressedPreview.of(context, PListPreviewTarget.row);
    if (_preview && !_previewMeasured) {
      _previewMeasured = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final size = context.size;
        if (size == null) return;
        setState(() {
          _basis = math.max(size.height, math.max(size.width / 4, 24));
          _previewReady = true;
        });
      });
    }
  }

  @override
  void didUpdateWidget(PListRowFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 누르는 사이 막히면 누름이 남지 않게
    if (_disabled) _pressed = false;
  }

  /// 뒤 붙이개를 입힌다 — 글 · 아이콘의 모양(16 · 옅은 색 / 화살표 18). [key] 는 줄 끝에 남는 쪽에만 둔다.
  Widget _styledSuffix(
    Widget suffix,
    Color detailColor,
    Color arrowColor, {
    Key? key = const ValueKey('plist-suffix'),
  }) => DefaultTextStyle(
    key: key,
    style: PTypography.t5.copyWith(color: detailColor),
    // 값은 줄 수와 상관없이 줄 끝 오른쪽 맞춤 — 여러 줄이어도 모든 줄의 끝이 한 줄 값과 같은 세로선(list.md suffixText
    // textAlign end). 좁은 줄에서 본문 아래로 내려간 값은 [_narrowBody] 가 start 로 따로 입힌다.
    textAlign: TextAlign.end,
    child: IconTheme(
      data: IconThemeData(size: PSpacing.x4_5, color: arrowColor),
      child: keepAllListValue(suffix),
    ),
  );

  /// 본문 + 뒤 붙이개(groo-design Q-001 "값이 길 때") — 뒤 붙이개는 값의 종류로 갈린다.
  ///   글([Text]로 넘긴 값 · [PListSuffix] 안의 글) — 본문이 최소 폭(제목의 가장 긴 낱말 폭 + 뒤 여백 10, [listTitleMinWidth])이
  ///   된 뒤에야 줄고, 줄 끝에서 끊어 본문 위로 넘치지 않는다. 값 + 화살표를 [PListSuffix] 로 넘겨도 값은 같은 폭 제한을 받는다.
  ///   금액 노드([PListValue]) — 글 값처럼 본문 최소 폭만 남기고 쉼표 뒤에서 줄을 바꾼다(글자는 줄이지 않는다).
  ///   그 밖 위젯(화살표 · 컨트롤 · 작은 버튼) — 줄지 않고 본문이 양보한다.
  ///
  /// [mergeValue] — 누르는 줄 · 링크 줄은 제목 + 설명 + 값이 한 이름이다(03-D 결정 4 A). 값(글 · [PListValue])만 본문과
  /// 같은 [MergeSemantics] 로 묶고, 화살표 · 작은 버튼 같은 조작 요소는 따로 읽힌다. 읽는 순서는 본문 → 값 → 조작 요소.
  Widget _bodyAndSuffix(
    Widget Function({bool container}) buildBodyNode,
    Color detailColor,
    Color arrowColor, {
    required TextStyle titleStyle,
    required double titleCap,
    List<Widget> leads = const [],
    bool mergeValue = false,
  }) {
    final suffix = widget.suffix;
    if (suffix == null) return buildBodyNode();
    final parts = splitListSuffix(suffix);
    // 값 안에 따로 누르는 조각이 있으면 합치지 않는다 — 합치면 조각이 줄 이름 속으로 들어가 따로 누를 수 없다
    final merge =
        mergeValue &&
        parts.values.isNotEmpty &&
        parts.values.every((v) => v is! PListValue || v.mergeSemantics);
    final bodyNode = buildBodyNode(container: !merge);
    // 글 값 · 금액 값(PListValue)은 본문 최소 폭만 남기고 줄을 바꾼다 — 금액은 쉼표 뒤에서만(03-D 결정 2 B, keepAllAmount 의 U+200B).
    // (값 + 화살표를 PListSuffix 로 넘긴 줄도 값이 있으면 같은 제한을 받는다 — 화살표는 제한 밖이다)
    // 편집 칸은 본문 때문에 줄지 않는다 — 문턱이 이름 자리를 이미 남겼다
    final isText = parts.values.any(
      (v) => !(v is PListValue && v.child is PListEditWidth),
    );
    final valueSide = merge
        ? (parts.values.length == 1
              ? parts.values.first
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: PSpacing.x1,
                  children: [for (final v in parts.values) _flexValue(v)],
                ))
        : suffix;
    final styled = _styledSuffix(valueSide, detailColor, arrowColor);
    final controls = merge && parts.controls.isNotEmpty
        ? KeyedSubtree(
            key: const ValueKey('plist-controls'),
            child: _styledSuffix(
              parts.controls.length == 1
                  ? parts.controls.first
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: PSpacing.x1,
                      children: parts.controls,
                    ),
              detailColor,
              arrowColor,
              key: null,
            ),
          )
        : null;
    final crossAxis = widget.align == PListAlign.top
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 본문 최소 폭 — 제목의 가장 긴 낱말 폭(본문 자리 폭의 절반까지) + 뒤 여백
        final titleMin =
            listTitleMinWidth(
              title: widget.title,
              style: DefaultTextStyle.of(context).style.merge(titleStyle),
              scaler: MediaQuery.textScalerOf(context),
              direction: Directionality.of(context),
              cap: titleCap,
            ) +
            kPListBodyTrailGap;
        // 줄 단추 내리기의 본문 최소 폭 — 제목 · 설명 가운데 긴 낱말, 절반 상한(groo-design #329)
        final controlsMin = listControlsMinBody(
          title: widget.title,
          detail: widget.detail,
          titleStyle: DefaultTextStyle.of(context).style.merge(titleStyle),
          detailStyle: DefaultTextStyle.of(context).style.merge(PTypography.t3),
          scaler: MediaQuery.textScalerOf(context),
          direction: Directionality.of(context),
          cap: titleCap,
        );
        // 글 값이 쓸 수 있는 가장 넓은 폭 — 본문 최소 폭을 남긴다(조작 요소 자리는 뺀다)
        Widget valueWidget(double available) => isText
            ? ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(0.0, available - titleMin),
                ),
                child: styled,
              )
            : styled;
        if (!merge) {
          // 단추 · 링크만 든 뒤 붙이개 — 본문 최소 폭을 남기지 못하면 본문 아래 8, 오른쪽 끝으로 내린다(groo-design #329).
          // 값이 섞인 줄은 아래 16em 규칙, 꺾쇠 · 스위치 · 체크 · 라디오는 늘 줄 끝
          if (_controlsOnly(suffix)) {
            return PListControlsWrap(
              minBody: controlsMin,
              crossAxis: crossAxis,
              lead: leads.isEmpty
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: crossAxis,
                      children: leads,
                    ),
              body: bodyNode,
              controls: styled,
            );
          }
          return Row(
            crossAxisAlignment: crossAxis,
            children: [
              Expanded(child: bodyNode),
              valueWidget(constraints.maxWidth),
            ],
          );
        }
        // 본문 + 값이 한 노드, 조작 요소는 그 뒤에 따로
        return Row(
          crossAxisAlignment: crossAxis,
          children: [
            Expanded(
              child: MergeSemantics(
                child: LayoutBuilder(
                  builder: (context, inner) => Row(
                    crossAxisAlignment: crossAxis,
                    children: [
                      Expanded(child: bodyNode),
                      valueWidget(inner.maxWidth),
                    ],
                  ),
                ),
              ),
            ),
            if (controls != null) ...[
              const SizedBox(width: PSpacing.x1),
              controls,
            ],
          ],
        );
      },
    );
  }

  /// 좁은 줄(03-D 결정 1 B) — 값(글 값 · 금액)은 본문 칸 안 설명 아래 4(본문 사이 2 + 2), 왼쪽 맞춤으로 내려가고 조작
  /// 요소(화살표 · 스위치 · 체크 · 작은 버튼)는 줄 끝에 그대로 선다. 앞 붙이개 · 꺾쇠 단추 · 조작 요소는 위에 맞춘다.
  /// 옆에 뒤 붙이개가 없으면 제목이 줄 안 폭을 다 쓴다(본문 뒤 여백 0).
  Widget _narrowBody(
    Widget Function({Widget? valueBelow, required bool padEnd}) buildBody,
    Color detailColor,
    Color arrowColor, {
    required TextStyle titleStyle,
    required double titleCap,
  }) {
    final parts = splitListSuffix(widget.suffix);
    Widget? valueBelow;
    if (parts.values.isNotEmpty) {
      valueBelow = Padding(
        key: const ValueKey('plist-value-below'),
        padding: const EdgeInsets.only(top: PSpacing.x0_5),
        child: DefaultTextStyle(
          style: PTypography.t5.copyWith(color: detailColor),
          textAlign: TextAlign.start,
          child: IconTheme(
            data: IconThemeData(size: PSpacing.x4_5, color: arrowColor),
            child: parts.values.length == 1
                ? keepAllListValue(alignListValueStart(parts.values.first))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final v in parts.values)
                        keepAllListValue(alignListValueStart(v)),
                    ],
                  ),
          ),
        ),
      );
    }
    final hasControls = parts.controls.isNotEmpty;
    final body = buildBody(valueBelow: valueBelow, padEnd: hasControls);
    if (!hasControls) return body;
    final controls = parts.controls.length == 1
        ? parts.controls.first
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: PSpacing.x1,
            children: parts.controls,
          );
    // 값이 섞였거나 단추 · 링크가 아닌 조작 요소(꺾쇠 · 스위치 · 체크 · 라디오)는 늘 줄 끝
    if (valueBelow != null || !parts.controls.every(isListButtonControl)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: body),
          _styledSuffix(controls, detailColor, arrowColor),
        ],
      );
    }
    // 단추 · 링크가 본문 최소 폭을 남기지 못하면 본문 아래 8, 오른쪽 끝으로 내린다(좁은 줄도 같은 기준, groo-design #329)
    return Builder(
      builder: (context) => PListControlsWrap(
        minBody: listControlsMinBody(
          title: widget.title,
          detail: widget.detail,
          titleStyle: DefaultTextStyle.of(context).style.merge(titleStyle),
          detailStyle: DefaultTextStyle.of(context).style.merge(PTypography.t3),
          scaler: MediaQuery.textScalerOf(context),
          direction: Directionality.of(context),
          cap: titleCap,
        ),
        crossAxis: CrossAxisAlignment.start,
        body: body,
        controls: _styledSuffix(controls, detailColor, arrowColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scope = PListScope.of(context);
    final nest = widget.nest ?? scope.nest;
    final disabled = _disabled;
    // 글 · 아이콘 색을 죽이는 막힘 — locked 는 누르지만 못 할 뿐 색은 보통이다
    final dim = disabled && !widget.locked;
    final pressed = (_pressed || _preview) && !disabled;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // 강조 줄을 누르는 동안 — 짙은 강조 바탕 위라 설명 · 값 글자만 한 단계 짙다(화살표 · 제목은 그대로)
    final muted = widget.highlighted && pressed;

    final titleColor = dim ? c.fgDisabled : (widget.titleColor ?? c.fgNeutral);
    final detailColor = dim
        ? c.fgDisabled
        : muted
        ? c.fgNeutralMuted
        : c.fgNeutralSubtle;
    final iconColor = dim ? c.fgDisabled : c.fgNeutral;
    final arrowColor = dim ? c.fgDisabled : c.fgNeutralSubtle;

    final detailStyle = PTypography.t3.copyWith(color: detailColor);
    final detail = widget.detail;
    final sem = widget.semantics;

    // 본문 — 제목 + 설명(좁은 줄이면 그 아래 값). 보기만 하는 줄 · 누르는 줄 · 링크 줄은 본문이 한 노드다.
    // 컨트롤 줄은 줄 전체가 한 노드(아래).
    Widget buildBody({
      Widget? valueBelow,
      bool padEnd = true,
      bool container = true,
    }) {
      final body = Padding(
        key: const ValueKey('plist-body'),
        // 본문과 뒤 붙이개 사이
        padding: EdgeInsetsDirectional.only(end: padEnd ? PSpacing.x2_5 : 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: PSpacing.x0_5,
          children: [
            if (widget.titleSuffix == null || widget.titleSuffix!.isEmpty)
              _titleColorAnimated(
                reduceMotion: reduceMotion,
                color: titleColor,
                builder: (color) => KeepAllFit(
                  child: Text(
                    keepAll(widget.title),
                    key: const ValueKey('plist-title'),
                    semanticsLabel: widget.semanticTitle ?? widget.title,
                    style: PTypography.t5.copyWith(
                      color: color,
                      fontWeight: widget.titleWeight ?? FontWeight.w400,
                      decoration: widget.titleStrike
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
              )
            else
              _titleColorAnimated(
                reduceMotion: reduceMotion,
                color: titleColor,
                builder: (color) => KeepAllFit(
                  child: Text.rich(
                    key: const ValueKey('plist-title'),
                    TextSpan(
                      children: [
                        TextSpan(
                          text: keepAll(widget.title),
                          semanticsLabel: widget.semanticTitle ?? widget.title,
                        ),
                        // 제목 ↔ 배지 6(Card 머리 덧붙임과 같은 값)
                        for (final b in widget.titleSuffix!)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            // 간격 6 도 같은 안에 둔다 — 밖에 두면 Flutter 가 곱하는 배율을 받아 200% 에서 12 가 된다
                            child: _UnscaleBySpan(
                              scale:
                                  MediaQuery.textScalerOf(
                                    context,
                                  ).scale(PTypography.t5.fontSize!) /
                                  PTypography.t5.fontSize!,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: PSpacing.x1_5,
                                ),
                                child: b,
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: PTypography.t5.copyWith(
                      color: color,
                      fontWeight: widget.titleWeight ?? FontWeight.w400,
                      decoration: widget.titleStrike
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
              ),
            if (detail != null)
              Text(
                keepAll(detail),
                key: const ValueKey('plist-detail'),
                semanticsLabel: detail,
                style: detailStyle,
              ),
            if (widget.detailChild != null)
              DefaultTextStyle(
                key: const ValueKey('plist-detail'),
                style: detailStyle,
                child: widget.detailChild!,
              ),
            ?valueBelow,
          ],
        ),
      );
      if (sem.wholeRow) return body;
      return Semantics(
        // 값과 한 노드로 묶일 때는 MergeSemantics 가 경계다 — 본문이 따로 경계가 되면 값이 본문 앞에 읽힌다
        container: container,
        button: sem.button ? true : null,
        link: sem.link ? true : null,
        selected: sem.selected,
        hint: sem.hint,
        enabled: widget.interactive ? !disabled : null,
        onTap: widget.interactive && !disabled ? _activate : null,
        child: body,
      );
    }

    final start = switch (nest) {
      PListNest.none => widget.gutter ?? PSpacing.globalGutter,
      PListNest.parent => PSpacing.x1,
      PListNest.child => kPListChildStart,
    };
    // 줄 안 폭(줄 폭 − 좌우 여백, 앞 붙이개 · 꺾쇠 자리 포함)이 제목 글자 16개보다 좁은가 — em 은 글자 배율을 곱한 크기
    final em = MediaQuery.textScalerOf(context).scale(PTypography.t5.fontSize!);
    var stackBelow = kPListStackBelowEm * em;
    // 줄 끝에 편집 칸([PListEditWidth])이 있으면 문턱은 px 다(글자 배율과 무관, 웹과 같은 식) — 앞 자리 + 칸 폭 × 2.
    // List 는 공백 없는 긴 이름의 본문을 (줄 안 폭 − 앞 자리) ÷ 2 까지 줄이므로, 그 이름에서도 칸이 줄 안에 남으려면
    // 줄 안 폭이 앞 자리 + 칸 × 2 이상이어야 한다. 이보다 좁으면 칸이 이름 아래 전폭으로 내려간다
    final editWidth = _editWidthOf(widget.suffix);
    if (editWidth != null) {
      stackBelow =
          listLead(
            hasPrefix: widget.prefix != null,
            hasExpandSlot: nest == PListNest.parent,
          ) +
          2 * editWidth;
    }
    Widget row = Padding(
      padding: EdgeInsetsDirectional.only(
        start: start,
        end: widget.endInset ?? widget.gutter ?? PSpacing.globalGutter,
        top: widget.verticalPadding ?? PSpacing.x3,
        bottom: widget.verticalPadding ?? PSpacing.x3,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < stackBelow;
          // 제목 낱말 상한의 앞 자리 — 줄에서 아는 값으로 상수 분기
          final lead = listLead(
            hasPrefix: widget.prefix != null,
            hasExpandSlot: nest == PListNest.parent,
          );
          final leads = <Widget>[
            if (nest == PListNest.parent)
              const SizedBox(
                key: ValueKey('plist-expand-slot'),
                width: kPListExpandSlot,
                height: kPListExpandSlotHeight,
              ),
            if (widget.prefix != null)
              Padding(
                key: const ValueKey('plist-prefix'),
                padding: const EdgeInsetsDirectional.only(end: PSpacing.x3),
                child: IconTheme(
                  data: IconThemeData(size: kPListIconSize, color: iconColor),
                  child: widget.prefix!,
                ),
              ),
          ];
          // 단추 · 링크뿐인 줄은 앞 자리를 [PListControlsWrap] 안에 넣는다 — 단추가 내려가도 앞 붙이개가 단추를 뺀 본문에 맞는다
          final leadsInWrap =
              !narrow && leads.isNotEmpty && _controlsOnly(widget.suffix);
          return Row(
            key: const ValueKey('plist-row'),
            crossAxisAlignment: narrow || widget.align == PListAlign.top
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (!leadsInWrap) ...leads,
              Expanded(
                child: narrow
                    ? _narrowBody(
                        buildBody,
                        detailColor,
                        arrowColor,
                        titleCap: (constraints.maxWidth - lead) / 2,
                        titleStyle: PTypography.t5.copyWith(
                          fontWeight: widget.titleWeight ?? FontWeight.w400,
                        ),
                      )
                    : _bodyAndSuffix(
                        ({bool container = true}) =>
                            buildBody(container: container),
                        detailColor,
                        arrowColor,
                        leads: leadsInWrap ? leads : const [],
                        titleCap: (constraints.maxWidth - lead) / 2,
                        titleStyle: PTypography.t5.copyWith(
                          fontWeight: widget.titleWeight ?? FontWeight.w400,
                        ),
                        // 줄 하나 = 한 노드 — 보기만 하는 줄도 제목 + 설명 + 값(컨트롤 줄은 줄 전체가 한 노드)
                        mergeValue: !sem.wholeRow,
                      ),
              ),
            ],
          );
        },
      ),
    );
    if (sem.wholeRow) {
      row = Semantics(
        container: true,
        enabled: !disabled,
        checked: sem.checked,
        mixed: sem.mixed,
        toggled: sem.toggled,
        selected: sem.selected,
        inMutuallyExclusiveGroup: sem.inMutuallyExclusiveGroup ? true : null,
        hint: sem.hint,
        onTap: !disabled && widget.onActivate != null ? _activate : null,
        child: row,
      );
    }

    // 꺾쇠 단추 — 콘텐츠 층 위에 얹혀(줄의 눌림에 함께 줄고, 눌림은 따로 받는다) 줄의 가운데(맞춤이 top 이면 위)에 선다
    final expand = widget.expandButton;
    Widget content = row;
    if (expand != null) {
      // 좁은 줄이면 꺾쇠 단추도 위에 맞춘다(list.yaml width narrow item.alignItems flex-start) — 줄 안 폭은
      // 안쪽 LayoutBuilder 와 같은 식(줄 폭 − 좌우 여백)으로 여기서도 잰다
      content = LayoutBuilder(
        builder: (context, box) {
          final narrow =
              box.maxWidth - start - PSpacing.globalGutter < stackBelow;
          return Stack(
            children: [
              row,
              if (widget.align == PListAlign.top || narrow)
                PositionedDirectional(
                  top: PSpacing.x3 - PSpacing.x0_5,
                  start: PSpacing.x1,
                  child: expand,
                )
              else
                Positioned.fill(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: PSpacing.x1,
                      ),
                      child: expand,
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    // 콘텐츠 층만 줄어든다 — 모션 줄이기면 축소 없이 색만
    // (멈춰 그리는 중에는 줄 크기를 잰 뒤에 줄어든다 — 틀린 배율로 먼저 줄지 않게)
    final shrink =
        pressed && !reduceMotion && (!_preview || _previewReady || _pressed);
    content = AnimatedScale(
      key: const ValueKey('plist-content'),
      scale: shrink ? (_basis - 2) / _basis : 1,
      duration: PDuration.pressedScale,
      curve: PEasing.pressedScale,
      child: content,
    );

    // 바탕 층 — 줄지 않는다. 누르면 좌우 6 들어오며 모서리가 둥글어지고 누름 색이 된다
    final restColor = widget.highlighted
        ? c.bgBrandWeak
        : const Color(0x00000000);
    final pressedColor = widget.highlighted
        ? c.bgBrandWeakPressed
        : c.bgLayerDefaultPressed;
    final background = Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: pressed ? 1 : 0),
        duration: PDuration.colorTransition,
        curve: PEasing.easing,
        builder: (context, t, _) => Padding(
          padding: EdgeInsets.symmetric(horizontal: PSpacing.x1_5 * t),
          child: DecoratedBox(
            key: const ValueKey('plist-background'),
            decoration: BoxDecoration(
              color: _lerpPremultiplied(restColor, pressedColor, t),
              borderRadius: BorderRadius.circular(scope.itemRadius * t),
            ),
          ),
        ),
      ),
    );

    Widget result = Stack(
      key: const ValueKey('plist-item'),
      fit: StackFit.passthrough,
      children: [background, content],
    );
    if (widget.interactive && !disabled) {
      // 키보드 초점 링 — 줄 안쪽 2px (list.yaml focused: 화면 폭 줄은 바깥 링이 잘린다)
      // 줄 자신이 초점을 가질 때만 — 줄 안의 꺾쇠 단추가 받으면 그 단추 몫이다. 터치로 눌러 생긴 초점에는 없다
      final row = result;
      result = Builder(
        builder: (context) => PFocusRing(
          visible: Focus.of(context).hasPrimaryFocus && keyboardHighlight(),
          style: PFocusRingStyle(radius: scope.itemRadius, inset: true),
          child: row,
        ),
      );
    }

    if (widget.interactive) {
      if (!disabled) {
        result = GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: _tapDown,
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: _activate,
          child: result,
        );
      }
      result = MouseRegion(
        // 웹 cursor pointer · not-allowed
        cursor: disabled
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.click,
        child: result,
      );
      Widget focus = Focus(
        focusNode: _node,
        canRequestFocus: !disabled,
        child: result,
      );
      if (expand != null) {
        // Tab 은 꺾쇠 단추 → 그 줄(단추는 줄의 포커스 안에 얹혀 있어 위치로는 줄이 앞선다)
        focus = FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: FocusTraversalOrder(
            order: const NumericFocusOrder(1),
            child: focus,
          ),
        );
      }
      result = Shortcuts(
        shortcuts: widget.activateOnEnter ? _spaceOrEnter : _spaceOnly,
        child: Actions(actions: _actions, child: focus),
      );
    }

    return PListRowScope(
      pressed: pressed,
      disabled: dim,
      tracker: _tracker,
      child: result,
    );
  }
}

/// 줄 안에서 따로 눌리는 것(작은 버튼 · 메뉴)을 감싼다 — 그 버튼이 눌리는 동안 줄은 눌린 모습이 되지 않는다.
///
/// 웹은 뒤 붙이개 안의 버튼 · 링크가 줄의 덮개 위(z-index 1)에 올라 따로 눌린다. Flutter 는 안쪽 버튼이 눌림을
/// 이기지만(줄의 onTap 은 불리지 않는다) 100ms 넘게 누르고 있으면 바깥 줄도 눌린 모습이 되므로, 이 감싸개가 그
/// 눌림을 알려 둔다. 한 줄에 따로 누르는 것(줄 자체 · 작은 버튼 · 메뉴)은 셋까지다.
class PListAction extends StatelessWidget {
  const PListAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = PListRowScope.maybeOf(context);
    if (scope == null) return child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => scope.tracker.down(e.pointer),
      onPointerUp: (e) => scope.tracker.up(e.pointer),
      onPointerCancel: (e) => scope.tracker.up(e.pointer),
      child: child,
    );
  }
}

/// 뒤 붙이개를 여럿 이을 때 — 값 글자 + 화살표처럼. 사이 4. 글은 값 글자(16 · 옅은 색), 아이콘은 화살표(18)의 모습이다.
class PListSuffix extends StatelessWidget {
  const PListSuffix({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: PSpacing.x1,
    // 글 값은 줄 안 폭이 모자라면 줄을 바꾼다(줄이 값에 폭 제한을 건다) — 화살표 같은 조작 요소는 줄지 않는다
    children: [for (final w in children) _flexValue(w)],
  );
}

/// 값(글 · 금액 노드)은 Row 안에서 남은 폭에 맞춰 줄을 바꾼다 — 폭이 넉넉하면 제 크기 그대로다.
Widget _flexValue(Widget w) =>
    w is Text || w is PListValue ? Flexible(child: w) : w;

/// 제목 색이 바뀌면 `motion-duration-color-transition` × `motion-ease-easing` 으로 옮긴다(끝낸 할 일 줄이 취소선 + 비활성 색으로
/// 바뀌는 순간 — DESIGN.desk 3965). 모션 줄이기면 바로 바뀐다. 처음 그릴 때는 모션이 없다.
Widget _titleColorAnimated({
  required bool reduceMotion,
  required Color color,
  required Widget Function(Color color) builder,
}) {
  if (reduceMotion) return builder(color);
  return TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: color),
    duration: PDuration.colorTransition,
    curve: PEasing.easing,
    builder: (context, value, _) => builder(value ?? color),
  );
}

/// WidgetSpan 안 위젯을 글 배율의 역수로 줄여 놓는다. Flutter 는 WidgetSpan 자식의 그려진 크기에 글자 배율을 한 번 더
/// 곱하는데, 배지는 글 · 여백이 스스로 정한 크기(글자 크기 설정을 따르지 않는 static, groo-design #260)라 그 배율이 걸리면
/// 홀로 둔 배지보다 커진다. 자식은 평소대로 배치하고, 자리 크기와 그림을 1/배율로 줄이면
/// Flutter 가 곱하는 배율과 상쇄돼 홀로 둔 배지와 같은 크기로 그려진다. 배율 1 이면 아무것도 바꾸지 않는다.
class _UnscaleBySpan extends SingleChildRenderObjectWidget {
  const _UnscaleBySpan({required this.scale, required Widget super.child});

  final double scale;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderUnscaleBySpan(scale);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderUnscaleBySpan renderObject,
  ) {
    renderObject.scale = scale;
  }
}

class _RenderUnscaleBySpan extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderUnscaleBySpan(this._scale);

  double _scale;
  set scale(double v) {
    if (v == _scale) return;
    _scale = v;
    markNeedsLayout();
  }

  // Flutter 는 이 자리에 폭 W/배율 을 준다 — 자식은 그대로 쓰면 W/배율 에서 줄바꿈 · 말줄임이 시작해 그린 뒤 줄 폭의 1/배율이
  // 상한이 된다. 자식 쪽 폭은 배율을 곱해 W 로 되돌린다.
  BoxConstraints _childConstraints(BoxConstraints c) => BoxConstraints(
    maxWidth: c.maxWidth.isFinite ? c.maxWidth * _scale : c.maxWidth,
  );

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size / _scale);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height * _scale) ?? 0) / _scale;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(height * _scale) ?? 0) / _scale;

  @override
  double computeMinIntrinsicHeight(double width) =>
      (child?.getMinIntrinsicHeight(width * _scale) ?? 0) / _scale;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (child?.getMaxIntrinsicHeight(width * _scale) ?? 0) / _scale;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    (child?.getDryLayout(_childConstraints(constraints)) ?? Size.zero) / _scale,
  );

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final d = child?.getDistanceToActualBaseline(baseline);
    return d == null ? null : d / _scale;
  }

  Matrix4 get _transform => Matrix4.diagonal3Values(1 / _scale, 1 / _scale, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      child.paint,
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      );
}

/// 줄 단추가 줄 안에 들지 않을 때의 자리(list.md "줄 단추가 넓으면 단추를 본문 아래로" · list.yaml suffix.controlsBelow,
/// groo-design #329 — 웹 · 앱 모든 목록 줄 같은 기준). 뒤 붙이개가 단추 · 링크뿐인 줄([isListButtonControl])에만 쓴다.
/// 단추 폭 > 줄 안 폭 − 본문 최소 폭([minBody])이면 단추를 본문 아래 8(controlsBelowGap), 오른쪽 끝(controlsBelowAlign)으로
/// 내린다. 그렇지 않으면 `Row[Expanded(본문), 단추]` 와 똑같이 놓는다(100% 모양 불변). 본문 최소 폭은
/// [listControlsMinBody](제목 · 설명 가운데 가장 긴 낱말, 본문 자리 절반까지 + 뒤 여백 10)다.
/// [lead](앞 붙이개 · 꺾쇠 자리)는 단추가 내려가도 단추를 뺀 본문에만 맞춘다 — 단추까지 합친 높이의 가운데로 처지지 않는다(웹과 같다).
class PListControlsWrap extends MultiChildRenderObjectWidget {
  PListControlsWrap({
    super.key,
    required this.minBody,
    required this.crossAxis,
    Widget? lead,
    required Widget body,
    required Widget controls,
  }) : super(children: [?lead, body, controls]);

  final double minBody;
  final CrossAxisAlignment crossAxis;

  /// 내려간 조작 요소와 본문 사이
  static const double gap = PSpacing.x2;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPListControlsWrap(
        minBody: minBody,
        crossAxis: crossAxis,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPListControlsWrap renderObject,
  ) {
    renderObject
      ..minBody = minBody
      ..crossAxis = crossAxis
      ..textDirection = Directionality.of(context);
  }
}

class _WrapParentData extends ContainerBoxParentData<RenderBox> {}

@visibleForTesting
class RenderPListControlsWrap extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WrapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WrapParentData> {
  RenderPListControlsWrap({
    required double minBody,
    required CrossAxisAlignment crossAxis,
    required TextDirection textDirection,
  }) : _minBody = minBody,
       _crossAxis = crossAxis,
       _textDirection = textDirection;

  double _minBody;
  set minBody(double v) {
    if (v == _minBody) return;
    _minBody = v;
    markNeedsLayout();
  }

  CrossAxisAlignment _crossAxis;
  set crossAxis(CrossAxisAlignment v) {
    if (v == _crossAxis) return;
    _crossAxis = v;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection v) {
    if (v == _textDirection) return;
    _textDirection = v;
    markNeedsLayout();
  }

  /// 마지막 배치에서 조작 요소를 본문 아래로 내렸는가 — 시험용
  bool get stacked => _stacked;
  bool _stacked = false;

  RenderBox? get _lead => childCount > 2 ? firstChild : null;
  RenderBox get _body => childBefore(_controls)!;
  RenderBox get _controls => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WrapParentData) {
      child.parentData = _WrapParentData();
    }
  }

  // 조작 요소는 늘 줄 안 폭(maxWidth)까지만 받는다 — 내려가도 줄 폭을 넘지 않고, 그 폭에도 들지 않는 단추 라벨은 줄을 바꾼다
  // (button.md 282 · 웹의 max-w-full · min-w-0 과 같다). 줄을 바꾼 단추는 줄 폭을 다 써([PButtonLabelBox]) 본문 옆에 끼지 않는다.
  bool _shouldStack(double maxWidth, double controlsWidth) =>
      maxWidth.isFinite && controlsWidth > maxWidth - _minBody;

  ({Size size, Offset lead, Offset body, Offset controls, bool stacked}) _place(
    BoxConstraints c,
    Size Function(RenderBox, BoxConstraints) layoutChild,
  ) {
    final lead = _lead;
    final ls = lead == null
        ? Size.zero
        : layoutChild(lead, const BoxConstraints());
    // 앞 자리를 뺀 본문 + 단추 자리
    final maxW = math.max(0.0, c.maxWidth - ls.width);
    final cs = layoutChild(_controls, BoxConstraints(maxWidth: maxW));
    final rtl = _textDirection == TextDirection.rtl;
    double dy(double childH, double h) => switch (_crossAxis) {
      CrossAxisAlignment.start => 0,
      CrossAxisAlignment.end => h - childH,
      _ => (h - childH) / 2,
    };
    if (_shouldStack(maxW, cs.width)) {
      final bs = layoutChild(_body, BoxConstraints.tightFor(width: maxW));
      // 첫 줄(앞 자리 + 본문)끼리만 맞추고, 단추는 그 아래
      final h = math.max(ls.height, bs.height);
      final controlsTop = h + PListControlsWrap.gap;
      return (
        size: c.constrain(Size(ls.width + maxW, controlsTop + cs.height)),
        lead: Offset(rtl ? maxW : 0, dy(ls.height, h)),
        body: Offset(rtl ? 0 : ls.width, dy(bs.height, h)),
        controls: Offset(rtl ? 0 : ls.width + maxW - cs.width, controlsTop),
        stacked: true,
      );
    }
    final bodyW = maxW.isFinite ? math.max(0.0, maxW - cs.width) : 0.0;
    final bs = layoutChild(_body, BoxConstraints.tightFor(width: bodyW));
    final h = math.max(ls.height, math.max(bs.height, cs.height));
    return (
      size: c.constrain(Size(ls.width + bodyW + cs.width, h)),
      lead: Offset(rtl ? cs.width + bodyW : 0, dy(ls.height, h)),
      body: Offset(rtl ? cs.width : ls.width, dy(bs.height, h)),
      controls: Offset(rtl ? 0 : ls.width + bodyW, dy(cs.height, h)),
      stacked: false,
    );
  }

  @override
  void performLayout() {
    final r = _place(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    });
    (_lead?.parentData as _WrapParentData?)?.offset = r.lead;
    (_body.parentData! as _WrapParentData).offset = r.body;
    (_controls.parentData! as _WrapParentData).offset = r.controls;
    _stacked = r.stacked;
    size = r.size;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _place(constraints, (child, c) => child.getDryLayout(c)).size;

  @override
  double computeMinIntrinsicWidth(double height) =>
      (_lead?.getMinIntrinsicWidth(height) ?? 0) +
      math.max(
        _body.getMinIntrinsicWidth(height),
        _controls.getMinIntrinsicWidth(height),
      );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (_lead?.getMaxIntrinsicWidth(height) ?? 0) +
      _body.getMaxIntrinsicWidth(height) +
      _controls.getMaxIntrinsicWidth(height);

  double _height(double width, double Function(RenderBox, double) h) {
    final lead = _lead;
    final lw = lead?.getMaxIntrinsicWidth(double.infinity) ?? 0;
    final lh = lead == null ? 0.0 : h(lead, lw);
    final inner = math.max(0.0, width - lw);
    final cw = _controls.getMaxIntrinsicWidth(double.infinity);
    if (_shouldStack(inner, cw)) {
      return math.max(lh, h(_body, inner)) +
          PListControlsWrap.gap +
          h(_controls, inner);
    }
    final side = math.max(
      h(_body, inner.isFinite ? math.max(0.0, inner - cw) : inner),
      h(_controls, double.infinity),
    );
    return math.max(lh, side);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (c, w) => c.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (c, w) => c.getMaxIntrinsicHeight(w));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
