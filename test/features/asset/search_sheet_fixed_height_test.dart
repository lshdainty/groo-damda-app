// 검색 시트(Searchable List 를 담은 시트)는 처음부터 화면 높이의 90% 로 고정이다(2026-12-04 사용자 결정) — 거르기 · 받는 중 ·
// 0건 · 실패 동안 높이가 바뀌지 않고 검색칸이 제자리다. 손잡이는 없다(스냅 높이가 아니다). 키보드가 올라오면 그 위 · 위 안전
// 영역 아래까지로 줄어들고, 그 안에서도 0건 ↔ 결과에 검색칸이 움직이지 않는다.
//
// 고치기 전에는 시트가 내용만큼이라 종목 추가 200% 에서 0건 ↔ 결과가 바뀔 때마다 검색칸이 화면 높이의 약 13% 만큼 오르내렸다.
//
// 그림: `SHEET_SHOT_OUT` 폴더에 상태별 PNG 와 표시할 자리(JSON)를 쓴다(없으면 건너뜀). `SHEET_SHOT_TAG` 가 파일 이름 끝에 붙는다
// (before · after).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/card_product_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/institution_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/watch_actions.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

// iPhone 15 와 같은 논리 크기
const _screen = Size(390, 844);
const _full = 844 * 0.9;

// 키보드가 올라온 폰 — 위 안전 영역 47 · 키보드 300. 시트 한도는 844 − 300 − 47 = 497(90% 보다 작다)
const _topInset = 47.0;
const _keyboard = 300.0;
const _withKeyboard = 844 - _keyboard - _topInset;

final _stocks = [
  for (var i = 0; i < 12; i++)
    StockMasterItem(
      countryCode: 'KR',
      marketCode: 'KOSPI',
      symbol: '00010$i',
      nameKr: '가나 종목 $i',
      securityType: 'STOCK',
      currency: 'KRW',
    ),
];

final _sheet = find.byKey(const ValueKey('p-bottom-sheet-root'));
final _handle = find.byKey(const ValueKey('p-bottom-sheet-handle'));

// ── 그림 ───────────────────────────────────────────────────────
final _shotKey = GlobalKey();
final _shotOut = Platform.environment['SHEET_SHOT_OUT'];
final _shotTag = Platform.environment['SHEET_SHOT_TAG'] ?? 'now';

