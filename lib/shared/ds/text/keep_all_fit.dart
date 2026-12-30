import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 칸 폭을 보고 줄바꿈 자리를 고르는 겉싸개 — 안의 글([Text] · [Text.rich] · [RichText])이 실제로 받은 폭으로 [keepAllFit] 을 건다
/// (Typography v114 · groo-design #307 — 띄어쓰기에서 먼저 꺾고, 한 줄보다 긴 낱말은 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다.
/// 금액 낱말은 쉼표 뒤로). 글 위젯은 그대로 두고 감싸기만 한다 — 키 · 글 위젯 종류 · 읽는 이름 · 글 조각(링크 · WidgetSpan)이
/// 그대로이고, 칸에 드는 글은 [keepAll] 결과와 같다(바뀌는 것은 한 줄보다 긴 낱말 · 금액이 있을 때의 줄바꿈 자리뿐).
///
/// **LayoutBuilder 를 쓰지 않는다** — 고유 크기 질의(IntrinsicHeight · IntrinsicWidth · 머리 판정의 min-content 등)를 그대로
/// 안의 글에 넘긴다. 레이아웃에서 안의 글을 한 번 놓고, 그 글이 받은 폭으로 맞춘 글이 지금 글과 다를 때만 글을 바꿔 한 번 더
/// 놓는다(긴 낱말이 있을 때만 — 보통은 한 번). 바꾸는 것은 그리는 글(RenderParagraph.text)뿐이고 위젯은 다시 만들지 않는다.
/// 안에 글이 하나가 아니면(여러 문단) 아무것도 하지 않는다 — 문단마다 감싼다.
class KeepAllFit extends SingleChildRenderObjectWidget {
  const KeepAllFit({
    super.key,
    required Widget super.child,
    this.joinOnlyWhenWrapped = false,
  });

  /// 안의 글이 이음 문자 없는 원래 글이다 — 한 줄에 들면 그대로 두고, 들지 않을 때만 [keepAll] 을 걸어 맞춘다(버튼 라벨).
  final bool joinOnlyWhenWrapped;

  @override
  RenderKeepAllFit createRenderObject(BuildContext context) =>
      RenderKeepAllFit(joinOnlyWhenWrapped: joinOnlyWhenWrapped);

  @override
  void updateRenderObject(BuildContext context, RenderKeepAllFit renderObject) {
    renderObject.joinOnlyWhenWrapped = joinOnlyWhenWrapped;
  }
}

/// [KeepAllFit] 의 렌더 — 크기 · 고유 크기 · 그리기 · 누르기는 안의 글 그대로(RenderProxyBox).
class RenderKeepAllFit extends RenderProxyBox {
  RenderKeepAllFit({RenderBox? child, bool joinOnlyWhenWrapped = false})
    : _joinOnlyWhenWrapped = joinOnlyWhenWrapped,
      super(child);

  bool _joinOnlyWhenWrapped;
  set joinOnlyWhenWrapped(bool value) {
    if (value == _joinOnlyWhenWrapped) return;
    _joinOnlyWhenWrapped = value;
    markNeedsLayout();
  }

  /// [source] 를 폭 [width] 에 맞춘 글.
  InlineSpan _fit(RenderParagraph p, InlineSpan source, double width) {
    if (!width.isFinite) return source;
    if (!_joinOnlyWhenWrapped) {
      return fitKeepAllSpan(source, scaler: p.textScaler, maxWidth: width);
    }
    final tp = TextPainter(
      text: source,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
      strutStyle: p.strutStyle,
    )..layout();
    final oneLine = tp.width <= width;
    tp.dispose();
    if (oneLine) return source;
    return fitKeepAllSpan(
      _joined(source),
      scaler: p.textScaler,
      maxWidth: width,
    );
  }

