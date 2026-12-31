// 전체 화면의 바닥 고정 버튼과 스낵바 — 띠는 버튼을 덮지 않고 그 위 8 에 선다(위에 선이 있는 바닥은 선 위 8).
//
// 더치페이 띠가 뜬 채 [금액 가리기] 로 들어가면 띠가 [저장] 을 덮어, 6초 동안 [저장] 이 눌리지 않고 띠의 [다시 시도] 가 눌렸다
// (QA 12-31 fix30f). 화면마다 PSnackbarAvoidOverlap 으로 감싸게 둔 탓이라 바닥 자리는 PPageFooter 하나로 둔다.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/core/update/app_update.dart';
import 'package:groo_damda_app/features/auth/presentation/splash_screen.dart';
import 'package:groo_damda_app/features/auth/presentation/withdrawn_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/features/settings/presentation/hide_amounts_screen.dart';
import 'package:groo_damda_app/features/stats/presentation/fixed_bulk_page.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/features/subscription/presentation/broker_connect_screen.dart';
import 'package:groo_damda_app/features/subscription/presentation/subscription_screen.dart';
import 'package:groo_damda_app/features/update/presentation/update_gate_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../support/offline_shot.dart';

class _AuthFailed extends AuthNotifier {
  @override
  Future<User?> build() async =>
      throw ApiException(code: 'X', message: '', statusCode: 500);
}

class _ExportRepo extends ExportRepository {
  _ExportRepo() : super(Dio());
  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async =>
      const [ExportTypeCount(type: 'expense', count: 3)];
}

/// 화면 — 이름 · 짓기 · 바닥 버튼 이름 · 띠와 버튼 사이(선 있는 바닥은 선 위 8 + 선 아래 12).
final _pages = <({String name, Widget page, String button, double gap})>[
  (name: '금액 가리기', page: const HideAmountsScreen(), button: '저장', gap: 20),
  (
    name: '고정으로 정리하기',
    page: const FixedBulkPage(
      range: (startDate: '2026-12-01', endDate: '2026-12-31'),
    ),
    button: '0건 적용',
    gap: 8,
  ),
  (
    name: '증권사 연결',
    page: const BrokerConnectScreen(broker: 'NAMU'),
    button: '연결하기',
    gap: 20,
  ),
  (name: '구독', page: const SubscriptionScreen(), button: 'Pro 시작하기', gap: 20),
  (name: '내보내기', page: const ExportScreen(), button: '내보내기', gap: 8),
  (name: '업데이트', page: const UpdateGateScreen(), button: '설치', gap: 8),
  (name: '해지 완료', page: const WithdrawnScreen(), button: '로그인 화면으로', gap: 8),
  (name: '첫 화면 확인 실패', page: const SplashScreen(), button: '다시 시도', gap: 8),
];

final _band = find.byKey(const ValueKey('snackbar-band'));

