// QA 가 본 화면(앱 3204, 안드로이드) — 홈 · 계정에서 받는 것이 없는데 숨은 라이브 영역의 "불러오는 중…" 이 8초 넘게
// 남았다. 실제 화면을 띄우고, 쿼리가 1초 알림과 같은 프레임에 끝나게 해 끝난 뒤 라이브 영역 글이 남지 않는지 본다(en · ko).
//
// 홈 — 순자산 띠의 값 조각(_heroSkelBar = loadingInline) · 이번 달 · 카테고리 · 예산 · 일정 · 오늘 쓴 돈의
//   loadingRegionWithText. 계정 — 금액 가리기 줄 끝(settings) · Google 줄(연결된 계정)의 값 조각 loadingInline.
// 쿼리가 끝나면 영역은 모두 트리에서 빠지고(dispose → leave) announcer 에 끝을 알린다. 옛 announcer 는 그 끝을
// 아직 그리지 않은 라이브 영역 값으로 견주어 놓쳤다(p_skeleton.dart _setLive · leave).
//
// 시험 트리는 실제 앱처럼 MaterialApp.builder 에서 syncIntlLocale 을 부르고 announcer 를 둔다.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/core/settings/hide_cards_repository.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/settings/application/oauth_link_providers.dart';
import 'package:groo_damda_app/features/settings/data/oauth_link_repository.dart';
import 'package:groo_damda_app/features/settings/presentation/account_screen.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../support/hide_cards_fake.dart';

/// 1초 알림과 같은 때에 온다 — 쿼리 타이머가 영역 타이머보다 먼저 만들어져 먼저 돈다(같은 프레임 안).
Future<T> _at1s<T>(T value) =>
    Future.delayed(PLoadingTiming.showAfter, () => value);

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

Widget _builder(BuildContext context, Widget? child) {
  // 실제 앱(lib/app/app.dart)과 같은 자리
  syncIntlLocale(Localizations.localeOf(context));
  return PLoadingAnnouncer(child: child ?? const SizedBox.shrink());
}

class _AtOneSecondSettings extends SettingsNotifier {
  @override
  Future<AppSettings> build() async {
    await Future<void>.delayed(PLoadingTiming.showAfter);
    return super.build();
  }
}

class _FakeAuthUser extends AuthNotifier {
  @override
  Future<User?> build() async => const User(
    rowId: 1,
    userId: 'tester',
    userName: 'Tester',
    userEmail: 'tester@example.com',
  );
}

Future<void> _pumpHome(WidgetTester tester, String locale) async {
  tester.view.physicalSize = const Size(720, 8000);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final now = DateTime.now();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hideCardsRepositoryProvider.overrideWith(
          (ref) async => OkHideCardsRepository(),
        ),
        assetSummaryProvider.overrideWith(
          (ref, key) => _at1s(
            const AssetSummary(
              netWorth: 1000,
              totalAssets: 1500,
              totalDebt: 500,
            ),
          ),
        ),
        rangeSummaryProvider.overrideWith(
          (ref, r) => _at1s(
            RangeSummary(
              startDate: r.startDate,
              endDate: r.endDate,
              totalExpense: 1000,
            ),
          ),
        ),
        monthExpensesProvider.overrideWith((ref, key) => _at1s(<Expense>[])),
        categoriesProvider.overrideWith((ref) => _at1s(<ExpenseCategory>[])),
        monthBudgetsProvider.overrideWith(
          (ref, key) => _at1s([
            Budget(
              rowId: 1,
              budgetAmount: 3000,
              budgetYear: now.year,
              budgetMonth: now.month,
            ),
          ]),
        ),
        dashboardSummaryProvider.overrideWith(
          (ref) => _at1s(DashboardSummary.fromJson(const {})),
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        builder: _builder,
        home: const Scaffold(body: DashboardScreen()),
      ),
    ),
  );
}

Future<void> _pumpAccount(WidgetTester tester, String locale) async {
  SharedPreferences.setMockInitialValues({});
  final router = GoRouter(
    initialLocation: '/account',
    routes: [
      GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_FakeAuthUser.new),
        settingsProvider.overrideWith(_AtOneSecondSettings.new),
        // 연결된 계정(Google 줄 끝 값 조각)도 같은 때에 온다
        oauthProvidersProvider.overrideWith(
          (ref) => _at1s(const [
            OAuthProviderInfo(type: 'GOOGLE', name: 'Google', linked: false),
          ]),
        ),
      ],
      child: MaterialApp.router(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        builder: _builder,
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  setUp(() {
    // 알림을 받지 않는 플랫폼(안드로이드) — 상태 글은 숨은 라이브 영역으로 읽힌다
    TestWidgetsFlutterBinding.ensureInitialized()
            .platformDispatcher
            .accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
  });
  tearDown(
    () => TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearAccessibilityFeaturesTestValue(),
  );

  for (final locale in ['ko', 'en']) {
    for (final (name, pump, skeleton) in [
      ('홈', _pumpHome, find.byKey(const ValueKey('home-hero-skeleton'))),
      ('계정', _pumpAccount, find.byType(PLoadingRegion)),
    ]) {
      testWidgets('[$locale] $name — 1초에 다 오면 라이브 영역 글이 남지 않는다', (
        tester,
      ) async {
        final h = tester.ensureSemantics();
        await pump(tester, locale);
        await tester.pump();
        // 받는 중 — 기다리는 영역이 있다
        expect(skeleton, findsWidgets);
        await tester.pump(PLoadingTiming.showAfter);
        await tester.pump();
        await tester.pump();
        // 다 왔다 — 기다리는 영역이 하나도 없다
        expect(find.byType(PLoadingRegion, skipOffstage: false), findsNothing);
        final atEnd = _liveLabels(tester);
        await tester.pump(const Duration(seconds: 8));
        await tester.pump();
        expect(atEnd, isEmpty, reason: '끝난 바로 뒤');
        expect(_liveLabels(tester), isEmpty, reason: '8초 뒤');
        h.dispose();
      });
    }
  }
}
