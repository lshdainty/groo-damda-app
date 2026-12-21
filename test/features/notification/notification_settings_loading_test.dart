// 알림 설정을 받는 동안 — 틀(줄 이름 · 설명 · 묶음 제목)은 글로 그리고 서버 값을 기다리는 자리만 값 조각으로 둔다(웹
// NotificationsManager 와 같다). skeleton.md "무엇으로 기다리나" 의 값 조각: 0 ~ 1초 보이지 않음 · 1초 "불러오는 중…" 한 번 ·
// 5초 보이는 글 없음.
// - 켬 · 끔은 막힌 꺼짐 스위치(대체값)가 아니라 스위치 크기(52 × 32 알약) 조각 — switch.md "켬 · 끔을 받는 동안"(groo-design #321)
// - 예산 알림 기준은 기본 85% 의 막힌 슬라이더가 아니라 트랙 + 손잡이 전체가 조각 하나(손잡이 높이 20 × 트랙 폭), 양 끝 표식은
//   글, 머리 값은 조각 — slider.md "값을 받는 동안"(groo-design #324)
// - 받은 뒤 같은 자리에 값이 선다 — 슬라이더 블록 · 아래 설명 · 다음 묶음의 y 가 그대로(밀림 0)
import 'dart:async';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/notification/data/user_preferences_repository.dart';
import 'package:groo_damda_app/features/notification/presentation/notification_settings_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/slider/p_slider.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/switch/p_switch.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/plain_text.dart';

class _NoAuth extends AuthNotifier {
  @override
  Future<User?> build() async => null;
}

UserPreferences _prefs() => const UserPreferences(
  pushEnabled: true,
  notifyPayment: true,
  notifyBudget: true,
  notifyAutoRecord: false,
  notifyDutchPay: true,
  notifyCalendar: true,
  notifyWeeklyReport: false,
  notifyMonthlyReport: true,
  budgetAlertThreshold: 70,
  quietHoursEnabled: false,
  quietHoursStart: '22:00',
  quietHoursEnd: '07:00',
  notificationSound: NotificationSound.defaultSound,
  vibrationEnabled: true,
  emailEnabled: false,
  emailFrequency: EmailFrequency.weekly,
  timezone: 'Asia/Seoul',
  defaultCurrency: 'KRW',
);

/// 값을 [gate] 가 풀릴 때 돌려준다.
class _Repo extends UserPreferencesRepository {
  _Repo() : super(Dio());
  final gate = Completer<void>();

  @override
  Future<UserPreferences> get() async {
    await gate.future;
    return _prefs();
  }
}

Future<_Repo> _pump(WidgetTester tester, {String locale = 'ko'}) async {
  tester.view.physicalSize = const Size(390, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final repo = _Repo();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        userPreferencesRepositoryProvider.overrideWith((ref) async => repo),
        authProvider.overrideWith(_NoAuth.new),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        // 상태 글을 라이브 영역으로 읽는 플랫폼 — 시험이 읽힌 글을 본다
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: false),
          child: PSnackbarHost(
            closeLabel: '닫기',
            child: PLoadingAnnouncer(child: child!),
          ),
        ),
        home: const NotificationSettingsScreen(),
      ),
    ),
  );
  await tester.pump();
  return repo;
}

