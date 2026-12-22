import 'dart:math' as math;

import 'package:flutter/rendering.dart'
    show
        BoxHitTestEntry,
        BoxHitTestResult,
        BoxParentData,
        RenderProxyBox,
        RenderShiftedBox;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/chart_palette.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event_form_rules.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/bottom_sheet_parts.dart'
    show PHeaderActionBleed;
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart'
    show kTextButtonPaddingX;
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/forms/picker_row.dart';

/// 고르기 시트에 줄로 오르는 캘린더 · 라벨 — 이름과 앞 색 점.
class CalendarChoiceSource {
  const CalendarChoiceSource({
    required this.rowId,
    required this.name,
    required this.dot,
    this.colorHex,
  });

  factory CalendarChoiceSource.of(
    BuildContext context,
    int rowId,
    String name,
    String? hex,
  ) => CalendarChoiceSource(
    rowId: rowId,
    name: name,
    colorHex: hex,
    dot: chartToneOf(context, hex).solid,
  );

  final int rowId;
  final String name;
  final String? colorHex;
  final Color dot;
}

enum CalendarFormStep { location, description }

const double _rowIcon = 22;

/// 줄의 값 자리 — 값은 줄 수와 상관없이 줄 끝 오른쪽 맞춤이다(모든 줄의 글자 끝이 한 세로선, 꺾쇠 줄은 꺾쇠 앞이 끝선). 좁은 줄에서
/// 제목 아래로 내려오면 왼쪽(list.md) — 글 값은 ds List 가 end → start 로 돌려준다. 폭 제한(제목의 가장 긴 낱말 폭을 남김)도 ds List 가 한다
/// (글 값 · [PListValue] 가 값이다) — 예전에 여기서 제목 글 폭을 재어 값의 최대 폭을 정하던 우회는 걷었다.
///
/// 점은 글 첫 글자 바로 앞에 붙는다(글 흐름 안 [WidgetSpan], 사이 6) — 오른쪽 맞춤에서 첫 줄과 같이 움직이고, 둘째 줄부터는 글만
/// 오른쪽 끝에 맞는다. 점은 px 고정이라 글자 배율을 따르지 않는다.
class CalendarRowValue {
  const CalendarRowValue({required this.text, this.dot, this.maxLines});

  final String text;

  /// 값 앞 색 점(8, px 고정 — 원은 글자 배율을 따르지 않는다).
  final Color? dot;
  final int? maxLines;

  /// 줄 값 — ds 가 값으로 읽는 [Text] 하나다.
  Widget build(BuildContext context) {
    // Flutter 는 WidgetSpan 자식의 자리에 글자 배율을 곱한다 — 점(8)과 사이(6)를 배율로 나눠 줘 늘 px 그대로 서게 한다
    final scale =
        MediaQuery.textScalerOf(context).scale(PTypography.t5.fontSize!) /
        PTypography.t5.fontSize!;
    return Text.rich(
      TextSpan(
        children: [
          if (dot != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(right: PSpacing.x1_5 / scale),
                child: PickerDot(color: dot!, size: 8 / scale),
              ),
            ),
          // 낱말 단위로 줄을 바꾼다(Typography v114 — keepAll)
          TextSpan(text: keepAll(text)),
        ],
      ),
      textAlign: TextAlign.end,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
      semanticsLabel: text,
    );
  }
}

/// 일정 폼 시트의 본문 — 제목 입력칸 + List 줄 칸 아홉(I-09 22 ~ 28). 상태는 부모가 든다.
class CalendarEventFormRows extends StatelessWidget {
  const CalendarEventFormRows({
    super.key,
    required this.titleController,
    required this.titleFocus,
    required this.titleError,
    required this.onTitleChanged,
    required this.saveError,
    required this.calendars,
    required this.calendarsLoading,
    required this.selectedCalendar,
    required this.onPickCalendar,
    this.calendarLocked = false,
    required this.onRetryCalendars,
    required this.labels,
    required this.selectedLabel,
    required this.onPickLabel,
    required this.allDay,
    required this.onAllDay,
    required this.start,
    required this.end,
    required this.today,
    required this.rangeError,
    required this.onPickStartDay,
    required this.onPickStartTime,
    required this.onPickEndDay,
    required this.onPickEndTime,
    required this.recurrence,
    required this.onPickRecurrence,
    required this.reminders,
    required this.onPickReminders,
    required this.location,
    required this.description,
    required this.onStep,
  });

