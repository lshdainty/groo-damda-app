// 수동 보유 줄의 평가 — 서버와 같은 `holdingValue ?? totalCost`(QA 2026-12-03).
//
// 전량 매도를 취소해 되살린 줄 · 매매로 처음 생긴 수동 줄은 holdingValue 가 비어 온다. 줄은 "0원" 을 찍는데 서버 평가는
// 원가로 잡아 줄 합계와 머리 평가액이 어긋났다. 편집 폼은 그 줄을 0 으로 채워 저장해 편집만 해도 원가만큼 빠졌다.
//
// 여기서 고정하는 것.
//   ① 식 — 수동 줄 = holdingValue ?? totalCost ?? 0, 연동 줄(시세 없음) = holdingValue ?? totalCost
//   ② 투자 평가 합계(investmentValuationMapProvider)와 상세 줄 합계가 같다
//   ③ 편집 폼 — 평가 칸을 원가로 채워 열고, 손대지 않고 저장해도 원가가 실린다(0 이 아니다)
//   ④ 저장 본문 — holdingValue 가 비어도 0 이 아니라 원가를 싣는다
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_krw.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/stocks/application/live_prices.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';

import '../../support/plain_text.dart';

/// 되살린 줄 — holdingValue 가 비고 원가만 있다.
const _revived = AssetHolding(
  rowId: 1,
  holdingName: '비상장A',
  quantity: '10',
  totalCost: 500000,
);

/// 값을 적어 둔 수동 줄.
const _valued = AssetHolding(
  rowId: 2,
  holdingName: '비상장B',
  holdingValue: 200000,
  totalCost: 150000,
);

const _invest = Asset(
  rowId: 40,
  assetName: '수동 증권',
  assetType: 'INVESTMENT',
  balance: 700000,
  holdingBalance: 700000,
  isIncludedInTotal: 'Y',
  holdings: [_revived, _valued],
);

/// 나가는 요청 본문을 그대로 잡는다.
class _BodyAdapter implements HttpClientAdapter {
  Map<String, dynamic>? body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final d = options.data;
    if (d is Map) body = Map<String, dynamic>.from(d);
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'code': 'OK',
        'message': '',
        'data': {'rowId': 40, 'assetName': 'x', 'assetType': 'INVESTMENT'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  List<Map<String, dynamic>> get holdings => [
    for (final h in body!['holdings'] as List)
      Map<String, dynamic>.from(h as Map),
  ];
}

const _noGate = MyFeatures(features: [], connectedBrokers: []);

Future<void> _pump(
  WidgetTester tester, {
  required void Function(BuildContext ctx) open,
  _BodyAdapter? adapter,
  List<Override> extra = const [],
}) async {
  final saved = Intl.defaultLocale;
  addTearDown(() => Intl.defaultLocale = saved);
  Intl.defaultLocale = 'ko';
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [_invest]),
        myFeaturesProvider.overrideWith((ref) async => _noGate),
        livePricesProvider.overrideWith(
          (ref, key) async => const LivePrices.empty(),
        ),
        assetRepositoryProvider.overrideWith(
          (ref) async => AssetRepository(
            Dio()..httpClientAdapter = adapter ?? _BodyAdapter(),
          ),
        ),
        ...extra,
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => open(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

List<Override> get _detailOverrides => [
  assetBalanceTrendProvider.overrideWith(
    (ref, key) async => const <AssetBalancePoint>[],
  ),
  assetTradesProvider.overrideWith((ref, id) async => const <AssetTrade>[]),
  assetTransfersProvider.overrideWith(
    (ref, key) async => const <AssetTransfer>[],
  ),
  expensesByAssetProvider.overrideWith((ref, key) async => const []),
  assetPeriodExpensesProvider.overrideWith((ref, key) async => const []),
];

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('① 식 — 서버와 같다', () {
    test('수동 줄 = holdingValue ?? totalCost ?? 0', () {
      expect(manualHoldingKrw(_revived), 500000, reason: '비면 원가');
      expect(manualHoldingKrw(_valued), 200000, reason: '값이 있으면 그 값');
      expect(
        manualHoldingKrw(const AssetHolding(holdingName: 'x')),
        0,
        reason: '둘 다 없으면 0',
      );
      // 0 을 적어 둔 줄은 0 이다(원가로 바꾸지 않는다)
      expect(
        manualHoldingKrw(
          const AssetHolding(holdingName: 'x', holdingValue: 0, totalCost: 9),
        ),
        0,
      );
    });

    test('장부 값(연동 줄 시세 없음 폴백) — 둘 다 없으면 null', () {
      expect(holdingBookKrw(_revived), 500000);
      expect(
        holdingBookKrw(const AssetHolding(linked: true, tossSymbol: 'SPY')),
        isNull,
      );
    });
  });

  test('② 투자 평가 합계 — 되살린 줄을 원가로 더한다(줄 합계와 같다)', () async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        assetsProvider.overrideWith((ref) async => [_invest]),
        myFeaturesProvider.overrideWith((ref) async => _noGate),
      ],
    );
    addTearDown(container.dispose);
    // 듣는 이가 있어야 계산이 돈다(riverpod 3 은 듣는 이 없는 provider 를 멈춘다)
    final sub = container.listen(investmentValuationMapProvider, (_, _) {});
    addTearDown(sub.close);
    final map = await container.read(investmentValuationMapProvider.future);
    expect(map[_invest.rowId]?.value, 700000);
    expect(
      map[_invest.rowId]?.value,
      _invest.holdings.map(manualHoldingKrw).reduce((a, b) => a + b),
    );
  });

  testWidgets('② 자산 상세 — 되살린 줄이 "0원" 이 아니라 원가 500,000원', (tester) async {
    await _pump(
      tester,
      extra: _detailOverrides,
      open: (ctx) => showAssetDetailRich(ctx, _invest),
    );
    expect(findText('비상장A'), findsOneWidget);
    expect(findText('500,000원'), findsOneWidget);
    expect(findText('200,000원'), findsOneWidget);
    expect(findText('0원'), findsNothing);
  });

  testWidgets('③ 편집 폼 — 평가 칸을 원가로 열고, 손대지 않고 저장해도 원가가 실린다', (tester) async {
    final adapter = _BodyAdapter();
    await _pump(
      tester,
      adapter: adapter,
      open: (ctx) => showInvestmentEditDialog(ctx, _invest),
    );
    final value = find
        .descendant(
          of: find.byWidgetPredicate(
            (w) => w is PField && w.label == l.assetHoldingValueLabel,
          ),
          matching: find.byType(EditableText),
        )
        .first;
    expect(tester.widget<EditableText>(value).controller.text, '500,000');
    // 합계 칸도 원가를 더한다
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('holdings-total')),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      '700,000',
    );

    await tester.tap(findText(l.actionSave).last);
    await tester.pumpAndSettle();
    final [revived, valued] = adapter.holdings;
    expect(revived['holdingValue'], 500000, reason: '0 으로 덮이면 원가만큼 빠진다');
    expect(revived['totalCost'], 500000);
    expect(valued['holdingValue'], 200000);
  });

  test('④ 저장 본문 — holdingValue 가 비면 0 이 아니라 원가', () async {
    final adapter = _BodyAdapter();
    await AssetRepository(Dio()..httpClientAdapter = adapter).create(
      assetName: '증권',
      assetType: 'INVESTMENT',
      holdings: const [
        _revived,
        AssetHolding(holdingName: '빈 줄'),
      ],
    );
    final [revived, empty] = adapter.holdings;
    expect(revived['holdingValue'], 500000);
    expect(empty['holdingValue'], 0);
  });
}
