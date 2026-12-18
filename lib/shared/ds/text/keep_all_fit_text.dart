import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 칸 폭을 보고 줄바꿈 자리를 고르는 글(`keepAllFit`) — 띄어쓰기에서 먼저 꺾고 쉼표 뒤 줄바꿈은 낱말 하나가 칸보다 길 때만 쓴다.
/// 금액이 든 키-값 줄 · 한도 줄처럼 "앞 말 + 금액" 이 한 문장인 자리에 쓴다. 읽는 이름은 원래 글이다.
class KeepAllFitText extends StatelessWidget {
  const KeepAllFitText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.textKey,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  /// 안의 [Text] 에 다는 키 — 글 위젯을 키로 찾는 자리(시트 머리 제목 `p-bottom-sheet-title` 등)가 그대로 [Text] 를 찾게.
  final Key? textKey;

  /// 줄 끝 맞춤을 시작 맞춤으로 바꾼 같은 글 — 목록 값이 본문 아래로 내려갈 때 쓴다.
  KeepAllFitText alignedStart() => KeepAllFitText(
    text,
    key: key,
    style: style,
    textAlign: TextAlign.start,
    maxLines: maxLines,
    textKey: textKey,
  );

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) => Text(
        key: textKey,
        box.maxWidth.isFinite
            ? keepAllFit(
                text,
                style: resolved,
                scaler: scaler,
                maxWidth: box.maxWidth,
              )
            : keepAllAmount(text),
        semanticsLabel: text,
        textAlign: textAlign,
        maxLines: maxLines,
        style: style,
      ),
    );
  }
}
