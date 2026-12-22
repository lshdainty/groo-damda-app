// 보유 종목 줄 → 보유 상세 시트(groo-design #328 bottom-sheet.md "보유 상세 — 바닥 [매도] · [매수]"). 줄 끝 [매수] [매도] 는 없다.
// 시트: 제목 = 종목 이름 · 설명 = 줄의 메타 줄 · 키-값 줄 평가액 · (오늘) · 수량 · 매수원가 · 바닥 [매도] [매수].
// [매도] · [매수] 는 같은 시트 안 다음 단계로 매매 폼(누른 쪽을 고른 채)을 열고, 머리 ← 로 상세에 돌아간다.
// "오늘" 은 시세가 있는 종목(연동 + 전일 종가)에만 — 직접 입력 종목에는 값을 지어 넣지 않는다.
// 시세는 가짜 저장소로만 준다(나무 · 토스 호출 없음).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_trade_sheet.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/data/securities_repository.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit_text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../support/plain_text.dart';
import '../../support/step_focus.dart';

/// 시세 저장소 대역 — 005930 을 70,000원(전일 69,000원)으로 준다.
class _Prices extends SecuritiesRepository {
  _Prices() : super(Dio());

  @override
  Future<List<SecuritiesQuote>> getPrices(
    List<String> symbols, {
    SecuritiesBroker? broker,
  }) async => const [
    SecuritiesQuote(
      symbol: '005930',
      price: 70000,
      currency: 'KRW',
      previousClose: 69000,
    ),
  ];

  @override
  Future<double?> getExchangeRate({
    String base = 'USD',
    String quote = 'KRW',
    SecuritiesBroker? broker,
  }) async => null;
}

const _manual = AssetHolding(
  rowId: 3,
  linked: false,
  holdingName: 'Garam',
  quantity: '10',
  holdingValue: 700000,
  totalCost: 650000,
);

const _linked = AssetHolding(
  rowId: 4,
  linked: true,
  tossSymbol: '005930',
  marketCode: 'KR',
  holdingName: 'Samsung',
  quantity: '10',
  totalCost: 650000,
);

Asset _invest(AssetHolding h) => Asset(
  rowId: 20,
  assetName: 'Pension',
  assetType: 'INVESTMENT',
  balance: 1000000,
  cashBalance: 300000,
  holdingBalance: 700000,
  isIncludedInTotal: 'Y',
  holdings: [h],
);

Future<void> _openSheet(
  WidgetTester tester, {
  required AssetHolding holding,
  double width = 390,
  double scale = 1,
  bool open = true,
}) async {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = 'en';
  tester.view.physicalSize = Size(width, 4000);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final asset = _invest(holding);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [asset]),
        myFeaturesProvider.overrideWith(
          (ref) async => const MyFeatures(
            features: ['SECURITIES'],
            connectedBrokers: ['TOSS'],
            primaryBroker: 'TOSS',
          ),
        ),
        securitiesRepositoryProvider.overrideWith((ref) async => _Prices()),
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
              onPressed: () => showAssetDetailRich(ctx, asset),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    findText(holding.holdingName!),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  final row = find.ancestor(
    of: findText(holding.holdingName!),
    matching: find.byType(PListButtonItem),
  );
  expect(row, findsOneWidget, reason: '보유 줄은 누르는 줄');
  if (!open) return;
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Finder _kv(String label) =>
    find.ancestor(of: findText(label), matching: find.byType(KvRow));

