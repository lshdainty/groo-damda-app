// QA 12-30 14 — 앱을 켠 채 글자 크기를 바꾸면(AX5 → 2.0, 2.0 → AX5) 가계부 하위 탭 밑줄이 보고 있는 탭이 아니라 옛 자리에 남았다
// ([통계] 를 보는데 밑줄은 [예산] 쪽, [자산] 도). 줄 폭 · 스크롤 여부가 그대로면 막대를 다시 재지 않았다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';

import '../../support/plain_text.dart';

const _ax5 = 53 / 17;

Finder get _bar => find.byKey(const ValueKey('tabs-indicator'));

/// 탭을 둔 화면 — 글자 크기가 바뀌어도 이 위젯은 다시 만들지 않는다(앱의 가계부 묶음처럼 MediaQuery 를 보지 않는 부모).
class _Screen extends StatelessWidget {
  const _Screen(this.value);
  final String value;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: PTabs<String>(
        semanticLabel: 'Money',
        size: PTabsSize.medium,
        value: value,
        onChanged: (_) {},
        items: const [
          PTab(value: 'ledger', label: 'Ledger'),
          PTab(value: 'assets', label: 'Assets'),
          PTab(value: 'stats', label: 'Stats'),
          PTab(value: 'budget', label: 'Budget'),
        ],
      ),
    ),
  );
}

/// 시스템 글자 크기(앱을 켠 채 설정에서 바꾸는 것과 같은 길)로 띄운다.
Future<void> _pump(WidgetTester tester, String value, double scale) async {
  tester.view.physicalSize = const Size(402 * 2, 874 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(theme: GrooTheme.light(), home: _Screen(value)),
  );
  await tester.pumpAndSettle();
}

/// 막대가 고른 탭 아래에 있다 — 막대 가운데가 그 탭 글의 가로 범위 안.
void _expectUnder(WidgetTester tester, String label) {
  final bar = tester.getRect(_bar);
  final text = tester.getRect(findText(label));
  expect(
    bar.center.dx,
    inInclusiveRange(text.left, text.right),
    reason: '막대 ${bar.left}~${bar.right} · "$label" ${text.left}~${text.right}',
  );
}

void main() {
  for (final (value, label) in const [
    ('stats', 'Stats'),
    ('assets', 'Assets'),
  ]) {
    for (final (from, to) in const [(_ax5, 2.0), (2.0, _ax5), (1.0, 2.0)]) {
      testWidgets('"$label" 을 보는 채 글자 크기 $from → $to — 막대가 그 탭 아래로 따라간다', (
        tester,
      ) async {
        await _pump(tester, value, from);
        _expectUnder(tester, label);
        tester.platformDispatcher.textScaleFactorTestValue = to;
        await tester.pumpAndSettle();
        _expectUnder(tester, label);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
