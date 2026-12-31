import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 끝에 아이콘이 붙는 제목 글 — 달 글 "2026년 12월 ⌄"(Date Picker 머리 · 가계부 · 할 일 · 캘린더 · 예산의 달 줄이 함께 쓴다).
///
/// 한 줄에 들지 않으면 말줄임도 축소도 없이 낱말 사이에서 줄을 바꾸고("2026년" / "12월 ⌄"), 아이콘은 마지막 낱말에 붙어 함께
/// 내려간다(date-picker.md "글자 크기 설정" · groo-design #334). 아이콘과 앞 틈은 글자 배율을 따르지 않는다(px 그대로).
class TailIconText extends StatelessWidget {
  const TailIconText({
    super.key,
    required this.text,
    required this.style,
    required this.icon,
    this.textKey,
    this.lastWordKey,
  });

  final String text;
  final TextStyle style;

  /// 끝 아이콘 — [scale] 로 나눈 크기로 그린다(WidgetSpan 은 자리째 글자 배율로 커진다).
  final Widget Function(double scale) icon;

  /// 글 전체([Text.rich])의 키(시험이 글 모양을 읽는다).
  final Key? textKey;

  /// 마지막 낱말 글의 키(시험이 줄 자리를 잰다).
  final Key? lastWordKey;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // WidgetSpan 은 글자 배율로 커진다 — 아이콘 · 앞 4 는 배율로 나눠 px 그대로 그린다
    final spanScale = scaler.scale(style.fontSize!) / style.fontSize!;
    final split = text.lastIndexOf(' ') + 1;
    final lead = text.substring(0, split);
    final lastWord = text.substring(split);
    return Text.rich(
      TextSpan(
        // 낱말 사이에서만 줄을 바꾼다. 마지막 낱말과 아이콘은 한 자리(WidgetSpan)에 묶어 함께 넘어간다 — 글 뒤 자리 하나만 두면
        // 아이콘이 홀로 다음 줄로 넘어간다
        text: keepAll(lead),
        semanticsLabel: lead,
        children: [
          WidgetSpan(
            // 기준선 맞춤 — 마지막 낱말이 앞 글과 같은 기준선 · 같은 줄 높이에 선다. 아이콘은 기준선을 내지 않아([_NoBaseline]) 줄
            // 가운데에 선다
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 낱말 하나가 줄보다 길면 그 안에서 끊는다(칸 끝 끊기 — DESIGN.md 줄바꿈)
                Flexible(
                  child: Text(
                    keepAll(lastWord),
                    key: lastWordKey,
                    semanticsLabel: lastWord,
                    // 자리째 제목 배율로 커진다 — 글자가 한 번 더 커지지 않게
                    textScaler: TextScaler.noScaling,
                    style: style,
                  ),
                ),
                SizedBox(width: PSpacing.x1 / spanScale),
                _NoBaseline(child: icon(spanScale)),
              ],
            ),
          ),
        ],
      ),
      key: textKey,
      style: style,
      // 줄마다 제목 한 줄 높이 — 마지막 낱말 자리만 남은 줄이 2 ~ 3 더 늘어나지 않게
      strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
    );
  }
}

/// 기준선을 내지 않는 상자 — 머리 제목 끝 자리(마지막 낱말 + 셰브론)에서 셰브론이 줄의 기준선을 정하지 않게 한다. 그러면 자리의
/// 기준선은 마지막 낱말의 것이고(기준선 맞춤 WidgetSpan), 셰브론은 줄 가운데(Row center)에 선다.
class _NoBaseline extends SingleChildRenderObjectWidget {
  const _NoBaseline({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNoBaseline();
}

class _RenderNoBaseline extends RenderProxyBox {
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => null;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;
}
