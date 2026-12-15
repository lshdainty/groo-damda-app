// 고르기 시트 셋(I-17 18 ~ 20) — 기관 · 카드 상품 · 종목 추가. 검색칸 초점 · 거르기 · 고르면 닫힘 · 서버 검색 300ms 한 번 ·
// 단종 스위치 · 0건 · 실패 · 라디오 없는 종목 줄.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/card_product_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/institution_picker.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/stock_add_picker.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';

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

const _stocks = [
  StockMasterItem(
    countryCode: 'KR',
    marketCode: 'KOSPI',
    symbol: '000001',
    nameKr: '가나 전자',
    securityType: 'STOCK',
    currency: 'KRW',
  ),
  StockMasterItem(
    countryCode: 'KR',
    marketCode: 'KOSPI',
    symbol: '000002',
    nameKr: '가나 화학',
    securityType: 'STOCK',
    currency: 'KRW',
  ),
];

Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(BuildContext context) open, {
  List<Override> overrides = const [],
  double scale = 1,
  // 처음부터 스켈레톤이면(반짝임이 늘 돈다) 가라앉기를 기다리지 않고 시트가 다 열릴 만큼만 흘린다
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) =>
                TextButton(onPressed: () => open(ctx), child: const Text('열기')),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findPlain('열기'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  group('기관 고르기', () {
    testWidgets('분류 머리 + 줄, 별칭으로 걸러지고 고르면 이름이 돌아오고 닫힌다', (tester) async {
      String? picked;
      await _pump(tester, (ctx) async {
        picked = await showInstitutionPicker(
          ctx,
          invest: false,
          current: 'KB국민',
        );
      });
      expect(findPlain(l.assetPickInstitutionTitle), findsOneWidget);
      expect(findPlain(l.assetCategoryCommercialBank), findsOneWidget);
      // 증권사는 이 시트에 없다
      expect(findPlain(l.assetCategoryBrokerage), findsNothing);
      // 별칭 · 공백 · 대소문자를 무시해 찾는다
      await tester.enterText(find.byType(TextField), ' 국 민 ');
      await tester.pumpAndSettle();
      expect(findPlain('KB국민'), findsWidgets);
      await tester.tap(findPlain('KB국민').first);
      await tester.pumpAndSettle();
      expect(picked, 'KB국민');
      expect(findPlain(l.assetPickInstitutionTitle), findsNothing);
    });

    testWidgets('0건은 검색어를 넣은 글, 투자는 증권사 · 거래소만', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: true,
          current: null,
        ).then((_) {}),
      );
      expect(findPlain(l.assetPickBrokerTitle), findsOneWidget);
      expect(findPlain(l.assetCategoryBrokerage), findsOneWidget);
      expect(findPlain(l.assetCategoryCommercialBank), findsNothing);
      await tester.enterText(find.byType(TextField), '없는기관');
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchEmpty('없는기관')), findsOneWidget);
    });
  });

  group('카드 상품 고르기', () {
    const normal = CardCatalogSummary(
      rowId: 1,
      cardName: '윤슬 포인트 아주 긴 이름의 프리미엄 카드 에디션',
      cardType: 'CREDIT',
      company: CardCompany(name: '숲빛카드'),
      isDiscontinued: 'N',
      annualFee: CardAnnualFee(amount: 12000),
    );
    const old = CardCatalogSummary(
      rowId: 2,
      cardName: '옛 카드',
      cardType: 'CREDIT',
      company: CardCompany(name: '숲빛카드'),
      isDiscontinued: 'Y',
    );

    testWidgets('단종 스위치가 목록을 바꾸고 단종 줄에 배지가 붙는다 · 고르면 상품이 돌아온다', (tester) async {
      final asked = <CardSearchKey>[];
      CardCatalogSummary? picked;
      await _pump(
        tester,
        (ctx) async {
          picked = await showCardProductPicker(
            ctx,
            cardType: 'CREDIT',
            currentRowId: null,
          );
        },
        overrides: [
          cardCatalogPageProvider.overrideWith((ref, key) async {
            asked.add(key);
            return _page(
              key.includeDiscontinued == true ? [normal, old] : [normal],
            );
          }),
        ],
      );
      expect(findPlain(l.assetPickCardTitle), findsOneWidget);
      expect(findPlain(normal.cardName), findsOneWidget);
      expect(findPlain(old.cardName), findsNothing);
      expect(findPlain(l.assetDiscontinued), findsNothing);
      // 요청은 시트를 열 때 한 번
      expect(asked.length, 1);
      expect(asked.single.cardType, 'CREDIT');

      await tester.tap(findPlain(l.assetIncludeDiscontinued));
      await tester.pumpAndSettle();
      expect(findPlain(old.cardName), findsOneWidget);
      expect(findPlain(l.assetDiscontinued), findsOneWidget);

      await tester.tap(findPlain(old.cardName));
      await tester.pumpAndSettle();
      expect(picked?.rowId, 2);
    });

    testWidgets('서버 검색은 마지막 입력 뒤 300ms 에 한 번이다', (tester) async {
      final asked = <String?>[];
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CHECK',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith((ref, key) async {
            asked.add(key.keyword);
            return _page([normal]);
          }),
        ],
      );
      asked.clear();
      final field = find.byType(TextField);
      await tester.enterText(field, '윤');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(field, '윤슬');
      await tester.pump(const Duration(milliseconds: 200));
      expect(asked, isEmpty);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(asked, ['윤슬']);
    });

    testWidgets('0건 · 실패는 따로, 실패는 다시 시도가 있다', (tester) async {
      var fail = true;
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
            return _page(const []);
          }),
        ],
      );
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      fail = false;
      await tester.tap(findPlain(l.actionRetry));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchFailed), findsNothing);
      expect(findPlain(l.assetCardEmptyHint), findsOneWidget);
    });
  });

  group('종목 추가', () {
    testWidgets('검색이 실패하면 0건 안내가 아니라 실패 갈래와 다시 시도가 뜬다', (tester) async {
      var fail = true;
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async {
            if (q.isEmpty) return [];
            if (fail) throw Exception('x');
            return _stocks;
          }),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      expect(findPlain(l.assetSearchEmpty('가나')), findsNothing);
      // 실패해도 손으로 더할 길 — 맨 아래 직접 추가 줄(지시서 20)
      expect(findPlain(l.assetHoldingAddManual('가나')), findsOneWidget);
      fail = false;
      await tester.tap(findPlain(l.actionRetry));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchFailed), findsNothing);
      expect(find.byType(PSearchableListItem), findsWidgets);
    });

    testWidgets('다시 시도하는 동안은 실패 안내를 두고 스켈레톤으로 안 바뀐다', (tester) async {
      final gate = Completer<List<StockMasterItem>>();
      var fail = true;
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) {
            if (q.isEmpty) return Future.value(<StockMasterItem>[]);
            if (fail) throw Exception('x');
            return gate.future;
          }),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      fail = false;
      await tester.tap(findPlain(l.actionRetry));
      await tester.pump();
      await tester.pump();
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      expect(find.byType(PSearchableListSkeleton), findsNothing);
      gate.complete(const []);
      await tester.pumpAndSettle();
    });

    testWidgets('받는 동안은 스켈레톤 다섯 줄이다', (tester) async {
      final gate = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) =>
                q.isEmpty ? Future.value(<StockMasterItem>[]) : gate.future,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      final skeleton = tester.widget<PSearchableListSkeleton>(
        find.byType(PSearchableListSkeleton),
      );
      expect(skeleton.rows, 5);
      gate.complete(const []);
      await tester.pumpAndSettle();
    });

    testWidgets('시트는 처음부터 90% 로 서고 결과가 늘어도 높이가 그대로다', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) async => q.isEmpty ? [] : _stocks,
          ),
        ],
      );
      final sheetKey = find.byKey(const ValueKey('p-bottom-sheet-root'));
      final before = tester.getRect(sheetKey).height;
      expect(
        before,
        moreOrLessEquals(760 * 0.9, epsilon: 0.5),
        reason: '검색칸만 있어도 90% 다(검색 시트는 높이 고정)',
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(tester.getRect(sheetKey).height, before);
    });

    testWidgets('검색어가 없으면 줄이 없고, 있으면 종목 줄 + 맨 아래 직접 추가 줄', (tester) async {
      StockPick? picked;
      await _pump(
        tester,
        (ctx) async {
          picked = await showStockAddPicker(ctx, excludeSymbols: {'000002'});
        },
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) async => q.isEmpty ? [] : _stocks,
          ),
        ],
      );
      expect(findPlain(l.assetAddStock), findsOneWidget);
      expect(find.byType(PSearchableListItem), findsNothing);
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      // 담은 연동 종목(000002)은 빠진다
      expect(findPlain('가나 전자'), findsOneWidget);
      expect(findPlain('가나 화학'), findsNothing);
      expect(findPlain(l.assetHoldingAddManual('가나')), findsOneWidget);
      await tester.tap(findPlain('가나 전자'));
      await tester.pumpAndSettle();
      expect(picked?.found?.symbol, '000001');
    });

    testWidgets('종목 줄 부제는 코드 그대로가 아니라 거래소 라벨 — 거래소가 없으면 시장', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) async => q.isEmpty
                ? []
                : const [
                    StockMasterItem(
                      countryCode: 'US',
                      marketCode: 'US',
                      exchangeCode: 'NASDAQ',
                      symbol: 'ZZUS',
                      nameKr: '구름 소프트',
                      securityType: 'STOCK',
                      currency: 'USD',
                    ),
                    StockMasterItem(
                      countryCode: 'US',
                      marketCode: 'US',
                      symbol: 'ZZOT',
                      nameKr: '구름 장외',
                      securityType: 'STOCK',
                      currency: 'USD',
                    ),
                  ],
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '구름');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findPlain('ZZUS · 나스닥'), findsOneWidget);
      expect(findPlain('ZZOT · 미국'), findsOneWidget);
    });

    testWidgets('0건이면 안내가 먼저, 직접 추가 줄은 늘 맨 아래', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async => const []),
        ],
      );
      await tester.enterText(find.byType(TextField).last, '없는종목');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final empty = tester.getRect(findPlain(l.assetSearchEmpty('없는종목')));
      final manual = tester.getRect(findPlain(l.assetHoldingAddManual('없는종목')));
      expect(empty.bottom, lessThanOrEqualTo(manual.top));
    });

    testWidgets('직접 추가 줄은 검색어 그대로 돌려준다', (tester) async {
      StockPick? picked;
      await _pump(
        tester,
        (ctx) async {
          picked = await showStockAddPicker(ctx, excludeSymbols: {});
        },
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async => const []),
        ],
      );
      await tester.enterText(find.byType(TextField), '내 금 보유분');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(findPlain(l.assetHoldingAddManual('내 금 보유분')));
      await tester.pumpAndSettle();
      expect(picked?.manualName, '내 금 보유분');
    });
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('기관 시트가 360 폭 글자 ${scale * 100}% 에서 넘치지 않는다', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: false,
          current: null,
        ).then((_) {}),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      final sheet = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-root')),
      );
      expect(sheet.left, 0);
      expect(sheet.right, 360);
      expect(sheet.height, lessThanOrEqualTo(760 * 0.9 + 0.5));
    });
  }

  // 불러오는 줄은 결과 자리(Searchable List 의 본문)다 — 높이가 정해진 시트에서 남는 높이 안에 서야 한다. 스켈레톤을 감싼
  // 기다리는 영역이 본문 밖에 있으면 남는 높이를 못 받아 큰 글자에서 묶음이 넘쳤다(200% — 34px)
  group('불러오는 동안 넘치지 않는다', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('종목 추가 · 글자 ${scale * 100}%', (tester) async {
        final gate = Completer<List<StockMasterItem>>();
        await _pump(
          tester,
          (ctx) =>
              showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
          overrides: [
            stockSearchProvider.overrideWith(
              (ref, q) =>
                  q.isEmpty ? Future.value(<StockMasterItem>[]) : gate.future,
            ),
          ],
          scale: scale,
        );
        await tester.enterText(find.byType(TextField), '가나');
        await tester.pump(const Duration(milliseconds: 400));
        // 1초 뒤 — 스켈레톤이 보인다(그 전에는 그리지 않아 넘침도 그려지지 않는다)
        await tester.pump(const Duration(milliseconds: 1100));
        expect(find.byType(PSearchableListSkeleton), findsOneWidget);
        expect(tester.takeException(), isNull);
        gate.complete(const []);
        await tester.pumpAndSettle();
      });

      testWidgets('카드 상품 · 글자 ${scale * 100}%', (tester) async {
        final gate = Completer<CardCatalogPage>();
        await _pump(
          tester,
          (ctx) => showCardProductPicker(
            ctx,
            cardType: 'CREDIT',
            currentRowId: null,
          ).then((_) {}),
          overrides: [
            cardCatalogPageProvider.overrideWith((ref, key) => gate.future),
          ],
          scale: scale,
          settle: false,
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(PSearchableListSkeleton), findsOneWidget);
        expect(tester.takeException(), isNull);
        gate.complete(_page(const []));
        await tester.pumpAndSettle();
      });
    }
  });

  // bottom-sheet.md "검색 시트는 90% 로 고정합니다" — 0건 · 실패 · 불러오는 중에도 높이가 그대로다(내용만큼 줄지 않는다)
  group('시트 높이', () {
    final sheet = find.byKey(const ValueKey('p-bottom-sheet-root'));

    testWidgets('기관 0건이어도 높이가 그대로다', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: false,
          current: null,
        ).then((_) {}),
      );
      final full = tester.getRect(sheet).height;
      await tester.enterText(find.byType(TextField), '없는기관');
      await tester.pumpAndSettle();
      expect(full, moreOrLessEquals(760 * 0.9, epsilon: 0.5));
      expect(tester.getRect(sheet).height, full);
    });

    testWidgets('종목 실패여도 높이가 그대로다', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async {
            if (q.isEmpty) return [];
            throw Exception('x');
          }),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchFailed), findsOneWidget);
      expect(
        tester.getRect(sheet).height,
        moreOrLessEquals(760 * 0.9, epsilon: 0.5),
      );
    });
  });

  // bottom-sheet.md — 길어질 수 있는 목록은 늘 끝 흐림을 건다(위 20 · 아래 80). 검색칸은 목록 밖이라 흐리지 않는다.
  group('끝 흐림', () {
    // 흐림은 묶음이 결과 자리에 둔 스크롤 상자에 걸린다 — 결과 목록은 그 안이다
    Finder fogInResults() => find.ancestor(
      of: find.byType(PSearchableListResults),
      matching: find.byType(PScrollFogMask),
    );

    testWidgets('기관 시트의 결과 목록에 끝 흐림이 걸리고 검색칸에는 안 걸린다', (tester) async {
      await _pump(
        tester,
        (ctx) => showInstitutionPicker(
          ctx,
          invest: false,
          current: null,
        ).then((_) {}),
      );
      expect(fogInResults(), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(TextField),
          matching: find.byType(PScrollFogMask),
        ),
        findsNothing,
      );
      final mask = tester.widget<PScrollFogMask>(fogInResults());
      expect(mask.start, 20);
      expect(mask.end, 80);
    });

    testWidgets('카드 상품 시트의 결과 목록에도 걸린다', (tester) async {
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith(
            (ref, key) async => _page([
              const CardCatalogSummary(
                rowId: 1,
                cardName: '예시 카드',
                cardType: 'CREDIT',
                company: CardCompany(name: '숲빛카드'),
                isDiscontinued: 'N',
              ),
            ]),
          ),
        ],
      );
      expect(fogInResults(), findsOneWidget);
    });

    testWidgets('종목 시트는 결과가 나오면 걸린다', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) async => q.isEmpty ? [] : _stocks,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(fogInResults(), findsOneWidget);
    });
  });

  // QA app3131 Android — 결과를 위로 끌면 검색칸이 같이 올라가 사라지고 아래로 끌어도 안 돌아왔다. 검색칸은 시트 머리 아래에
  // 붙고 결과만 스크롤한다(searchable-list.md 「끝 흐림은 결과에만」). 본문 높이를 시트가 실제로 내주는 높이보다 크게 잡으면
  // 시트 본문(바깥 스크롤)이 그 차이만큼 스크롤하게 되고 검색칸이 그 안에 있어 함께 밀렸다 — 키보드가 올라온 폰(위 안전 영역 ·
  // 바닥 없는 본문 아래 16 을 빼지 않았다)에서 그 차이가 검색칸 높이를 넘었다.
  group('검색칸은 머리 아래에 붙는다', () {
    Future<void> keyboardUp(WidgetTester tester) async {
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
    }

    // 끌기는 목록이 스크롤하면 목록이 받고, 목록 밖(검색칸 · 사이 8 · 0건 안내)에서 시작하면 시트 본문이 받는다. 본문이 밀린 뒤에는
    // 보이는 자리가 다 목록이라 아래로 끌어도 목록만 움직여 검색칸이 돌아오지 않았다
    Future<void> expectFieldPinned(WidgetTester tester) async {
      final body = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('p-bottom-sheet-body')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(
        body.maxScrollExtent,
        0,
        reason: '시트 본문이 스크롤할 거리가 있으면 검색칸이 결과와 함께 밀려 올라간다',
      );
      final field = find.byType(TextField);
      final top = tester.getTopLeft(field).dy;
      await tester.drag(field, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(PSearchableListResults),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(body.pixels, 0);
      expect(tester.getTopLeft(field).dy, top, reason: '검색칸은 제자리다');
    }

    final manyStocks = [
      for (var i = 0; i < 6; i++)
        StockMasterItem(
          countryCode: 'KR',
          marketCode: 'KOSPI',
          symbol: '00010$i',
          nameKr: '가나 종목 $i',
          securityType: 'STOCK',
          currency: 'KRW',
        ),
    ];

    testWidgets('종목 추가 — 키보드가 올라온 폰', (tester) async {
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) async => q.isEmpty ? [] : manyStocks,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '가나');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await keyboardUp(tester);
      await expectFieldPinned(tester);
    });

    // 큰 글자에서 제목이 줄을 바꾸면 머리가 높아진다 — 그만큼 본문이 작아야 한다
    for (final scale in [1.0, 2.0]) {
      testWidgets('기관 고르기 — 키보드가 올라온 폰 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) => showInstitutionPicker(
            ctx,
            invest: false,
            current: null,
          ).then((_) {}),
          scale: scale,
        );
        await keyboardUp(tester);
        await expectFieldPinned(tester);
      });
    }

    testWidgets('카드 상품 고르기 — 키보드가 올라온 폰', (tester) async {
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith(
            (ref, key) async => _page([
              for (var i = 1; i <= 12; i++)
                CardCatalogSummary(
                  rowId: i,
                  cardName: '예시 카드 $i',
                  cardType: 'CREDIT',
                  company: const CardCompany(name: '숲빛카드'),
                  isDiscontinued: 'N',
                ),
            ]),
          ),
        ],
      );
      await keyboardUp(tester);
      await expectFieldPinned(tester);
    });
  });

  // 결과 자리(searchable-list.md 「결과 없음」) — 0건 · 실패 안내도 결과 자리 안에서 스크롤한다. 검색칸은 위에 붙어 있다.
  // 안내를 높이를 풀어(UnconstrainedBox) 세웠더니 큰 글자 · 키보드가 올라온 폰에서 남는 높이를 넘어 위아래로 넘쳤다 —
  // 0건 아이콘이 검색칸 밑줄 위로 올라가고 제목 · "직접 추가" 가 잘렸다(dev 실측 200% — 71px)
  group('0건 · 실패 안내는 결과 자리 안에서 스크롤한다', () {
    Future<void> keyboardUp(WidgetTester tester) async {
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
    }

    // 안내가 검색칸 밑줄 아래에서 시작하고, 시트 본문은 스크롤하지 않는다(검색칸이 제자리)
    void expectBelowField(WidgetTester tester, Finder status) {
      expect(tester.takeException(), isNull, reason: '넘치지 않는다');
      final field = tester.getRect(find.byType(TextField));
      expect(
        tester.getRect(status).top,
        greaterThanOrEqualTo(field.bottom),
        reason: '안내가 검색칸 위로 올라가지 않는다',
      );
      final body = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('p-bottom-sheet-body')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(body.maxScrollExtent, 0, reason: '검색칸은 결과와 함께 밀리지 않는다');
    }

    // 안내를 끝까지 끌면 마지막 글이 보인다 — 잘리지 않는다
    Future<void> expectScrollsTo(WidgetTester tester, Finder last) async {
      await tester.drag(
        find.byKey(const ValueKey('p-bottom-sheet-root')),
        const Offset(0, -600),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      final sheet = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-root')),
      );
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(sheet.bottom));
      expect(tester.takeException(), isNull);
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets('종목 추가 0건 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) =>
              showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
          overrides: [
            stockSearchProvider.overrideWith((ref, q) async => const []),
          ],
          scale: scale,
        );
        await keyboardUp(tester);
        await tester.enterText(find.byType(TextField), 'ㅋㅋㅋ');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expectBelowField(tester, find.byIcon(LucideIcons.searchX));
        await expectScrollsTo(
          tester,
          findPlain(l.assetHoldingAddManual('ㅋㅋㅋ')),
        );
      });

      testWidgets('종목 추가 실패 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) =>
              showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
          overrides: [
            stockSearchProvider.overrideWith((ref, q) async {
              if (q.isEmpty) return [];
              throw Exception('x');
            }),
          ],
          scale: scale,
        );
        await keyboardUp(tester);
        await tester.enterText(find.byType(TextField), 'ㅋㅋㅋ');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expectBelowField(tester, findPlain(l.assetSearchFailed));
        await expectScrollsTo(
          tester,
          findPlain(l.assetHoldingAddManual('ㅋㅋㅋ')),
        );
      });

      testWidgets('카드 상품 0건 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) => showCardProductPicker(
            ctx,
            cardType: 'CREDIT',
            currentRowId: null,
          ).then((_) {}),
          overrides: [
            cardCatalogPageProvider.overrideWith(
              (ref, key) async => _page(const []),
            ),
          ],
          scale: scale,
        );
        await keyboardUp(tester);
        await tester.enterText(find.byType(TextField), 'ㅋㅋㅋ');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expectBelowField(tester, find.byIcon(LucideIcons.searchX));
        await expectScrollsTo(tester, findPlain(l.assetCardEmptyHint));
      });

      testWidgets('카드 상품 실패 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) => showCardProductPicker(
            ctx,
            cardType: 'CREDIT',
            currentRowId: null,
          ).then((_) {}),
          overrides: [
            cardCatalogPageProvider.overrideWith(
              (ref, key) async => throw Exception('x'),
            ),
          ],
          scale: scale,
        );
        await keyboardUp(tester);
        expectBelowField(tester, findPlain(l.assetSearchFailed));
        await expectScrollsTo(tester, findPlain(l.actionRetry));
      });

      testWidgets('기관 0건 · 글자 ${scale * 100}%', (tester) async {
        await _pump(
          tester,
          (ctx) => showInstitutionPicker(
            ctx,
            invest: false,
            current: null,
          ).then((_) {}),
          scale: scale,
        );
        await keyboardUp(tester);
        // 들고 있는 목록이라 바로 거른다 — 긴 검색어(제목이 여러 줄)
        const q = 'ㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋ';
        await tester.enterText(find.byType(TextField), q);
        await tester.pumpAndSettle();
        expectBelowField(tester, find.byIcon(LucideIcons.searchX));
        await expectScrollsTo(tester, findPlain(l.assetSearchEmpty(q)));
      });
    }
  });

  // searchable-list.md 「서버 검색은 300ms 기다립니다」 — 받는 중은 마지막 입력 뒤 300ms 와 응답을 기다리는 동안 둘뿐이다.
  // 검색어를 바꿔 다시 받으면 이전 결과는 1초까지만 두고 그 뒤 줄 스켈레톤, 처음 받는 것이면 1초까지 빈 자리(높이만)다.
  // 1초는 보낸 때(마지막 입력 뒤 300ms)부터 잰다. 0건 안내는 지금 검색어의 응답이 실제로 0건일 때만이다
  group('받는 동안 0건 안내가 없다', () {
    testWidgets('종목 추가 — 이전 결과를 1초 두고 줄 스켈레톤, 응답이 0건이면 그때 안내', (tester) async {
      final gate = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) => switch (q) {
              '' => Future.value(<StockMasterItem>[]),
              '가' => Future.value(_stocks),
              _ => gate.future,
            },
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '가');
      await _advance(tester, 400);
      await tester.pumpAndSettle();
      expect(findPlain('가나 전자'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '가나');
      // 100ms(300ms 를 기다리는 중) · 400ms(보냈다) · 900ms
      for (final (step, at) in [(100, 100), (300, 400), (500, 900)]) {
        await _advance(tester, step);
        expect(
          findPlain(l.assetSearchEmpty('가나')),
          findsNothing,
          reason: '$at ms — 받는 중이다',
        );
        expect(findPlain('가나 전자'), findsOneWidget, reason: '$at ms — 이전 결과');
        expect(_skeletonShown(tester), isFalse, reason: '$at ms');
      }
      await _advance(tester, 500);
      expect(_skeletonShown(tester), isTrue, reason: '1초가 넘으면 줄 스켈레톤');
      expect(findPlain('가나 전자'), findsNothing);
      expect(findPlain(l.assetSearchEmpty('가나')), findsNothing);

      gate.complete(const []);
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchEmpty('가나')), findsOneWidget);
    });

    testWidgets('종목 추가 — 처음이면 1초까지 빈 자리, 그 뒤 줄 스켈레톤', (tester) async {
      final gate = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) =>
                q.isEmpty ? Future.value(<StockMasterItem>[]) : gate.future,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '삼성');
      await _advance(tester, 100);
      // 300ms 를 기다리는 중 — 옛 검색어('')의 0건 응답을 안내로 보이지 않는다
      expect(findPlain(l.assetSearchEmpty('삼성')), findsNothing);
      expect(find.byType(PSearchableListSkeleton), findsOneWidget);
      expect(_skeletonShown(tester), isFalse, reason: '1초까지는 빈 자리');
      await _advance(tester, 600);
      expect(findPlain(l.assetSearchEmpty('삼성')), findsNothing);
      expect(_skeletonShown(tester), isFalse);
      await _advance(tester, 700);
      expect(_skeletonShown(tester), isTrue);
      gate.complete(_stocks);
      await tester.pumpAndSettle();
      expect(findPlain('가나 전자'), findsOneWidget);
    });

    testWidgets('카드 상품 — 앞 응답이 0건이어도 새 검색어를 받는 동안은 안내가 없다', (tester) async {
      final gate = Completer<CardCatalogPage>();
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith(
            (ref, key) => key.keyword == null
                ? Future.value(_page(const []))
                : gate.future,
          ),
        ],
      );
      // 열 때의 응답이 실제로 0건 — 안내
      expect(findPlain(l.assetCardEmptyHint), findsOneWidget);
      await tester.enterText(find.byType(TextField), '삼성');
      await _advance(tester, 100);
      expect(findPlain(l.assetSearchEmpty('삼성')), findsNothing);
      expect(_skeletonShown(tester), isFalse, reason: '1초까지는 빈 자리');
      await _advance(tester, 600);
      expect(findPlain(l.assetSearchEmpty('삼성')), findsNothing);
      await _advance(tester, 700);
      expect(_skeletonShown(tester), isTrue);
      gate.complete(_page(const []));
      await tester.pumpAndSettle();
      expect(findPlain(l.assetSearchEmpty('삼성')), findsOneWidget);
    });

    testWidgets('카드 상품 — 이전 결과를 1초 두고 줄 스켈레톤', (tester) async {
      final gate = Completer<CardCatalogPage>();
      await _pump(
        tester,
        (ctx) => showCardProductPicker(
          ctx,
          cardType: 'CREDIT',
          currentRowId: null,
        ).then((_) {}),
        overrides: [
          cardCatalogPageProvider.overrideWith(
            (ref, key) => key.keyword == null
                ? Future.value(
                    _page(const [
                      CardCatalogSummary(
                        rowId: 1,
                        cardName: '예시 카드',
                        cardType: 'CREDIT',
                        company: CardCompany(name: '숲빛카드'),
                        isDiscontinued: 'N',
                      ),
                    ]),
                  )
                : gate.future,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '삼성');
      await tester.pump(); // 친 프레임 — 여기서부터 잰다
      await _advance(tester, 900);
      expect(findPlain('예시 카드'), findsOneWidget);
      expect(_skeletonShown(tester), isFalse);
      await _advance(tester, 500);
      expect(findPlain('예시 카드'), findsNothing);
      expect(_skeletonShown(tester), isTrue);
      gate.complete(_page(const []));
      await tester.pumpAndSettle();
    });

    testWidgets('종목 추가 — 한글을 조합한 채 멈추면 그 글자로 보내고 0건이면 안내', (tester) async {
      final asked = <String>[];
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith((ref, q) async {
            asked.add(q);
            return const [];
          }),
        ],
      );
      // 조합 중 글자가 바뀌는 것도 입력이다 — 300ms 를 다시 시작한다
      for (final (text, start) in [('ㅋ', 0), ('ㅋㅋ', 1), ('ㅋㅋㅋ', 2)]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: TextRange(start: start, end: text.length),
          ),
        );
        await _advance(tester, 200);
        expect(findPlain(l.assetSearchEmpty(text)), findsNothing);
      }
      expect(
        asked.where((q) => q.isNotEmpty),
        isEmpty,
        reason: '치는 동안은 보내지 않는다',
      );
      // 멈춘다 — 조합 중인 글자 그대로 보내고, 받은 0건을 안내한다
      await _advance(tester, 200);
      await tester.pumpAndSettle();
      expect(asked.last, 'ㅋㅋㅋ');
      expect(findPlain(l.assetSearchEmpty('ㅋㅋㅋ')), findsOneWidget);
    });

    testWidgets('종목 추가 — 5초에 오래 걸림 글, 10초에 실패 + 다시 시도', (tester) async {
      var gate = Completer<List<StockMasterItem>>();
      await _pump(
        tester,
        (ctx) => showStockAddPicker(ctx, excludeSymbols: const {}).then((_) {}),
        overrides: [
          stockSearchProvider.overrideWith(
            (ref, q) =>
                q.isEmpty ? Future.value(<StockMasterItem>[]) : gate.future,
          ),
        ],
      );
      await tester.enterText(find.byType(TextField), '삼성');
      await tester.pump();
      await _advance(tester, 300); // 보냈다
      await _advance(tester, 4900);
      expect(findPlain(l.dsLoadingSlow), findsNothing);
      await _advance(tester, 200);
      expect(
        findPlain(l.dsLoadingSlow),
        findsOneWidget,
        reason: '5초 — 오래 걸림 글',
      );
      expect(_skeletonShown(tester), isTrue);
      await _advance(tester, 5000);
      expect(
        findPlain(l.assetSearchFailed),
        findsOneWidget,
        reason: '10초 — 실패',
      );
      expect(findPlain(l.assetSearchEmpty('삼성')), findsNothing);
      // 다시 시도 — 시계를 처음부터 다시 잰다(1초까지 빈 자리)
      gate = Completer<List<StockMasterItem>>();
      await tester.tap(findPlain(l.actionRetry));
      await tester.pump();
      expect(findPlain(l.assetSearchFailed), findsNothing);
      expect(_skeletonShown(tester), isFalse);
      gate.complete(_stocks);
      await tester.pumpAndSettle();
      expect(findPlain('가나 전자'), findsOneWidget);
    });
  });
}

/// 줄 스켈레톤이 보이는가 — 1초까지는 그려 두되 보이지 않는다(높이만), 이전 결과를 두는 동안은 무대 밖이다.
bool _skeletonShown(WidgetTester tester) {
  final skeleton = find.byKey(const ValueKey('searchable-list-skeleton'));
  if (skeleton.evaluate().isEmpty) return false;
  return find
      .ancestor(
        of: skeleton,
        matching: find.byWidgetPredicate(
          (w) =>
              (w is Visibility && !w.visible) || (w is Offstage && w.offstage),
        ),
      )
      .evaluate()
      .isEmpty;
}

/// 시간을 50ms 씩 흘린다 — 실제 앱처럼 타이머(300ms 기다림 · 1초)가 울린 프레임을 바로 그린다. 한 번에 길게 흘리면 그 사이 울린
/// 타이머의 화면이 끝에 가서야 그려져 시계가 늦게 시작한다.
Future<void> _advance(WidgetTester tester, int ms) async {
  for (var left = ms; left > 0; left -= 50) {
    await tester.pump(Duration(milliseconds: left < 50 ? left : 50));
  }
}