  // 위젯이 준 글(원본)과 이 렌더가 바꿔 넣은 글 — 안의 글이 바꿔 넣은 것과 다르면 위젯이 새 글을 준 것이다
  InlineSpan? _source;
  InlineSpan? _applied;

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      size = constraints.smallest;
      return;
    }
    box.layout(constraints, parentUsesSize: true);
    final p = _paragraphOf(box);
    if (p != null) {
      final current = p.text;
      if (_applied == null || !identical(current, _applied)) _source = current;
      final source = _source!;
      final width = p.constraints.maxWidth;
      final fitted = _fit(p, source, width);
      if (fitted.compareTo(current) == RenderComparison.identical) {
        _applied = current;
      } else {
        _applied = fitted;
        // 안의 글을 레이아웃 안에서 바꾼다 — LayoutBuilder 가 쓰는 같은 길(invokeLayoutCallback)이라 위로 번지지 않는다
        invokeLayoutCallback<BoxConstraints>((_) => p.text = fitted);
        box.layout(constraints, parentUsesSize: true);
      }
    }
    size = box.size;
  }

  // 고유 크기 · 마른 레이아웃(dry layout) — 묻는 폭에서 맞춘 글로 잰다(폭 질의는 폭 제한이 없으니 원래 글 그대로 = keepAll).
  // 레이아웃이 안의 글을 맞춘 글로 바꿔 두었어도 질의 답은 그 폭의 답이다. 잴 글이 지금 글과 같거나 글 안에 WidgetSpan 이
  // 있으면(자리표 크기를 모른다) 안의 글에 그대로 묻는다.
  // min-content 는 원래 글(keepAll)의 끊지 않는 조각 중 가장 넓은 폭 — 웹 min-content 와 같다([keepAllMinContent])
  @override
  double computeMinIntrinsicWidth(double height) {
    final box = child;
    final p = box == null ? null : _paragraphOf(box);
    if (p != null) {
      final source = _applied != null && identical(p.text, _applied)
          ? _source!
          : p.text;
      final w = _paragraphMinContent(
        p,
        _joinOnlyWhenWrapped ? _joined(source) : source,
      );
      if (w != null) return w;
    }
    return super.computeMinIntrinsicWidth(height);
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _measure(double.infinity, (tp) => tp.maxIntrinsicWidth) ??
      super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _measure(width, (tp) => tp.height) ??
      super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _measure(width, (tp) => tp.height) ??
      super.computeMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _measure(
        constraints.maxWidth,
        (tp) => constraints.constrain(tp.size),
        minWidth: constraints.minWidth,
      ) ??
      super.computeDryLayout(constraints);

  /// [width] 에서 놓일 글로 잰 값 — 지금 안의 글로 재도 같으면 null(안의 글에 묻는다).
  T? _measure<T>(
    double width,
    T Function(TextPainter tp) read, {
    double minWidth = 0,
  }) {
    final box = child;
    if (box == null) return null;
    final p = _paragraphOf(box);
    if (p == null) return null;
    final current = p.text;
    final source = _applied != null && identical(current, _applied)
        ? _source!
        : current;
    var placeholder = false;
    source.visitChildren((s) {
      if (s is PlaceholderSpan) placeholder = true;
      return !placeholder;
    });
    if (placeholder) return null;
    final span = _fit(p, source, width);
    if (span.compareTo(current) == RenderComparison.identical) return null;
    final tp = TextPainter(
      text: span,
      textAlign: p.textAlign,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      locale: p.locale,
      strutStyle: p.strutStyle,
      textWidthBasis: p.textWidthBasis,
      textHeightBehavior: p.textHeightBehavior,
    )..layout(minWidth: minWidth, maxWidth: width);
    final value = read(tp);
    tp.dispose();
    return value;
  }

  /// 안의 글 하나 — 한 갈래로 내려가며 찾는다(글 안의 WidgetSpan 아래로는 들어가지 않는다). 둘 이상이면 null.
  static RenderParagraph? _paragraphOf(RenderObject root) {
    RenderParagraph? found;
    var many = false;
    void visit(RenderObject node, int depth) {
      if (many || depth > 12) return;
      if (node is RenderParagraph) {
        if (found != null) many = true;
        found = node;
        return;
      }
      node.visitChildren((c) => visit(c, depth + 1));
    }

    visit(root, 0);
    return many ? null : found;
  }
}

