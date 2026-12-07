// 숫자 자리를 0 으로 채우지 않는다(groo-design content-placeholder.md 113 · #293 "받는 동안에도") — 받는 중 · 실패에는 탭 · 머리
// · 요약에 붙는 건수를 빼고 이름만 둔다. 받으면 숫자를 붙이고, 진짜 0 이면 0 을 보인다.
//
// - 더치페이 탭 "진행 중 · 완료 · 친구" — 받는 중 · 실패에도 누를 수 있고, 칸 폭은 칸 수로 나뉘어 글만 바뀐다
// - 저축 목표 불러오는 중 — 목록 제목 "목표 목록"(옛: "목표 목록 · 0개")
// - 계정 > 금액 가리기 — 설정을 읽기 전 "0 / 37" 을 두지 않는다
// - 자산 상세 최근 거래 — 거래 · 이체 중 하나를 받는 중이면 모자란 수를 말하지 않는다
// - 밤하늘 — 할 일을 못 받았으면 "오늘 0건 완료" 를 두지 않는다
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>` 로 돌리면 더치페이 탭 세 장면(실패 · 받는 중 · 진짜 0)을 PNG 로 남긴다.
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
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/constellation/application/constellation_providers.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/features/constellation/presentation/night_sky_screen.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_pay_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/saving_goal/domain/saving_goal.dart';
import 'package:groo_damda_app/features/saving_goal/presentation/saving_goal_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/segmented_control/p_segmented_control.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';
import 'todo/todo_test_support.dart';

Widget _host(Widget home, List<Override> overrides) => ProviderScope(
  retry: (_, _) => null,
  overrides: overrides,
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: RepaintBoundary(key: offlineShotKey, child: home),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  List<Override> overrides,
) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(home, overrides));
  // 스켈레톤이 반짝여 settle 이 끝나지 않는다 — 시간만 흘린다. 스켈레톤은 1초부터 보인다(PLoadingTiming.showAfter)
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 숫자가 하나라도 든 글.
final _digit = RegExp(r'[0-9]');

// ─── 더치페이 ─────────────────────────────────────────────

enum _Dutch { loading, failed, empty }

List<Override> _dutchOverrides(_Dutch s) => [
  hideCardProvider.overrideWith((ref, card) => false),
  dutchPayListProvider.overrideWith(
    (ref) => switch (s) {
      _Dutch.loading => Completer<List<DutchPay>>().future,
      _Dutch.failed => Future<List<DutchPay>>.error(Exception('x')),
      _Dutch.empty => Future.value(const <DutchPay>[]),
    },
  ),
];

Finder get _segmented =>
    find.byWidgetPredicate((w) => w is PSegmentedControl, description: '탭');

/// 탭 칸 글 — 차례대로.
List<String> _tabLabels(WidgetTester tester) {
  final control = tester.widget(_segmented) as dynamic;
  return [for (final item in control.items as List) item.label as String];
}

/// 고른 탭의 이름(enum name).
String _selectedTab(WidgetTester tester) =>
    ((tester.widget(_segmented) as dynamic).value as Enum).name;

/// 탭 칸 세 개의 폭.
List<double> _tabWidths(WidgetTester tester) => [
  for (final e in find.byKey(const ValueKey('segmented-item')).evaluate())
    (e.renderObject! as RenderBox).size.width,
];

void main() {
  setUpAll(loadOfflineShotFonts);

  group('더치페이 탭 — 받는 중 · 실패는 이름만, 받으면 숫자', () {
    for (final s in [_Dutch.loading, _Dutch.failed]) {
      final name = s == _Dutch.loading ? '받는 중' : '실패';
      testWidgets('$name — "진행 중 · 완료 · 친구" (숫자 없음)', (tester) async {
        await _pump(tester, const DutchPayScreen(), _dutchOverrides(s));
        expect(_tabLabels(tester), ['진행 중', '완료', '친구']);
        for (final label in _tabLabels(tester)) {
          expect(label.contains(_digit), isFalse, reason: label);
        }
        expect(findTextContaining('진행 중 0'), findsNothing);
        await offlineShot(tester, 'dutch_tabs_${s.name}');
      });

      testWidgets('$name — 탭을 누를 수 있다', (tester) async {
        await _pump(tester, const DutchPayScreen(), _dutchOverrides(s));
        expect(_selectedTab(tester), 'active');
        await tester.tap(findText('완료'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(_selectedTab(tester), 'past');
        await tester.tap(findText('친구'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(_selectedTab(tester), 'friends');
      });
    }

    testWidgets('진짜 0 — "진행 중 0 · 완료 0 · 친구 0"', (tester) async {
      await _pump(
        tester,
        const DutchPayScreen(),
        _dutchOverrides(_Dutch.empty),
      );
      expect(_tabLabels(tester), ['진행 중 0', '완료 0', '친구 0']);
      await offlineShot(tester, 'dutch_tabs_real_zero');
    });

    testWidgets('칸 폭은 칸 수로 나뉜다 — 받는 중 · 실패 · 받음 모두 같은 폭', (tester) async {
      final widths = <_Dutch, List<double>>{};
      for (final s in _Dutch.values) {
        await _pump(tester, const DutchPayScreen(), _dutchOverrides(s));
        widths[s] = _tabWidths(tester);
        expect(widths[s], hasLength(3));
        // 세 칸이 같은 폭
        expect(widths[s]!.toSet().length, 1, reason: '${s.name} ${widths[s]}');
        // 다음 장면을 새로 그리게 덮개를 떼어 낸다
        await tester.pumpWidget(const SizedBox());
      }
      expect(widths[_Dutch.loading], widths[_Dutch.empty]);
      expect(widths[_Dutch.failed], widths[_Dutch.empty]);
    });
  });

  // ─── 저축 목표 ─────────────────────────────────────────────

  testWidgets('저축 목표 불러오는 중 — 목록 제목은 "목표 목록"(0개 아님)', (tester) async {
    await _pump(tester, const SavingGoalScreen(), [
      hideCardProvider.overrideWith((ref, card) => false),
      savingGoalListProvider.overrideWith(
        (ref) => Completer<List<SavingGoal>>().future,
      ),
    ]);
    await offlineShot(tester, 'saving_goal_loading');
    final header = tester.widget<PListHeader>(find.byType(PListHeader));
    expect(header.title, '목표 목록');
    expect(findTextContaining('0개'), findsNothing);
  });

  // ─── 자산 상세 — 최근 거래 ─────────────────────────────────

  group('자산 상세 최근 거래 머리', () {
    const account = Asset(
      rowId: 3,
      assetName: '숲빛은행 입출금',
      assetType: 'BANK_ACCOUNT',
      balance: 1250000,
    );
    final transfers = [
      for (var i = 1; i <= 2; i++)
        AssetTransfer(
          rowId: i,
          fromAssetRowId: 3,
          toAssetRowId: 4,
          amount: 10000,
          transferDate: '2026-11-0${i}T09:00:00',
        ),
    ];

    List<Override> overrides({required bool expensesLoaded}) => [
      assetsProvider.overrideWith((ref) async => [account]),
      hideCardProvider.overrideWith((ref, c) => false),
      assetBalanceTrendProvider.overrideWith((ref, key) async => const []),
      assetTransfersProvider.overrideWith((ref, key) async => transfers),
      expensesByAssetProvider.overrideWith(
        (ref, key) => expensesLoaded
            ? Future.value(const <Expense>[])
            : Completer<List<Expense>>().future,
      ),
    ];

    PListHeader recentHeader(WidgetTester tester) => tester
        .widgetList<PListHeader>(find.byType(PListHeader))
        .firstWhere((h) => h.title.startsWith('최근 거래'));

    testWidgets('거래를 받는 중 — 이체 2건만 세어 "최근 거래 · 2" 로 말하지 않는다', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
      await _pump(
        tester,
        const Scaffold(body: AssetDetailScreen(assetId: 3)),
        overrides(expensesLoaded: false),
      );
      expect(recentHeader(tester).title, '최근 거래');
    });

    testWidgets('둘 다 받으면 이체까지 센다 — "최근 거래 · 2"', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
      await _pump(
        tester,
        const Scaffold(body: AssetDetailScreen(assetId: 3)),
        overrides(expensesLoaded: true),
      );
      expect(recentHeader(tester).title, '최근 거래 · 2');
    });
  });

  // ─── 밤하늘 — 오늘 끝낸 할 일 ──────────────────────────────

  group('밤하늘 머리 글 — 할 일을 못 받았으면 "오늘 0건 완료" 가 없다', () {
    List<Override> overrides({bool hang = false, bool listError = false}) => [
      ...todoOverrides(sky: constToday(), hang: hang, listError: listError),
      constellationCollectionProvider.overrideWith(
        (ref) async => const ConstellationCollectionData(
          entries: [],
          collectedKinds: 0,
          totalCollected: 0,
        ),
      ),
    ];

    for (final (name, ov) in [
      ('할 일 받는 중', overrides(hang: true)),
      ('할 일 실패', overrides(listError: true)),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, const NightSkyScreen(), ov);
        expect(findTextContaining('오늘 0건 완료'), findsNothing);
        expect(findTextContaining('메모 별빛 +1 · 2별 남음'), findsWidgets);
      });
    }

    testWidgets('할 일을 받았고 오늘 끝낸 것이 없으면 "오늘 0건 완료"', (tester) async {
      await _pump(tester, const NightSkyScreen(), overrides());
      expect(findTextContaining('오늘 0건 완료 · 메모 별빛 +1 · 2별 남음'), findsWidgets);
    });
  });
}
