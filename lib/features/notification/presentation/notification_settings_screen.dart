import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/forms/time_sheet.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/notification/data/user_preferences_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/list_row.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/slider/p_slider.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/forms/pick_list.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_content.dart';

/// 알림 "설정" 화면(I-15 48 ~ 54) — 흰 면 하나: 푸시 알림 스위치 줄 → "알림 종류" + 스위치 줄 일곱 → "예산 알림 기준" +
/// Slider → "방해 금지 시간" → "소리 · 진동" → "이메일 알림". 묶음 제목은 목록 제목(boldSolid), 줄은 ds List.
/// 각 컨트롤은 누르는 순간 적용(낙관적 PATCH)하고, 저장하지 못하면 되돌리고 critical 스낵바 고정 글을 띄운다
/// (요청은 silent 표식을 싣는다 · [다시 시도] 는 두지 않는다 — 스위치는 다시 누르는 것이 재시도다).
///
/// 헤더는 고정, content 만 스크롤. 알림 "목록"(/notifications)과 별개.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final prefsAsync = ref.watch(userPreferencesProvider);
    final email = ref.watch(authProvider).value?.userEmail ?? '';

    return Scaffold(
      backgroundColor: context.colors.bgLayerDefault,
      // 머리 = ds 상단 바(← + 제목) — 높이 56, 스크롤해도 선이 없다(I-16 14)
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
        child: PTopNavigation(
          title: l.notiSettings,
          leading: PTopNavigationIconButton.back(
            label: l.actionBack,
            onPressed: () => context.pop(),
          ),
        ),
      ),
      body: PScreenContent(
        child: prefsAsync.when(
          // 받아 둔 값이 있으면 다시 받기 실패에도 내용을 그린다 — 실패 화면은 값이 없을 때만(검수 M2, result-section.md:53)
          skipError: true,
          // 받는 동안 — 틀(줄 이름 · 설명 · 묶음 제목)은 처음부터 글로 그리고 값 자리만 값 조각으로 기다린다(웹 NotificationsManager 와
          // 같다 — skeleton.md "무엇으로 기다리나" 의 값 조각: 5초 글 없음 · 상태 글 한 번). 10초에 못 받으면 요청 제한이 실패로 올려
          // 아래 error 가 화면 실패 + [다시 시도] 를 그린다 — 값 자리를 "—" 로 채우지 않는다(content-placeholder.md)
          loading: () => _PrefsSkeleton(email: email),
          // 실패는 상단 바 아래 남은 높이의 세로 가운데(result-section.md "놓인 자리의 가운데" · 프리셋 관리와 같다)
          error: (e, _) => CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: PResultSection(
                    kind: PResultKind.failure,
                    title: l.notiSettingsLoadError,
                    description: l.notiSettingsLoadFailedDesc,
                    primaryAction: PResultAction(
                      label: l.actionRetry,
                      loading: prefsAsync.loadRetrying,
                      onPressed: () => ref.invalidate(userPreferencesProvider),
                    ),
                  ),
                ),
              ),
            ],
          ),
          data: (prefs) => _Content(prefs: prefs, email: email),
        ),
      ),
    );
  }
}

/// 시각 값 글 — 오른쪽 값("오후 10:00" · "기본" · "매주"), 막히면 비활성 색.
Widget _valueText(BuildContext context, String text, {bool enabled = true}) {
  final c = context.colors;
  return Text(
    text,
    style: PTypography.t5.copyWith(
      color: enabled ? c.fgNeutralMuted : c.fgDisabled,
    ),
  );
}

/// "HH:mm" → 화면 글 "오후 10:00"(`a h:mm`).
String _clockLabel(String hhmm) {
  final v = _parseHm(hhmm);
  return timeOfDay12(DateTime(2000, 1, 1, v.hour, v.minute));
}

PTimeValue _parseHm(String hhmm) {
  final parts = hhmm.split(':');
  final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
  final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  return PTimeValue(h.clamp(0, 23), m.clamp(0, 59));
}

String _fmtHm(PTimeValue v) =>
    '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';

class _Content extends ConsumerWidget {
  const _Content({required this.prefs, required this.email});
  final UserPreferences prefs;
  final String email;

