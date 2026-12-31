// 짝 버튼의 Tab · 낭독 차례와, 한 줄 ↔ 쌓임이 바뀔 때 남아야 하는 것(디자인시스템 판정 2026-12-31).
// 나란하면 [취소] → [삭제], 쌓이면 [삭제] → [취소] — 보이는 차례(위 → 아래)다. 바뀌는 순간에도 버튼은 같은 버튼이라 초점 · 로딩 ·
// 처리 중 잠금(두 번 제출 방지)이 남는다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/button/p_responsive_pair.dart';
import '../../support/plain_text.dart';

const _narrow = 180.0;
const _wide = 342.0;

Widget _host(
  double width, {
  bool fitContent = false,
  bool loading = false,
  FutureOr<void> Function()? onPrimary,
}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: width,
        child: PResponsivePair(
          secondaryFitContent: fitContent,
          secondary: PButton(
            label: '취소',
            size: PButtonSize.large,
            variant: PButtonVariant.neutralWeak,
            onPressed: () {},
          ),
          primary: PButton(
            label: '모두 삭제하기',
            size: PButtonSize.large,
            loading: loading,
            onPressed: onPrimary ?? () {},
          ),
        ),
      ),
    ),
  ),
);

final _row = find.byKey(const ValueKey('pair-row'));
final _column = find.byKey(const ValueKey('pair-column'));

/// 초점이 있는 버튼의 라벨
String? _focused() => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<PButton>()
    ?.label;

Future<List<String?>> _tabOrder(WidgetTester tester) async {
  final order = <String?>[];
  for (var i = 0; i < 2; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    order.add(_focused());
  }
  return order;
}

List<String> _spoken(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.flagsCollection.isButton) node.label,
];

void main() {
  for (final fit in [false, true]) {
    final name = fit ? '보조가 글자만큼' : '반씩';

    testWidgets('$name — 나란하면 보조 → 주, 쌓이면 주 → 보조(Tab · 낭독)', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_host(_wide, fitContent: fit));
      expect(_row, findsOneWidget);
      expect(await _tabOrder(tester), ['취소', '모두 삭제하기']);
      expect(_spoken(tester).map(plainOf), ['취소', '모두 삭제하기']);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(_narrow, fitContent: fit));
      expect(_column, findsOneWidget);
      expect(await _tabOrder(tester), ['모두 삭제하기', '취소']);
      expect(_spoken(tester).map(plainOf), ['모두 삭제하기', '취소']);
      semantics.dispose();
    });

    for (final (steps, label) in [(1, '취소'), (2, '모두 삭제하기')]) {
      testWidgets('$name — [$label] 에 초점이 있는 채 쌓이고 풀려도 초점이 남는다', (
        tester,
      ) async {
        await tester.pumpWidget(_host(_wide, fitContent: fit));
        for (var i = 0; i < steps; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(_focused(), label);
        await tester.pumpWidget(_host(_narrow, fitContent: fit));
        await tester.pump();
        expect(_column, findsOneWidget);
        expect(_focused(), label);
        await tester.pumpWidget(_host(_wide, fitContent: fit));
        await tester.pump();
        expect(_row, findsOneWidget);
        expect(_focused(), label);
      });
    }

    testWidgets('$name — 로딩 중에 쌓여도 로딩 · 막힘이 남는다', (tester) async {
      var pressed = 0;
      Widget at(double width) => _host(
        width,
        fitContent: fit,
        loading: true,
        onPrimary: () => pressed++,
      );
      await tester.pumpWidget(at(_wide));
      final state = tester.state(find.byType(PButton).last);
      await tester.pumpWidget(at(_narrow));
      expect(_column, findsOneWidget);
      final primary = find.byWidgetPredicate(
        (w) => w is PButton && w.label == '모두 삭제하기',
      );
      expect(tester.widget<PButton>(primary).loading, isTrue);
      expect(tester.state(primary), same(state));
      await tester.tap(primary, warnIfMissed: false);
      expect(pressed, 0);
    });

    testWidgets('$name — 누른 동작이 끝나기 전에 쌓여도 두 번 제출되지 않는다', (tester) async {
      var pressed = 0;
      final done = Completer<void>();
      Widget at(double width) => _host(
        width,
        fitContent: fit,
        onPrimary: () {
          pressed++;
          return done.future;
        },
      );
      await tester.pumpWidget(at(_wide));
      await tester.tap(findText('모두 삭제하기'));
      await tester.pump();
      expect(pressed, 1);
      await tester.pumpWidget(at(_narrow));
      expect(_column, findsOneWidget);
      await tester.tap(findText('모두 삭제하기'));
      await tester.pump();
      expect(pressed, 1);
      done.complete();
      await tester.pumpAndSettle();
    });
  }
}
