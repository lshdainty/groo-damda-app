import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