  final TextEditingController titleController;
  final FocusNode titleFocus;
  final String? titleError;
  final ValueChanged<String> onTitleChanged;
  final String? saveError;
  final List<CalendarChoiceSource> calendars;
  final bool calendarsLoading;
  final int? selectedCalendar;
  final VoidCallback onPickCalendar;

  /// 공유 캘린더 일정이라 캘린더를 못 바꾼다 — 칸에 까닭 한 줄을 단다([calendarLockedTo]).
  final bool calendarLocked;
  final VoidCallback onRetryCalendars;
  final List<CalendarChoiceSource> labels;
  final int? selectedLabel;
  final VoidCallback onPickLabel;
  final bool allDay;
  final ValueChanged<bool> onAllDay;
  final DateTime start;
  final DateTime end;
  final DateTime today;
  final bool rangeError;
  final VoidCallback onPickStartDay;
  final VoidCallback onPickStartTime;
  final VoidCallback onPickEndDay;
  final VoidCallback onPickEndTime;
  final CalendarRecurrence recurrence;
  final VoidCallback onPickRecurrence;
  final List<int> reminders;
  final VoidCallback onPickReminders;
  final String location;
  final String description;
  final ValueChanged<CalendarFormStep> onStep;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;

    CalendarChoiceSource? find(List<CalendarChoiceSource> from, int? id) {
      for (final s in from) {
        if (s.rowId == id) return s;
      }
      return null;
    }

    final cal = find(calendars, selectedCalendar);
    final label = find(labels, selectedLabel);
    final none = l.calFormNone;

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;