Future<BuildContext> _pump(WidgetTester t, {double scale = 1}) async {
  for (final name in ['connectivity', 'connectivity_status']) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel('dev.fluttercommunity.plus/$name'),
      (call) async => call.method == 'check' ? ['wifi'] : null,
    );
  }
  SharedPreferences.setMockInitialValues({PrefsKeys.hideCards: <String>[]});
  t.view.physicalSize = const Size(402 * 2, 874 * 2);
  t.view.devicePixelRatio = 2;
  t.view.viewPadding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
  t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
  addTearDown(t.view.reset);
  late BuildContext home;
  await t.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        authProvider.overrideWith(_AuthFailed.new),
        hideCardProvider.overrideWith((ref, card) => false),
        rangeExpensesProvider.overrideWith(
          (ref, k) async => const [
            Expense(
              rowId: 1,
              expenseType: 'EXPENSE',
              amount: 700000,
              merchant: '월세',
              expenseDate: '2026-12-01T00:00:00',
            ),
          ],
        ),
        brokerConnectionsProvider.overrideWith(
          (ref) async => const [
            BrokerConnection(
              broker: 'NAMU',
              displayName: '나무증권',
              issueUrl: 'https://example.test/issue',
              keyLabel: 'App Key',
              secretLabel: 'App Secret',
              connected: false,
              verified: false,
              primary: false,
            ),
          ],
        ),
        mySubscriptionProvider.overrideWith((ref) async => null),
        subscriptionPlansProvider.overrideWith(
          (ref) async => const [
            SubscriptionPlanInfo(
              planCode: 'M',
              planName: 'Pro 월간',
              durationMonths: 1,
              price: 9900,
            ),
          ],
        ),
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(
            features: [],
            connectedBrokers: [],
            selfSignupEnabled: true,
          ),
        ),
        exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        updateStatusProvider.overrideWith(
          (ref) async => const UpdateStatus(
            currentBuild: 100,
            latest: AppRelease(
              version: '9.9.9',
              buildNumber: 101,
              androidFile: 'a.apk',
              iosFile: 'a.ipa',
              notes: '새 기능\n- 무엇',
              minBuildNumber: 0,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => RepaintBoundary(
          key: offlineShotKey,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: Material(
              type: MaterialType.transparency,
              child: PSnackbarHost(closeLabel: '닫기', child: child!),
            ),
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return home;
}

void _show(BuildContext context) => PSnackbar.of(context).show(
  message: '더치페이를 바꾸지 못했어요.',
  tone: PSnackbarTone.critical,
  action: PSnackbarAction(label: '다시 시도', onPressed: () {}),
);

Future<void> _frames(WidgetTester t, [int ms = 700]) async {
  await t.pump();
  for (var i = 0; i < ms; i += 50) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(loadOfflineShotFonts);

  for (final p in _pages) {
    final button = find.byWidgetPredicate(
      (w) => w is PButton && w.label == p.button && w.size == PButtonSize.large,
    );
    double gap(WidgetTester t) =>
        t.getRect(button).top - t.getRect(_band).bottom;
    Future<void> enter(WidgetTester t, BuildContext home) async {
      Navigator.of(
        home,
      ).push(MaterialPageRoute<void>(builder: (_) => p.page)).ignore();
      await _frames(t);
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets('${p.name} · 글자 ${(scale * 100).round()}% — 띠가 뜬 채 들어가도, '
          '있는 동안 떠도, 키보드가 올라와도 버튼을 덮지 않는다', (t) async {
        final home = await _pump(t, scale: scale);
        _show(home);
        await _frames(t, 300);
        await enter(t, home);
        expect(button, findsOneWidget);
        await offlineShot(t, 'pf_${p.name}_${(scale * 100).round()}');
        expect(gap(t), moreOrLessEquals(p.gap, epsilon: 0.5));

        await t.pump(const Duration(seconds: 7));
        await _frames(t);
        expect(_band, findsNothing);
        _show(home);
        await _frames(t);
        expect(gap(t), moreOrLessEquals(p.gap, epsilon: 0.5));

        t.view.viewInsets = const FakeViewPadding(bottom: 336 * 2);
        t.view.padding = const FakeViewPadding(top: 59 * 2);
        await _frames(t);
        if (t.getRect(button).top < 874 - 336) {
          expect(gap(t), moreOrLessEquals(p.gap, epsilon: 0.5));
        } else {
          // 입력칸이 없는 화면(고정으로 정리하기) — 버튼은 키보드 뒤, 띠는 키보드 위 8
          expect(p.name, '고정으로 정리하기');
          expect(t.getRect(_band).bottom, 874 - 336 - 8);
        }
        await t.pump(const Duration(seconds: 7));
        await _frames(t);
      });
    }
  }

  group('바닥 고정 버튼은 PPageFooter 로만 둔다', () {
    final files = [
      for (final dir in ['lib/features', 'lib/core', 'lib/app'])
        for (final f in Directory(dir).listSync(recursive: true))
          if (f is File && f.path.endsWith('.dart')) f,
    ];

    test('bottomNavigationBar · 아래만 비우는 SafeArea 로 버튼을 고정하지 않는다', () {
      // 화면 본문 전체를 감싼 것 — 버튼을 고정한 것이 아니다
      const body = {
        'lib/features/asset/presentation/asset_detail_dialog.dart',
        'lib/features/sms/presentation/sms_paste_screen.dart',
      };
      final bad = <String>[];
      for (final f in files) {
        final s = f.readAsStringSync();
        if (RegExp(r'bottomNavigationBar:(?!\s*PPageFooter)').hasMatch(s)) {
          bad.add('${f.path} bottomNavigationBar');
        }
        if (!body.contains(f.path) &&
            RegExp(r'SafeArea\(\s*top: false').hasMatch(s)) {
          bad.add('${f.path} SafeArea(top: false)');
        }
        if (RegExp(
          r'PSpacing\.\w+ \+ bottomInset|PSpacing\.\w+ \+ inset\b',
        ).hasMatch(s)) {
          bad.add('${f.path} 아래 여백 + 안전 영역');
        }
      }
      expect(bad, isEmpty);
    });

    test('큰 버튼이 있는 전체 화면은 PPageFooter 를 쓰거나, 고정이 아닌 까닭이 적혀 있다', () {
      const flowing = {
        'lib/features/settings/presentation/update_screen.dart': '본문 흐름 안',
        'lib/features/settings/presentation/devices_screen.dart': '본문 흐름 안',
        'lib/features/calendar/presentation/calendar_labels_screen.dart': '시트',
        'lib/features/asset/presentation/asset_detail_dialog.dart': '시트',
        'lib/features/sms/presentation/sms_paste_screen.dart': '본문 흐름 안',
        'lib/features/auth/presentation/login_screen.dart': '화면 가운데',
        'lib/features/stocks/presentation/toss_stocks_view.dart': '본문 흐름 안',
        'lib/features/search/presentation/search_screen.dart': '시트',
      };
      final missing = [
        for (final f in files)
          if (f.readAsStringSync() case final s
              when s.contains('Scaffold(') &&
                  s.contains('PButtonSize.large') &&
                  !s.contains('PPageFooter(') &&
                  !flowing.containsKey(f.path))
            f.path,
      ];
      expect(missing, isEmpty, reason: '바닥에 고정했으면 PPageFooter, 아니면 위 표에 까닭');
    });
  });
}
