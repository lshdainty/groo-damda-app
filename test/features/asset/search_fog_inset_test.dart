// 흐림을 끌 때는 마스크만 걷는다 — 상자 · 안쪽 여백(위 20 · 아래 80) · 스크롤 여유는 그대로(groo-design #290 — scroll-fog.md
// `fog`, searchable-list.md 「끝 흐림은 결과에만」, icon-picker.md 찾기).
//
// 고치기 전에는 `PSearchableListResults(scrollFog: false)` 가 Scroll Fog 대신 맨 SingleChildScrollView 라 여백까지 빠졌고, 종목
// 추가는 결과(흐림 상자) ↔ 0건(안내 + 직접 추가 줄을 묶은 다른 스크롤)으로 바뀔 때 상자가 갈아 끼워져 첫 줄이 20 튀었다. Icon
// Picker 는 찾기 0건에도 흐림을 걸었다.
//
// 그림: `FOG_SHOT_OUT` 폴더에 PNG 와 표시할 자리(JSON)를 쓴다(없으면 건너뜀). `FOG_SHOT_TAG` 가 파일 이름 끝에 붙는다
// (before · after).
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
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/p_icon_picker.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

// iPhone 15 와 같은 논리 크기 · 키보드가 올라온 폰(위 안전 영역 47 · 키보드 300)
const _screen = Size(390, 844);
const _topInset = 47.0;
const _keyboard = 300.0;

// searchable-list.yaml root.gap(검색칸 ↔ 결과 자리) · scroll-fog overlayBody 안쪽 여백(위 20 · 아래 80)
const _gap = 8.0;
const _padTop = 20.0;
const _padBottom = 80.0;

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
Widget _app(Widget home, {List<Override> overrides = const []}) =>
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
          home: home,
        ),
      ),
    );

Future<void> _open(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open, {
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (ctx) =>
              TextButton(onPressed: () => open(ctx), child: const Text('열기')),
        ),
      ),
      overrides: overrides,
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

/// 검색어를 치고 300ms 를 넘겨 보낸 뒤 가라앉힌다.
Future<void> _search(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(EditableText).last, q);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// [target] 을 품은 스크롤 상자(가장 가까운 Scrollable).
ScrollableState _scrollOf(WidgetTester tester, Finder target) =>
    tester.state<ScrollableState>(
      find.ancestor(of: target, matching: find.byType(Scrollable)).first,
    );