List<String> _liveLabels(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.flagsCollection.isLiveRegion && d.label.isNotEmpty) out.add(d.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

/// 누르거나 포커스를 받는 노드 · 스위치 · 슬라이더 노드 — 받는 동안의 본문에는 없어야 한다.
List<String> _controls(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    final f = d.flagsCollection;
    if (f.isSlider ||
        f.isToggled != ui.Tristate.none ||
        f.isFocused != ui.Tristate.none ||
        d.hasAction(SemanticsAction.tap)) {
      out.add(d.label);
    }
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

bool _visible(WidgetTester tester, Finder f) => tester
    .widget<Visibility>(find.ancestor(of: f, matching: find.byType(Visibility)))
    .visible;

/// 받기 전후로 같아야 하는 자리 — 슬라이더 블록 위 · 높이, 아래 설명 y, 다음 묶음 제목 y, 머리 줄 라벨 y.
Map<String, double> _geometry(WidgetTester tester, AppLocalizations l) {
  final skeleton = find.byKey(const ValueKey('slider-skeleton-control'));
  final control = skeleton.evaluate().isNotEmpty
      ? tester.getRect(skeleton)
      : tester.getRect(
          find.descendant(
            of: find.byType(PSlider),
            matching: find.byWidgetPredicate(
              (w) => w is SizedBox && w.height == 44,
            ),
          ),
        );
  final markers = tester.getRect(find.byKey(const ValueKey('slider-markers')));
  return {
    'label.y': tester.getTopLeft(findText(l.notiThresholdLabel)).dy,
    'control.y': control.top,
    'control.h': control.height,
    'markers.y': markers.top,
    'block.bottom': markers.bottom,
    'desc.y': tester.getTopLeft(find.text(keepAll(l.notiThresholdDesc))).dy,
    'quiet.y': tester.getTopLeft(findText(l.notiQuietTitle)).dy,
    'email.y': tester.getTopLeft(findText(l.notiEmailTitle)).dy,
  };
}

void main() {
  final l = lookupAppLocalizations(const Locale('ko'));

  testWidgets('받는 동안 — 스위치 0 · 스위치 조각 11, 슬라이더 0 · 슬라이더 조각 하나, 누름 · 포커스 0', (
    tester,
  ) async {
    final h = tester.ensureSemantics();
    final repo = await _pump(tester);
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.byType(PSwitch), findsNothing);
    final switches = find.byKey(const ValueKey('switch-skeleton'));
    // 푸시 · 알림 종류 7 · 방해 금지 · 진동 · 이메일
    expect(switches, findsNWidgets(11));
    for (final e in switches.evaluate()) {
      expect(e.size, const Size(52, 32));
      final s = e.widget as PSkeleton;
      expect(s.radius, PSkeletonRadius.full);
    }

    expect(find.byType(PSlider), findsNothing);
    final slider = find.byKey(const ValueKey('slider-skeleton'));
    expect(slider, findsOneWidget);
    // 손잡이 높이 20 × 트랙 폭(390 − 좌우 24), 알약
    expect(tester.getSize(slider), const Size(342, 20));
    expect(tester.widget<PSkeleton>(slider).radius, PSkeletonRadius.full);
    // 양 끝 표식 · 라벨 · 설명은 글 그대로
    expect(findText('50%'), findsOneWidget);
    expect(findText('100%'), findsOneWidget);
    expect(findText(l.notiThresholdLabel), findsOneWidget);
    expect(find.text(keepAll(l.notiThresholdDesc)), findsOneWidget);
    // 기본값(85%)을 어디에도 말하지 않는다
    expect(findText('85%'), findsNothing);
    expect(find.byKey(const ValueKey('slider-value-skeleton')), findsOneWidget);
    // 이메일이 켜졌을 때만 있는 받기 주기 줄은 받는 동안 그리지 않는다
    expect(findText(l.notiEmailFreq), findsNothing);

    // 받는 동안 본문에 누를 것 · 포커스 받을 것 · 스위치 · 슬라이더가 없다(상단 바의 뒤로 가기만)
    expect(_controls(tester), [l.actionBack]);

    repo.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('switch-skeleton')), findsNothing);
    expect(find.byKey(const ValueKey('slider-skeleton')), findsNothing);
    expect(find.byType(PSlider), findsOneWidget);
    expect(findText('70%'), findsOneWidget);
    h.dispose();
  });

  testWidgets('값 조각 시간표 — 0.5초 보이지 않음 · 1.2초 보이고 "불러오는 중…" 한 번 · 5초 보이는 글 없음', (
    tester,
  ) async {
    final h = tester.ensureSemantics();
    final repo = await _pump(tester);
    final slider = find.byKey(const ValueKey('slider-skeleton'));
    final sw = find.byKey(const ValueKey('switch-skeleton')).first;

    await tester.pump(const Duration(milliseconds: 500));
    expect(_visible(tester, slider), isFalse);
    expect(_visible(tester, sw), isFalse);
    expect(_liveLabels(tester), isEmpty);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(_visible(tester, slider), isTrue);
    expect(_visible(tester, sw), isTrue);
    expect(_liveLabels(tester), ['불러오는 중…']);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(_liveLabels(tester), ['평소보다 오래 걸리고 있어요.']);
    expect(find.text('평소보다 오래 걸리고 있어요.'), findsNothing);

    repo.gate.complete();
    await tester.pumpAndSettle();
    h.dispose();
  });

  for (final locale in ['ko', 'en']) {
    testWidgets('$locale — 받은 뒤 밀림 0: 슬라이더 블록 · 아래 설명 · 다음 묶음이 같은 자리', (
      tester,
    ) async {
      final ll = lookupAppLocalizations(Locale(locale));
      final repo = await _pump(tester, locale: locale);
      await tester.pump(const Duration(milliseconds: 1200));
      final before = _geometry(tester, ll);

      repo.gate.complete();
      await tester.pumpAndSettle();
      final after = _geometry(tester, ll);

      expect(after, before);
      expect(before['control.h'], 44);
    });
  }

  testWidgets('글자 크기 200% 에서도 받기 전후 자리가 같다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = await _pump(tester);
    await tester.pump(const Duration(milliseconds: 1200));
    final before = _geometry(tester, l);

    repo.gate.complete();
    await tester.pumpAndSettle();
    expect(_geometry(tester, l), before);
  });
}
