// 키보드 높이가 화면보다 큰 프레임 — iOS 에서 앱을 처음 띄운 직후 거래 입력 시트에 키보드가 뜰 때, 엔진이 화면보다 훨씬 큰
// 키보드 높이(viewInsets.bottom 약 56만 · 6조 pt)를 한두 프레임 넘겼다(QA 2026-12-18, AX5 en, flutter_run_ax5kb_A2.log).
// 시트 자리 계산(bottom_sheet_route.dart `_SheetLayoutDelegate`)이 그 값을 그대로 빼 시트 최대 높이가 음수가 되고
// (BoxConstraints 0 ≤ h ≤ −568461 NOT NORMALIZED) 레이아웃이 깨져 시트가 사라졌다.
// 키보드는 위 안전 영역 아래 화면보다 클 수 없다 — 그런 값은 앞의 멀쩡한 키보드 높이로 읽고, 시트는 제자리에 남는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import '../../support/plain_text.dart';

Widget _app() => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  builder: (c, child) => MediaQuery(
    // iOS AX5 — 53 / 17
    data: MediaQuery.of(
      c,
    ).copyWith(textScaler: const TextScaler.linear(53 / 17)),
    child: child!,
  ),
  home: Scaffold(
    body: Builder(
      builder: (ctx) => TextButton(
        onPressed: () => PBottomSheet.show<void>(
          ctx,
          form: true,
          builder: (c) => PBottomSheetContent(
            title: 'Add',
            closeLabel: 'Close',
            scrollFog: true,
            body: Column(
              children: [
                PInput(
                  key: const ValueKey('field'),
                  controller: TextEditingController(),
                  placeholder: 'Amount',
                ),
                for (var i = 0; i < 6; i++) const SizedBox(height: 80),
              ],
            ),
          ),
        ),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  // iPhone 17 Pro: 402 × 874 pt, 위 62 · 아래 34
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3.0;
  tester.view.padding = const FakeViewPadding(top: 186, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 186, bottom: 102);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

Rect _sheet(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('p-bottom-sheet-root')));

void main() {
  for (final (name, bogus) in [
    ('약 56만 pt', 568461.0 + 874),
    ('약 6조 pt', 6.0e12),
    ('무한', double.infinity),
  ]) {
    testWidgets('첫 키보드 프레임이 화면보다 크면($name) 시트가 깨지지 않고 제자리에 남는다', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('field')));
      await tester.pump();
      final before = _sheet(tester);

      // 엔진이 넘긴 터무니없는 키보드 높이 한 프레임
      tester.view.viewInsets = FakeViewPadding(bottom: bogus * 3);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '음수 높이 제약');
      final during = _sheet(tester);
      expect(during.height, greaterThan(0));
      expect(during.top, greaterThanOrEqualTo(62), reason: '상태 표시줄 밑');
      expect(during.bottom, lessThanOrEqualTo(874));
      expect(during, before, reason: '앞의 멀쩡한 키보드 높이(0) 자리 그대로');

      // 이어서 진짜 키보드(336pt)가 오면 그 위에 선다
      tester.view.viewInsets = const FakeViewPadding(bottom: 1008);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final after = _sheet(tester);
      expect(after.bottom, closeTo(874 - 336, 0.01));
      expect(after.top, greaterThanOrEqualTo(62));
      expect(find.byType(PBottomSheetContent), findsOneWidget);
    });
  }

  testWidgets('키보드가 떠 있는 동안 터무니없는 프레임이 오면 앞의 키보드 높이 자리에 남는다', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('field')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 1008);
    await tester.pumpAndSettle();
    final before = _sheet(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: 568461.0 * 3);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_sheet(tester), before);
  });
}