/// [target] 을 품은 스크롤 상자의 보이는 자리.
Rect _viewportOf(WidgetTester tester, Finder target) {
  final s = _scrollOf(tester, target);
  final box = s.context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// [target] 위에 걸린 끝 흐림.
Finder _fogOver(Finder target) =>
    find.ancestor(of: target, matching: find.byType(PScrollFogMask));

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    await _loadFonts();
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('Searchable List — 흐림을 꺼도 결과 자리의 상자 · 여백은 그대로', () {
    // 높이가 정해진 자리(시트의 남는 높이와 같다)에 결과 자리를 둔다
    Widget host({required bool scrollFog, int rows = 30}) => _app(
      Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 390,
            height: 500,
            child: PSearchableList(
              children: [
                const PSearchableListInput(
                  autofocus: false,
                  placeholder: '은행 이름 검색',
                  semanticLabel: '검색',
                ),
                PSearchableListResults(
                  semanticLabel: '은행',
                  scrollFog: scrollFog,
                  children: [
                    for (var i = 0; i < rows; i++)
                      PSearchableListItem(value: '$i', title: '은행 $i'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final results = find.byKey(const ValueKey('searchable-list-results'));

    testWidgets('scrollFog: false — 흐림이 없고 위 20 · 아래 80 여백이 남는다', (
      tester,
    ) async {
      await tester.pumpWidget(host(scrollFog: false));
      await tester.pump();
      expect(_fogOver(results), findsNothing, reason: '흐림만 끈다');

      // 위 — 검색칸 ↔ 상자 8, 상자 맨 위 ↔ 첫 줄 20
      final field = tester.getRect(find.byType(PInput));
      final view = _viewportOf(tester, results);
      expect(view.top - field.bottom, _gap);
      expect(
        tester.getRect(results).top - view.top,
        _padTop,
        reason: '위 여백 20',
      );

      // 아래 — 끝까지 내리면 마지막 줄 아래에 80 이 남는다
      final scroll = _scrollOf(tester, results);
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(
        view.bottom - tester.getRect(results).bottom,
        _padBottom,
        reason: '아래 여백 80',
      );
    });

    testWidgets('scrollFog 를 켜고 꺼도 같은 상자 — 첫 줄 y · 스크롤 위치가 그대로', (
      tester,
    ) async {
      await tester.pumpWidget(host(scrollFog: true));
      await tester.pump();
      expect(_fogOver(results), findsOneWidget);
      final scroll = _scrollOf(tester, results);
      final on = tester.getRect(results);

      await tester.pumpWidget(host(scrollFog: false));
      await tester.pump();
      expect(_fogOver(results), findsNothing);
      expect(
        _scrollOf(tester, results),
        same(scroll),
        reason: '상자를 갈아 끼우지 않는다',
      );
      expect(tester.getRect(results).top, on.top, reason: '첫 줄이 튀지 않는다');
    });
  });

  group('종목 추가 — 결과 ↔ 0건에서 줄이 튀지 않는다', () {
    Future<void> openStockAdd(WidgetTester tester) => _open(
      tester,
      (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
      overrides: [
        stockSearchProvider.overrideWith(
          (ref, q) => Future.value(q.startsWith('가나') ? _stocks : const []),
        ),
      ],
    );

    Finder manualRow(String q) => find.byWidgetPredicate(
      (w) => w is PSearchableListItem && w.title == l.assetHoldingAddManual(q),
    );

    testWidgets('키보드를 올린 채 결과 → 0건 → 결과 — 첫 줄은 검색칸 아래 8 + 20, 상자는 같다', (
      tester,
    ) async {
      await openStockAdd(tester);
      await _keyboardUp(tester);

      // 결과 — 첫 줄(첫 종목)
      await _search(tester, '가나');
      final firstStock = findPlain('가나 종목 0');
      expect(firstStock, findsOneWidget);
      final fieldBottom = tester.getRect(find.byType(PInput)).bottom;
      final resultsTop = tester
          .getRect(
            find.ancestor(
              of: firstStock,
              matching: find.byType(PSearchableListItem),
            ),
          )
          .top;
      final box = _scrollOf(tester, firstStock);
      await _shot(
        tester,
        'stock_results',
        marks: {
          '첫 줄': Rect.fromLTRB(0, resultsTop, 390, resultsTop + 1),
          '검색칸 아래': Rect.fromLTRB(0, fieldBottom, 390, fieldBottom + 1),
        },
      );
      expect(resultsTop - fieldBottom, _gap + _padTop, reason: '결과 첫 줄');
      expect(_fogOver(firstStock), findsOneWidget, reason: '결과에는 흐림');

      // 0건 — 첫 줄(안내)이 같은 자리, 같은 상자에서 흐림만 끈다
      await _search(tester, 'zzz');
      final notice = find.byType(PResultSection);
      expect(notice, findsOneWidget);
      expect(manualRow('zzz'), findsOneWidget);
      final zeroTop = tester.getRect(notice).top;
      await _shot(
        tester,
        'stock_zero',
        marks: {
          '첫 줄': Rect.fromLTRB(0, zeroTop, 390, zeroTop + 1),
          '검색칸 아래': Rect.fromLTRB(0, fieldBottom, 390, fieldBottom + 1),
          '직접 추가 줄': tester.getRect(manualRow('zzz')),
        },
      );
      expect(zeroTop, resultsTop, reason: '결과 ↔ 0건에서 첫 줄 y 가 같다(20 튀지 않는다)');
      expect(_fogOver(notice), findsNothing, reason: '0건에는 흐림이 없다');
      expect(
        _scrollOf(tester, notice),
        same(box),
        reason: '결과 ↔ 0건에 스크롤 상자를 갈아 끼우지 않는다',
      );
      // 직접 추가 줄은 키보드 위에 다 보인다
      expect(
        tester.getRect(manualRow('zzz')).bottom,
        lessThanOrEqualTo(_screen.height - _keyboard),
      );

      // 다시 결과 — 그대로 돌아온다
      await _search(tester, '가나다');
      expect(
        tester
            .getRect(
              find.ancestor(
                of: findPlain('가나 종목 0'),
                matching: find.byType(PSearchableListItem),
              ),
            )
            .top,
        resultsTop,
      );
      expect(_scrollOf(tester, findPlain('가나 종목 0')), same(box));
    });
  });

  group('Icon Picker — 찾기 0건에는 흐림이 없다(여백은 그대로)', () {
    Future<void> openIconPicker(WidgetTester tester) => _open(
      tester,
      (ctx) => showPIconPickerSheet(ctx, value: 'coffee', onChanged: (_) {}),
    );

    testWidgets('키보드를 올린 채 0건 — 흐림 없음, 안내는 상자 맨 위 20 아래', (tester) async {
      await openIconPicker(tester);
      await _keyboardUp(tester);
      final panel = find.byType(PIconPickerPanel);
      expect(panel, findsOneWidget);
      // 결과가 있을 때(묶음 격자)는 흐림을 건다
      expect(
        find.descendant(of: panel, matching: find.byType(PScrollFogMask)),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(of: panel, matching: find.byType(EditableText)),
        '유니콘',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final notice = find.byType(PResultSection);
      expect(notice, findsOneWidget);
      final view = _viewportOf(tester, notice);
      final top = tester.getRect(notice).top;
      // 그림에는 걸린 흐림 띠만 표시한다(위 20 · 아래 80 — 걸리지 않았으면 없다). 위 여백 20 은 늘 표시한다
      final fogged = find
          .descendant(of: panel, matching: find.byType(PScrollFogMask))
          .evaluate()
          .isNotEmpty;
      await _shot(
        tester,
        'icon_zero_keyboard',
        marks: {
          '안내': tester.getRect(notice),
          '상자 위': Rect.fromLTRB(view.left, view.top, view.right, view.top + 1),
          if (fogged) ...{
            '흐림 위 20': Rect.fromLTRB(
              view.left,
              view.top,
              view.right,
              view.top + _padTop,
            ),
            '흐림 아래 80': Rect.fromLTRB(
              view.left,
              view.bottom - _padBottom,
              view.right,
              view.bottom,
            ),
          },
        },
      );
      expect(
        find.descendant(of: panel, matching: find.byType(PScrollFogMask)),
        findsNothing,
        reason: '찾기 0건에는 끝 흐림을 걸지 않는다',
      );
      expect(top - view.top, _padTop, reason: '흐림만 끄고 위 여백 20 은 그대로');
      // 지우면 격자 · 흐림이 돌아온다
      await tester.enterText(
        find.descendant(of: panel, matching: find.byType(EditableText)),
        '',
      );
      await tester.pump();
      expect(
        find.descendant(of: panel, matching: find.byType(PScrollFogMask)),
        findsOneWidget,
      );
    });
  });
}
