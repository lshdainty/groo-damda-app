// 의미 이름 찾기 — ds 목록 · 표는 값을 줄 이름에 합친다(03-D 결정 4 A, list_row MergeSemantics). 그래서 "안 읽음" 같은 조각은
// 따로 된 노드가 아니라 줄 이름("오늘 알림⏎안 읽음⏎…") 안에 있다. 보조 기술은 그 줄을 읽을 때 조각도 읽는다.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';

/// 이름에 [part] 가 **한 줄로** 들어 있는 의미 노드 — 합친 이름은 조각마다 줄을 바꾼다.
Finder findSemanticsContaining(String part) =>
    find.bySemanticsLabel(RegExp('(^|\\n)${RegExp.escape(part)}(\\n|\$)'));

/// 보조 기술이 실제로 받는 의미 노드 — 뿌리에서 걸어 모은다. `find.bySemanticsLabel` · `tester.getSemantics` 는 크기 0 이라 트리에서
/// 빠진 노드도 돌려주므로, "읽히는가" 는 이것으로 본다.
List<SemanticsData> spokenNodes(WidgetTester tester) {
  final out = <SemanticsData>[];
  void walk(SemanticsNode n) {
    out.add(n.getSemanticsData());
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

/// 의미 노드가 화면에서 차지하는 자리(논리 픽셀이 아니라 뿌리 좌표 — 서로 겹치는지 볼 때 쓴다).
Rect semanticsRect(SemanticsNode node) {
  var r = node.rect;
  for (SemanticsNode? n = node; n != null; n = n.parent) {
    if (n.transform case final t?) r = MatrixUtils.transformRect(t, r);
  }
  return r;
}

/// 화면의 숨은 표([PChartDataTable])가 모두 보조 기술에서 표 이름 → 줄마다("이름, 열 값, …") 차례로 한 번씩 따로 넘겨지는지 보고, 표마다
/// 읽는 줄을 이은 글을 돌려준다. 머리 줄은 따로 없고, 줄의 자리는 높이 1 을 넘지 않는다(차트 · 범례를 덮지 않게).
/// [count] — 이 화면에 있어야 할 표 수(표가 안 그려져 시험이 헛도는 것을 막는다).
List<String> expectChartTablesSpoken(
  WidgetTester tester, {
  required int count,
}) {
  final tables = tester
      .widgetList<PChartDataTable>(find.byType(PChartDataTable))
      .where((t) => t.visuallyHidden)
      .toList();
  expect(tables, hasLength(count));
  final order = tester.semantics.simulatedAccessibilityTraversal().toList();
  return [
    for (final t in tables)
      () {
        expect(t.rows, isNotEmpty, reason: t.caption);
        final want = [
          t.caption,
          for (final row in t.rows)
            [
              row.first,
              for (var i = 1; i < row.length; i++)
                '${t.columns[i].label} ${row[i]}',
            ].join(', '),
        ];
        // 차트 상자도 같은 이름을 쓰는 화면이 있어, 이름 바로 뒤에 첫 줄이 오는 자리를 찾는다
        final at = [
          for (var i = 0; i + want.length <= order.length; i++)
            if (order[i].label == want[0] && order[i + 1].label == want[1]) i,
        ];
        expect(at, hasLength(1), reason: '낭독 차례에 표가 없다: ${t.caption}');
        final nodes = order.sublist(at.single, at.single + want.length);
        expect([for (final n in nodes) n.label], want);
        for (final n in nodes) {
          expect(n.rect.height, 1, reason: n.label);
        }
        return want.skip(1).join('\n');
      }(),
  ];
}
