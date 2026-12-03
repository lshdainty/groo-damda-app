// 자산 탭을 당겨서 새로 고치면 **상세가 읽는 자산별 조회까지** 새로 받는다(2-C QA).
//
// 웹 · API 로 바꾼 자산이 앱에서 당겨도 안 바뀌고 다시 켜야 보였다. 당겨서 새로 고침이 목록(`assetsProvider`) · 요약 · 추이 ·
// 시세 · 저축 목표만 비우고, 상세(`/asset/:id`)가 읽는 거래 기록 · 잔액 추이 · 최근 내역은 비우지 않았다. 그 family 들은
// autoDispose 가 아니고 탭의 60초 규칙에도 없어, 한 번 연 자산의 값이 앱을 끌 때까지 그대로였다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_screen.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/saving_goal/data/saving_goal_repository.dart';
import 'package:groo_damda_app/features/saving_goal/domain/saving_goal.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/widgets/mobile_scaffold.dart';

import '../../support/plain_text.dart';

/// 서버 대역 — [version] 을 올리면 다음 조회부터 바뀐 값을 준다(웹에서 고친 것처럼).
class _Repo extends AssetRepository {
  _Repo() : super(Dio());

  int version = 1;

  @override
  Future<List<Asset>> list() async => [
    Asset(
      rowId: 1,
      assetName: '입출금',
      assetType: 'BANK_ACCOUNT',
      balance: version == 1 ? 100000 : 250000,
    ),
  ];

  @override
  Future<AssetSummary> summary({int? year, int? month}) async =>
      const AssetSummary();

  @override
  Future<List<AssetTrade>> getTrades(int assetRowId) async => [
    AssetTrade(
      rowId: version,
      assetRowId: assetRowId,
      tradeType: 'BUY',
      linked: false,
      holdingKey: 'v$version',
    ),
  ];

  @override
  Future<List<AssetBalancePoint>> balanceTrend(
    int id, {
    int weeks = 12,
  }) async => [
    AssetBalancePoint(weekStart: '2026-11-30', balance: version * 1000),
  ];
}

class _Goals extends SavingGoalRepository {
  _Goals() : super(Dio());

  @override
  Future<List<SavingGoal>> list() async => const <SavingGoal>[];
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<(_Repo, ProviderContainer)> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(const <String, Object>{});
  final repo = _Repo();
  final router = GoRouter(
    initialLocation: assetRoute,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MobileScaffold(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const Text('home')),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: assetRoute, builder: (_, _) => const AssetScreen()),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        assetRepositoryProvider.overrideWith((ref) async => repo),
        savingGoalRepositoryProvider.overrideWith((ref) async => _Goals()),
        unreadCountProvider.overrideWith((ref) async => 0),
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(features: [], connectedBrokers: []),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
      ),
    ),
  );
  await _settle(tester);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(AssetScreen)),
  );
  return (repo, container);
}

/// 목록 맨 위에서 손가락으로 끌어 문턱(88)을 넘긴 뒤 놓는다.
Future<void> _pullToRefresh(WidgetTester tester) async {
  final g = await tester.startGesture(const Offset(195, 300));
  await g.moveBy(const Offset(0, 24));
  await tester.pump();
  await g.moveBy(const Offset(0, 200));
  await tester.pump();
  await g.up();
  await _settle(tester);
}

void main() {
  testWidgets(
    '당겨서 새로 고치면 상세의 거래 기록 · 잔액 추이도 새로 받는다 — 웹에서 바꾼 값이 다시 켜지 않아도 보인다',
    (tester) async {
      final (repo, container) = await _pump(tester);
      expect(findPlainContaining('100,000'), findsWidgets);

      // 상세를 한 번 열었던 것처럼 자산별 조회를 받아 둔다
      const trendKey = (assetId: 1, weeks: 12);
      expect(
        (await container.read(assetTradesProvider(1).future)).single.holdingKey,
        'v1',
      );
      expect(
        (await container.read(
          assetBalanceTrendProvider(trendKey).future,
        )).single.balance,
        1000,
      );

      // 웹에서 바꿨다 → 앱에서 자산 탭을 당긴다
      repo.version = 2;
      await _pullToRefresh(tester);

      expect(findPlainContaining('250,000'), findsWidgets, reason: '목록');
      expect(
        (await container.read(assetTradesProvider(1).future)).single.holdingKey,
        'v2',
        reason: '거래 기록 — 당겨서 새로 고침이 비우지 않으면 앱을 끌 때까지 옛 값이다',
      );
      expect(
        (await container.read(
          assetBalanceTrendProvider(trendKey).future,
        )).single.balance,
        2000,
        reason: '잔액 추이',
      );
    },
  );
}
