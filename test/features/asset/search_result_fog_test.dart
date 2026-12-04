// 검색 시트의 끝 흐림은 결과가 있을 때만 건다(groo-design #288 — searchable-list.md 「끝 흐림은 결과에만」). 받는 동안 남긴
// 이전 결과와 줄 스켈레톤도 결과 자리에 줄이 있는 것이라 그대로 걸고, 0건 · 실패(안내 + 그 아래 "직접 추가" 줄)에는 걸지 않는다 —
// 앱은 그 자리에서 `PSearchableListResults(scrollFog: false)` 다.
//
// 고치기 전에는 종목 추가가 0건 · 실패에도 늘 `scrollFog: true` 였고(키보드가 올라와 결과 자리가 짧아지면 직접 추가 줄이 아래
// 흐림 80 에 걸리는 짜임 — 웹 iPhone Safari 실측), 줄 스켈레톤에는 흐림이 없어 이전 결과(흐림) → 스켈레톤(흐림 없음)으로 바뀔
// 때 흐림이 사라지고 줄이 20 올라갔다.
//
// 그림: `FOG_SHOT_OUT` 폴더에 PNG 와 표시할 자리(JSON)를 쓴다(없으면 건너뜀). `FOG_SHOT_TAG` 가 파일 이름 끝에 붙는다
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
import 'package:groo_damda_app/features/asset/presentation/pickers/card_product_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/institution_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_pick_sheet.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/watch_actions.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

// iPhone 15 와 같은 논리 크기 · 키보드가 올라온 폰(위 안전 영역 47 · 키보드 300)
const _screen = Size(390, 844);
const _topInset = 47.0;
const _keyboard = 300.0;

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

CardCatalogPage _page(List<CardCatalogSummary> content) => CardCatalogPage(
  content: content,
  totalElements: content.length,
  totalPages: 1,
  number: 0,
  size: 40,
  first: true,
  last: true,
  empty: content.isEmpty,
);

// ── 그림 ───────────────────────────────────────────────────────
final _shotKey = GlobalKey();
final _shotOut = Platform.environment['FOG_SHOT_OUT'];
final _shotTag = Platform.environment['FOG_SHOT_TAG'] ?? 'now';

