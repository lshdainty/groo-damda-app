import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plain_text.dart';

/// 키보드 사용자처럼 Tab 만으로 [there] 가 참인 자리까지 간다. 그 전에 지나온 자리들을 돌려준다 — `requestFocus` 로 바로 두면
/// 범위의 초점 기록(바로 앞 자리)이 비어, 자리가 사라질 때 Flutter 가 앞 자리를 되살리는 길을 재지 못한다.
Future<List<FocusNode>> tabTo(
  WidgetTester tester,
  bool Function() there, {
  int limit = 40,
}) async {
  final passed = <FocusNode>[];
  for (var i = 0; i < limit; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    if (there()) return passed;
    final node = FocusManager.instance.primaryFocus;
    if (node != null && node is! FocusScopeNode) passed.add(node);
  }
  fail('Tab $limit번으로 닿지 못했다');
}

/// 지금 초점이 든 자리의 첫 글 — 단추 글 · 제목. 글이 없으면 노드 이름(시트 표면 `PBottomSheet`), 범위면 "(범위)".
String focusedText() {
  final node = FocusManager.instance.primaryFocus;
  final ctx = node?.context;
  if (node == null || ctx is! Element) return '(없음)';
  if (node is FocusScopeNode) return '(범위)';
  if (node.debugLabel == 'PBottomSheet') return 'PBottomSheet';
  String? first;
  void visit(Element e) {
    final w = e.widget;
    if (first == null && w is Text) {
      final s = plainOf(
        w.data ?? w.textSpan?.toPlainText(includePlaceholders: false) ?? '',
      ).trim();
      if (s.isNotEmpty) first = s;
    }
    e.visitChildren(visit);
  }

  ctx.visitChildren(visit);
  return first ?? '(${node.debugLabel})';
}

/// Tab 만으로 [button] 에 가서 Enter — 앞 자리를 지나온다. 끝나지 않는 그림(스켈레톤)이 남는 화면은 [settle] 을 준다.
Future<void> tabAndPress(
  WidgetTester tester,
  Finder button, {
  Future<void> Function()? settle,
}) async {
  final node = Focus.of(
    tester.element(
      find.descendant(of: button, matching: find.byType(Text)).first,
    ),
  );
  final passed = await tabTo(tester, () => node.hasPrimaryFocus);
  expect(passed, isNotEmpty, reason: '앞 자리를 지나왔다');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await (settle?.call() ?? tester.pumpAndSettle());
}