  /// 부분 저장(낙관적) — 못 저장하면 알림 설정 저장 실패 글을 띄운다(critical · 고정 글 · [다시 시도] 없음).
  /// 응답을 못 받았으면 되돌리지 않고 서버 값을 다시 받은 뒤 "바뀌었는지 확인하지 못했어요."(판단 ②).
  /// 띠는 앱 뿌리 호스트에 있어 화면을 닫아도 남으므로 호스트 · 글을 await 앞에서 잡는다.
  Future<void> _patch(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> fields,
    UserPreferences Function(UserPreferences prev) optimistic,
  ) async {
    final snack = PSnackbar.maybeOf(context);
    final l = AppLocalizations.of(context);
    final outcome = await ref
        .read(userPreferencesProvider.notifier)
        .patch(fields, optimistic: optimistic, silent: true);
    _notifyOutcome(snack, l, outcome);
  }

  /// 바로 바뀌는 값의 결과 알림 — 실패는 저장 실패 글(두 문장), 응답 없음은 "바뀌었는지 확인하지 못했어요."(한 문장) · 둘 다 다시 시도 버튼 없음.
  static void _notifyOutcome(
    PSnackbarApi? snack,
    AppLocalizations l,
    WriteOutcome outcome,
  ) {
    final message = switch (outcome) {
      WriteOutcome.done => null,
      WriteOutcome.failed => l.notiPrefsSaveFailed,
      WriteOutcome.unconfirmed => l.unconfirmedToggle,
    };
    if (message != null) {
      snack?.show(message: message, tone: PSnackbarTone.critical);
    }
  }

  /// 예산 알림 기준만 저장 뒤 한 곳을 더 비운다.
  ///
  /// 이 화면이 저장하는 값 중 **밖에서도 읽히는 건 이것 하나**다. 홈·예산의 게이지
  /// 경고선은 `userPreferences` 가 아니라 [budgetAlertThresholdProvider] 에서 온다 —
  /// 같은 `/users/me/preferences` 를 따로 GET 하는 별개 조회다. 여기서 안 비우면
  /// 방금 내가 민 눈금이 게이지에는 60초 신선도 규칙이 돌 때까지 안 선다.
  /// **무효화는 내가 한 것, 시계는 남이 한 것** — 내 손으로 바꾼 값을 남의 시계로
  /// 기다리게 두지 않는다.
  ///
  /// **저장이 끝난 뒤**에 비운다. 먼저 비우면 새 GET 이 PATCH 를 앞질러 옛 값을
  /// 물어 와, 게이지가 오히려 옛 눈금에 굳는다.
  ///
  /// 컨테이너를 미리 잡아 두는 이유 — 슬라이더를 놓자마자 뒤로 가면 PATCH 가
  /// 끝나기 전에 이 위젯이 사라진다. `WidgetRef` 는 unmount 뒤에 쓰면 던지지만
  /// 컨테이너는 `ProviderScope` 의 것이라 화면보다 오래 산다.
  Future<void> _patchThreshold(
    ProviderContainer container,
    PSnackbarApi? snack,
    AppLocalizations l,
    int v,
  ) async {
    final outcome = await container
        .read(userPreferencesProvider.notifier)
        .patch(
          {'budgetAlertThreshold': v},
          optimistic: (p) => p.copyWith(budgetAlertThreshold: v),
          silent: true,
        );
    // 응답을 못 받았어도 들어갔을 수 있다 — 게이지 쪽도 다시 받는다
    if (outcome != WriteOutcome.failed) {
      container.invalidate(budgetAlertThresholdProvider);
    }
    _notifyOutcome(snack, l, outcome);
  }

  /// 스위치 줄 — 앞 아이콘 22 · 제목 · 설명 · 오른쪽 Switch 32. [enabled] 가 거짓이면 막힌 줄(켜진 모양 그대로 회색).
  Widget _switchRow(
    BuildContext context,
    WidgetRef ref, {
    required IconData icon,
    required String title,
    required String desc,
    required bool value,
    required String field,
    required UserPreferences Function(UserPreferences p, bool v) apply,
    bool enabled = true,
  }) {
    return PListSwitchItem(
      prefix: Icon(icon),
      title: title,
      detail: desc,
      checked: value,
      onChanged: enabled
          ? (v) => _patch(context, ref, {field: v}, (p) => apply(p, v))
          : null,
    );
  }