        /// 값이 있는 줄 — 값은 줄 끝에서 줄바꿈하고 제목은 한 줄이다.
        Widget row({
          required String title,
          required IconData icon,
          required String? value,
          required VoidCallback? onTap,
          Color? dot,
          bool chevron = false,
          int? maxLines,
          String? detail,
        }) => PListButtonItem(
          title: title,
          detail: detail,
          prefix: Icon(icon, size: _rowIcon),
          onTap: onTap,
          suffix: value == null && !chevron
              ? null
              : PListSuffix(
                  children: [
                    if (value != null)
                      CalendarRowValue(
                        text: value,
                        dot: dot,
                        maxLines: maxLines,
                      ).build(context),
                    if (chevron)
                      const ExcludeSemantics(
                        child: Icon(LucideIcons.chevronRight),
                      ),
                  ],
                ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (saveError != null)
              CalendarSaveErrorCallout(message: saveError!),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PSpacing.globalGutter,
                PSpacing.x3,
                PSpacing.globalGutter,
                PSpacing.x2,
              ),
              child: PField(
                required: true,
                invalid: titleError != null,
                errorMessage: titleError,
                child: PInput(
                  controller: titleController,
                  focusNode: titleFocus,
                  semanticLabel: l.calFieldTitle,
                  placeholder: l.calTitlePlaceholder,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(kCalendarTitleMax),
                  ],
                  onChanged: onTitleChanged,
                ),
              ),
            ),
            PList(
              semanticLabel: l.calFormRows,
              children: [
                // 고를 캘린더가 0 개 — 불러오는 중이면 값 없이, 실패면 "불러오지 못했어요" + 누르면 다시 받는다
                calendars.isNotEmpty
                    ? row(
                        title: l.calFieldCalendar,
                        icon: LucideIcons.calendar,
                        value: cal?.name,
                        dot: cal?.dot,
                        onTap: onPickCalendar,
                        detail: calendarLocked
                            ? l.calFormCalendarSharedLocked
                            : null,
                      )
                    : row(
                        title: l.calFieldCalendar,
                        icon: LucideIcons.calendar,
                        value: calendarsLoading
                            ? null
                            : l.calFormCalendarLoadFailed,
                        onTap: calendarsLoading ? null : onRetryCalendars,
                      ),
                row(
                  title: l.calFieldLabel,
                  icon: LucideIcons.tag,
                  value: label?.name ?? l.calNoLabel,
                  dot: label?.dot,
                  onTap: onPickLabel,
                ),
                PListSwitchItem(
                  title: l.calAllDay,
                  prefix: const Icon(LucideIcons.sun, size: _rowIcon),
                  checked: allDay,
                  onChanged: onAllDay,
                ),
                _DateRow(
                  title: l.calStartDate,
                  dayName: l.calFormStartDay,
                  timeName: l.calFormStartTime,
                  value: start,
                  today: today,
                  allDay: allDay,
                  rowWidth: width,
                  onDay: onPickStartDay,
                  onTime: onPickStartTime,
                ),
                _DateRow(
                  title: l.calEndDate,
                  dayName: l.calFormEndDay,
                  timeName: l.calFormEndTime,
                  value: end,
                  today: today,
                  allDay: allDay,
                  rowWidth: width,
                  onDay: onPickEndDay,
                  onTime: onPickEndTime,
                ),
              ],
            ),
            if (rangeError)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  PSpacing.globalGutter,
                  0,
                  PSpacing.globalGutter,
                  PSpacing.x2,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: PText(
                    l.calFormEndBeforeStart,
                    style: PTypography.t3.copyWith(color: c.fgCritical),
                  ),
                ),
              ),
            PList(
              semanticLabel: l.calFormRowsMore,
              children: [
                row(
                  title: l.calRepeat,
                  icon: LucideIcons.repeat,
                  value: recurrenceLabel(l, recurrence),
                  onTap: onPickRecurrence,
                ),
                row(
                  title: l.calFieldReminder,
                  icon: LucideIcons.bell,
                  value: reminderValueText(l, reminders),
                  onTap: onPickReminders,
                ),
                row(
                  title: l.calLocation,
                  icon: LucideIcons.mapPin,
                  value: location.isEmpty ? none : location,
                  chevron: true,
                  onTap: () => onStep(CalendarFormStep.location),
                ),
                row(
                  title: l.calFieldDescription,
                  icon: LucideIcons.text,
                  // 설명은 값 미리보기라 두 줄까지(list.md:158)
                  value: description.isEmpty ? none : description,
                  maxLines: 2,
                  chevron: true,
                  onTap: () => onStep(CalendarFormStep.description),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 시작 · 종료 줄 — 날짜 조각 + 시각 조각 둘(time-picker.md:71). 조각마다 누르는 자리 44 이상 · 이름을 따로 두고, 종일이면 시각 조각이
/// 없다. 두 조각이 한 줄에 안 들어가면 시각 조각이 다음 줄로 간다(글은 자르지 않는다).
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.title,
    required this.dayName,
    required this.timeName,
    required this.value,
    required this.today,
    required this.allDay,
    required this.rowWidth,
    required this.onDay,
    required this.onTime,
  });

  final String title;
  final String dayName;
  final String timeName;
  final DateTime value;
  final DateTime today;
  final bool allDay;
  final double rowWidth;
  final VoidCallback onDay;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    final dayText = formatDateValue(value, today);
    final timeText = formatTimeValue(
      PTimeValue.fromDateTime(value),
      labels: PTimePickerLabels.of(context),
    );
    return PListItem(
      title: title,
      prefix: const Icon(LucideIcons.clock, size: _rowIcon),
      // 조각 묶음도 값이다(웹: 글 값이면 후손 버튼이 있어도 값으로 본다) — 좁은 줄에서 제목 아래로 내려가고 폭 제한은 ds 가 한다
      suffix: FormPieceGroup(
        children: [
          FormPiece(label: '$dayName, $dayText', text: dayText, onTap: onDay),
          if (!allDay)
            FormPiece(
              label: '$timeName, $timeText',
              text: timeText,
              onTap: onTime,
            ),
        ],
      ),
    );
  }
}

