// 실패한 내용에 딸린 컨트롤도 함께 걷는다(디자인시스템 지적 — result-section.md 실패는 [다시 시도] 하나).
//
// 받지 못한 목록 옆에 그 목록만 바꾸는 정렬 · 거르기 · 기간 고르기가 홀로 남으면, 누를 수 있는데 아무 일도 하지 않는
// 컨트롤이 된다. 실패면 걷고 [다시 시도] 하나만 남긴다. 화면 길을 바꾸는 탭 · 달 이동처럼 다른 조회로 회복할 수 있는 길은
// 남긴다.
//
// 여기서는 카드 상세 이용 내역 정렬(최근 · 금액 · 카테고리)을 본다. 다른 자리는 그 화면의 시험 파일에 있다 —
// 메모 검색칸 · 카테고리 탭 · 검색칸 · 할 일 거르기 단추 · 통계 고정 추이 고르기 · 고정 정리 페이지 고르기 · 종목 상세 기간 칩.
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>`.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/domain/card_billing.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/segmented_control/p_segmented_control.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';

const _card = Asset(
  rowId: 9,
  assetName: '숲빛카드',
  assetType: 'CREDIT_CARD',
  balance: -125000,
  paymentDay: 12,
);

List<Override> _overrides({required bool usageFails}) => [
  assetsProvider.overrideWith((ref) async => [_card]),
  hideCardProvider.overrideWith((ref, c) => false),
  cardBillingProvider.overrideWith(
    (ref, id) async => CardBilling(cardAssetRowId: id, upcomingAmount: 0),
  ),
  cardPerformanceProvider.overrideWith((ref, key) => Completer<Never>().future),
  assetBalanceTrendProvider.overrideWith((ref, key) async => const []),
  assetTransfersProvider.overrideWith(
    (ref, key) async => const <AssetTransfer>[],
  ),
  expensesByAssetProvider.overrideWith(
    (ref, key) async => usageFails ? throw Exception('x') : const <Expense>[],
  ),
  assetPeriodExpensesProvider.overrideWith(
    (ref, key) async => usageFails ? throw Exception('x') : const <Expense>[],
  ),
];

Future<void> _pump(WidgetTester tester, {required bool usageFails}) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: _overrides(usageFails: usageFails),
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(body: AssetDetailScreen(assetId: _card.rowId)),
      ),
    ),
  );
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 이용 내역 정렬(최근순 · 고액순 · 카테고리별).
final _sort = find.byWidgetPredicate(
  (w) => w is PSegmentedControl && w.semanticLabel == '이용 내역 정렬',
);

void main() {
  setUpAll(loadOfflineShotFonts);

  group('카드 상세 이용 내역 — 받지 못하면 정렬도 걷는다', () {
    testWidgets('실패 — 실패 띠 + [다시 시도] 만, 정렬 없음 · "전체 보기" 는 남는다(다른 화면으로 가는 길)', (
      tester,
    ) async {
      await _pump(tester, usageFails: true);
      await offlineShotScreen(tester, 'app_card_usage_failed');
      expect(findText('내역을 불러오지 못했어요'), findsOneWidget);
      expect(_sort, findsNothing, reason: '실패한 목록만 정렬하는 고르기가 남았다');
      expect(findText('전체 보기'), findsOneWidget);
    });

    testWidgets('받으면 정렬이 있다', (tester) async {
      await _pump(tester, usageFails: false);
      expect(_sort, findsOneWidget);
    });
  });
}