/// 그림 한 장 — 표시할 자리([marks] — 이름 → 사각형, 논리 px)를 옆 JSON 에 적는다(표시는 그리는 도구가 한다).
Future<void> _shot(
  WidgetTester tester,
  String name, {
  Map<String, Rect> marks = const {},
}) async {
  final out = _shotOut;
  if (out == null) return;
  Directory(out).createSync(recursive: true);
  final file = '${name}_$_shotTag';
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
      'marks': {
        for (final MapEntry(key: label, value: r) in marks.entries)
          label: [r.left, r.top, r.right, r.bottom],
      },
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// 검색어를 치고 300ms 를 넘겨 보낸다. 응답이 바로 오는 자리면 가라앉을 때까지.
Future<void> _search(
  WidgetTester tester,
  String q, {
  bool settle = true,
}) async {
  await tester.enterText(find.byType(TextField).last, q);
  await tester.pump(const Duration(milliseconds: 400));
  if (settle) await tester.pumpAndSettle();
}

// ── 흐림 재기 ───────────────────────────────────────────────────
final _anyFog = find.byType(PScrollFogMask);

/// [target] 위에 걸린 끝 흐림(조상 [PScrollFogMask]).
Finder _fogOver(Finder target) =>
    find.ancestor(of: target, matching: find.byType(PScrollFogMask));

/// 결과 목록마다 부르는 쪽이 건 흐림 값.
List<bool> _resultsFogFlags(WidgetTester tester) => [
  for (final w in tester.widgetList<PSearchableListResults>(
    find.byType(PSearchableListResults),
  ))
    w.scrollFog,
];

/// [target] 이 끝 흐림의 위 · 아래 띠(위 20 · 아래 80)에 들지 않는다 — 걸린 흐림이 있으면 그 띠와 겹치지 않는지 잰다.
void _expectClearOfFog(WidgetTester tester, Finder target, String reason) {
  final rect = tester.getRect(target);
  for (final e in _fogOver(target).evaluate()) {
    final mask = e.widget as PScrollFogMask;
    final box = tester.getRect(find.byWidget(mask));
    final top = Rect.fromLTRB(
      box.left,
      box.top,
      box.right,
      box.top + mask.start,
    );
    final bottom = Rect.fromLTRB(
      box.left,
      box.bottom - mask.end,
      box.right,
      box.bottom,
    );
    expect(
      rect.overlaps(top) || rect.overlaps(bottom),
      isFalse,
      reason: '$reason — 흐림 띠($top · $bottom)가 $rect 를 덮는다',
    );
  }
}

/// 결과 목록 아래 흐림 띠 — 그림에 표시한다.
Rect? _bottomFogBand(WidgetTester tester) {
  final masks = find.descendant(
    of: find.byType(PSearchableListResults),
    matching: _anyFog,
  );
  if (masks.evaluate().isEmpty) return null;
  final mask = tester.widget<PScrollFogMask>(masks.first);
  final box = tester.getRect(masks.first);
  return Rect.fromLTRB(box.left, box.bottom - mask.end, box.right, box.bottom);
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    await _loadFonts();
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  Future<void> openStockAdd(
    WidgetTester tester,
    Future<List<StockMasterItem>> Function(String q) search,
  ) => _pump(
    tester,
    (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
    overrides: [
      stockSearchProvider.overrideWith(
        (ref, q) => q.isEmpty ? Future.value(const []) : search(q),
      ),
    ],
  );

  Finder manualRow(String q) => find.byWidgetPredicate(
    (w) => w is PSearchableListItem && w.title == l.assetHoldingAddManual(q),
  );

  group('종목 추가 — 0건 · 실패에는 흐림이 없다', () {
    testWidgets('키보드를 올린 채 0건이면 직접 추가 줄이 흐림에 덮이지 않는다', (tester) async {
      await openStockAdd(tester, (_) async => const []);
      await _keyboardUp(tester);
      await _search(tester, 'zzz');
      expect(findPlain(l.assetSearchEmpty('zzz')), findsOneWidget);
      final row = manualRow('zzz');
      expect(row, findsOneWidget);
      await _shot(
        tester,
        'stock_zero_keyboard',
        marks: {'직접 추가 줄': tester.getRect(row)},
      );

      expect(
        _resultsFogFlags(tester),
        [false],
        reason: '0건 자리는 PSearchableListResults(scrollFog: false) 다',
      );
      expect(_fogOver(row), findsNothing, reason: '직접 추가 줄 위에 흐림이 없다');
      expect(_anyFog, findsNothing, reason: '0건 자리에는 흐림을 걸지 않는다');
      _expectClearOfFog(tester, row, '직접 추가 줄');
      // 키보드 위에 다 보인다
      expect(tester.getRect(row).bottom, lessThanOrEqualTo(844 - _keyboard));
    });

    testWidgets('실패여도 직접 추가 줄에 흐림이 없다', (tester) async {
      await openStockAdd(tester, (_) async => throw Exception('x'));
      await _keyboardUp(tester);
      await _search(tester, 'zzz');
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      final row = manualRow('zzz');
      expect(row, findsOneWidget);
      expect(_resultsFogFlags(tester), [false]);
      expect(_anyFog, findsNothing);
      _expectClearOfFog(tester, row, '직접 추가 줄');
    });
  });

  group('종목 추가 — 결과 · 이전 결과 · 줄 스켈레톤에는 흐림이 있다', () {
    testWidgets('결과가 있으면 흐림을 건다(키보드를 올려도 그대로)', (tester) async {
      await openStockAdd(tester, (_) async => _stocks);
      await _keyboardUp(tester);
      await _search(tester, '가나');
      expect(_resultsFogFlags(tester), [true]);
      final fog = find.descendant(
        of: find.byType(PSearchableListResults),
        matching: _anyFog,
      );
      expect(fog, findsOneWidget);
      final mask = tester.widget<PScrollFogMask>(fog);
      expect((mask.start, mask.end), (20, 80));
      await _shot(
        tester,
        'stock_results_keyboard',
        marks: {'아래 흐림 80': _bottomFogBand(tester)!},
      );
    });

    testWidgets('받는 동안 남긴 이전 결과에도 흐림을 건다', (tester) async {
      final pending = Completer<List<StockMasterItem>>();
      await openStockAdd(
        tester,
        (q) => q == '가나' ? Future.value(_stocks) : pending.future,
      );
      await _search(tester, '가나');
      // 다음 검색어를 보내 받는 중 — 1초까지 이전 결과를 둔다
      await _search(tester, '가나다', settle: false);
      await tester.pump(const Duration(milliseconds: 200));
      final previous = findPlain('가나 종목 0');
      expect(previous, findsOneWidget);
      expect(_fogOver(previous), findsOneWidget, reason: '이전 결과는 결과처럼 흐림');
      // 정리 — 응답이 와야 반짝임 · 시계가 멈춘다
      pending.complete(_stocks);
      await tester.pumpAndSettle();
    });

    testWidgets('줄 스켈레톤에 흐림을 걸고, 10초 실패로 바뀌면 걷는다', (tester) async {
      final pending = Completer<List<StockMasterItem>>();
      await openStockAdd(tester, (_) => pending.future);
      await _search(tester, '가나', settle: false);
      await tester.pump(const Duration(milliseconds: 1200));
      final skeleton = find.byKey(const ValueKey('searchable-list-skeleton'));
      expect(skeleton, findsOneWidget);
      final fog = _fogOver(skeleton);
      await _shot(
        tester,
        'stock_skeleton',
        marks: {
          '첫 줄': tester.getRect(
            find.byKey(const ValueKey('searchable-list-skeleton-row-0')),
          ),
          if (fog.evaluate().isNotEmpty)
            '아래 흐림 80': () {
              final box = tester.getRect(fog.first);
              return Rect.fromLTRB(
                box.left,
                box.bottom - 80,
                box.right,
                box.bottom,
              );
            }(),
        },
      );
      expect(fog, findsOneWidget, reason: '줄 스켈레톤도 결과처럼 흐림');
      final mask = tester.widget<PScrollFogMask>(fog);
      expect((mask.start, mask.end), (20, 80));

      // 10초 — 실패 안내로 바뀌면 흐림이 없다(직접 추가 줄은 받는 동안 없다)
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 400));
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '10초 실패 안내에는 흐림을 걸지 않는다');
      pending.complete(const []);
      await tester.pumpAndSettle();
    });
  });

  group('다른 검색 시트도 같다', () {
    testWidgets('카드 상품 — 결과 · 줄 스켈레톤엔 흐림, 0건 · 실패엔 없음', (tester) async {
      final pending = Completer<CardCatalogPage>();
      var mode = 'results';
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith((ref, key) async {
            switch (mode) {
              case 'empty':
                return _page(const []);
              case 'fail':
                throw Exception('x');
              case 'wait':
                return pending.future;
            }
            return _page([
              const CardCatalogSummary(
                rowId: 1,
                cardName: '예시 카드',
                cardType: 'CREDIT',
                company: CardCompany(name: '숲빛카드'),
                isDiscontinued: 'N',
              ),
            ]);
          }),
        ],
      );
      expect(_resultsFogFlags(tester), [true]);
      expect(_anyFog, findsOneWidget);

      mode = 'empty';
      await _search(tester, 'zzz');
      expect(findPlain(l.assetSearchEmpty('zzz')), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '0건');

      mode = 'fail';
      await _search(tester, 'yyy');
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '실패');

      mode = 'wait';
      await _search(tester, 'xxx', settle: false);
      await tester.pump(const Duration(milliseconds: 1200));
      final skeleton = find.byKey(const ValueKey('searchable-list-skeleton'));
      expect(_fogOver(skeleton), findsOneWidget, reason: '줄 스켈레톤');
      pending.complete(_page(const []));
      await tester.pumpAndSettle();
    });

    testWidgets('종목 찾기 — 결과 · 줄 스켈레톤엔 흐림, 0건 · 실패엔 없음', (tester) async {
      final pending = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockSearchSheet(ctx, onPick: (_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async {
            if (q == '가나') return _stocks;
            if (q == 'zzz') return const [];
            if (q == 'yyy') throw Exception('x');
            return pending.future;
          }),
        ],
      );
      await _search(tester, '가나');
      expect(_resultsFogFlags(tester), [true]);
      expect(_anyFog, findsOneWidget);

      await _search(tester, 'zzz');
      expect(findPlain(l.stocksSearchNoResults('zzz')), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '0건');

      await _search(tester, 'yyy');
      expect(findPlain(l.stocksFailSearch), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '실패');

      await _search(tester, 'xxx', settle: false);
      await tester.pump(const Duration(milliseconds: 1200));
      final skeleton = find.byKey(const ValueKey('searchable-list-skeleton'));
      expect(_fogOver(skeleton), findsOneWidget, reason: '줄 스켈레톤');
      pending.complete(const []);
      await tester.pumpAndSettle();
    });

    testWidgets('기관 — 결과엔 흐림, 0건엔 없음', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: false,
          current: null,
        ).then((_) {}),
      );
      expect(_anyFog, findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '없는기관');
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchEmpty('없는기관')), findsOneWidget);
      expect(_anyFog, findsNothing);
    });

    testWidgets('프리셋 모두 보기 — 줄 스켈레톤 · 결과엔 흐림, 0건엔 없음', (tester) async {
      tester.view.physicalSize = _screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final categories = Completer<List<ExpenseCategory>>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoriesProvider.overrideWith((ref) => categories.future),
          ],
          child: MaterialApp(
            theme: GrooTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ko'),
            home: Scaffold(
              body: SizedBox(
                height: 600,
                child: PresetPickBody(
                  presets: const [
                    ExpenseTemplate(
                      rowId: 1,
                      templateName: '점심',
                      expenseType: 'EXPENSE',
                    ),
                  ],
                  onPick: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1200));
      expect(
        find.byKey(const ValueKey('preset-pick-skeleton')),
        findsOneWidget,
        reason: '카테고리를 받는 동안 줄 스켈레톤에 흐림',
      );
      expect(_anyFog, findsOneWidget);

      categories.complete(const []);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('preset-pick-results')), findsOneWidget);
      expect(_anyFog, findsOneWidget, reason: '결과');

      await tester.enterText(find.byType(TextField).last, '없는이름');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('preset-pick-empty')), findsOneWidget);
      expect(_anyFog, findsNothing, reason: '0건');
    });
  });
}