/// 줄의 값 자리에 서는 조각 묶음 — 조각이 한 줄에 안 들어가면 다음 줄로 간다(글은 자르지 않는다). 일정 폼의 시작 · 종료 줄과 거래 폼의
/// 날짜 줄이 같은 부품을 쓴다(I-21 21-2 · 웹 `PieceGroup`). 조각 묶음도 값이다 — 좁은 줄에서 제목 아래로 내려가고 폭 제한은 ds 가 한다.
///
/// 조각끼리는 붙어 있다(묶음 간격 0) — 조각마다 좌우 안쪽 여백 4 라 글 사이는 8 이고 누르는 자리가 맞닿는다(웹 `px-x1`). 값 글자 끝이
/// 다른 줄과 같은 선에 서도록 묶음이 조각의 안쪽 여백만큼 줄 끝 쪽으로 블리드하고(웹 `-mr-x1`), 좁은 줄에서 제목 아래로 내려가면
/// 줄 앞쪽으로 블리드한다(웹 `-ml-x1`). 두 줄로 내려가면 줄 사이는 조각 번짐의 두 배 max(0, 44 − 값 줄 높이) — 위아래 조각의 누르는
/// 자리가 겹치지 않고 맞닿는다(글자 100% 에서 22, 200% 에서 0).
class FormPieceGroup extends PListValue {
  // PListValue 를 이어받아야 줄이 이 묶음을 "값" 으로 읽는다(StatelessWidget 으로 감싸면 조작 요소로 읽혀 200% 에서 넘친다)
  // 조각은 각자 누르는 노드다 — 줄 이름("시작")과 합치지 않는다(낭독기가 날짜 · 시각을 따로 누른다)
  FormPieceGroup({super.key, required List<Widget> children})
    : super(mergeSemantics: false, child: _FormPieceWrap(children));
}

/// 조각의 위아래 번짐 — 누르는 자리 44 에서 값 줄 높이를 뺀 절반, 줄 높이가 44 이상이면 0(웹 Piece 의 바깥 여백과 같은 식).
double formPieceBleed(BuildContext context) =>
    math.max(0.0, (PTouch.min - formPieceLineHeight(context)) / 2);

/// 조각 글(값 글자 t5)의 한 줄 높이 — 글자 크기 설정을 따른다.
double formPieceLineHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(PTypography.t5.fontSize!) *
    (PTypography.t5.height ?? 1);

class _FormPieceWrap extends StatelessWidget {
  const _FormPieceWrap(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // 줄 끝 값은 끝 맞춤(textAlign end), 좁은 줄에서 제목 아래로 내려간 값은 앞 맞춤(start)으로 입혀 온다 — 블리드 쪽도 따라간다
    final below = DefaultTextStyle.of(context).textAlign == TextAlign.start;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final bleedLeft = below != rtl;
    return _SideBleed(
      left: bleedLeft ? PSpacing.x1 : 0,
      right: bleedLeft ? 0 : PSpacing.x1,
      child: Wrap(
        // 제목 아래로 내려가면 다음 줄로 간 시각 조각도 앞에 맞춘다(time-picker.md "고르는 칸이 List 줄인 폼" — 왼쪽에 맞추고)
        alignment: below ? WrapAlignment.start : WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: formPieceBleed(context) * 2,
        children: children,
      ),
    );
  }
}

