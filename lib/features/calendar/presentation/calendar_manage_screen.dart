import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/format/chart_palette.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_ownership.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_manage_forms.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_surface_parts.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_transfer_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/forms/color_pick.dart';
import 'package:groo_damda_app/shared/forms/picker_row.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart_values.dart'
    show PChartColor;
import 'package:groo_damda_app/shared/ds/avatar/p_avatar.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/menu_sheet/p_menu_sheet.dart';
import 'package:groo_damda_app/shared/ds/pull_to_refresh/p_pull_to_refresh.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_band.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/ui/confirm_fail_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

/// 캘린더 관리 — 캘린더 하나 = 페이지(I-09b 22 · 3-B). `/settings/calendar-share/:calendarId`.
///
/// 흰 면 하나 — 소유자는 "캘린더"(이름 · 색상 줄) · "초대 코드" · "멤버" 목록 제목이 가르고, 공유받은 캘린더는 멤버만 보인다.
/// 이름 · 색은 줄마다 그 자리에서 저장한다(한 번의 [저장] 없음). 목록에서 이 캘린더를 못 찾으면(지움 · 내보내짐 · 틀린 주소) 돌아간다.
class CalendarManageScreen extends ConsumerStatefulWidget {
  const CalendarManageScreen({super.key, required this.calendarId});

  final int? calendarId;

  @override
  ConsumerState<CalendarManageScreen> createState() =>
      _CalendarManageScreenState();
}

class _CalendarManageScreenState extends ConsumerState<CalendarManageScreen> {
  bool _leaving = false;

  // 이름 · 색을 저장한 뒤 목록을 다시 받는 동안 옛 값이 보이지 않게 성공한 값을 먼저 보인다.
  // 다시 받은 목록의 값이 [base] 에서 바뀌면(다시 받음 끝) 더는 쓰지 않는다.
  String? _nameOverride;
  String? _nameBase;
  String? _colorOverride;
  String? _colorBase;

  /// 목록으로 돌아간다 — 한 번만. 이 화면이 맨 위일 때만(나가는 중이거나 가려졌으면 부르지 않는다: go_router 의
  /// pop 은 맨 위 라우트를 닫으므로 두 번 부르면 목록까지 닫힌다).
  void _leave() {
    if (_leaving || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _leaving = true;
    _back();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/settings/calendar-share');
    }
  }

