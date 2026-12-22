// 매매 시트 — 자산을 만든 시각보다 이른 매매(back AST_046) · 머리 보유 수량 쉼표(QA 2026-12-03).
//
// ① 미리보기 응답의 `earliestTradeAt`(사용자 시계 ISO, 그 시각 자체는 허용)을 문자열 그대로 읽는다. 제한이 없으면 칸이
//    빠져 null 이다.
// ② 저장이 AST_046 으로 거절되면 화면이 쓴 글(디자인시스템 판정 2026-12-22)을 거래 일시 짝(날짜 칸 + 시각 칸) 아래 오류 글로
//    보인다 — 하한이 있으면 "자산을 만든 {요일 · 시각} 이후로 골라주세요.", 없으면 고정 문구. 서버 글(시각이 "2026-12-03 19:13"
//    꼴)은 쓰지 않는다 · 맨 위 Callout 은 없다(웹과 같다). 다른 코드는 지금처럼 우리 글이다.
// ③ 머리 "보유 1234.5" — 목록과 같이 "보유 1,234.5".
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_trade_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/forms/date_time_fields.dart';
import 'package:groo_damda_app/shared/forms/form_error_callout.dart';

import '../../support/plain_text.dart';
import '../../support/trade_form_sheet.dart';

const _invest = Asset(
  rowId: 12,
  assetName: 'IBKR',
  assetType: 'INVESTMENT',
  balance: 5000000,
  institution: '키움증권',
  isIncludedInTotal: 'Y',
);

const _holding = AssetHolding(
  rowId: 3,
  holdingType: AssetHoldingType.crypto,
  holdingName: '도지',
  quantity: '1234.5',
  totalCost: 100000,
);

/// 서버 글 — 시각이 "2026-12-03 19:13" 꼴이다. 화면에 나오면 안 된다
const _beforeInit =
    '이 자산은 2026-12-03 19:13에 만들었어요. 그보다 이른 매매는 적을 수 없으니 거래 일시를 2026-12-03 19:13 이후로 골라주세요';

/// 저장을 [code] 로 거절하는 가짜. [earliest] 는 미리보기가 주는 하한(null 이면 제한 없음 · 옛 서버).
class _FailingRepo extends AssetRepository {
  _FailingRepo(this.code, this.message, {this.earliest = '2026-12-03T19:13:00'})
    : super(Dio());
  final String code;
  final String message;
  final String? earliest;

  @override
  Future<AssetTrade> createTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    String? description,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
    bool silent = false,
  }) async => throw ApiException(code: code, message: message, statusCode: 400);

  @override
  Future<AssetTradePreview> previewTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
  }) async => AssetTradePreview(
    cashDelta: -150000,
    cashAfter: 4850000,
    earliestTradeAt: earliest,
  );

  @override
  Future<List<AssetTrade>> getTrades(int assetRowId) async => const [];
}

Finder _submitButton(String label) =>
    find.ancestor(of: findText(label), matching: find.byType(PButton)).last;

Future<void> _open(WidgetTester tester, AssetRepository repo) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        assetsProvider.overrideWith((ref) async => [_invest]),
        assetRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () =>
                  showTradeFormSheet(ctx, asset: _invest, holding: _holding),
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

