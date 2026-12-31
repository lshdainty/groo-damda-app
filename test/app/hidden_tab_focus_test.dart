// 안 보이는 탭 · 쪽은 키보드 초점을 받지 않고 읽히지 않는다 — 보이는 탭의 끝 다음은 바로 메뉴 막대다.
//
// QA F4(안드로이드 6b4ea1c4): 예산 탭에서 [예산 설정] 다음 Tab 부터 테두리가 사라지고 스무 번째에야 메뉴 막대에 닿았다. 그 사이
// Enter 는 가려진 다른 탭의 "월 선택" 시트를 열었다. 네 탭을 모두 살려 두는 쪽 넘김(PageView)이 안 보이는 쪽을 초점에서 빼지 않았다.
//
// 진짜 `GrooDamdaApp` 에서 다른 탭을 모두 연 뒤(열어야 살아 있다) 잰다.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/features/money/presentation/money_bundle_screen.dart';
import 'package:groo_damda_app/shared/ds/bottom_navigation/p_bottom_navigation.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';

import '../support/live_app.dart';
import '../support/plain_text.dart';
import '../support/tab_to.dart';

const _width = 390.0;
const _names = ['가계부', '자산', '통계', '예산'];

Finder _tab(String name) =>
    find.descendant(of: find.byType(PTabs<MoneyTab>), matching: findText(name));

FocusNode get _focus => FocusManager.instance.primaryFocus!;

bool _within<T extends Widget>() =>
    _focus.context?.findAncestorWidgetOfExactType<T>() != null;