/// 날짜 · 시각 줄의 조각 — 누르는 자리는 44 이지만 줄 높이는 글 줄 하나(100% 에서 22)다(웹 Piece). 위아래 번짐은 줄 밖으로 나가
/// 있고 [_BleedHit] 이 그 자리의 누름도 받는다(줄의 위아래 여백 12 안이라 다른 줄과 겹치지 않는다). 좌우 안쪽 여백 4.
///
/// 누르면 누르는 자리 전체(번짐 포함)에 바탕 `bg-neutral-weak-pressed` · 모서리 r2 가 깔린다(웹 Piece 의 누름 바탕). 키보드로 초점이
/// 오면 같은 상자 안쪽에 초점 링을 그린다(웹 `outline-offset -2` — 조각끼리 맞닿아 바깥 링은 이웃을 덮는다). Space · Enter 로 누른다.
class FormPiece extends StatefulWidget {
  const FormPiece({
    super.key,
    required this.label,
    required this.text,
    required this.onTap,
  });

  final String label;
  final String text;
  final VoidCallback onTap;

  @override
  State<FormPiece> createState() => _FormPieceState();
}

class _FormPieceState extends State<FormPiece> {
  bool _pressed = false;
  bool _focused = false;
  bool _ringVisible = false;

  @override
  void initState() {
    super.initState();
    // Tab 으로 초점이 온 뒤 손가락으로 바꾸면(또는 반대) 링도 입력 방식을 따라간다
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    final next = _focused && mode == FocusHighlightMode.traditional;
    if (mounted && next != _ringVisible) setState(() => _ringVisible = next);
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lineHeight = formPieceLineHeight(context);
    final bleed = formPieceBleed(context);
    // 누르는 자리 전체(번짐 포함)를 덮는 바탕 · 초점 링 — 자리를 차지하지 않는다
    final surface = Positioned(
      left: 0,
      right: 0,
      top: -bleed,
      bottom: -bleed,
      child: IgnorePointer(
        child: PFocusRing(
          visible: _ringVisible,
          style: const PFocusRingStyle(radius: PRounded.r2, inset: true),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(
              end: _pressed
                  ? c.bgNeutralWeakPressed
                  : c.bgNeutralWeakPressed.withValues(alpha: 0),
            ),
            duration: PDuration.colorTransition,
            curve: PEasing.easing,
            builder: (context, color, _) => DecoratedBox(
              key: const ValueKey('form-piece-surface'),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(PRounded.r2),
              ),
            ),
          ),
        ),
      ),
    );
    final content = Padding(
      key: const ValueKey('form-piece-box'),
      padding: const EdgeInsets.symmetric(horizontal: PSpacing.x1),
      child: SizedBox(
        height: lineHeight,
        child: Align(
          widthFactor: 1,
          alignment: Alignment.center,
          child: Text(widget.text),
        ),
      ),
    );
    return PListAction(
      child: Semantics(
        button: true,
        label: widget.label,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: _BleedHit(
          bleed: bleed,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.space): widget.onTap,
              const SingleActivator(LogicalKeyboardKey.enter): widget.onTap,
              const SingleActivator(LogicalKeyboardKey.numpadEnter):
                  widget.onTap,
            },
            child: Focus(
              onFocusChange: (focused) {
                _focused = focused;
                final next = focused && keyboardHighlight();
                if (next != _ringVisible) setState(() => _ringVisible = next);
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapDown: (_) => _setPressed(true),
                  onTapUp: (_) => _setPressed(false),
                  onTapCancel: () => _setPressed(false),
                  onTap: widget.onTap,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [surface, content],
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

/// 자식의 위아래로 [bleed] 만큼 누르는 자리를 넓힌다 — 크기(줄 높이)는 그대로다(Material 의 tap target 패딩과 같은 길).
class _BleedHit extends SingleChildRenderObjectWidget {
  const _BleedHit({required this.bleed, required super.child});

  final double bleed;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBleedHit(bleed);

  @override
  void updateRenderObject(BuildContext context, _RenderBleedHit renderObject) =>
      renderObject.bleed = bleed;
}

class _RenderBleedHit extends RenderProxyBox {
  _RenderBleedHit(this.bleed);

  double bleed;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    final inflated = Rect.fromLTRB(0, -bleed, size.width, size.height + bleed);
    if (!inflated.contains(position)) return false;
    // 줄 밖(위아래 bleed)을 누르면 자식 안쪽 가장자리를 누른 것으로 넘긴다
    final clamped = Offset(
      position.dx,
      position.dy.clamp(0.0, size.height - 0.01),
    );
    return c.hitTest(result, position: clamped);
  }
}

/// 자식을 왼쪽 [left] · 오른쪽 [right] 만큼 제 자리 밖으로 내어 놓는다 — 웹의 음수 바깥 여백(`-mr-x1` · `-ml-x1`)처럼 자식이 그만큼
/// 넓은 폭을 받고, 제 크기는 그만큼 좁다. 밖으로 나간 자리도 누른 것을 받는다.
class _SideBleed extends SingleChildRenderObjectWidget {
  const _SideBleed({
    required this.left,
    required this.right,
    required super.child,
  });

  final double left;
  final double right;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSideBleed(left, right);

  @override
  void updateRenderObject(BuildContext context, _RenderSideBleed renderObject) {
    renderObject
      ..left = left
      ..right = right;
  }
}

class _RenderSideBleed extends RenderShiftedBox {
  _RenderSideBleed(this._left, this._right) : super(null);

  double _left;
  double _right;
  set left(double v) {
    if (v == _left) return;
    _left = v;
    markNeedsLayout();
  }

  set right(double v) {
    if (v == _right) return;
    _right = v;
    markNeedsLayout();
  }

  double get _extra => _left + _right;

  BoxConstraints _inner(BoxConstraints c) => BoxConstraints(
    minWidth: c.minWidth + _extra,
    maxWidth: c.maxWidth + _extra,
    minHeight: c.minHeight,
    maxHeight: c.maxHeight,
  );

  Size _outer(BoxConstraints c, Size inner) =>
      c.constrain(Size(math.max(0.0, inner.width - _extra), inner.height));

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(0.0, (child?.getMinIntrinsicWidth(height) ?? 0) - _extra);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(0.0, (child?.getMaxIntrinsicWidth(height) ?? 0) - _extra);

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(width + _extra) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(width + _extra) ?? 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    return _outer(constraints, c.getDryLayout(_inner(constraints)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(_inner(constraints), parentUsesSize: true);
    size = _outer(constraints, c.size);
    (c.parentData! as BoxParentData).offset = Offset(-_left, 0);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // 제 크기 밖(블리드 자리)도 자식에게 묻는다
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// 한 단계 머리의 오른쪽 "완료" — 닫기 원 자리의 글 버튼(t4 14 · 700 · `fg-neutral` · 보이는 36). 끝 블리드 14 — 글자 끝이 화면
/// 여백 24 에 선다([PHeaderActionBleed], 웹은 단추에 `-mr-x3_5`). 폭은 글 그대로다 — 시트 머리가 그 폭을 제목 옆에 비우고, 큰 글자에서
/// 제목 줄의 절반을 넘거나 제목의 가장 긴 낱말이 옆에 들지 않으면 제목 아래 줄 오른쪽 끝으로 내린다.
class CalendarStepDone extends StatelessWidget implements PHeaderActionBleed {
  const CalendarStepDone({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  /// 끝 블리드 14 — 글 버튼의 안쪽 여백만큼 바깥으로 내어 글자 끝이 화면 여백 24 에 선다(Card 머리 글 동작과 같다).
  @override
  double get headerActionBleed => kTextButtonPaddingX;

  @override
  Widget build(BuildContext context) {
    return PButton(
      label: label,
      variant: PButtonVariant.ghost,
      ghostColor: PButtonGhostColor.neutral,
      size: PButtonSize.small,
      onPressed: onPressed,
    );
  }
}

/// 폼 맨 위 저장 실패 알림 — 서버가 낸 글이 아니라 우리 글.
class CalendarSaveErrorCallout extends StatelessWidget {
  const CalendarSaveErrorCallout({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      PSpacing.globalGutter,
      PSpacing.x3,
      PSpacing.globalGutter,
      0,
    ),
    child: PCallout(
      tone: PCalloutTone.critical,
      description: message,
      alert: true,
    ),
  );
}
