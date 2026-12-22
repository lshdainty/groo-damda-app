import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input_button/p_input_button.dart';

/// 날짜 칸 + 시각 칸 나란히 — 고르는 칸이 상자(Input Button · Select)인 폼의 날짜 · 시각(groo-design #333
/// `time-picker.md` "날짜와 함께 — 고르는 칸이 상자인 폼"). 고르는 칸이 List 줄인 폼(거래 추가 2단계)은 이것을 쓰지 않는다.
///
/// 날짜 칸은 글이 다 들어가는 폭 이상, 시각 칸은 최소 [minTimeWidth] 이고 글자 크기 설정을 따라 글만큼 넓어진다. 한 줄에 둘이
/// 들어가지 않으면 시각 칸이 다음 줄로 내려간다. 칸의 글은 자르지 않는다(말줄임 없음).
///
/// 라벨은 짝마다 하나(날짜 칸 위). 시각 칸은 라벨 없이 아래를 맞춘다.
///
/// 이름(groo-design #336 `time-picker.md` 접근성 "날짜 칸 · 시각 칸 짝") — 보이는 라벨([label])은 두 칸을 감싼 묶음(Semantics
/// container)의 이름이고, 칸은 [dateName] · [timeName] + 값이다(짝이 하나면 "날짜" · "시각", 한 폼에 짝이 여럿이면 짝 라벨을 앞에
/// 붙인 "시작 날짜" · "종료 시각"). 값은 칸에 보이는 글 그대로 [PInputButton] 이 이어 읽는다 — "날짜, 12월 22일 (화)".
///
/// 오류 글([errorMessage])은 짝 아래 한 줄이다 — 날짜 칸 하나의 꼬리에 두면 짝의 아래 맞춤 때문에 시각 칸이 오류 글만큼
/// 내려간다. 짝 전체를 [PField] 하나로 감싸 그 꼬리를 쓰므로 생기거나 바뀔 때 읽는 것도 Field 와 같다. 두 칸 모두 오류 테를
/// 두른다.
class DateTimeFields extends StatelessWidget {
  const DateTimeFields({
    super.key,
    required this.label,
    required this.dateName,
    required this.timeName,
    required this.dateText,
    required this.timeText,
    required this.onDate,
    required this.onTime,
    this.errorMessage,
  });

  /// 짝의 라벨 — 날짜 칸 위에 보이고 두 칸을 감싼 묶음의 이름이다.
  final String label;

  /// 날짜 칸의 이름 — 보조 기술에만("날짜" · 짝이 여럿이면 "시작 날짜").
  final String dateName;

  /// 시각 칸의 이름 — 보조 기술에만("시각" · 짝이 여럿이면 "시작 시각"). "시간" 이 아니다.
  final String timeName;
  final String dateText;
  final String timeText;
  final VoidCallback onDate;
  final VoidCallback onTime;

  /// 짝 아래 오류 글 — 있으면 두 칸 모두 오류 테.
  final String? errorMessage;

  /// 시각 칸의 최소 폭 — large 에서 "오후 12:30" 이 잘리지 않는 폭(time-picker.md "고르는 칸이 상자인 폼").
  static const double minTimeWidth = 144;

  /// 시각 칸 · 날짜 칸 사이 — 스펙 코드의 `gap-x2`.
  static const double gap = PSpacing.x2;

  // PInputButton large — 좌우 16 · 뒤 아이콘 20 · 글과 아이콘 사이 10 · 값 t5(input-button.md)
  static const double _paddingX = PSpacing.x4;
  static const double _iconSize = 20;
  static const double _iconGap = PSpacing.x2_5;

  /// 칸 안 글이 다 들어가는 폭(글자 크기 설정 반영).
  static double _boxWidth(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: PTypography.t5.copyWith(fontWeight: FontWeight.w400),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = painter.width + _paddingX * 2 + _iconSize + _iconGap;
    painter.dispose();
    // 반올림으로 1px 모자라 글이 잘리지 않게 올리고 1 을 더 둔다
    return w.ceilToDouble() + 1;
  }

  @override
  Widget build(BuildContext context) {
    final invalid = errorMessage != null;
    // 묶음 — 이름은 보이는 라벨(웹 role="group" + aria-labelledby). Field 의 라벨 글은 보조 기술에서 빠져 있다
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: _pair(context, invalid),
    );
  }

  Widget _pair(BuildContext context, bool invalid) {
    return PField(
      label: label,
      invalid: invalid,
      errorMessage: errorMessage,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dateNeed = _boxWidth(context, dateText);
          final timeW = math.max(minTimeWidth, _boxWidth(context, timeText));
          final oneLine = constraints.maxWidth >= dateNeed + gap + timeW;
          final date = PInputButton(
            key: const ValueKey('date-time-fields-date'),
            value: dateText,
            suffixIcon: LucideIcons.calendarDays,
            semanticLabel: dateName,
            onPressed: onDate,
          );
          // 시각 칸은 라벨 없는 Field 안 — 짝 Field 의 라벨을 누르면 날짜 칸에 초점이 간다
          final time = PField(
            invalid: invalid,
            child: PInputButton(
              key: const ValueKey('date-time-fields-time'),
              value: timeText,
              suffixIcon: LucideIcons.clock,
              semanticLabel: timeName,
              onPressed: onTime,
            ),
          );
          if (oneLine) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: gap,
              children: [
                Expanded(child: date),
                SizedBox(width: timeW, child: time),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              date,
              SizedBox(
                width: math.min(timeW, constraints.maxWidth),
                child: time,
              ),
            ],
          );
        },
      ),
    );
  }
}