/// 그림 한 장 — 표시할 자리([marks] — 이름 → 자리)의 사각형(논리 px)을 옆 JSON 에 적는다(표시는 그리는 도구가 한다).
Future<void> _shot(
  WidgetTester tester,
  String name, {
  Map<String, Finder> marks = const {},
}) async {
  final out = _shotOut;
  if (out == null) return;
  Directory(out).createSync(recursive: true);
  final file = '${name}_$_shotTag';
  final rects = <String, List<double>>{
    for (final MapEntry(key: label, value: f) in marks.entries)
      if (f.evaluate().isNotEmpty)
        label: () {
          final r = tester.getRect(f.first);
          return [r.left, r.top, r.right, r.bottom];
        }(),
  };
  await tester.runAsync(() async {
    final r =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await r.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File('$out/$file.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
  File('$out/$file.json').writeAsStringSync(
    jsonEncode({
      'scale': 2,
      'sheet': [tester.getRect(_sheet).top, tester.getRect(_sheet).height],
      'marks': rects,
    }),
  );
}

Future<void> _loadFonts() async {
  await loadRealFonts();
  if (_shotOut == null) return;
  const pkg = 'packages/lucide_icons_flutter';
  final fonts = {
    'Lucide': 'assets/lucide.ttf',
    for (final w in [100, 200, 300, 400, 500, 600])
      'Lucide$w': 'assets/build_font/LucideVariable-w$w.ttf',
  };
  for (final MapEntry(key: family, value: asset) in fonts.entries) {
    final bytes = await rootBundle.load('$pkg/$asset');
    await (FontLoader('$pkg/$family')..addFont(Future.value(bytes))).load();
  }
}

// ── 띄우기 ─────────────────────────────────────────────────────
Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open, {
  List<Override> overrides = const [],
  double scale = 1,
}) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: RepaintBoundary(
        key: _shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => open(ctx),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findPlain('열기'));
  await tester.pumpAndSettle();
}

Future<void> _keyboardUp(WidgetTester tester) async {
  tester.view.padding = const FakeViewPadding(top: _topInset);
  tester.view.viewPadding = const FakeViewPadding(top: _topInset);
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
  await tester.pumpAndSettle();
}

/// 시트 높이 · 검색칸 위치 한 벌.
typedef _Frame = ({double height, double top, double field});

_Frame _frame(WidgetTester tester, {Finder? field}) {
  final sheet = tester.getRect(_sheet);
  return (
    height: sheet.height,
    top: sheet.top,
    field: tester.getTopLeft(field ?? find.byType(TextField).last).dy,
  );
}

/// 모든 상태에서 시트 높이 · 위치 · 검색칸 위치가 같고, 높이는 [height] 다.
void _expectSteady(Map<String, _Frame> frames, double height) {
  final first = frames.entries.first;
  for (final MapEntry(key: state, value: f) in frames.entries) {
    expect(
      f.height,
      moreOrLessEquals(height, epsilon: 0.5),
      reason: '$state — 시트는 처음부터 고정 높이다',
    );
    expect(
      f.top,
      moreOrLessEquals(first.value.top, epsilon: 0.01),
      reason: '$state — 시트 윗변이 ${first.key} 와 같다',
    );
    expect(
      f.field,
      moreOrLessEquals(first.value.field, epsilon: 0.01),
      reason: '$state — 검색칸이 ${first.key} 와 같은 자리다',
    );
  }
}

Future<void> _search(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(TextField).last, q);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
    await _loadFonts();
  });

  // 서버 검색 — '가나' 는 결과, '기다림' 은 응답이 오지 않는다(받는 중), 그 밖은 0건
  List<Override> stockOverrides(Completer<List<StockMasterItem>> gate) => [
    stockSearchProvider.overrideWith((ref, q) {
      if (q == '가나') return Future.value(_stocks);
      if (q == '기다림') return gate.future;
      return Future.value(const <StockMasterItem>[]);
    }),
  ];

  group('종목 추가 — 0건 ↔ 결과 · 받는 중에 높이와 검색칸이 그대로다', () {
    for (final scale in [1.0, 2.0]) {
      final pct = (scale * 100).round();
      testWidgets('글자 $pct%', (tester) async {
        final gate = Completer<List<StockMasterItem>>();
        await _pump(
          tester,
          (ctx) =>
              showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
          overrides: stockOverrides(gate),
          scale: scale,
        );
        final frames = <String, _Frame>{'열림': _frame(tester)};
        await _shot(
          tester,
          'stockadd_1_open_$pct',
          marks: {'검색칸': find.byType(TextField).last},
        );
        await _search(tester, '가나');
        expect(findPlain('가나 종목 0'), findsOneWidget);
        frames['결과'] = _frame(tester);
        await _shot(
          tester,
          'stockadd_2_results_$pct',
          marks: {
            '검색칸': find.byType(TextField).last,
            '직접 추가': findPlain(l.assetHoldingAddManual('가나')),
          },
        );
        await _search(tester, 'zzz');
        expect(findPlain(l.assetSearchEmpty('zzz')), findsOneWidget);
        frames['0건'] = _frame(tester);
        await _shot(
          tester,
          'stockadd_3_empty_$pct',
          marks: {
            '검색칸': find.byType(TextField).last,
            '직접 추가': findPlain(l.assetHoldingAddManual('zzz')),
          },
        );
        await _search(tester, '가나');
        frames['다시 결과'] = _frame(tester);
        await tester.enterText(find.byType(TextField).last, '기다림');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 1100));
        expect(find.byType(PSearchableListSkeleton), findsOneWidget);
        frames['받는 중'] = _frame(tester);
        gate.complete(const []);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        _expectSteady(frames, _full);
        expect(_handle, findsNothing, reason: '손잡이는 없다(스냅 높이가 아니다)');
      });
    }
  });

  group('종목 추가 — 키보드가 올라와도 0건 ↔ 결과에 검색칸이 그대로다', () {
    for (final scale in [1.0, 2.0]) {
      final pct = (scale * 100).round();
      testWidgets('글자 $pct%', (tester) async {
        final gate = Completer<List<StockMasterItem>>();
        await _pump(
          tester,
          (ctx) =>
              showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
          overrides: stockOverrides(gate),
          scale: scale,
        );
        await _keyboardUp(tester);
        final frames = <String, _Frame>{'열림': _frame(tester)};
        await _shot(
          tester,
          'stockadd_kb_1_open_$pct',
          marks: {'검색칸': find.byType(TextField).last},
        );
        await _search(tester, '가나');
        frames['결과'] = _frame(tester);
        await _shot(
          tester,
          'stockadd_kb_2_results_$pct',
          marks: {'검색칸': find.byType(TextField).last},
        );
        await _search(tester, 'zzz');
        frames['0건'] = _frame(tester);
        final field = tester.getRect(find.byType(TextField).last);
        final empty = tester.getRect(findPlain(l.assetSearchEmpty('zzz')));
        await _shot(
          tester,
          'stockadd_kb_3_empty_$pct',
          marks: {
            '검색칸': find.byType(TextField).last,
            '0건 안내': findPlain(l.assetSearchEmpty('zzz')),
          },
        );

        // 0건 안내는 검색칸 바로 아래 — 키보드 위에서 보인다(세로 가운데가 아니다)
        expect(empty.top, greaterThanOrEqualTo(field.bottom));
        expect(empty.bottom, lessThanOrEqualTo(844 - _keyboard));
        expect(tester.takeException(), isNull);
        _expectSteady(frames, _withKeyboard);
        expect(
          frames['열림']!.top,
          moreOrLessEquals(_topInset, epsilon: 0.5),
          reason: '키보드가 올라오면 위 안전 영역 아래까지 선다',
        );
      });
    }
  });

  group('다른 검색 시트도 처음부터 90% 고정이다', () {
    testWidgets('기관 고르기 — 열림 ↔ 0건', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: false,
          current: null,
        ).then((_) {}),
      );
      final frames = <String, _Frame>{'열림': _frame(tester)};
      await tester.enterText(find.byType(TextField).last, '없는기관');
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchEmpty('없는기관')), findsOneWidget);
      frames['0건'] = _frame(tester);
      _expectSteady(frames, _full);
      expect(_handle, findsNothing);
    });

    testWidgets('카드 상품 — 결과 ↔ 0건 · 실패', (tester) async {
      var fail = false;
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith((ref, key) async {
            if (fail) throw Exception('x');
            final items = [
              if (key.keyword == null || key.keyword!.isEmpty)
                for (var i = 1; i <= 3; i++)
                  CardCatalogSummary(
                    rowId: i,
                    cardName: '예시 카드 $i',
                    cardType: 'CREDIT',
                    isDiscontinued: 'N',
                  ),
            ];
            return CardCatalogPage(
              content: items,
              totalElements: items.length,
              totalPages: 1,
              number: 0,
              size: 40,
              first: true,
              last: true,
              empty: items.isEmpty,
            );
          }),
        ],
      );
      final frames = <String, _Frame>{'결과': _frame(tester)};
      await _search(tester, '없는카드');
      expect(findPlain(l.assetSearchEmpty('없는카드')), findsOneWidget);
      frames['0건'] = _frame(tester);
      fail = true;
      await _search(tester, '실패');
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      frames['실패'] = _frame(tester);
      _expectSteady(frames, _full);
      expect(_handle, findsNothing);
    });

    testWidgets('증권 종목 찾기 — 빈 검색어 ↔ 0건 ↔ 결과', (tester) async {
      final gate = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockSearchSheet(ctx, onPick: (_) {}),
        overrides: stockOverrides(gate),
      );
      final frames = <String, _Frame>{'열림': _frame(tester)};
      await _search(tester, 'zzz');
      frames['0건'] = _frame(tester);
      await _search(tester, '가나');
      expect(findPlain('가나 종목 0'), findsOneWidget);
      frames['결과'] = _frame(tester);
      _expectSteady(frames, _full);
      expect(_handle, findsNothing);
    });
  });

  // 내역 추가 시트 안 한 단계 — 시트를 고정 높이로 열 수 없어 본문 높이를 같은 셈으로 잰다
  testWidgets('프리셋 모두 보기 — 결과 ↔ 0건에 높이와 검색칸이 그대로다', (tester) async {
    const cat = ExpenseCategory(
      rowId: 5,
      categoryName: '식비',
      expenseType: 'EXPENSE',
      sortOrder: 0,
      icon: 'utensils',
      color: '#2c70bf',
    );
    await _pump(
      tester,
      (ctx) async => showAddTxSheet(ctx),
      overrides: [
        categoriesProvider.overrideWith((ref) async => [cat]),
        assetsProvider.overrideWith((ref) async => []),
        presetListProvider.overrideWith(
          (ref) async => [
            for (var i = 0; i < 9; i++)
              ExpenseTemplate(
                rowId: i + 1,
                templateName: '지출$i',
                expenseType: 'EXPENSE',
                categoryRowId: 5,
                useCount: 100 - i,
              ),
          ],
        ),
      ],
    );
    await tester.ensureVisible(findText(l.txfShowAll));
    await tester.pumpAndSettle();
    await tester.tap(findText(l.txfShowAll));
    await tester.pumpAndSettle();
    final step = find.byKey(const ValueKey('tx-sub-preset-all'));
    final field = find.descendant(of: step, matching: find.byType(TextField));
    final frames = <String, _Frame>{'결과': _frame(tester, field: field)};
    await tester.enterText(field, '없는프리셋');
    await tester.pumpAndSettle();
    expect(findPlain(l.assetSearchEmpty('없는프리셋')), findsOneWidget);
    frames['0건'] = _frame(tester, field: field);
    _expectSteady(frames, _full);
  });
}
