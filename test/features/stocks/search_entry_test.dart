import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/stocks_parts.dart';
import 'package:groo_damda_app/features/stocks/presentation/watch_actions.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

import '../../support/plain_text.dart';

Future<void> _pump(
  WidgetTester t, {
  List<StockMasterItem> results = const [],
  Future<List<StockMasterItem>>? pending,
  Future<List<StockMasterItem>> Function(String q)? search,
  double scale = 1,
}) => t.pumpWidget(
  ProviderScope(
    overrides: [
      stockSearchResultProvider.overrideWith(
        (ref, q) => q.trim().isEmpty
            ? Future.value(<StockMasterItem>[])
            : search?.call(q) ?? pending ?? Future.value(results),
      ),
    ],
    child: MaterialApp(
      theme: GrooTheme.light(),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: StocksSearchEntry(
            onTap: () => showStockSearchSheet(context, onPick: (_) {}),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('종목 찾기 입구 — 역할 단추 · 이름 "종목 검색" (입력칸이 아니다)', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t);
    // 누르는 영역을 넓히는 상자(TouchTarget)가 가장 바깥이라 이름은 그 안의 Semantics 가 단다
    final node = t.getSemantics(
      find
          .descendant(
            of: find.byKey(const ValueKey('stocks-search-entry')),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(node.label, '종목 검색');
    // ignore: deprecated_member_use
    expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
    // ignore: deprecated_member_use
    expect(node.hasFlag(SemanticsFlag.isTextField), isFalse);
    handle.dispose();
  });

  testWidgets('누르면 시트 안 입력칸에 초점, 닫으면 초점은 입구로', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
    await t.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);
    expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    // 시트 닫기
    final nav = Navigator.of(t.element(field), rootNavigator: true);
    nav.pop();
    await t.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'stocks search entry',
    );
  });

  // QA app3131 Android(종목 추가 시트와 같은 꼴) — 검색칸은 시트 머리 아래에 붙고 결과만 스크롤한다(searchable-list.md
  // 「끝 흐림은 결과에만」). 본문 높이를 화면 70% 로 잡으면 키보드가 올라온 폰에서 시트가 내주는 자리를 넘어 시트 본문이 스크롤하게
  // 되고, 검색칸이 결과와 함께 밀려 올라가 아래로 끌어도 돌아오지 않았다.
  testWidgets('키보드가 올라온 폰에서도 검색칸은 머리 아래 제자리다', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await _pump(
      t,
      results: [
        for (var i = 0; i < 20; i++)
          StockMasterItem(
            countryCode: 'KR',
            marketCode: 'KOSPI',
            symbol: '00020$i',
            nameKr: '가나 종목 $i',
            securityType: 'STOCK',
            currency: 'KRW',
          ),
      ],
    );
    await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '가나');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    t.view.padding = const FakeViewPadding(top: 24);
    t.view.viewPadding = const FakeViewPadding(top: 24);
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pumpAndSettle();

    final body = t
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
    final top = t.getTopLeft(field).dy;
    await t.drag(field, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.drag(find.byType(PSearchableListResults), const Offset(0, -400));
    await t.pumpAndSettle();
    expect(body.pixels, 0);
    expect(t.getTopLeft(field).dy, top, reason: '검색칸은 제자리다');
  });

  // 불러오는 줄은 결과 자리(Searchable List 의 본문)다 — 높이가 정해진 시트의 남는 높이 안에 서야 큰 글자에서 넘치지 않는다
  for (final scale in [1.0, 2.0]) {
    testWidgets('불러오는 동안 넘치지 않는다 · 글자 ${scale * 100}%', (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final gate = Completer<List<StockMasterItem>>();
      await _pump(t, pending: gate.future, scale: scale);
      await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '가나');
      await t.pump(const Duration(milliseconds: 400));
      // 처음 받는 것이라 1초까지 빈 자리, 그 뒤 줄 스켈레톤
      await t.pump(const Duration(milliseconds: 1100));
      expect(find.byType(PSearchableListSkeleton), findsOneWidget);
      expect(t.takeException(), isNull);
      gate.complete(const []);
      await t.pumpAndSettle();
    });
  }

  // 결과 자리(searchable-list.md 「결과 없음」) — 0건 · 실패 안내도 결과 자리 안에서 스크롤하고 검색칸은 제자리다(종목 추가
  // 시트와 같은 꼴 — 큰 글자 · 키보드가 올라온 폰에서 안내가 위아래로 넘쳤다)
  for (final scale in [1.0, 2.0]) {
    for (final failing in [false, true]) {
      testWidgets('${failing ? '실패' : '0건'} 안내가 넘치지 않는다 · 글자 ${scale * 100}%', (
        t,
      ) async {
        t.view.physicalSize = const Size(360, 760);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await _pump(
          t,
          search: (q) =>
              failing ? Future.error(Exception('x')) : Future.value(const []),
          scale: scale,
        );
        await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
        await t.pumpAndSettle();
        t.view.padding = const FakeViewPadding(top: 24);
        t.view.viewPadding = const FakeViewPadding(top: 24);
        t.view.viewInsets = const FakeViewPadding(bottom: 300);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), 'ㅋㅋㅋ');
        await t.pump(const Duration(milliseconds: 400));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '넘치지 않는다');
        final status = failing
            ? findPlain('검색 결과를 불러오지 못했어요')
            : find.byIcon(LucideIcons.searchX);
        expect(status, findsOneWidget);
        expect(
          t.getRect(status).top,
          greaterThanOrEqualTo(t.getRect(find.byType(TextField)).bottom),
          reason: '안내가 검색칸 위로 올라가지 않는다',
        );
      });
    }
  }

  // searchable-list.md 「서버 검색은 300ms 기다립니다」 — 받는 동안 이전 결과를 1초까지만 두고 그 뒤 줄 스켈레톤이다(1초는
  // 보낸 때부터). 스켈레톤으로 바뀔 때 1초를 다시 기다리지 않는다(이전 결과 1초 → 빈 자리 1초 → 스켈레톤이던 것)
  testWidgets('받는 동안 — 이전 결과 1초, 그 뒤 바로 줄 스켈레톤 · 0건 안내 없음', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final gate = Completer<List<StockMasterItem>>();
    await _pump(
      t,
      search: (q) => q == '가'
          ? Future.value(const [
              StockMasterItem(
                countryCode: 'KR',
                marketCode: 'KOSPI',
                symbol: '000001',
                nameKr: '가나 전자',
                securityType: 'STOCK',
                currency: 'KRW',
              ),
            ])
          : gate.future,
    );
    await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '가');
    await _advance(t, 400);
    await t.pumpAndSettle();
    expect(findPlain('가나 전자'), findsOneWidget);

    await t.enterText(find.byType(TextField), '가나');
    await t.pump(); // 친 프레임 — 여기서부터 잰다
    await _advance(t, 900);
    expect(findPlain('가나 전자'), findsOneWidget);
    expect(_skeletonShown(t), isFalse);
    // 1초는 보낸 때(마지막 입력 뒤 300ms)부터 — 1.3초
    await _advance(t, 500);
    expect(findPlain('가나 전자'), findsNothing);
    expect(_skeletonShown(t), isTrue, reason: '1초가 넘으면 바로 줄 스켈레톤');
    expect(find.byIcon(LucideIcons.searchX), findsNothing);
    gate.complete(const []);
    await t.pumpAndSettle();
    expect(find.byIcon(LucideIcons.searchX), findsOneWidget);
  });

  testWidgets('받는 동안 — 처음이면 1초까지 빈 자리, 1초가 넘으면 줄 스켈레톤', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final gate = Completer<List<StockMasterItem>>();
    await _pump(t, pending: gate.future);
    await t.tap(find.byKey(const ValueKey('stocks-search-entry')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '삼성');
    await t.pump(); // 친 프레임 — 여기서부터 잰다
    await _advance(t, 900);
    expect(find.byType(PSearchableListSkeleton), findsOneWidget);
    expect(_skeletonShown(t), isFalse);
    expect(find.byIcon(LucideIcons.searchX), findsNothing);
    await _advance(t, 500);
    expect(_skeletonShown(t), isTrue);
    gate.complete(const []);
    await t.pumpAndSettle();
  });
}

/// 줄 스켈레톤이 보이는가 — 1초까지는 그려 두되 보이지 않는다(높이만), 이전 결과를 두는 동안은 무대 밖이다.
bool _skeletonShown(WidgetTester t) {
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
Future<void> _advance(WidgetTester t, int ms) async {
  for (var left = ms; left > 0; left -= 50) {
    await t.pump(Duration(milliseconds: left < 50 ? left : 50));
  }
}