void main() {
  testWidgets('직접 입력 종목 — 평가액 · 수량 · 매수원가, "오늘" 은 없다', (tester) async {
    await _openSheet(tester, holding: _manual);
    expect(findText('10 shares · Manual entry'), findsNWidgets(2));
    expect(_kv('Valuation'), findsOneWidget);
    expect(_kv('Quantity'), findsOneWidget);
    expect(_kv('Cost basis'), findsOneWidget);
    expect(findText('Today'), findsNothing, reason: '시세가 없는 종목에 등락을 지어 넣지 않는다');
    expect(find.byType(PDelta), findsNothing);
  });

  testWidgets('시세가 있는 연동 종목 — "오늘" 줄에 등락 Delta', (tester) async {
    await _openSheet(tester, holding: _linked);
    final today = _kv('Today');
    expect(today, findsOneWidget);
    expect(
      find.descendant(of: today, matching: find.byType(PDelta)),
      findsOneWidget,
    );
    // 차례: 평가액 → 오늘 → 수량 → 매수원가
    double y(String label) => tester.getTopLeft(_kv(label)).dy;
    expect(y('Today'), greaterThan(y('Valuation')));
    expect(y('Quantity'), greaterThan(y('Today')));
    expect(y('Cost basis'), greaterThan(y('Quantity')));
  });

  testWidgets('AX5(글자 5배) · 폭 320 — 바닥 [Sell] [Buy] 가 넘치지 않고 화면 안', (
    tester,
  ) async {
    await _openSheet(tester, holding: _manual, width: 320, scale: 5);
    expect(tester.takeException(), isNull, reason: '넘침(RenderFlex overflow)');
    for (final label in ['Sell', 'Buy']) {
      final box = tester.getRect(
        find.ancestor(of: findText(label), matching: find.byType(PButton)),
      );
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(320));
    }
  });

  Finder btn(String label) =>
      find.ancestor(of: findText(label), matching: find.byType(PButton));
  Finder back() => find.byKey(const ValueKey('p-bottom-sheet-back-slot'));

  for (final (label, type) in [('Sell', 'SELL'), ('Buy', 'BUY')]) {
    testWidgets('[$label] — 같은 시트 안 다음 단계로 매매 폼($type 고른 채), ← 로 보유 상세', (
      tester,
    ) async {
      await _openSheet(tester, holding: _manual);
      final routesBefore = find.byType(PBottomSheetContent).evaluate().length;
      await tester.tap(btn(label));
      await tester.pumpAndSettle();

      expect(find.byType(AssetTradeForm), findsOneWidget);
      // 두 단계 시트의 초점(bottom-sheet.md "초점 · 뒤로 가기") — 들어가면 매매 단계 제목
      expect(focusedStepLabel(), 'title');
      final group = tester.widget<PChipRadioGroup<String>>(
        find.byType(PChipRadioGroup<String>),
      );
      expect(group.value, type, reason: '누른 쪽을 고른 채');
      // 바닥은 고른 쪽을 따라 [Record buy] / [Record sell](button.md 206 — 웹과 같은 말)
      expect(
        btn(type == 'SELL' ? 'Record sell' : 'Record buy'),
        findsOneWidget,
      );
      expect(findText('Save'), findsNothing);
      // 칸이 여럿인 폼은 상자(outline) — 밑줄은 한 화면에 칸이 하나일 때만(input.md 33, 웹과 같다)
      final inputs = tester.widgetList<PInput>(
        find.descendant(
          of: find.byType(AssetTradeForm),
          matching: find.byType(PInput),
        ),
      );
      expect(inputs.length, greaterThan(1));
      expect(inputs.map((i) => i.variant).toSet(), {PInputVariant.outline});
      expect(_kv('Valuation'), findsNothing, reason: '상세를 갈아 끼웠다(시트를 겹치지 않는다)');
      expect(
        find.byType(PBottomSheetContent).evaluate().length,
        routesBefore,
        reason: '새 시트가 아니라 같은 시트의 다음 단계',
      );

      await tester.tap(back());
      await tester.pumpAndSettle();
      expect(find.byType(AssetTradeForm), findsNothing);
      expect(_kv('Valuation'), findsOneWidget, reason: '← 는 보유 상세로 한 단계 뒤');
      expect(findText('10 shares · Manual entry'), findsNWidgets(2));
      expect(focusedStepLabel(), label, reason: '← 로 돌아오면 누른 [$label] 에 초점');
    });
  }

  testWidgets('매매 폼에 쓴 값이 있으면 ← 전에 "작성한 내용이 사라져요" — [계속 작성] 이면 폼에 남는다', (
    tester,
  ) async {
    await _openSheet(tester, holding: _manual);
    await tester.tap(btn('Buy'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    await tester.tap(back());
    await tester.pumpAndSettle();
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    expect(findText(l.sheetLeaveTitle), findsOneWidget);
    await tester.tap(findText(l.sheetLeaveStay));
    await tester.pumpAndSettle();
    expect(find.byType(AssetTradeForm), findsOneWidget);

    await tester.tap(back());
    await tester.pumpAndSettle();
    await tester.tap(findText(l.sheetLeaveLeave));
    await tester.pumpAndSettle();
    expect(find.byType(AssetTradeForm), findsNothing);
    expect(_kv('Valuation'), findsOneWidget);
  });

  // list.md 150 — 줄 안 폭이 16em 보다 좁으면(320 · 글자 200%) 값이 본문 아래로, 꺾쇠는 줄 끝(177)
  testWidgets('320 · 200% — 보유 줄 값은 이름 · 메타 줄 아래로, 꺾쇠는 줄 끝', (tester) async {
    await _openSheet(
      tester,
      holding: _linked,
      width: 320,
      scale: 2,
      open: false,
    );
    final row = find.ancestor(
      of: findText('Samsung'),
      matching: find.byType(PListButtonItem),
    );
    final name = tester.getRect(findText('Samsung'));
    final meta = tester.getRect(
      find.descendant(of: row, matching: findTextContaining('005930')).first,
    );
    final amount = tester.getRect(
      find.descendant(of: row, matching: findTextContaining('700,')).first,
    );
    final chevron = tester.getRect(
      find.descendant(of: row, matching: find.byIcon(LucideIcons.chevronRight)),
    );
    expect(amount.top, greaterThanOrEqualTo(meta.bottom), reason: '값이 본문 아래');
    expect(amount.left, closeTo(name.left, 1), reason: '내려간 값은 본문 칸 왼쪽 맞춤');
    expect(chevron.left, greaterThan(name.right), reason: '꺾쇠는 줄 끝');
    expect(name.width, greaterThan(100), reason: '이름이 한두 글자 폭으로 눌리지 않는다');
  });

  testWidgets('320 · 200% — 상세 시트 키-값 줄도 값이 키 아래로(KvRow 는 ds 줄)', (
    tester,
  ) async {
    await _openSheet(tester, holding: _manual, width: 320, scale: 2);
    for (final label in ['Valuation', 'Quantity', 'Cost basis']) {
      final key = tester.getRect(
        find.descendant(of: _kv(label), matching: findText(label)),
      );
      final valueText = find.descendant(
        of: _kv(label),
        matching: find.byType(KeepAllFitText),
      );
      final value = tester.getRect(valueText.first);
      expect(
        value.top,
        greaterThanOrEqualTo(key.bottom),
        reason: '$label 값이 키 아래',
      );
      expect(value.left, closeTo(key.left, 1), reason: '$label 값은 왼쪽 맞춤');
    }
  });

  testWidgets('390 · 100% — 키-값 줄은 한 줄(값 줄 끝 오른쪽 맞춤)', (tester) async {
    await _openSheet(tester, holding: _manual);
    final key = tester.getRect(
      find.descendant(of: _kv('Valuation'), matching: findText('Valuation')),
    );
    final value = tester.getRect(
      find.descendant(
        of: _kv('Valuation'),
        matching: find.byType(KeepAllFitText),
      ),
    );
    expect(value.top, lessThan(key.bottom), reason: '넓은 줄은 값이 키 옆');
    expect(value.right, closeTo(390 - 24, 1));
  });
}
