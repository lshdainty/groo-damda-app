// 고르기 시트의 검색 실패 — 저장소가 실패하면(오프라인 · 10초 한도) 0건 안내가 아니라 실패 + [다시 시도]를 보이고, 다시
// 시도로 회복하고, 실패한 시트를 닫았다 다시 열면 새로 요청한다(QA A1 · 카드 상품 실패 남음).
//
// provider 를 통째로 덮지 않고 저장소만 덮는다 — provider 가 오류를 삼키면(옛 `stockSearchProvider`) 시트가 실패 갈래를 탈
// 수 없다는 것을 이 시험이 잡는다. provider 를 덮는 시험(asset_pickers_test)은 그 층을 건너뛰어 놓쳤다.
//
// 그림: `PICKER_SHOT_OUT` 폴더에 상태별 PNG 와 표시할 자리(JSON)를 쓴다(없으면 건너뜀). 실제 글꼴(Pretendard · Lucide)로
// 그린다. `PICKER_SHOT_TAG` 가 파일 이름 끝에 붙는다(before · after).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/card_product_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/data/card_repository.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/data/stocks_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _stocks = [
  StockMasterItem(
    countryCode: 'US',
    marketCode: 'NASDAQ',
    symbol: 'MSFT',
    nameKr: '마이크로소프트',
    nameEn: 'Microsoft',
    securityType: 'STOCK',
    currency: 'USD',
  ),
];

const _card = CardCatalogSummary(
  rowId: 1,
  cardName: '윤슬 카드',
  cardType: 'CREDIT',
  isDiscontinued: 'N',
);

/// 와이파이 · 데이터를 끈 채 보낸 요청 — dio 가 내는 그대로.
DioException _offline(String path) => DioException(
  requestOptions: RequestOptions(path: path),
  type: DioExceptionType.connectionError,
  error: const SocketException('Failed host lookup: api.hangroo.io'),
);

/// 읽기 10초 한도(dio receiveTimeout)를 넘긴 요청.
DioException _timeout(String path) => DioException(
  requestOptions: RequestOptions(path: path),
  type: DioExceptionType.receiveTimeout,
);

class _StockRepo extends StocksRepository {
  _StockRepo() : super(Dio());

  final asked = <String>[];
  Object? failWith;
  Duration delay = Duration.zero;

  @override
  Future<List<StockMasterItem>> searchStocks(
    String keyword, {
    int size = 8,
  }) async {
    asked.add(keyword);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final e = failWith;
    if (e != null) throw e;
    return _stocks;
  }
}

class _CardRepo extends CardRepository {
  _CardRepo() : super(Dio());

  int asked = 0;
  Object? failWith;

  @override
  Future<CardCatalogPage> searchPage({
    String? keyword,
    String? cardType,
    String? benefitType,
    bool? includeDiscontinued,
    int page = 0,
    int size = 30,
  }) async {
    asked++;
    final e = failWith;
    if (e != null) throw e;
    return const CardCatalogPage(
      content: [_card],
      totalElements: 1,
      totalPages: 1,
      number: 0,
      size: 40,
      first: true,
      last: true,
      empty: false,
    );
  }
}

final _shotKey = GlobalKey();
final _shotOut = Platform.environment['PICKER_SHOT_OUT'];
final _shotTag = Platform.environment['PICKER_SHOT_TAG'] ?? 'now';

/// 그림 한 장 — 표시할 자리([mark])가 있으면 그 사각형(논리 px)과 글을 옆 JSON 에 적는다(표시는 그리는 도구가 한다).
Future<void> _shot(
  WidgetTester tester,
  String name, {
  Finder? mark,
  String? note,
}) async {
  final out = _shotOut;
  if (out == null) return;
  Directory(out).createSync(recursive: true);
  final file = '${name}_$_shotTag';
  Rect? rect;
  if (mark != null && mark.evaluate().isNotEmpty) {
    rect = tester.getRect(mark.first);
  }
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
      'note': ?note,
      if (rect != null) 'rect': [rect.left, rect.top, rect.right, rect.bottom],
    }),
  );
}

