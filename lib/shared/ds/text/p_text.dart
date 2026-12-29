import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';

/// 낱말 단위로 줄이 바뀌는 글 — [Text] 에 [keepAll] 을 적용하고 읽는 이름은 원래 글로 둔다(DESIGN.md v114).
///
/// 화면에서 읽는 글(문장 · 이름 · 안내)을 그릴 때 `Text` 대신 이것을 쓴다. 띄어쓰기와 하이픈 뒤에서만 줄이 바뀌고(웹 UAX #14,
/// [keepAll]), 한 줄보다 긴 낱말은 새 줄 맨 앞에서 시작해 칸 끝에서 끊긴다([KeepAllFit] 이 칸 폭을 보고 맞춘다,
/// groo-design #307). 보조 기술에는
/// 이음 문자 · 맞춘 줄바꿈이 들어가지 않은 원래 글이 읽힌다([semanticsLabel] 로 바꿀 수 있다).
///
/// 한 줄 자리(maxLines 1 · softWrap false)는 맞추지 않는다. 선택 · 복사가 되는 자리(SelectionArea) 안에는 두지 않는다 —
/// 그리는 글이 맞춘 글이라 복사하면 원래 글이 나오지 않는다(디버그에서 assert 로 막는다).
///
/// **쓰지 않는 자리** — 입력 중인 글(글자 단위로 줄이 바뀐다 — 스펙), 숫자 · 기호만 있는 글(`0 / 0`), 한 줄 말줄임 금액. 금액이 든 글은
/// [PText.amount]. ds 부품 안의 글은 부품이 [keepAll] 을 직접 적용한다.
class PText extends StatelessWidget {
  const PText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
  }) : _amount = false;

  /// 금액이 든 글 — [keepAllAmount](쉼표 뒤에서만 줄이 바뀐다, 스펙 v114 예외). 여러 줄 자리에서는 [keepAllFit] 의 금액 상자
  /// 규칙을 따른다(한 줄보다 긴 금액은 새 줄 맨 앞에서 시작해 쉼표 뒤에서 꺾는다). 읽는 이름은 원래 글.
  const PText.amount(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
  }) : _amount = true;

  final bool _amount;
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;

  /// 읽는 이름 — 기본은 [data] 그대로(이음 문자 없음).
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;

  /// 줄 끝 맞춤을 시작 맞춤으로 바꾼 같은 글 — 목록 값이 본문 아래로 내려갈 때 쓴다([KeepAllFitText.alignedStart] 와 같다).
  PText alignedStart() => _amount
      ? PText.amount(
          data,
          key: key,
          style: style,
          strutStyle: strutStyle,
          textAlign: TextAlign.start,
          textDirection: textDirection,
          softWrap: softWrap,
          overflow: overflow,
          textScaler: textScaler,
          maxLines: maxLines,
          semanticsLabel: semanticsLabel,
          textWidthBasis: textWidthBasis,
        )
      : PText(
          data,
          key: key,
          style: style,
          strutStyle: strutStyle,
          textAlign: TextAlign.start,
          textDirection: textDirection,
          softWrap: softWrap,
          overflow: overflow,
          textScaler: textScaler,
          maxLines: maxLines,
          semanticsLabel: semanticsLabel,
          textWidthBasis: textWidthBasis,
        );

  // 여러 줄 자리만 칸 폭에 맞춘다(groo-design #307 — 한 줄보다 긴 낱말은 새 줄 맨 앞에서 시작). 한 줄 자리(maxLines 1 ·
  // softWrap false — 직접 주었거나 DefaultTextStyle 에서 물려받았거나)는 맞추지 않는다: 긴 낱말을 새 줄로 보내면 첫 줄이
  // 짧아져 "Move transa…" 가 "Move…" 가 된다.
  @override
  Widget build(BuildContext context) {
    assert(
      SelectionContainer.maybeOf(context) == null,
      'PText 는 선택 · 복사가 되는 자리(SelectionArea) 안에 두지 않는다 — 그리는 글은 맞춘 글(이음 문자 U+2060 · 끊는 자리 · '
      '줄바꿈)이라 복사하면 원래 글이 아닌 것이 나온다. 선택할 글은 원래 글로 그린다(groo-design #307).',
    );
    final text = Text(
      _amount ? keepAllAmount(data) : keepAll(data),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel ?? data,
      textWidthBasis: textWidthBasis,
    );
    final inherited = DefaultTextStyle.of(context);
    final oneLine =
        (maxLines ?? inherited.maxLines) == 1 ||
        !(softWrap ?? inherited.softWrap);
    return oneLine ? text : KeepAllFit(child: text);
  }
}
