import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/stocks_parts.dart';
import 'package:groo_damda_app/features/stocks/presentation/watch_actions.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';

Future<void> _pump(
  WidgetTester t, {
  List<StockMasterItem> results = const [],
  Future<List<StockMasterItem>>? pending,
  double scale = 1,
}) => t.pumpWidget(
  ProviderScope(
    overrides: [
      stockSearchResultProvider.overrideWith(
        (ref, q) => q.trim().isEmpty
            ? Future.value(<StockMasterItem>[])
            : pending ?? Future.value(results),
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
      // 옛 결과를 1초 두고 스켈레톤, 스켈레톤은 다시 1초 뒤에 보인다
      await t.pump(const Duration(milliseconds: 1100));
      await t.pump(const Duration(milliseconds: 1100));
      expect(find.byType(PSearchableListSkeleton), findsOneWidget);
      expect(t.takeException(), isNull);
      gate.complete(const []);
      await t.pumpAndSettle();
    });
  }
}