Future<void> _fillAndSave(WidgetTester tester, AppLocalizations l) async {
  await tester.enterText(find.byType(TextField).at(0), '3');
  await tester.enterText(find.byType(TextField).at(1), '150000');
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
  await tester.tap(_submitButton(l.tradeRecordBuy));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('① 미리보기 earliestTradeAt', () {
    test('사용자 시계 ISO 를 문자열 그대로 읽는다', () {
      final p = AssetTradePreview.fromJson(const {
        'cashDelta': -1,
        'cashAfter': 0,
        'earliestTradeAt': '2026-12-03T19:13:00',
      });
      expect(p.earliestTradeAt, '2026-12-03T19:13:00');
    });

    test('제한이 없으면(OPENING · 옛 자산) 칸이 빠져 null', () {
      final p = AssetTradePreview.fromJson(const {
        'cashDelta': -1,
        'cashAfter': 0,
      });
      expect(p.earliestTradeAt, isNull);
    });
  });

  group('② AST_046 — 글은 화면이 쓴다', () {
    final y = DateTime.now().year;
    const dowKo = ['월', '화', '수', '목', '금', '토', '일'];
    const dowEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final nb = String.fromCharCode(0x00A0);
    // 올해 하한 — 12월 22일 오후 2:00(요일은 올해 달력으로)
    final thisYear = DateTime(y, 12, 22, 14, 0);
    // 다른 해 하한 — 2025-11-03(월) 오전 9:05
    final otherYear = DateTime(2025, 11, 3, 9, 5);

    setUpAll(() async => initializeDateFormatting());
    tearDown(() => Intl.defaultLocale = null);

    test('하한이 올해 — ko 요일 · 시각, 연도 없음', () {
      expect(
        tradeFloorErrorText(l, thisYear),
        '자산을 만든 12월 22일 (${dowKo[thisYear.weekday - 1]}) 오후 2:00 이후로 골라주세요.',
      );
    });

    test('하한이 다른 해 — ko 연도를 붙인다', () {
      expect(
        tradeFloorErrorText(l, otherYear),
        '자산을 만든 2025년 11월 3일 (월) 오전 9:05 이후로 골라주세요.',
      );
    });

    test('하한이 올해 · 다른 해 — en `E, MMM d \'at\' h:mm a`', () async {
      Intl.defaultLocale = 'en';
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        tradeFloorErrorText(en, thisYear),
        'Pick a time on or after ${dowEn[thisYear.weekday - 1]}, Dec 22 at 2:00${nb}PM, '
        'when this asset was created.',
      );
      expect(
        tradeFloorErrorText(en, otherYear),
        'Pick a time on or after Mon, Nov 3, 2025 at 9:05${nb}AM, '
        'when this asset was created.',
      );
    });

    test('하한이 없으면 고정 문구 — ko · en', () async {
      expect(
        tradeFloorErrorText(l, null),
        '자산을 만든 때보다 이른 매매는 적을 수 없어요. 거래 일시를 확인해주세요.',
      );
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        tradeFloorErrorText(en, null),
        "You can't record a trade before this asset was created. Check the trade date.",
      );
    });

    testWidgets(
      '저장 AST_046 — 하한 시각을 실은 글을 짝 아래에, 서버 글 · 맨 위 Callout · 우리 실패 글은 없다',
      (tester) async {
        await _open(tester, _FailingRepo(kTradeBeforeInitCode, _beforeInit));
        await _fillAndSave(tester, l);
        expect(find.byType(FormErrorCallout), findsNothing);
        expect(
          find.descendant(
            of: find.byType(DateTimeFields),
            matching: findPlain(
              tradeFloorErrorText(l, DateTime(2026, 12, 3, 19, 13)),
            ),
          ),
          findsOneWidget,
        );
        expect(findTextContaining('2026-12-03 19:13'), findsNothing);
        expect(findPlain(l.tradeSaveFailed), findsNothing);
        // 시트는 열린 채 쓴 값이 남는다
        expect(_submitButton(l.tradeRecordBuy), findsOneWidget);
      },
    );

    testWidgets('하한이 없으면 고정 문구를 짝 아래에 — 서버 글로 되돌아가지 않는다', (tester) async {
      await _open(
        tester,
        _FailingRepo(kTradeBeforeInitCode, _beforeInit, earliest: null),
      );
      await _fillAndSave(tester, l);
      expect(
        find.descendant(
          of: find.byType(DateTimeFields),
          matching: findPlain(l.tradeFloorErrorNoTime),
        ),
        findsOneWidget,
      );
      expect(findTextContaining('2026-12-03 19:13'), findsNothing);
      expect(find.byType(FormErrorCallout), findsNothing);
    });

    testWidgets('서버 글이 비어 와도 같은 글 — 서버 글을 읽지 않는다', (tester) async {
      await _open(tester, _FailingRepo(kTradeBeforeInitCode, ' '));
      await _fillAndSave(tester, l);
      expect(
        findPlain(tradeFloorErrorText(l, DateTime(2026, 12, 3, 19, 13))),
        findsOneWidget,
      );
      expect(findPlain(l.tradeSaveFailed), findsNothing);
    });

    testWidgets('다른 코드는 지금처럼 서버 글을 띄우지 않는다', (tester) async {
      await _open(tester, _FailingRepo('ASSET_011', '서버 원문'));
      await _fillAndSave(tester, l);
      expect(findPlain(l.tradeSaveFailed), findsOneWidget);
      expect(findTextContaining('서버 원문'), findsNothing);
    });
  });

  testWidgets('③ 머리 보유 수량 — 천 단위 쉼표(목록과 같다)', (tester) async {
    await _open(tester, _FailingRepo('ASSET_011', ''));
    expect(findTextContaining('보유 1,234.5'), findsOneWidget);
    expect(findTextContaining('보유 1234.5'), findsNothing);
  });
}
