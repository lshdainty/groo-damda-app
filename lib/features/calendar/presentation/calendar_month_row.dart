import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/forms/month_row.dart';

/// 달 줄 — 흰 면 맨 위(I-09 6). 높이 52 · 왼쪽 달 글이 화면 여백 24 · 오른쪽 16, 달 글 + 꺾쇠(‹ › 없음)와 오른쪽 캘린더 고르기 칩.
///
/// 캘린더 목록을 받는 중이면 칩 자리에 칩 모양 스켈레톤([calendarCount] null — 0 ~ 1초 빈 자리, 1초부터 스켈레톤). 받기 전 개수를
/// 공휴일 하나만 센 "1개" 로 두지 않는다(content-placeholder.md "숫자 자리를 대체값으로 채우지 않습니다", QA 12-25 F11).
///
/// 캘린더 목록만 값 없이 못 받았으면([calendarsFailed]) 칩은 개수 없이 남는다 — 칩이 여는 시트에 공휴일 · 캘린더 관리도 있어
/// "그 내용에만 딸린 버튼" 이 아니다. 실패 안내 + [다시 시도] 는 시트의 "내 캘린더" 자리에 선다(디자인시스템 판정 12-30 8번).
///
/// 일정을 못 받았으면 칩을 걷는다([showFilter] false) — 칩 안 토글(캘린더 표시 · 공휴일)은 받아 둔 일정을 화면에서 거르기만 해
/// 실패한 그 질의를 피해 가지 못한다(content-placeholder.md "실패하면 그 내용에만 딸린 버튼은 함께 걷습니다").
class CalendarMonthRow extends StatelessWidget {
  const CalendarMonthRow({
    super.key,
    required this.month,
    required this.onPick,
    required this.calendarCount,
    required this.dotColors,
    required this.onFilterTap,
    this.calendarsFailed = false,
    this.showFilter = true,
  });

  final DateTime month;
  final VoidCallback onPick;

  /// 보이는 캘린더 + 켠 공휴일 수 — 캘린더 목록을 아직 못 받았으면 null(칩 자리 스켈레톤, 못 받았으면 개수 없는 칩).
  final int? calendarCount;

  /// 캘린더 목록을 값 없이 못 받았다 — 칩을 개수 없이 둔다.
  final bool calendarsFailed;
  final List<Color> dotColors;
  final VoidCallback onFilterTap;

  /// 캘린더 고르기 칩을 둘지 — 일정 질의가 값 없이 실패하면 false.
  final bool showFilter;

  /// 줄 높이.
  static const double height = 52;

  // 칩 스켈레톤 폭 — 점 셋 + "{n}개" + 꺾쇠를 담은 칩(좌우 12)의 보통 폭
  static const double _skeletonWidth = 72;

  @override
  Widget build(BuildContext context) {
    return MonthRow(
      month: month,
      onPick: onPick,
      minHeight: height,
      // 달 글 상자 안 여백 10 만큼 덜어 글이 화면 여백 24 에 선다
      padding: const EdgeInsets.only(
        left: PSpacing.globalGutter - PSpacing.x2_5,
        right: PSpacing.x4,
      ),
      labelStyle: PTypography.t6,
      trailing: !showFilter
          ? const SizedBox.shrink()
          : calendarCount == null && !calendarsFailed
          // 칩 크기의 알약 — 높이는 칩과 같이 글자를 따라 늘어난다
          ? loadingInline(
              PSkeleton(
                key: const ValueKey('calendar-filter-skeleton'),
                width: _skeletonWidth,
                height: chipHeight(
                  PChipSize.medium,
                  MediaQuery.textScalerOf(context),
                ),
                radius: PSkeletonRadius.full,
              ),
            )
          : CalendarFilterChip(
              count: calendarCount,
              dotColors: dotColors,
              onPressed: onFilterTap,
            ),
    );
  }
}

/// 캘린더 고르기 여는 칩 — 보이는 캘린더 색 점(8 · 최대 셋 · 겹침 −2) + "{n}개" + 아래 꺾쇠.
class CalendarFilterChip extends StatelessWidget {
  const CalendarFilterChip({
    super.key,
    required this.count,
    required this.dotColors,
    required this.onPressed,
  });

  /// 보는 캘린더 수 — 모르면(목록을 못 받음) null, 칩은 개수 없이 "캘린더".
  final int? count;
  final List<Color> dotColors;
  final VoidCallback onPressed;

  static const double dotSize = 8;
  static const double dotOverlap = 2;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final dots = dotColors.take(3).toList();
    final count = this.count;
    return PChip(
      label: count == null ? l.calFieldCalendar : l.calCalendarChipCount(count),
      semanticLabel: count == null
          ? l.calFieldCalendar
          : l.calFilterChipName(count),
      onPressed: onPressed,
      suffixIcon: LucideIcons.chevronDown,
      leading: dots.isEmpty
          ? null
          : ExcludeSemantics(
              child: SizedBox(
                key: const ValueKey('calendar-filter-dots'),
                width: dotSize + (dots.length - 1) * (dotSize - dotOverlap),
                height: dotSize,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < dots.length; i++)
                      Positioned(
                        left: i * (dotSize - dotOverlap),
                        child: Container(
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            color: dots[i],
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