Future<void> _loadShotFonts() async {
  if (_shotOut == null) return;
  await loadRealFonts();
  // 아이콘 글꼴 — 기본 'Lucide' 와 굵기판(실패 안내의 circleAlert300 은 'Lucide300')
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

Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open, {
  required List<Object> repos,
  Locale locale = const Locale('ko'),
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      // 앱과 같다 — Riverpod 의 기본 재시도(최대 10회)를 끈다(session_scope.dart)
      retry: appProviderRetry,
      overrides: [
        for (final r in repos)
          if (r is StocksRepository)
            stocksRepositoryProvider.overrideWith((ref) async => r)
          else if (r is CardRepository)
            cardRepositoryProvider.overrideWith((ref) async => r),
      ],
      child: RepaintBoundary(
        key: _shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () => open(ctx),
                  child: const Text('열기'),
                ),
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

/// 검색어를 치고 300ms 를 넘겨 서버로 보낸다.
Future<void> _search(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(TextField), q);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  late AppLocalizations ko;
  late AppLocalizations en;
  setUpAll(() async {
    ko = await AppLocalizations.delegate.load(const Locale('ko'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
    await _loadShotFonts();
  });

  group('종목 추가 — 실패는 0건이 아니다(A1)', () {
    testWidgets('오프라인(Failed host lookup)이면 실패 + 다시 시도, 0건 안내가 아니다', (
      tester,
    ) async {
      final repo = _StockRepo()..failWith = _offline('/stocks');
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        repos: [repo],
        locale: const Locale('en'),
      );
      await _search(tester, 'msft');
      await tester.pumpAndSettle();
      await _shot(
        tester,
        'stockadd_offline',
        mark: find.byWidgetPredicate(
          (w) => w is PSearchableListEmpty || w is PSearchableListError,
        ),
        note: 'Offline (Failed host lookup)',
      );
      expect(repo.asked, ['msft']);
      expect(findPlain(en.assetSearchEmpty('msft')), findsNothing);
      expect(findPlain(en.assetSearchFailed), findsOneWidget);
      expect(findPlain(en.actionRetry), findsOneWidget);
      // 실패해도 손으로 더할 길은 남는다(지시서 20)
      expect(findPlain(en.assetHoldingAddManual('msft')), findsOneWidget);
    });

    testWidgets('10초 한도를 넘기면 실패 + 다시 시도, 0건 안내가 아니다', (tester) async {
      final repo = _StockRepo()
        ..delay = const Duration(seconds: 10)
        ..failWith = _timeout('/stocks');
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        repos: [repo],
      );
      await _search(tester, '현대');
      // 받는 동안 — 실패가 아니다
      await tester.pump(const Duration(seconds: 6));
      expect(findPlain(ko.assetSearchFailed), findsNothing);
      // 10초 — 한도를 넘겼다
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _shot(
        tester,
        'stockadd_timeout10s',
        mark: find.byWidgetPredicate(
          (w) => w is PSearchableListEmpty || w is PSearchableListError,
        ),
        note: '10초 시간 초과',
      );
      expect(findPlain(ko.assetSearchEmpty('현대')), findsNothing);
      expect(findPlain(ko.assetSearchFailed), findsOneWidget);
      expect(findPlain(ko.actionRetry), findsOneWidget);
    });

    testWidgets('다시 시도로 회복한다 — 새로 요청해 결과를 보인다', (tester) async {
      final repo = _StockRepo()..failWith = _offline('/stocks');
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        repos: [repo],
      );
      await _search(tester, 'msft');
      await tester.pumpAndSettle();
      expect(findPlain(ko.assetSearchFailed), findsOneWidget);
      repo.failWith = null;
      await tester.tap(findPlain(ko.actionRetry));
      await tester.pumpAndSettle();
      expect(repo.asked, ['msft', 'msft']);
      expect(findPlain(ko.assetSearchFailed), findsNothing);
      expect(findPlain('마이크로소프트'), findsOneWidget);
    });

    testWidgets('실패한 시트를 닫았다 다시 열면 새로 요청한다', (tester) async {
      final repo = _StockRepo()..failWith = _offline('/stocks');
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        repos: [repo],
      );
      await _search(tester, 'msft');
      await tester.pumpAndSettle();
      expect(findPlain(ko.assetSearchFailed), findsOneWidget);
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      repo.failWith = null;
      await tester.tap(findPlain('열기'));
      await tester.pumpAndSettle();
      await _search(tester, 'msft');
      await tester.pumpAndSettle();
      expect(repo.asked, ['msft', 'msft']);
      expect(findPlain(ko.assetSearchFailed), findsNothing);
      expect(findPlain('마이크로소프트'), findsOneWidget);
    });
  });

  group('카드 상품 — 실패가 남지 않는다', () {
    testWidgets('오프라인 실패 뒤 망을 되살려 다시 열면 새로 요청하고 실패가 바로 뜨지 않는다', (tester) async {
      final repo = _CardRepo()..failWith = _offline('/card-catalogs');
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        repos: [repo],
      );
      expect(repo.asked, 1);
      expect(findPlain(ko.assetSearchFailed), findsOneWidget);
      // 닫는다 → 망을 되살린다 → 다시 연다
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      repo.failWith = null;
      await tester.tap(findPlain('열기'));
      // 시트가 떠오르는 첫 프레임 — 요청 없이 실패를 꺼내 보이지 않는다
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(
        tester,
        'cardproduct_reopen',
        mark: find.byType(PSearchableListError).evaluate().isNotEmpty
            ? find.byType(PSearchableListError)
            : find.byType(PSearchableListResults),
        note: '오프라인 실패 뒤 망을 되살려 다시 엶',
      );
      expect(repo.asked, 2, reason: '다시 열면 새로 요청한다');
      expect(findPlain(ko.assetSearchFailed), findsNothing);
      await tester.pumpAndSettle();
      expect(findPlain(_card.cardName), findsOneWidget);
    });
  });
}
