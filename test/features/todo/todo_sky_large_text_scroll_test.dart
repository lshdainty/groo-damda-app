// QA 12-30 2 — iOS 가장 큰 글자(AX5 en)에서 [Night sky] 를 펼치면 숨는 머리가 화면보다 커진다. 손을 떼면 50% 스냅이 머리를 다
// 드러내거나(쓸기) 다 숨겨(튕기기) 카드 아래 [Observation report] · [Night sky] 단추 자리에 멈출 수 없었다(3/3). 머리가 스크롤
// 상자보다 크면 스냅하지 않고 손을 뗀 자리에 둔다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/todo/presentation/todo_screen.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import 'todo_test_support.dart';

const _size = Size(402, 874);
const _ax5 = 53 / 17;

Future<void> _openSky(WidgetTester tester) async {
  await pumpApp(
    tester,
    const TodoScreen(),
    overrides: todoOverrides(
      todos: [
        for (var i = 0; i < 12; i++) todo(i + 1, 'Task $i', due: today()),
      ],
    ),
    textScale: _ax5,
    locale: 'en',
    size: _size,
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('Night sky').first);
  await tester.pumpAndSettle();
}

Finder get _report => findWidgetWithText(PButton, 'Observation report');

/// 손가락을 천천히 [dy] 만큼 끌고 뗀다(튕김 없음).
Future<void> _slowDrag(WidgetTester tester, double dy) async {
  final g = await tester.startGesture(const Offset(200, 600));
  const step = 20.0;
  await g.moveBy(Offset(0, dy.sign * 30)); // 슬롭
  await tester.pump(const Duration(milliseconds: 16));
  for (var moved = 0.0; moved < dy.abs(); moved += step) {
    await g.moveBy(Offset(0, dy.sign * step));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await g.up();
  await tester.pumpAndSettle();
}

Rect _screen(WidgetTester tester) => tester.getRect(find.byType(TodoScreen));

void _expectReportShown(WidgetTester tester) {
  final r = tester.getRect(_report);
  final screen = _screen(tester);
  expect(r.top, greaterThanOrEqualTo(screen.top));
  expect(r.bottom, lessThanOrEqualTo(screen.bottom));
  // 보이고 누를 수 있다(목록 · 고정 줄에 가리지 않는다)
  expect(_report.hitTestable(), findsOneWidget);
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets(
    'AX5 en — 펼친 밤하늘이 화면보다 크면 보통 쓸기 두 번으로 [Observation report] 에 닿는다',
    (tester) async {
      await _openSky(tester);
      expect(
        tester.getRect(_report).top,
        greaterThan(_screen(tester).bottom),
        reason: '처음엔 화면 아래',
      );
      // 고치기 전 — 쓸 때마다 손을 떼면 50% 스냅이 머리를 도로 다 드러냈다
      await _slowDrag(tester, -600);
      await _slowDrag(tester, -600);
      _expectReportShown(tester);
    },
  );

  testWidgets('AX5 en — 세게 밀어 머리가 다 숨은 뒤 조금 올리면 [Observation report] 앞에 멈춘다', (
    tester,
  ) async {
    await _openSky(tester);
    await tester.fling(find.byType(TodoScreen), const Offset(0, -2400), 3000);
    await tester.pumpAndSettle();
    expect(_report.hitTestable(), findsNothing, reason: '머리가 다 숨었다');
    // 고치기 전 — 올린 거리가 머리의 50% 보다 작아 손을 떼면 도로 다 숨었다
    await _slowDrag(tester, 360);
    _expectReportShown(tester);
  });

  testWidgets('AX5 en — 펼친 밤하늘을 조금 내렸다 놓아도 도로 다 드러나지 않는다', (tester) async {
    await _openSky(tester);
    final hero = find.byKey(const ValueKey('night-sky-hero'));
    final before = tester.getRect(hero).top;
    await _slowDrag(tester, -200);
    final after = tester.getRect(hero).top;
    expect(after, closeTo(before - 230, 30), reason: '손을 뗀 자리에 남는다');
  });
}
