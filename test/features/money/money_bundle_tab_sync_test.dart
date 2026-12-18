// 가계부 묶음 탭 ↔ 쪽 맞춤 — 탭을 누른 직후 본문을 만지거나 끌어 넘김이 끊겨도 표시 탭과 보이는 쪽이 같아야 한다
// (QA app4b 15: 넘김이 끊기면 옛 쪽에 멈추고 탭 표시만 새 탭으로 바뀌었다).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/money/presentation/money_bundle_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';
import '../../support/plain_text.dart';

class _Page extends StatelessWidget {
  const _Page(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => ListView(
    key: ValueKey('list-$name'),
    children: [
      for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('$name$i')),
    ],
  );
}

void main() {
  Future<GoRouter> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/expense',
      routes: [
        GoRoute(
          path: '/expense',
          builder: (_, state) => Scaffold(
            body: MoneyBundleScreen(
              tab: MoneyTab.fromQuery(state.uri.queryParameters['tab']),
              pages: const [
                _Page('expense'),
                _Page('assets'),
                _Page('stats'),
                _Page('budget'),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  /// 표시 탭 · 주소의 탭 · 보이는 쪽이 모두 같은지 — 넘김이 다 끝난 뒤에 부른다.
  void expectInSync(WidgetTester tester, GoRouter router) {
    final shown = tester
        .widget<PTabs<MoneyTab>>(find.byType(PTabs<MoneyTab>))
        .value;
    final view = tester.widget<PageView>(find.byType(PageView));
    final page = view.controller!.page!;
    expect(page, page.roundToDouble(), reason: '쪽이 칸 사이에 멈추지 않는다');
    expect(MoneyTab.values[page.round()], shown, reason: '보이는 쪽 = 표시 탭');
    expect(
      MoneyTab.fromQuery(router.state.uri.queryParameters['tab']),
      shown,
      reason: '주소의 탭 = 표시 탭',
    );
    expect(
      find.text('${shown.query}0').hitTestable(),
      findsOneWidget,
      reason: '표시 탭의 쪽이 실제로 보인다',
    );
  }

  Offset body(WidgetTester tester) =>
      tester.getCenter(find.byType(PageView)) + const Offset(0, 120);

  testWidgets('탭을 누른 직후 본문을 눌렀다 떼면(넘김 끊김) 탭과 쪽이 같다', (tester) async {
    final router = await pump(tester);
    await tester.tap(findText('통계').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final g = await tester.startGesture(body(tester));
    await tester.pump(const Duration(milliseconds: 100));
    await g.up();
    await tester.pumpAndSettle();
    expectInSync(tester, router);
  });

  testWidgets('탭을 누른 직후 본문을 위아래로 스크롤해도 탭과 쪽이 같다', (tester) async {
    final router = await pump(tester);
    await tester.tap(findText('통계').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.dragFrom(body(tester), const Offset(0, -200));
    await tester.pumpAndSettle();
    expectInSync(tester, router);
  });

  testWidgets('탭을 누른 직후 옆으로 끌어 다른 쪽에 놓아도 탭과 쪽이 같다', (tester) async {
    final router = await pump(tester);
    await tester.tap(findText('예산').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final g = await tester.startGesture(body(tester));
    await g.moveBy(const Offset(40, 0));
    await tester.pump();
    await g.moveBy(const Offset(40, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expectInSync(tester, router);
  });

  testWidgets('넘김이 끊긴 뒤에도 다음 탭 누름이 그대로 듣는다', (tester) async {
    final router = await pump(tester);
    await tester.tap(findText('통계').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.dragFrom(body(tester), const Offset(0, -200));
    await tester.pumpAndSettle();
    for (final (label, tab) in [
      ('통계', MoneyTab.stats),
      ('자산', MoneyTab.assets),
      ('예산', MoneyTab.budget),
    ]) {
      await tester.tap(findText(label).first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<PTabs<MoneyTab>>(find.byType(PTabs<MoneyTab>)).value,
        tab,
      );
      expectInSync(tester, router);
    }
  });
}