/// 초점이 안 보이는 자리에 있는가 — 화면 옆으로 나간 쪽이거나 가려진(Offstage) 가지.
bool _hidden() {
  final context = _focus.context;
  if (context == null || _focus is FocusScopeNode) return false;
  final rect = _focus.rect;
  // 살려 둔 채 뗀 쪽(KeepAlive)은 자리가 없어 셈이 유한하지 않거나 0 이다
  if (!rect.isFinite || rect.isEmpty) return true;
  if (rect.right <= 0 || rect.left >= _width) return true;
  var off = false;
  context.visitAncestorElements((e) {
    final w = e.widget;
    if (w is Offstage && w.offstage) off = true;
    return !off;
  });
  return off;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// 네 탭을 모두 열고 [last] 에서 멈춘다.
Future<LiveServer> _visitAll(
  WidgetTester tester,
  String last, {
  String? broken,
}) async {
  final app = await openLiveApp(tester, '/expense', broken: broken);
  for (final name in [..._names.where((n) => n != last), last]) {
    await tester.tap(_tab(name));
    await waitLive(tester, 1200);
  }
  return app.server;
}

bool _selected(WidgetTester tester, MoneyTab tab) =>
    tester.widget<PTabs<MoneyTab>>(find.byType(PTabs<MoneyTab>)).value == tab;

Future<void> _drain(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 15));

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final name in _names) {
    testWidgets('$name 탭 — Tab 은 보이는 자리만 돌고, 탭의 끝 다음은 메뉴 막대', (tester) async {
      await _visitAll(tester, name);
      await tabTo(tester, () => _within<PTabs<MoneyTab>>());
      final seen = <String>[];
      while (!_within<PBottomNavigation>()) {
        await _key(tester, LogicalKeyboardKey.tab);
        seen.add(focusedText());
        expect(_hidden(), isFalse, reason: 'Tab ${seen.length} — $seen');
        expect(seen.length, lessThan(60), reason: '$seen');
      }
      expect(focusedText(), '홈', reason: '$seen');
      // 거꾸로 돌아와도 안 보이는 탭에 들르지 않는다
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      for (var i = 0; i < seen.length; i++) {
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_hidden(), isFalse, reason: 'Shift+Tab ${i + 1}');
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await _drain(tester);
    });
  }

  testWidgets('키보드로 탭을 바꾸면 초점은 고른 탭에 남고, 다음 Tab 은 그 탭의 본문', (tester) async {
    await _visitAll(tester, '가계부');
    await tabTo(tester, () => _within<PTabs<MoneyTab>>());
    await _key(tester, LogicalKeyboardKey.arrowRight);
    if (!_selected(tester, MoneyTab.assets)) {
      await _key(tester, LogicalKeyboardKey.enter);
    }
    await waitLive(tester, 1000);
    expect(_selected(tester, MoneyTab.assets), isTrue);
    expect(focusedText(), '자산');
    expect(_within<PTabs<MoneyTab>>(), isTrue);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_hidden(), isFalse, reason: focusedText());
    expect(_within<PageView>(), isTrue, reason: focusedText());
    await _drain(tester);
  });

  testWidgets('본문에 초점을 둔 채 손가락으로 넘기면 초점은 고른 탭으로 간다', (tester) async {
    await _visitAll(tester, '예산');
    await tabTo(tester, () => _within<PageView>());
    final before = _focus;
    // 넘기는 중 — 반이 안 넘으면 고른 탭도 초점도 그대로다
    final drag = await tester.startGesture(const Offset(60, 600));
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_selected(tester, MoneyTab.budget), isTrue);
    expect(before.hasPrimaryFocus, isTrue);
    for (var i = 0; i < 11; i++) {
      await drag.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await waitLive(tester, 1500);
    expect(_selected(tester, MoneyTab.stats), isTrue);
    expect(_hidden(), isFalse, reason: focusedText());
    // 고른 탭에 — 옛 탭(예산)에 두면 Enter 가 되돌린다
    expect(focusedText(), '통계');
    expect(_within<PTabs<MoneyTab>>(), isTrue);
    await _key(tester, LogicalKeyboardKey.enter);
    await waitLive(tester, 600);
    expect(find.byType(PBottomSheetContent), findsNothing);
    expect(_selected(tester, MoneyTab.stats), isTrue);
    for (var i = 0; i < 6; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_hidden(), isFalse, reason: focusedText());
    }
    await _drain(tester);
  });

  testWidgets('손가락으로만 쓰면 탭을 바꿔도 초점이 생기지 않는다', (tester) async {
    await openLiveApp(tester, '/expense');
    await tester.tap(_tab('예산'));
    await waitLive(tester, 1000);
    expect(_focus, isA<FocusScopeNode>());
    await _drain(tester);
  });

  testWidgets('안 보이는 탭은 읽히지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _visitAll(tester, '예산');
    final outside = <String>[];
    void visit(SemanticsNode node, Matrix4 parent) {
      final m = parent.multiplied(node.transform ?? Matrix4.identity());
      final r = MatrixUtils.transformRect(m, node.rect);
      if (node.label.isNotEmpty &&
          !node.flagsCollection.isHidden &&
          (r.right <= 0 || r.left >= _width * 3)) {
        outside.add(node.label);
      }
      node.visitChildren((c) {
        visit(c, m);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .single
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
      Matrix4.identity(),
    );
    expect(outside, isEmpty);
    handle.dispose();
    await _drain(tester);
  });

  testWidgets('카테고리 관리 — 안 보이는 수입 목록에 초점이 가지 않는다', (tester) async {
    final app = await openLiveApp(tester, '/more');
    app.router.push('/categories');
    await waitLive(tester, 1500);
    for (var i = 0; i < 20; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_hidden(), isFalse, reason: focusedText());
    }
    await _drain(tester);
  });

  testWidgets('셸 — 가계부 · 캘린더를 연 뒤 "전체" 에서 Tab 은 가려진 화면에 들르지 않는다', (
    tester,
  ) async {
    await _visitAll(tester, '예산');
    for (final name in ['캘린더', '전체']) {
      await tester.tap(
        find.descendant(
          of: find.byType(PBottomNavigation),
          matching: findText(name),
        ),
      );
      await waitLive(tester, 1200);
    }
    for (var i = 0; i < 40; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_hidden(), isFalse, reason: 'Tab ${i + 1} — ${focusedText()}');
    }
    await _drain(tester);
  });

  testWidgets('다른 탭을 연 뒤 예산 실패 → [다시 시도] 성공 — 초점은 안 보이는 탭의 제목으로 가지 않는다', (
    tester,
  ) async {
    final server = await _visitAll(tester, '예산', broken: '/');
    await tabTo(tester, () => focusedText() == '다시 시도');
    server.broken = null;
    await _key(tester, LogicalKeyboardKey.enter);
    for (var t = 0; t < 2000; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(_hidden(), isFalse, reason: '${t}ms — ${focusedText()}');
    }
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_hidden(), isFalse, reason: focusedText());
    await _drain(tester);
  });
}