  UserCalendar _effective(UserCalendar c) {
    final name = _nameOverride != null && c.calendarName == _nameBase
        ? _nameOverride!
        : c.calendarName;
    final color = _colorOverride != null && c.color == _colorBase
        ? _colorOverride
        : c.color;
    if (name == c.calendarName && color == c.color) return c;
    return UserCalendar(
      rowId: c.rowId,
      ownerRowId: c.ownerRowId,
      ownerName: c.ownerName,
      calendarName: name,
      color: color,
      sortOrder: c.sortOrder,
      isDefault: c.isDefault,
      isVisible: c.isVisible,
      inviteCode: c.inviteCode,
      isShared: c.isShared,
      isOwner: c.isOwner,
      myRole: c.myRole,
      memberCount: c.memberCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final listAsync = ref.watch(userCalendarListProvider);
    final calendars = listAsync.value;
    UserCalendar? cal;
    if (calendars != null) {
      for (final c in calendars) {
        if (c.rowId == widget.calendarId) cal = _effective(c);
      }
      // 못 찾음은 다시 받는 중이 아닐 때만 — 지운 직후 다시 받는 사이에 두 번 닫지 않게
      if (cal == null && !listAsync.isLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
      }
    }

    return Scaffold(
      backgroundColor: context.colors.bgLayerDefault,
      // 머리 = 상단 바(← + 캘린더 이름 한 줄 말줄임). 이름 전체는 "이름" 줄에 있다. 불러오는 동안은 제목 자리를 비운다
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
        child: PTopNavigation(
          title: cal?.calendarName ?? '',
          leading: PTopNavigationIconButton.back(
            label: l.actionBack,
            onPressed: _back,
          ),
        ),
      ),
      body: PScreenBandBody(
        child: PPullToRefresh(
          onRefresh: () async {
            ref.invalidate(userCalendarListProvider);
            if (cal != null) ref.invalidate(calendarMembersProvider(cal.rowId));
            await ref.read(userCalendarListProvider.future);
          },
          child: listAsync.hasError && calendars == null
              // 실패 한 벌만 남는다 — 남은 본문의 세로 가운데(메모 화면 실패와 같다, result-section.md "놓인 자리의 가운데")
              ? CustomScrollView(
                  key: const ValueKey('calendar-manage-failed-body'),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CalendarSurfaceFailure(
                          title: l.calCalendarLoadError,
                          retrying: listAsync.isLoading,
                          onRetry: () =>
                              ref.invalidate(userCalendarListProvider),
                        ),
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: EdgeInsets.only(
                    bottom: PSpacing.x6 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    if (cal != null)
                      _ManageBody(
                        calendar: cal,
                        onLeave: _leave,
                        onRenamed: (name) => setState(() {
                          _nameBase = calendars!
                              .firstWhere((c) => c.rowId == cal!.rowId)
                              .calendarName;
                          _nameOverride = name;
                        }),
                        onRecolored: (color) => setState(() {
                          _colorBase = calendars!
                              .firstWhere((c) => c.rowId == cal!.rowId)
                              .color;
                          _colorOverride = color;
                        }),
                      )
                    else if (calendars == null)
                      loadingRegionWithText(
                        const _ManageSkeleton(),
                        bleed: true,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 목록을 처음 불러오는 동안 — 목록 제목 셋 + 줄 모양.
class _ManageSkeleton extends StatelessWidget {
  const _ManageSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      CalendarSurfaceHeaderSkeleton(),
      CalendarSurfaceRowSkeleton(),
      CalendarSurfaceRowSkeleton(),
      CalendarSurfaceHeaderSkeleton(topInset: PSpacing.x6),
      CalendarSurfaceRowSkeleton(),
      CalendarSurfaceHeaderSkeleton(topInset: PSpacing.x6),
      CalendarSurfaceRowSkeleton(),
      CalendarSurfaceRowSkeleton(),
    ],
  );
}

class _ManageBody extends ConsumerStatefulWidget {
  const _ManageBody({
    required this.calendar,
    required this.onLeave,
    required this.onRenamed,
    required this.onRecolored,
  });
  final UserCalendar calendar;

  /// 목록으로 돌아간다(화면이 한 번만 부른다).
  final VoidCallback onLeave;
  final ValueChanged<String> onRenamed;
  final ValueChanged<String> onRecolored;

  @override
  ConsumerState<_ManageBody> createState() => _ManageBodyState();
}

class _ManageBodyState extends ConsumerState<_ManageBody> {
  bool _regenerating = false;
  bool _stopping = false;
  bool _colorBusy = false;

  UserCalendar get cal => widget.calendar;

  Future<void> _pickColor() async {
    if (_colorBusy) return;
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final stored = cal.color ?? chartHexOf(PChartColor.blue);
    final foreign = chartColorOfHex(stored) == null ? stored : null;
    final picked = await showColorPickSheet(
      context,
      title: l.calFieldColor,
      hex: stored,
      foreignHex: foreign,
    );
    if (picked == null || picked == stored || !mounted) return;
    _colorBusy = true;
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final repo = await container.read(userCalendarRepositoryProvider.future);
      // 색만 보낸다. 바로 반영하는 값이라 실패하면 줄 값은 옛 색 그대로 — 알림만, [다시 시도] 없음
      await repo.update(id: cal.rowId, color: picked, silent: true);
      container.invalidate(userCalendarListProvider);
      container.invalidate(monthEventsProvider);
      // 부모 setState 라 화면이 나간 뒤엔 던진다 — 비우기 뒤에, 살아 있을 때만
      if (mounted) widget.onRecolored(picked);
    } on ApiException {
      snack?.show(
        message: l.calColorChangeFailed,
        tone: PSnackbarTone.critical,
      );
    } finally {
      _colorBusy = false;
    }
  }

  /// 초대 코드 새로 만들기 · 끄기의 [다시 시도] — 처음 누를 때의 코드([seen], 없으면 빈 글) 그대로일 때만 [request] 를 보낸다.
  /// 그 뒤 코드를 새로 만들었거나 껐으면 보내지 않고 목록만 다시 받는다(나눠 준 새 코드를 무효로 만들거나 다시 켠 공유를 끄지
  /// 않게). 지금 상태를 못 읽으면 던진다 — 실패 띠가 다시 뜬다.
  static Future<void> _ifSameCode(
    ProviderContainer container,
    int id,
    String seen,
    Future<void> Function() request,
  ) async {
    final repo = await container.read(userCalendarRepositoryProvider.future);
    await repo.sharingSettled(id);
    final now = (await readBeforeRetry(
      repo.list,
    )).where((c) => c.rowId == id).firstOrNull;
    if (now != null && _codeOf(now) == seen) return request();
    container.invalidate(userCalendarListProvider);
  }

  /// 초대 코드 — 없음(null)과 빈 글은 같은 "공유 꺼짐" 이다.
  static String _codeOf(UserCalendar c) => (c.inviteCode ?? '').trim();

  Future<void> _regenerate() async {
    if (_regenerating) return;
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    final code = _codeOf(cal);
    Future<void> request() async {
      final repo = await container.read(userCalendarRepositoryProvider.future);
      await repo.whileSharing(id, () => repo.regenerateInviteCode(id));
      container.invalidate(userCalendarListProvider);
      snack?.show(
        message: l.calInviteCodeRegenerated,
        tone: PSnackbarTone.positive,
      );
    }

    setState(() => _regenerating = true);
    try {
      await request();
    } catch (e) {
      showConfirmFailSnackbar(
        snack,
        error: e,
        message: l.calRegenerateFailed,
        retryLabel: l.actionRetry,
        retry: () => _ifSameCode(container, id, code, request),
        // 응답을 못 받았다 — 새 코드가 생겼을 수 있다. 다시 받아 보이는 코드를 맞춘다
        unconfirmedMessage: unconfirmedWriteText(l, WriteKind.process),
        onUnconfirmed: () => container.invalidate(userCalendarListProvider),
      );
    } finally {
      if (mounted) setState(() => _regenerating = false);
    }
  }

  Future<void> _stopSharing() async {
    if (_stopping) return;
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    final code = _codeOf(cal);
    Future<void> request() async {
      final repo = await container.read(userCalendarRepositoryProvider.future);
      await repo.whileSharing(id, () => repo.stopSharing(id));
      container.invalidate(userCalendarListProvider);
      snack?.show(message: l.calSharingStopped, tone: PSnackbarTone.positive);
    }

    setState(() => _stopping = true);
    try {
      await request();
    } catch (e) {
      showConfirmFailSnackbar(
        snack,
        error: e,
        message: l.calStopSharingFailed,
        retryLabel: l.actionRetry,
        retry: () => _ifSameCode(container, id, code, request),
        // 응답을 못 받았다 — 코드가 지워졌을 수 있다. 다시 받아 보이는 상태를 맞춘다
        unconfirmedMessage: unconfirmedWriteText(l, WriteKind.process),
        onUnconfirmed: () => container.invalidate(userCalendarListProvider),
      );
    } finally {
      if (mounted) setState(() => _stopping = false);
    }
  }

  Future<void> _copyCode() async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: cal.inviteCode ?? ''));
    snack?.show(message: l.calInviteCodeCopied, tone: PSnackbarTone.positive);
  }

  Future<void> _changeRole(CalendarMember member, String permission) async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    Future<void> request() async {
      final repo = await container.read(userCalendarRepositoryProvider.future);
      await repo.changeMemberRole(id, member.rowId, permission);
      container.invalidate(calendarMembersProvider(id));
      container.invalidate(userCalendarListProvider);
    }

    try {
      await request();
    } catch (e) {
      showConfirmFailSnackbar(
        snack,
        error: e,
        message: l.calRoleChangeFailed,
        rows: [(RowKind.calendarMember, member.rowId), (RowKind.calendar, id)],
        retryLabel: l.actionRetry,
        retry: request,
        unconfirmedMessage: unconfirmedWriteText(l, WriteKind.save),
        onUnconfirmed: () => container
          ..invalidate(calendarMembersProvider(id))
          ..invalidate(userCalendarListProvider),
      );
    }
  }

  Future<void> _removeMember(CalendarMember member) async {
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    await askConfirmThenRequest(
      context,
      title: l.calRemoveMember,
      description: l.calRemoveMemberConfirm(member.userName),
      cancelLabel: l.actionCancel,
      actionLabel: l.calRemove,
      request: () async {
        final repo = await container.read(
          userCalendarRepositoryProvider.future,
        );
        await repo.removeMember(id, member.rowId);
        container.invalidate(calendarMembersProvider(id));
        container.invalidate(userCalendarListProvider);
      },
      failedMessage: l.calRemoveMemberFailed,
      rows: [(RowKind.calendarMember, member.rowId), (RowKind.calendar, id)],
      retryLabel: l.actionRetry,
      kind: WriteKind.process,
      onUnconfirmed: () => container
        ..invalidate(calendarMembersProvider(id))
        ..invalidate(userCalendarListProvider),
    );
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    final ok = await askConfirmThenRequest(
      context,
      title: l.calDeleteCalendar,
      description: l.calDeleteCalendarConfirm(cal.calendarName),
      cancelLabel: l.actionCancel,
      actionLabel: l.actionDelete,
      request: () => _deleteCalendarRequest(container, id),
      failedMessage: l.calDeleteCalendarFailed,
      rows: [(RowKind.calendar, id)],
      retryLabel: l.actionRetry,
      // 스낵바는 화면을 떠난 뒤에도 남는다 — 아직 이 화면이 맨 위일 때만 돌아간다
      onRetried: () {
        if (mounted) widget.onLeave();
      },
      kind: WriteKind.delete,
      // 응답을 못 받았다 — 지워졌을 수 있다. 목록 · 일정만 다시 받는다(화면을 떠나는 성공 뒷정리는 하지 않는다)
      onUnconfirmed: () => container
        ..invalidate(userCalendarListProvider)
        ..invalidate(monthEventsProvider),
    );
    if (ok && mounted) widget.onLeave();
  }

  /// 소유자 넘기고 나가기 — 넘겨받을 멤버 고르기 → 확인 → 요청. 성공하면 나는 빠지므로 목록으로 돌아간다.
  Future<void> _transfer() async {
    final l = AppLocalizations.of(context);
    final snack = PSnackbar.maybeOf(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    final calendarName = cal.calendarName;
    final myId = ref.read(authProvider).value?.rowId;
    final List<CalendarMember> members;
    try {
      members = await container.read(calendarMembersProvider(id).future);
    } catch (_) {
      snack?.show(message: l.calMemberLoadFailed, tone: PSnackbarTone.critical);
      return;
    }
    if (!mounted) return;
    final others = otherCalendarMembers(members, myUserRowId: myId);
    final picked = await showCalendarTransferSheet(context, others: others);
    if (picked == null || !mounted) return;
    final ok = await askConfirmThenRequest(
      context,
      title: l.calTransferConfirmTitle,
      description: l.calTransferConfirm(picked.userName, calendarName),
      cancelLabel: l.actionCancel,
      actionLabel: l.calTransferAction,
      request: () => _transferRequest(container, id, picked.rowId),
      failedMessage: l.calTransferFailed,
      rows: [(RowKind.calendar, id)],
      retryLabel: l.actionRetry,
      onRetried: () {
        if (mounted) widget.onLeave();
      },
      kind: WriteKind.process,
      // 응답을 못 받았다 — 넘어갔을 수 있다. 목록 · 멤버 · 일정을 다시 받아 보이는 상태를 맞춘다
      onUnconfirmed: () => _invalidateUnconfirmed(container, id),
    );
    if (ok && mounted) widget.onLeave();
  }

  /// 공유받은 캘린더에서 나가기 — 확인 → 요청. 성공하면 목록으로 돌아간다.
  Future<void> _leaveCalendar() async {
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context);
    final id = cal.rowId;
    final ok = await askConfirmThenRequest(
      context,
      title: l.calLeaveCalendar,
      description: l.calLeaveConfirm(cal.calendarName),
      cancelLabel: l.actionCancel,
      actionLabel: l.calLeaveAction,
      request: () => _leaveRequest(container, id),
      failedMessage: l.calLeaveFailed,
      rows: [(RowKind.calendar, id)],
      retryLabel: l.actionRetry,
      onRetried: () {
        if (mounted) widget.onLeave();
      },
      kind: WriteKind.process,
      onUnconfirmed: () => _invalidateUnconfirmed(container, id),
    );
    if (ok && mounted) widget.onLeave();
  }

  void _openMenu(CalendarMember member) {
    final l = AppLocalizations.of(context);
    PMenuSheet.show(
      context,
      title: member.userName,
      layout: PMenuSheetLayout.textOnly,
      groups: [
        // 줄이 둘이라 묶음 하나 — 지금 권한이 아닌 쪽 + 내보내기(맨 아래 critical)
        PMenuSheetGroup([
          if (member.permission != 'EDIT')
            PMenuSheetItem(
              label: l.calChangeToEditor,
              onSelect: () => _changeRole(member, 'EDIT'),
            ),
          if (member.permission != 'READ')
            PMenuSheetItem(
              label: l.calChangeToViewer,
              onSelect: () => _changeRole(member, 'READ'),
            ),
          PMenuSheetItem(
            label: l.calRemove,
            tone: PMenuSheetTone.critical,
            onSelect: () => _removeMember(member),
          ),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final membersAsync = ref.watch(calendarMembersProvider(cal.rowId));
    final myId = ref.watch(authProvider).value?.rowId;
    final isOwner = cal.isOwner;
    final stored = cal.color ?? chartHexOf(PChartColor.blue);
    // 맨 아래 동작 — 멤버 목록을 받았으면 그걸로, 아직이면 목록 응답의 memberCount(나 포함)로 센다
    final loaded = membersAsync.value;
    final exit = calendarExitAction(
      isOwner: isOwner,
      isDefault: cal.isDefault,
      otherMemberCount: loaded != null
          ? otherCalendarMembers(loaded, myUserRowId: myId).length
          : cal.memberCount - 1,
    );
    final (String? exitLabel, VoidCallback? onExit) = switch (exit) {
      CalendarExitAction.delete => (l.calDeleteCalendar, _delete),
      CalendarExitAction.transferAndLeave => (l.calTransferAndLeave, _transfer),
      CalendarExitAction.leave => (l.calLeaveCalendar, _leaveCalendar),
      CalendarExitAction.none => (null, null),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isOwner) ...[
          PListHeader(
            title: l.calFieldCalendar,
            variant: PListHeaderVariant.boldSolid,
          ),
          PList(
            children: [
              PickerRow(
                title: l.calFieldName,
                prefix: const ExcludeSemantics(child: Icon(LucideIcons.type)),
                value: cal.calendarName,
                onTap: () => showCalendarRenameSheet(
                  context,
                  calendar: cal,
                  onRenamed: widget.onRenamed,
                ),
              ),
              PickerRow(
                title: l.calFieldColor,
                prefix: const ExcludeSemantics(
                  child: Icon(LucideIcons.palette),
                ),
                value: colorPickName(context, stored),
                leading: PickerDot(
                  color: resolveChartColor(
                    context,
                    stored,
                    fallback: c.fgBrand,
                  ),
                ),
                onTap: _pickColor,
              ),
            ],
          ),
          PListHeader(
            title: l.calInviteCode,
            variant: PListHeaderVariant.boldSolid,
            topInset: PSpacing.x6,
          ),
          _InviteBlock(
            code: _codeOf(cal),
            regenerating: _regenerating,
            stopping: _stopping,
            onCopy: _copyCode,
            onRegenerate: _regenerate,
            onStop: _stopSharing,
          ),
        ],
        PListHeader(
          title: membersAsync.hasValue
              ? l.calMembersCount(membersAsync.value!.length)
              : l.calMembers,
          variant: PListHeaderVariant.boldSolid,
          topInset: isOwner ? PSpacing.x6 : null,
        ),
        membersAsync.when(
          skipError: true,
          loading: () => loadingRegion(
            const Column(children: [_MemberSkeleton(), _MemberSkeleton()]),
          ),
          error: (e, _) => CalendarSurfaceFailure(
            title: l.calMemberLoadFailed,
            retrying: membersAsync.isLoading,
            onRetry: () => ref.invalidate(calendarMembersProvider(cal.rowId)),
          ),
          data: (members) => PList(
            children: [
              for (final m in members)
                _memberRow(
                  context,
                  m,
                  isMe: m.userRowId != null && m.userRowId == myId,
                  canManage:
                      isOwner && m.permission != 'OWNER' && m.userRowId != myId,
                ),
            ],
          ),
        ),
        if (exitLabel != null && onExit != null) ...[
          // 되돌릴 수 없는 동작을 멤버 줄과 떼어 놓는 흰 여백
          const SizedBox(height: PSpacing.x2),
          PList(
            semanticLabel: exitLabel,
            children: [
              PListButtonItem(
                title: exitLabel,
                titleColor: c.fgCritical,
                onTap: onExit,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _memberRow(
    BuildContext context,
    CalendarMember m, {
    required bool isMe,
    required bool canManage,
  }) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final (label, tone, icon) = switch (m.permission) {
      'OWNER' => (l.calRoleOwner, PBadgeTone.neutral, LucideIcons.crown),
      'EDIT' => (l.calRoleEditor, PBadgeTone.positive, LucideIcons.pencil),
      _ => (l.calRoleViewer, PBadgeTone.informative, LucideIcons.eye),
    };
    final email = (m.userEmail ?? '').trim();
    final avatar = PAvatar(
      name: m.userName,
      size: PAvatarSize.s36,
      decorative: true,
    );
    final suffix = PBadge(
      label: label,
      variant: PBadgeVariant.outline,
      tone: tone,
      prefixIcon: icon,
    );
    final meSuffix = [
      if (isMe)
        Text(
          l.calMeSuffix,
          style: PTypography.t5.copyWith(color: c.fgNeutralSubtle),
        ),
    ];
    // 소유자에게만 누르는 줄 — 눌러서 권한 바꾸기 · 내보내기 Menu Sheet 를 연다(줄 끝 ⋮ 없음, 10-25)
    if (canManage) {
      return PListButtonItem(
        key: ValueKey('cal-member-${m.rowId}'),
        prefix: avatar,
        title: m.userName,
        titleSuffix: meSuffix,
        detail: email.isEmpty ? null : email,
        suffix: suffix,
        semanticHint: l.calMemberManage(m.userName),
        onTap: () => _openMenu(m),
      );
    }
    return PListItem(
      key: ValueKey('cal-member-${m.rowId}'),
      prefix: avatar,
      title: m.userName,
      titleSuffix: meSuffix,
      detail: email.isEmpty ? null : email,
      suffix: suffix,
    );
  }
}

/// 초대 코드 덩어리 — 코드(t8 700 · 고정폭 숫자) + [복사] [새로 만들기], 아래 안내. 좁으면 버튼 묶음이 다음 줄로 내려간다.
/// 초대 코드 — 공유를 켤 때만 있다(보안 점검 DAM-4: 새 캘린더 · 기본 캘린더는 꺼진 채 시작).
/// 없으면 "공유 꺼짐" + [만들기], 있으면 32자 코드 + [복사] · [새로 만들기] · [끄기]. 코드는 길어 손으로 옮기기보다 복사해 보낸다.
class _InviteBlock extends StatelessWidget {
  const _InviteBlock({
    required this.code,
    required this.regenerating,
    required this.stopping,
    required this.onCopy,
    required this.onRegenerate,
    required this.onStop,
  });

  final String code;
  final bool regenerating;
  final bool stopping;
  final VoidCallback onCopy;
  final VoidCallback onRegenerate;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PSpacing.globalGutter,
        PSpacing.x1,
        PSpacing.globalGutter,
        PSpacing.x3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PSpacing.x3,
            runSpacing: PSpacing.x3,
            children: [
              // 공유가 꺼진 캘린더(코드 없음)는 값 자리에 글, [복사] · [끄기] 는 숨긴다
              if (code.isEmpty)
                PText(
                  l.calInviteNone,
                  style: PTypography.t8.copyWith(
                    color: c.fgNeutralSubtle,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else
                Text(
                  code,
                  style: PTypography.t8.copyWith(
                    color: c.fgNeutral,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              // 버튼이 셋까지 늘어 좁은 폭 · 영어에서 한 줄을 넘칠 수 있다 — 줄을 바꿔 받는다
              Wrap(
                spacing: PSpacing.x2,
                runSpacing: PSpacing.x2,
                children: [
                  if (code.isNotEmpty)
                    PButton(
                      label: l.calCopy,
                      variant: PButtonVariant.neutralWeak,
                      size: PButtonSize.small,
                      onPressed: onCopy,
                    ),
                  PButton(
                    label: code.isEmpty ? l.calCreateCode : l.calRegenerate,
                    variant: PButtonVariant.neutralWeak,
                    size: PButtonSize.small,
                    loading: regenerating,
                    onPressed: regenerating ? null : onRegenerate,
                  ),
                  if (code.isNotEmpty)
                    PButton(
                      label: l.calStopSharing,
                      variant: PButtonVariant.neutralWeak,
                      size: PButtonSize.small,
                      loading: stopping,
                      onPressed: stopping ? null : onStop,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: PSpacing.x2),
          PText(
            code.isEmpty ? l.calInviteOffHint : l.calInviteHint,
            style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
          ),
        ],
      ),
    );
  }
}

class _MemberSkeleton extends StatelessWidget {
  const _MemberSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: PSpacing.globalGutter,
      vertical: PSpacing.x3,
    ),
    child: Row(
      children: [
        const PSkeleton(width: 36, height: 36, radius: PSkeletonRadius.full),
        const SizedBox(width: PSpacing.x3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: PSpacing.x0_5,
            children: [
              PSkeleton.text(PTypography.t5, width: 120),
              PSkeleton.text(PTypography.t3, width: 160),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 캘린더 삭제 요청 — 컨테이너로 한다([다시 시도] 도 이걸 부른다). 실패는 던진다.
Future<void> _deleteCalendarRequest(ProviderContainer container, int id) async {
  final repo = await container.read(userCalendarRepositoryProvider.future);
  await repo.delete(id);
  container.invalidate(userCalendarListProvider);
  // 서버가 이 캘린더의 일정을 기본 캘린더로 옮긴다(UserCalendarServiceImpl).
  // 월 일정을 다시 받지 않으면 지운 캘린더 소속인 채로(색·소속 모두 옛것) 남는다.
  container.invalidate(monthEventsProvider);
}

/// 소유자 넘기기 요청 — 성공하면 나는 이 캘린더에서 빠진다. 실패는 던진다.
Future<void> _transferRequest(
  ProviderContainer container,
  int id,
  int memberId,
) async {
  final repo = await container.read(userCalendarRepositoryProvider.future);
  await repo.transferOwnership(id, memberId);
  _invalidateAfterExit(container);
}

/// 공유받은 캘린더에서 나가기 요청. 실패는 던진다.
Future<void> _leaveRequest(ProviderContainer container, int id) async {
  final repo = await container.read(userCalendarRepositoryProvider.future);
  await repo.leave(id);
  _invalidateAfterExit(container);
}

/// 캘린더에서 빠진 뒤 — 목록(빠진 캘린더 · 기본 캘린더를 넘겼으면 새 기본) · 월 일정(그 캘린더 일정이 사라진다).
/// 멤버는 다시 받지 않는다 — 빠진 캘린더의 멤버를 물으면 거절되어 나가는 사이 실패 칸이 번쩍인다.
/// 응답을 못 받았을 때(넘어갔는지 모름)만 멤버까지 다시 받는다([_invalidateUnconfirmed]).
void _invalidateAfterExit(ProviderContainer container) => container
  ..invalidate(userCalendarListProvider)
  ..invalidate(monthEventsProvider);

void _invalidateUnconfirmed(ProviderContainer container, int id) {
  _invalidateAfterExit(container);
  container.invalidate(calendarMembersProvider(id));
}
