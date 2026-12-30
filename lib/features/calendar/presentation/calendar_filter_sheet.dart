import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/chart_palette.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

/// 캘린더 고르기 시트(I-09 7) — 내 캘린더 · 기타 소스(공휴일) · "캘린더 관리 · 공유 설정". 구조와 동작은 그대로,
/// 부품만 ds(Bottom Sheet 고르기 · List 체크 줄 · List Header)다.
Future<void> showCalendarFilterSheet(
  BuildContext context, {
  required VoidCallback onManage,
}) {
  return PBottomSheet.show<void>(
    context,
    builder: (_) => _CalendarFilterSheet(onManage: onManage),
  );
}

class _CalendarFilterSheet extends ConsumerWidget {
  const _CalendarFilterSheet({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final calendarsAsync = ref.watch(userCalendarListProvider);
    final calendars = calendarsAsync.value ?? const <UserCalendar>[];
    final holidayVisible = ref.watch(holidayVisibleProvider);

    Future<void> toggle(UserCalendar cal) async {
      // 저장 중 시트가 닫혀도 목록은 갱신된다 — await 전에 컨테이너를 잡아 둔다
      final container = ProviderScope.containerOf(context, listen: false);
      try {
        final repo = await container.read(
          userCalendarRepositoryProvider.future,
        );
        await repo.toggleVisibility(cal.rowId);
        container.invalidate(userCalendarListProvider);
      } catch (e) {
        // 바로 바뀌는 값 — 서버 값 그대로라 되돌릴 것이 없다. 스낵바 두 문장("… 잠시 뒤 다시 시도해주세요."), 다시 시도 버튼 없음(요청은 silent).
        // 응답을 못 받았으면 뒤집혔을 수 있다 — 목록을 다시 받아 체크를 서버 값에 맞추고 "바뀌었는지" 한 문장(판단 ②)
        final unconfirmed = isUnconfirmedSave(e);
        if (unconfirmed) container.invalidate(userCalendarListProvider);
        if (context.mounted) {
          PSnackbar.maybeOf(context)?.show(
            message: unconfirmed ? l.unconfirmedToggle : l.calUpdateFailed,
            tone: PSnackbarTone.critical,
          );
        }
      }
    }

    return PBottomSheetContent(
      title: l.calFieldCalendar,
      closeLabel: l.actionClose,
      flushBody: true,
      scrollFog: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PListHeader(title: l.calMyCalendars),
          // 목록을 값 없이 못 받았으면 이 자리에만 실패 안내 + [다시 시도] — "캘린더가 없어요." 와 가른다. 공휴일 · 캘린더 관리 줄은
          // 이 목록과 상관없어 그대로 둔다(디자인시스템 판정 12-30 8번)
          if (calendarsAsync.loadFailed)
            PResultSection(
              key: const ValueKey('calendar-filter-mine-failure'),
              kind: PResultKind.failure,
              size: PResultSize.medium,
              title: l.calCalendarsLoadFailed,
              description: l.dashFailDesc,
              primaryAction: PResultAction(
                label: l.actionRetry,
                loading: calendarsAsync.loadRetrying,
                onPressed: () => ref.invalidate(userCalendarListProvider),
              ),
            )
          else if (calendars.isEmpty)
            PList(children: [PListItem(title: l.calNoCalendars)])
          else
            PListCheckGroup(
              semanticLabel: l.calMyCalendars,
              labelledByTitle: true,
              children: [
                for (final cal in calendars)
                  if (cal.isDefault)
                    // 기본 캘린더는 표시를 끌 수 없다 — 서버가 이 토글을 400 으로 막는다. 칸만 켠 채 막고(locked) 줄은 보통 색
                    // 으로 둔다 — "꺼진 것" 으로 읽히지 않고, 끌 수 없는 까닭은 "기본" 배지가 말한다(9-09 · 10-29 사용자 결정)
                    PListCheckItem(
                      title: cal.calendarName,
                      checked: true,
                      locked: true,
                      onChanged: (_) {},
                      prefix: _Dot(chartToneOf(context, cal.color).solid),
                      titleSuffix: [PBadge(label: l.calDefault)],
                    )
                  else
                    PListCheckItem(
                      title: cal.calendarName,
                      checked: cal.isVisible,
                      onChanged: (_) => toggle(cal),
                      prefix: _Dot(chartToneOf(context, cal.color).solid),
                    ),
              ],
            ),
          PListHeader(title: l.calOtherSources),
          PListCheckGroup(
            semanticLabel: l.calOtherSources,
            labelledByTitle: true,
            children: [
              PListCheckItem(
                title: l.calHolidays,
                checked: holidayVisible,
                onChanged: (_) =>
                    ref.read(holidayVisibleProvider.notifier).toggle(),
                prefix: ExcludeSemantics(
                  child: Icon(
                    LucideIcons.flag,
                    size: PSpacing.x4,
                    color: chartToneOfKey(context, 'red').solid,
                  ),
                ),
              ),
            ],
          ),
          // 화면을 옮기는 줄 — 오른쪽 꺾쇠. 사이 Separator 는 목록 제목이 가르므로 두지 않는다.
          PList(
            children: [
              PListButtonItem(
                title: l.calManageShareSettings,
                suffix: Icon(
                  LucideIcons.chevronRight,
                  color: c.fgNeutralSubtle,
                ),
                onTap: () {
                  PBottomSheet.of(context).close();
                  onManage();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 줄 앞 캘린더 색 점 — 지름 10.
class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    // 공휴일 줄 flag(16) 와 이름이 한 세로선에 서도록 점(10)을 16 칸 가운데에 둔다
    child: SizedBox(
      key: const ValueKey('calendar-filter-row-dot'),
      width: PSpacing.x4,
      child: Center(
        child: Container(
          width: PSpacing.x2_5,
          height: PSpacing.x2_5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    ),
  );
}
