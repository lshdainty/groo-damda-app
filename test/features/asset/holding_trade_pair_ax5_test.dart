// 투자 상세 보유 줄의 [매수] [매도] — QA 앱 238(en AX5) 에서 두 버튼이 한 줄에 41px 넘쳐 "Sell" 이 잘렸다.
// 판정: button.md "긴 라벨" — 나란한 두 버튼이 넘치면 세로로 쌓는다(주 버튼이 위). 판정은 ds 짝 버튼(PResponsivePair)이 맡는다.
// 한 줄일 때는 지금처럼 [매수] [매도] 순서 — 보조 = 매수 · 주 = 매도라 쌓이면 매도가 위다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stocks/application/live_prices.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/button/p_responsive_pair.dart';

const _holding = AssetHolding(
  rowId: 3,
  linked: false,
  holdingName: 'Samsung Electronics',
  quantity: '10',
  holdingValue: 700000,
);

const _invest = Asset(
  rowId: 20,
  assetName: 'Pension',
  assetType: 'INVESTMENT',
  balance: 1000000,
  cashBalance: 300000,
  holdingBalance: 700000,
  isIncludedInTotal: 'Y',
  holdings: [_holding],
);

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required double scale,
}) async {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = 'en';
  tester.view.physicalSize = Size(width, 6000);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [_invest]),
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(features: [], connectedBrokers: []),
        ),
        livePricesProvider.overrideWith(
          (ref, key) async => const LivePrices.empty(),
        ),
        assetBalanceTrendProvider.overrideWith(
          (ref, key) async => const <AssetBalancePoint>[],
        ),
        assetTradesProvider.overrideWith((ref, id) async => const []),
        assetTransfersProvider.overrideWith(
          (ref, key) async => const <AssetTransfer>[],
        ),
        expensesByAssetProvider.overrideWith((ref, key) async => const []),
        assetPeriodExpensesProvider.overrideWith((ref, key) async => const []),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAssetDetailRich(ctx, _invest),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder _btn(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(PButton));

void main() {
  testWidgets(
    'AX5(글자 5배) · 좁은 폭 — [Buy] [Sell] 이 넘치지 않고 세로로 쌓인다(주 버튼 Sell 이 위)',
    (tester) async {
      await _pump(tester, width: 320, scale: 5);
      expect(tester.takeException(), isNull, reason: '넘침(RenderFlex overflow)');
      final pair = find.byType(PResponsivePair);
      expect(pair, findsOneWidget);
      expect(
        find.descendant(
          of: pair,
          matching: find.byKey(const ValueKey('pair-column')),
        ),
        findsOneWidget,
      );
      final buy = tester.getRect(_btn('Buy').first);
      final sell = tester.getRect(_btn('Sell').first);
      expect(sell.bottom, lessThanOrEqualTo(buy.top), reason: 'Sell 이 위');
      // 두 버튼 모두 줄 오른쪽 기둥 안 — 화면 밖으로 나가지 않는다
      expect(buy.right, lessThanOrEqualTo(320));
      expect(sell.right, lessThanOrEqualTo(320));
    },
  );

  // 시험 글꼴은 글자마다 정사각형이라 실제 글꼴보다 넓다("Sell" 56 + 좌우 28) — 폭 430 의 오른쪽 기둥(42%)에서 한 줄을 본다
  testWidgets('글자 100% — 지금처럼 [Buy] [Sell] 한 줄', (tester) async {
    await _pump(tester, width: 430, scale: 1);
    expect(tester.takeException(), isNull);
    final pair = find.byType(PResponsivePair);
    expect(
      find.descendant(
        of: pair,
        matching: find.byKey(const ValueKey('pair-row')),
      ),
      findsOneWidget,
    );
    final buy = tester.getRect(_btn('Buy').first);
    final sell = tester.getRect(_btn('Sell').first);
    expect(buy.right, lessThanOrEqualTo(sell.left));
    expect(buy.top, sell.top);
  });
}
