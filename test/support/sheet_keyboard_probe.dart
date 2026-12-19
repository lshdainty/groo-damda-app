// 시트 키보드 짜임(bottom-sheet.md 키보드 규정) 시험의 공용 잣대 — 머리가 본문 스크롤 안에 들었는지 · 초점 칸이 다 보이는지를 잰다.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const sheetHeaderKey = ValueKey('p-bottom-sheet-header');
const sheetFooterKey = ValueKey('p-bottom-sheet-footer');

const sheetRootKey = ValueKey('p-bottom-sheet-root');

/// 본문 스크롤 — 시트 안 첫 스크롤(머리에는 스크롤이 없고, 본문 안 가로 줄 · 안쪽 목록은 그 뒤다).
Finder get sheetScrollable => find
    .descendant(of: find.byKey(sheetRootKey), matching: find.byType(Scrollable))
    .first;

/// 머리가 본문과 함께 스크롤되는 짜임인지 — 머리가 본문 스크롤 상자 안에 있다.
bool sheetHeaderScrolls() => find
    .descendant(of: sheetScrollable, matching: find.byKey(sheetHeaderKey))
    .evaluate()
    .isNotEmpty;

/// 본문 스크롤 칸(뷰포트)의 자리.
Rect sheetScrollBox(WidgetTester tester) => tester.getRect(sheetScrollable);

ScrollPosition sheetScrollPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(sheetScrollable).position;

/// 본문이 보이는 자리 — 머리가 고정이면 머리 아래부터, 스크롤되면 스크롤 칸 위부터 바닥 위까지(바닥이 없으면 칸 아래까지).
double sheetVisibleBody(WidgetTester tester) {
  final box = sheetScrollBox(tester);
  final top = sheetHeaderScrolls()
      ? box.top
      : tester.getRect(find.byKey(sheetHeaderKey)).bottom;
  final footer = find.byKey(sheetFooterKey);
  final bottom = footer.evaluate().isEmpty
      ? box.bottom
      : tester.getRect(footer).top;
  return bottom - top;
}

/// [field] 가 본문 스크롤 칸 안 · 바닥 위 · 화면 키보드 위에 다 보이는지.
void expectFieldFullyShown(
  WidgetTester tester,
  Finder field, {
  required double keyboardTop,
}) {
  final f = tester.getRect(field);
  final box = sheetScrollBox(tester);
  expect(f.top, greaterThanOrEqualTo(box.top - 0.5), reason: '칸 윗변 ≥ 스크롤 칸 윗변');
  expect(
    f.bottom,
    lessThanOrEqualTo(box.bottom + 0.5),
    reason: '칸 아랫변 ≤ 스크롤 칸 아랫변',
  );
  if (!sheetHeaderScrolls()) {
    expect(
      f.top,
      greaterThanOrEqualTo(
        tester.getRect(find.byKey(sheetHeaderKey)).bottom - 0.5,
      ),
      reason: '칸 윗변 ≥ 머리 아랫변',
    );
  }
  final footer = find.byKey(sheetFooterKey);
  if (footer.evaluate().isNotEmpty) {
    expect(
      f.bottom,
      lessThanOrEqualTo(tester.getRect(footer).top + 0.5),
      reason: '칸 아랫변 ≤ 바닥 윗변',
    );
  }
  expect(f.bottom, lessThanOrEqualTo(keyboardTop + 0.5), reason: '키보드 위');
}