/// 글 하나짜리 조각에 [keepAll] 을 건 것 — 감싼 조각([Text] 가 만드는 뿌리)은 안까지 내려간다.
InlineSpan _joined(InlineSpan span) {
  if (span is! TextSpan) return span;
  final text = span.text;
  return TextSpan(
    text: text == null ? null : keepAll(text),
    children: span.children?.map(_joined).toList(),
    style: span.style,
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

/// 글 조각 나무의 글마다 [keepAllFit] — 조각마다 제 글자(위 조각 글자를 물려받은 것)로 잰다. WidgetSpan 은 그대로 둔다.
/// 띄어쓰기 없이 이어진 두 조각(굵은 "10:30" + 보통 "예요.")의 경계는 낱말 안이다 — 이음 문자로 묶고, 앞 조각의 끝 낱말 폭을 뒤
/// 조각 머리까지 넣어 잰다([_headOf]).
/// 앞 조각이 띄어쓰기로 끝나면 다음 조각은 이어지는 글로 본다(첫 낱말이 한 줄보다 길면 그 앞에서 새 줄).
/// 이미 [keepAll] · [keepAllAmount] 를 건 글이 들어와도 이음 문자를 걷고 다시 건다(같은 결과, 멱등). 긴 낱말 · 금액이 없어
/// [keepAll] 과 같으면 조각을 그대로 둔다(같은 객체).
InlineSpan fitKeepAllSpan(
  InlineSpan span, {
  required TextScaler scaler,
  required double maxWidth,
}) => _fitSpan(span, scaler, maxWidth, null, _SpanCursor(), _noHead);

/// 뒤 조각 머리에서 앞 글에 붙는 글 — [style] 이 있으면 띄어쓰기 없이 이어진 낱말 나머지, 없으면 U+00A0 으로 붙은 글([_glueHead]).
typedef _Head = ({String text, TextStyle? style});
const _Head _noHead = (text: '', style: null);

/// 문단 안에서 앞 조각이 띄어쓰기로 끝났는지.
class _SpanCursor {
  bool afterSpace = false;
}

InlineSpan _fitSpan(
  InlineSpan span,
  TextScaler scaler,
  double maxWidth,
  TextStyle? inherited,
  _SpanCursor cursor,
  _Head tail,
) {
  if (span is! TextSpan) {
    cursor.afterSpace = false;
    return span;
  }
  final style = inherited == null
      ? span.style
      : (span.style == null ? inherited : inherited.merge(span.style));
  final text = span.text;
  String? fitted = text;
  if (text != null && text.isNotEmpty) {
    final plain = withoutJoiners(text);
    // 자식이 있으면 끝 낱말 뒤는 첫 자식 글이다 — 뒤 조각 머리는 마지막 자식이 받는다
    final next = span.children == null || span.children!.isEmpty
        ? tail
        : _headOf(span.children!.first, style);
    // 이 조각이 낱말 안에서 끝난다 — 뒤 조각과 묶는다(하이픈 · 구간 기호 · 쉼표 뒤는 끊는 자리라 그대로)
    final joined = next.style != null && !_openEnd.hasMatch(plain);
    final fit = keepAllFit(
      plain,
      style: style ?? const TextStyle(),
      scaler: scaler,
      maxWidth: maxWidth,
      continued: cursor.afterSpace,
      tail: next.style == null || joined ? next.text : '',
      tailStyle: joined ? next.style : null,
    );
    // 긴 낱말 · 금액이 없어 keepAll 과 같으면 원래 글 그대로(금액 쉼표 자리 등 부르는 쪽이 고른 글을 지킨다)
    if (fit != keepAll(plain)) fitted = fit;
    if (joined) fitted = '$fitted${String.fromCharCode(0x2060)}';
    cursor.afterSpace = plain.endsWith(' ');
  }
  final children = span.children;
  final fittedChildren = children == null
      ? null
      : [
          for (var i = 0; i < children.length; i++)
            _fitSpan(
              children[i],
              scaler,
              maxWidth,
              style,
              cursor,
              i + 1 < children.length ? _headOf(children[i + 1], style) : tail,
            ),
        ];
  var same = fitted == text;
  if (same && children != null) {
    for (var i = 0; i < children.length; i++) {
      if (!identical(children[i], fittedChildren![i])) same = false;
    }
  }
  if (same) return span;
  return TextSpan(
    text: fitted,
    children: fittedChildren,
    style: span.style,
    recognizer: span.recognizer,
    mouseCursor: span.mouseCursor,
    onEnter: span.onEnter,
    onExit: span.onExit,
    // 읽는 이름은 부르는 쪽 것 그대로 — 여기서 달면 toPlainText 가 그리는 글과 어긋난다(Text 의 semanticsLabel 이 원래 글을 읽는다)
    semanticsLabel: span.semanticsLabel,
    semanticsIdentifier: span.semanticsIdentifier,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

/// 뒤 조각 머리에서 앞 글에 붙는 글 — U+00A0 으로 시작하면 첫 끊는 자리(띄어쓰기)까지("\u00a0· " → "\u00a0·"), 아니면 없음.
/// 웹이 구분 머리를 앞 상자 안 끝에 두는 것과 같은 덩이다(groo-design #326).
String _glueHead(InlineSpan next) {
  if (next is! TextSpan) return '';
  final t = next.text ?? '';
  if (!t.startsWith('\u00a0')) return '';
  final end = t.indexOf(' ');
  return end < 0 ? t : t.substring(0, end);
}

/// 끝이 끊는 자리인 글 — 띄어쓰기 · 줄바꿈, 하이픈 · 구간 기호 · 쉼표.
final RegExp _openEnd = RegExp('[ \\n\\t\\u3000~–,-]\$');

/// 뒤 조각 머리 — U+00A0 으로 붙은 글([_glueHead]), 아니면 띄어쓰기 없이 이어진 낱말 나머지(첫 끊는 자리까지 — "예요. 다음" →
/// "예요."). 글이 아니거나 끊는 자리로 시작하면 없음. [inherited] 는 두 조각의 위 조각 글자 모양.
_Head _headOf(InlineSpan next, TextStyle? inherited) {
  final glue = _glueHead(next);
  if (glue.isNotEmpty) return (text: glue, style: null);
  final t = next is TextSpan ? withoutJoiners(next.text ?? '') : '';
  final end = t.indexOf(RegExp('[ \n\t\u3000]'));
  final word = end < 0 ? t : t.substring(0, end);
  if (word.isEmpty) return _noHead;
  final own = (next as TextSpan).style;
  return (text: word, style: (inherited ?? const TextStyle()).merge(own));
}

/// 글의 min-content — 끊는 자리(띄어쓰기 · 줄바꿈 · 너비 0 공백 — 하이픈 뒤 · 쉼표 뒤 · 숫자 구간 기호 뒤) 사이 조각 중 가장 넓은 폭.
/// 웹 min-content 와 같은 값이라 머리 판정([headerActionFitsInline] 의 가장 긴 낱말)이 쓴다.
///
/// 숫자 구간(숫자~숫자 · 숫자–숫자)은 구간 기호 뒤가 끊는 자리라(groo-design #319 — 웹은 기호 뒤 `<wbr>`) 조각 폭이다 —
/// "6,172,701–6,172,800" 은 "6,172,701–" 폭. 보이는 글은 [keepAll] 로 기호 앞뒤를 이어 두므로, 잴 때만 기호 뒤를 띄어쓰기로
/// 연다([_openRanges]). 너비 0 공백이 아니라 띄어쓰기인 까닭 — Skia 는 너비 0 공백을 건너 앞뒤 글자를 붙여 깎아(커닝 "~2")
/// 조각 폭을 웹보다 좁게 잰다("11~" 23.55 · 크로미움 24.06). 줄 끝 띄어쓰기는 폭에 들지 않는다.
///
/// TextPainter · RenderParagraph 의 minIntrinsicWidth 는 **띄어쓰기가 하나도 없는 글**에서 너비 0 공백 자리를 보지 않고 글 전체 폭을
/// 돌려준다(Skia — "Re-enter" 가 "enter" 가 아니라 "Re-enter" 폭). 그런 글만 끝에 띄어쓰기 하나를 붙여 잰다 — 끝 띄어쓰기는 폭에
/// 들지 않는다. 글 안에 WidgetSpan(자리표)이 있으면 크기를 모르므로 null.
double? keepAllMinContent(
  InlineSpan span, {
  required TextScaler scaler,
  TextDirection textDirection = TextDirection.ltr,
  TextAlign textAlign = TextAlign.start,
  Locale? locale,
  StrutStyle? strutStyle,
  TextWidthBasis textWidthBasis = TextWidthBasis.parent,
  TextHeightBehavior? textHeightBehavior,
}) {
  var placeholder = false;
  span.visitChildren((s) {
    if (s is PlaceholderSpan) placeholder = true;
    return !placeholder;
  });
  if (placeholder) return null;
  final measured = _openRanges(span);
  final plain = measured.toPlainText(includeSemanticsLabels: false);
  final open =
      plain.contains(_zwsp) && !plain.contains(RegExp('[ \n\t\u3000]'));
  final tp = TextPainter(
    text: open
        ? TextSpan(
            children: [
              measured,
              const TextSpan(text: ' '),
            ],
          )
        : measured,
    textDirection: textDirection,
    textAlign: textAlign,
    textScaler: scaler,
    locale: locale,
    strutStyle: strutStyle,
    textWidthBasis: textWidthBasis,
    textHeightBehavior: textHeightBehavior,
  )..layout();
  final w = tp.minIntrinsicWidth;
  tp.dispose();
  return w;
}

final String _zwsp = String.fromCharCode(0x200B);

/// 글 조각 나무의 글마다 숫자 구간 기호 뒤를 끊는 자리(띄어쓰기)로 연 것 — 잴 때만 쓴다. 바뀐 글이 없으면 같은 객체.
InlineSpan _openRanges(InlineSpan span) {
  if (span is! TextSpan) return span;
  final text = span.text;
  final opened = text == null ? null : openNumberRanges(text, ' ');
  final children = span.children;
  final openedChildren = children?.map(_openRanges).toList();
  var same = opened == text;
  if (same && children != null) {
    for (var i = 0; i < children.length; i++) {
      if (!identical(children[i], openedChildren![i])) same = false;
    }
  }
  if (same) return span;
  return TextSpan(
    text: opened,
    children: openedChildren,
    style: span.style,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

double? _paragraphMinContent(RenderParagraph p, InlineSpan text) =>
    keepAllMinContent(
      text,
      scaler: p.textScaler,
      textDirection: p.textDirection,
      textAlign: p.textAlign,
      locale: p.locale,
      strutStyle: p.strutStyle,
      textWidthBasis: p.textWidthBasis,
      textHeightBehavior: p.textHeightBehavior,
    );

/// [box](제목 자리)의 min-content — 안의 글 하나를 감싼 겉싸개(Semantics · ExcludeSemantics · [KeepAllFit] 등 RenderProxyBox)만
/// 있으면 그 글의 [keepAllMinContent], 아니면(여백 · 여러 글 · 자리표) [RenderBox.getMinIntrinsicWidth] 그대로.
double keepAllMinContentOf(RenderBox box) {
  RenderObject node = box;
  while (true) {
    if (node is RenderKeepAllFit) {
      return node.getMinIntrinsicWidth(double.infinity);
    }
    if (node is RenderParagraph) {
      return _paragraphMinContent(node, node.text) ??
          box.getMinIntrinsicWidth(double.infinity);
    }
    if (node is! RenderProxyBox || node.child == null) break;
    node = node.child!;
  }
  return box.getMinIntrinsicWidth(double.infinity);
}