  /// 고르기 시트 — 누르면 바로 넣고 닫힌다, 바닥 버튼 없음. 닫으면 null.
  Future<String?> _pick(
    BuildContext context, {
    required String title,
    required String selected,
    required List<(String, String)> options,
  }) {
    return PBottomSheet.show<String>(
      context,
      builder: (ctx) {
        final l = AppLocalizations.of(ctx);
        return PBottomSheetContent(
          title: title,
          closeLabel: l.actionClose,
          flushBody: true,
          body: PickList<String>(
            label: title,
            selected: selected,
            items: [
              for (final o in options) PickItem(value: o.$1, title: o.$2),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final pushOn = prefs.pushEnabled;
    // [_patchThreshold] 가 화면이 사라진 뒤에도 비울 수 있게 지금 잡아 둔다.
    final container = ProviderScope.containerOf(context, listen: false);
    final snack = PSnackbar.maybeOf(context);
    final quietOn = pushOn && prefs.quietHoursEnabled;

    String soundLabel(String v) => switch (v) {
      NotificationSound.chime => l.notiSoundChime,
      NotificationSound.none => l.notiSoundNone,
      _ => l.notiSoundDefault,
    };
    String freqLabel(String v) => switch (v) {
      EmailFrequency.daily => l.notiEmailDaily,
      EmailFrequency.monthly => l.notiEmailMonthly,
      _ => l.notiEmailWeekly,
    };

    Future<void> pickTime(String title, String current, String field) async {
      final picked = await showTimeSheet(
        context,
        title: title,
        value: _parseHm(current),
      );
      if (picked == null || !context.mounted) return;
      final hm = _fmtHm(picked);
      await _patch(
        context,
        ref,
        {field: hm},
        (p) => field == 'quietHoursStart'
            ? p.copyWith(quietHoursStart: hm)
            : p.copyWith(quietHoursEnd: hm),
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // 1) 푸시 알림 (맨 위 · 묶음 제목 없음)
        PList(
          semanticLabel: l.notiPush,
          children: [
            _switchRow(
              context,
              ref,
              icon: LucideIcons.bell,
              title: l.notiPush,
              desc: pushOn ? l.notiPushOn : l.notiPushOff,
              value: pushOn,
              field: 'pushEnabled',
              apply: (p, v) => p.copyWith(pushEnabled: v),
            ),
          ],
        ),

        // 2) 알림 종류 — 푸시를 끄면 막는다
        PListHeader(
          title: l.notiKindTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _switchRow(
              context,
              ref,
              icon: LucideIcons.creditCard,
              title: l.notiPayment,
              desc: l.notiPaymentDesc,
              value: prefs.notifyPayment,
              field: 'notifyPayment',
              apply: (p, v) => p.copyWith(notifyPayment: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.target,
              title: l.notiTypeBudgetAlert,
              // DB(budget_alert_threshold) 기반 — 아래 기준 값과 같다.
              desc: l.notiBudgetDesc(prefs.budgetAlertThreshold),
              value: prefs.notifyBudget,
              field: 'notifyBudget',
              apply: (p, v) => p.copyWith(notifyBudget: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.zap,
              title: l.notiAutoRecord,
              desc: l.notiAutoRecordDesc,
              value: prefs.notifyAutoRecord,
              field: 'notifyAutoRecord',
              apply: (p, v) => p.copyWith(notifyAutoRecord: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.users,
              title: l.notiDutchPay,
              desc: l.notiDutchPayDesc,
              value: prefs.notifyDutchPay,
              field: 'notifyDutchPay',
              apply: (p, v) => p.copyWith(notifyDutchPay: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.calendarClock,
              title: l.notiTypeEventReminder,
              desc: l.notiCalendarDesc,
              value: prefs.notifyCalendar,
              field: 'notifyCalendar',
              apply: (p, v) => p.copyWith(notifyCalendar: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.barChart3,
              title: l.notiWeeklyReport,
              desc: l.notiWeeklyReportDesc,
              value: prefs.notifyWeeklyReport,
              field: 'notifyWeeklyReport',
              apply: (p, v) => p.copyWith(notifyWeeklyReport: v),
              enabled: pushOn,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.fileBarChart,
              title: l.notiMonthlyReport,
              desc: l.notiMonthlyReportDesc,
              value: prefs.notifyMonthlyReport,
              field: 'notifyMonthlyReport',
              apply: (p, v) => p.copyWith(notifyMonthlyReport: v),
              enabled: pushOn,
            ),
          ],
        ),

        // 3) 예산 알림 기준 — 예산 · 홈 경고에도 쓰여 푸시를 꺼도 남긴다(Q1 C)
        PListHeader(
          title: l.notiThresholdTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        _ThresholdBlock(
          value: prefs.budgetAlertThreshold,
          onSave: (v) => _patchThreshold(container, snack, l, v),
        ),

        // 4) 방해 금지 시간
        PListHeader(
          title: l.notiQuietTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _switchRow(
              context,
              ref,
              icon: LucideIcons.moon,
              title: l.notiQuietToggle,
              desc: l.notiQuietToggleDesc,
              value: prefs.quietHoursEnabled,
              field: 'quietHoursEnabled',
              apply: (p, v) => p.copyWith(quietHoursEnabled: v),
              enabled: pushOn,
            ),
            // 시작 · 종료 — 들인 줄(앞 아이콘 자리만큼), 방해 금지가 꺼져 있으면 막힘(값은 그대로 보인다)
            PListButtonItem(
              prefix: const SizedBox(width: kPListIconSize),
              title: l.notiQuietStart,
              suffix: _valueText(
                context,
                _clockLabel(prefs.quietHoursStart),
                enabled: quietOn,
              ),
              onTap: quietOn
                  ? () => pickTime(
                      l.notiQuietStart,
                      prefs.quietHoursStart,
                      'quietHoursStart',
                    )
                  : null,
            ),
            PListButtonItem(
              prefix: const SizedBox(width: kPListIconSize),
              title: l.notiQuietEnd,
              suffix: _valueText(
                context,
                _clockLabel(prefs.quietHoursEnd),
                enabled: quietOn,
              ),
              onTap: quietOn
                  ? () => pickTime(
                      l.notiQuietEnd,
                      prefs.quietHoursEnd,
                      'quietHoursEnd',
                    )
                  : null,
            ),
          ],
        ),

        // 5) 소리 · 진동
        PListHeader(
          title: l.notiSoundTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            PListButtonItem(
              prefix: const Icon(LucideIcons.volume2),
              title: l.notiSound,
              detail: l.notiSoundDesc,
              suffix: _valueText(
                context,
                soundLabel(prefs.notificationSound),
                enabled: pushOn,
              ),
              onTap: pushOn
                  ? () async {
                      final v = await _pick(
                        context,
                        title: l.notiSound,
                        selected: prefs.notificationSound,
                        options: [
                          (NotificationSound.chime, l.notiSoundChime),
                          (NotificationSound.defaultSound, l.notiSoundDefault),
                          (NotificationSound.none, l.notiSoundNone),
                        ],
                      );
                      if (v == null || !context.mounted) return;
                      await _patch(context, ref, {
                        'notificationSound': v,
                      }, (p) => p.copyWith(notificationSound: v));
                    }
                  : null,
            ),
            _switchRow(
              context,
              ref,
              icon: LucideIcons.vibrate,
              title: l.notiVibration,
              desc: l.notiVibrationDesc,
              value: prefs.vibrationEnabled,
              field: 'vibrationEnabled',
              apply: (p, v) => p.copyWith(vibrationEnabled: v),
              enabled: pushOn,
            ),
          ],
        ),

        // 6) 이메일 알림 — 푸시와 따로라 푸시를 꺼도 그대로
        PListHeader(
          title: l.notiEmailTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _switchRow(
              context,
              ref,
              icon: LucideIcons.mail,
              title: l.notiEmailToggle,
              // 긴 이메일은 줄바꿈(말줄임 없음)
              desc: email.isNotEmpty ? email : l.notiEmailNone,
              value: prefs.emailEnabled,
              field: 'emailEnabled',
              apply: (p, v) => p.copyWith(emailEnabled: v),
            ),
            if (prefs.emailEnabled)
              PListButtonItem(
                prefix: const SizedBox(width: kPListIconSize),
                title: l.notiEmailFreq,
                suffix: _valueText(context, freqLabel(prefs.emailFrequency)),
                onTap: () async {
                  final v = await _pick(
                    context,
                    title: l.notiEmailFreq,
                    selected: prefs.emailFrequency,
                    options: [
                      (EmailFrequency.daily, l.notiEmailDaily),
                      (EmailFrequency.weekly, l.notiEmailWeekly),
                      (EmailFrequency.monthly, l.notiEmailMonthly),
                    ],
                  );
                  if (v == null || !context.mounted) return;
                  await _patch(context, ref, {
                    'emailFrequency': v,
                  }, (p) => p.copyWith(emailFrequency: v));
                },
              ),
          ],
        ),

        // 흰 면 끝 여백 24
        const SizedBox(height: 24),
      ],
    );
  }
}

// ── 예산 알림 기준 ────────────────────────────────────────────────────────────

/// 예산 알림 기준 — 머리 줄 "경고로 표시할 사용률" + 오른쪽 값 "80%", ds Slider(눈금 없이 양 끝 "50%" · "100%"), 설명.
/// 값 50 ~ 100 · 5 단위 · 손을 뗄 때 한 번 저장 · 요청 중에도 막지 않는다. 끄는 동안 값은 이 상태가 쥔다.
class _ThresholdBlock extends StatefulWidget {
  const _ThresholdBlock({required this.value, required this.onSave});
  final int value;
  final Future<void> Function(int v) onSave;

  @override
  State<_ThresholdBlock> createState() => _ThresholdBlockState();
}

class _ThresholdBlockState extends State<_ThresholdBlock> {
  // 끄는 동안의 값 — 손을 떼면 저장하고 서버 값(prefs)이 돌아오면 그쪽을 따른다
  int? _drag;

  @override
  void didUpdateWidget(covariant _ThresholdBlock old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _drag = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final shown = (_drag ?? widget.value).clamp(50, 100);
    return Padding(
      // 좌우 24 · 위 4 · 아래 16
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  keepAll(l.notiThresholdLabel),
                  semanticsLabel: l.notiThresholdLabel,
                  style: PTypography.t4.copyWith(
                    color: c.fgNeutral,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // 머리 값 — 보조 기술에는 숨긴다(값은 손잡이가 읽는다)
              PSliderValue('$shown%'),
            ],
          ),
          // 머리 줄 아래 ~ 손잡이 위 21 (웹과 같다) — 말풍선 자리를 뺀 만큼 8 을 둔다
          const SizedBox(height: 8),
          PSlider(
            value: shown.toDouble(),
            min: 50,
            max: 100,
            step: 5,
            label: l.notiThresholdLabel,
            bubbleSpace: false,
            formatValue: (v) => '${v.round()}%',
            onChanged: (v) => setState(() => _drag = v.round()),
            onChangeEnd: (v) => widget.onSave(v.round()),
          ),
          const SizedBox(height: 8),
          Text(
            keepAll(l.notiThresholdDesc),
            semanticsLabel: l.notiThresholdDesc,
            style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
          ),
        ],
      ),
    );
  }
}

// ── skeleton ──────────────────────────────────────────────────────────────────

/// 불러오는 동안 — [_Content] 와 같은 틀(묶음 제목 · 줄 제목 · 아이콘 · 값과 상관없는 설명)을 글로 그리고, 서버 값을 기다리는 자리만
/// 값 조각([loadingInline])으로 둔다. 받은 뒤 같은 자리에 값이 서 아래가 밀리지 않는다.
/// - 켬 · 끔 — 막힌 꺼짐 스위치(대체값)가 아니라 스위치 크기(52 × 32 알약)의 조각, 줄은 누를 수 없는 보기 줄(switch.md
///   "켬 · 끔을 받는 동안", groo-design #321)
/// - 예산 알림 기준 — 기본 85% 의 막힌 슬라이더가 아니라 트랙 + 손잡이 전체가 조각 하나([PSliderSkeleton]), 양 끝 표식은 글,
///   머리 값은 조각(slider.md "값을 받는 동안", groo-design #324)
/// - 값에 따라 바뀌는 설명 — 푸시 켬 · 끔은 그 글 줄 높이의 조각, 예산 알림 설명은 글 그대로 두고 기준 % 숫자 자리만 조각
///   (설명이 두 줄로 접히는 자리 · 언어에서도 받은 뒤와 같은 줄 수가 되게). 시각 · 소리 값은 그 글 줄 높이의 조각
/// - 이메일 받기 주기 줄은 이메일 알림이 켜졌을 때만 있는 줄이라 받는 동안 그리지 않는다(웹과 같다)
class _PrefsSkeleton extends StatelessWidget {
  const _PrefsSkeleton({required this.email});

  /// 이메일 줄 설명 — 알림 설정이 아니라 로그인 정보라 받는 동안에도 글 그대로다.
  final String email;

  static Widget get _switchSlot => loadingInline(
    const PSkeleton(
      key: ValueKey('switch-skeleton'),
      width: 52,
      height: 32,
      radius: PSkeletonRadius.full,
    ),
  );

  /// 예산 알림 설명 — 글은 그대로, 기준 % 숫자 자리만 조각. 받은 뒤의 설명과 같은 자리에서 접히도록 숫자 앞뒤 글을 받은 뒤와 같은
  /// 줄바꿈 규칙(keepAll)으로 둔다. 숫자 없이 읽히는 반쪽 글을 들려주지 않게 보조 기술에는 숨긴다(값 조각).
  static Widget _budgetDetail(AppLocalizations l) {
    const mark = 987654321;
    final parts = l.notiBudgetDesc(mark).split('$mark');
    return ExcludeSemantics(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: keepAll(parts.first), semanticsLabel: parts.first),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: loadingInline(
                PSkeleton.text(
                  PTypography.t3,
                  // 기준 % 두 자리 숫자 폭
                  width: 16,
                  scaled: false,
                  key: const ValueKey('budget-threshold-skeleton'),
                ),
              ),
            ),
            if (parts.length > 1)
              TextSpan(text: keepAll(parts.last), semanticsLabel: parts.last),
          ],
        ),
      ),
    );
  }

  Widget _row(
    IconData icon,
    String title, {
    String? detail,
    Widget? detailChild,
  }) => PListItem(
    prefix: Icon(icon),
    title: title,
    detail: detail,
    detailChild: detailChild,
    suffix: _switchSlot,
  );

  /// 시작 · 종료 — 들인 줄, 값 자리만 조각. 폭은 두 자리 시각(오전 · 오후) 글의 폭 — 큰 글자에서 값이 본문 아래로 내려가는
  /// 좁은 줄 배치도 받은 뒤와 같게.
  Widget _valueRow(String title) => PListItem(
    prefix: const SizedBox(width: kPListIconSize),
    title: title,
    // 값 노드(PListValue) — 큰 글자에서 받은 뒤의 값 글처럼 본문 아래로 내려간다
    suffix: PListValue(
      child: _CandidateWidth([_clockLabel('10:00'), _clockLabel('22:00')]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    return ListView(
      padding: EdgeInsets.zero,
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        PList(
          semanticLabel: l.notiPush,
          children: [
            _row(
              LucideIcons.bell,
              l.notiPush,
              detailChild: _CandidateLines([l.notiPushOn, l.notiPushOff]),
            ),
          ],
        ),
        PListHeader(
          title: l.notiKindTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _row(
              LucideIcons.creditCard,
              l.notiPayment,
              detail: l.notiPaymentDesc,
            ),
            _row(
              LucideIcons.target,
              l.notiTypeBudgetAlert,
              detailChild: _budgetDetail(l),
            ),
            _row(
              LucideIcons.zap,
              l.notiAutoRecord,
              detail: l.notiAutoRecordDesc,
            ),
            _row(LucideIcons.users, l.notiDutchPay, detail: l.notiDutchPayDesc),
            _row(
              LucideIcons.calendarClock,
              l.notiTypeEventReminder,
              detail: l.notiCalendarDesc,
            ),
            _row(
              LucideIcons.barChart3,
              l.notiWeeklyReport,
              detail: l.notiWeeklyReportDesc,
            ),
            _row(
              LucideIcons.fileBarChart,
              l.notiMonthlyReport,
              detail: l.notiMonthlyReportDesc,
            ),
          ],
        ),
        PListHeader(
          title: l.notiThresholdTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        // [_ThresholdBlock] 과 같은 자리 — 머리 줄 · 8 · 슬라이더 · 8 · 설명
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      keepAll(l.notiThresholdLabel),
                      semanticsLabel: l.notiThresholdLabel,
                      style: PTypography.t4.copyWith(
                        color: c.fgNeutral,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  // 머리 값 PSliderValue(t5) 자리
                  loadingInline(
                    PSkeleton.text(
                      PTypography.t5,
                      width: 40,
                      key: const ValueKey('slider-value-skeleton'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const PSliderSkeleton(
                markers: ['50%', '100%'],
                bubbleSpace: false,
              ),
              const SizedBox(height: 8),
              Text(
                keepAll(l.notiThresholdDesc),
                semanticsLabel: l.notiThresholdDesc,
                style: PTypography.t3.copyWith(color: c.fgNeutralSubtle),
              ),
            ],
          ),
        ),
        PListHeader(
          title: l.notiQuietTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _row(
              LucideIcons.moon,
              l.notiQuietToggle,
              detail: l.notiQuietToggleDesc,
            ),
            _valueRow(l.notiQuietStart),
            _valueRow(l.notiQuietEnd),
          ],
        ),
        PListHeader(
          title: l.notiSoundTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            // 소리는 고르는 줄(스위치가 아니다) — 값 글 자리만 조각
            PListItem(
              prefix: const Icon(LucideIcons.volume2),
              title: l.notiSound,
              detail: l.notiSoundDesc,
              suffix: PListValue(
                child: _CandidateWidth([
                  l.notiSoundChime,
                  l.notiSoundDefault,
                  l.notiSoundNone,
                ]),
              ),
            ),
            _row(
              LucideIcons.vibrate,
              l.notiVibration,
              detail: l.notiVibrationDesc,
            ),
          ],
        ),
        PListHeader(
          title: l.notiEmailTitle,
          variant: PListHeaderVariant.boldSolid,
          topInset: 16,
        ),
        PList(
          children: [
            _row(
              LucideIcons.mail,
              l.notiEmailToggle,
              detail: email.isNotEmpty ? email : l.notiEmailNone,
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// 값에 따라 바뀌는 설명 자리 — 올 수 있는 글(후보) 가운데 이 폭에서 가장 많은 줄 수만큼 설명 글(t3) 줄 높이의 조각을 둔다. 한 줄
/// 조각만 두면 받은 글이 두 줄로 접히는 언어 · 글자 크기에서 받은 뒤 아래가 한 줄 밀린다. 마지막 줄은 짧게(skeleton.md).
class _CandidateLines extends StatelessWidget {
  const _CandidateLines(this.candidates);

  final List<String> candidates;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(PTypography.t3);
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        var lines = 1;
        for (final t in candidates) {
          final tp = TextPainter(
            text: TextSpan(text: keepAll(t), style: style),
            textDirection: dir,
            textScaler: scaler,
          )..layout(maxWidth: constraints.maxWidth);
          lines = math.max(lines, tp.computeLineMetrics().length);
          tp.dispose();
        }
        return loadingInline(
          Column(
            key: const ValueKey('candidate-lines-skeleton'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < lines; i++)
                PSkeleton.text(
                  PTypography.t3,
                  width: i == lines - 1
                      ? math.min(160, constraints.maxWidth)
                      : constraints.maxWidth,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 고르는 값 글(t5) 자리 — 올 수 있는 값 글(후보) 가운데 가장 넓은 글의 폭. 값 폭이 줄 본문(설명)의 접힘을 바꾸므로 받은 뒤와
/// 같은 폭을 남긴다(언어마다 값 글 길이가 다르다).
class _CandidateWidth extends StatelessWidget {
  const _CandidateWidth(this.candidates);

  final List<String> candidates;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(PTypography.t5);
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    var width = 0.0;
    for (final t in candidates) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: style),
        textDirection: dir,
        textScaler: scaler,
      )..layout();
      width = math.max(width, tp.width);
      tp.dispose();
    }
    return loadingInline(
      PSkeleton.text(PTypography.t5, width: width.ceilToDouble()),
    );
  }
}
