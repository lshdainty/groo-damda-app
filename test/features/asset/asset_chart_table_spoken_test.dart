// 순자산 추이 · 자산 상세 추이의 숨은 표 — 날짜마다 값이 실제로 읽히고(보조 기술이 받는 의미 트리), 금액을 가리면 한 금액도 읽히지
// 않는다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/domain/net_worth_point.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/widgets/net_worth_chart.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/semantics.dart';

const _mask = '••••';

Asset _account({bool hidden = false}) => Asset(
  rowId: 3,
  assetName: '숲빛은행 입출금',
  assetType: 'BANK_ACCOUNT',
  balance: 1250000,
  isAmountHidden: hidden ? 'Y' : 'N',
);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  bool cardHidden = false,
  bool assetHidden = false,
}) async {
  tester.view.physicalSize = const Size(360, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith(
          (ref) async => [_account(hidden: assetHidden)],
        ),
        hideCardProvider.overrideWith((ref, c) => cardHidden),
        netWorthTrendProvider.overrideWith(
          (ref, months) async => const [
            NetWorthPoint(year: 2026, month: 11, netWorth: 3210000),
            NetWorthPoint(year: 2026, month: 12, netWorth: 4320000),
          ],
        ),
        assetBalanceTrendProvider.overrideWith(
          (ref, key) async => const [
            AssetBalancePoint(weekStart: '2026-12-14', balance: 1110000),
            AssetBalancePoint(weekStart: '2026-12-21', balance: 1250000),
          ],
        ),
        assetTransfersProvider.overrideWith(
          (ref, key) async => const <AssetTransfer>[],
        ),
        expensesByAssetProvider.overrideWith(
          (ref, key) => Completer<Never>().future,
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: home,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// 의미 트리의 읽는 글 가운데 원 금액이 든 것.
List<String> _leaked(WidgetTester tester) => [
  for (final n in spokenNodes(tester))
    for (final t in [n.label, n.value, n.hint, n.tooltip])
      if (RegExp(r'\d원|\d{1,3}(,\d{3})+|\d{5,}').hasMatch(t)) t,
];

void main() {
  for (final (name, home, amounts) in [
    (
      '순자산 추이',
      const Scaffold(body: Column(children: [NetWorthChart()])) as Widget,
      const ['3,210,000원', '4,320,000원'],
    ),
    (
      '자산 상세 추이',
      const AssetDetailScreen(assetId: 3) as Widget,
      const ['1,110,000원', '1,250,000원'],
    ),
  ]) {
    testWidgets('$name — 표의 줄마다 값이 읽힌다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, home);
      final spoken = expectChartTablesSpoken(tester, count: 1).single;
      for (final a in amounts) {
        expect(spoken, contains(a));
      }
      handle.dispose();
    });

    testWidgets('$name — 금액을 가리면 표도 점으로 읽히고 금액이 새지 않는다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, home, cardHidden: true);
      expect(expectChartTablesSpoken(tester, count: 1).single, contains(_mask));
      expect(_leaked(tester), isEmpty);
      handle.dispose();
    });
  }

  testWidgets('자산 상세 추이 — 이 자산만 가려도(화면 카드는 그대로) 표가 가려진다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const AssetDetailScreen(assetId: 3), assetHidden: true);
    expect(expectChartTablesSpoken(tester, count: 1).single, contains(_mask));
    expect(_leaked(tester), isEmpty);
    handle.dispose();
  });
}
