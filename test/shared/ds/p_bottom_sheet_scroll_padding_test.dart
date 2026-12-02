// Bottom Sheet 본문 스크롤 여유(scroll-padding) 위 4 · 아래 4 — groo-design #276 · #279(bottom-sheet.yaml body.scrollPadding).
// 끝 흐림 없는 본문은 위 안쪽 4 를 두어 맨 위(오프셋 0)에서 첫 줄 컨트롤의 초점 고리(바깥 4)가 칸 안에 든다. 본문을 내린 뒤
// 키보드로 위 컨트롤에 돌아오면(Shift+Tab) 기본 `ensureVisible` 은 칸을 컨트롤 윗변에 맞춰 고리 윗변이 칸 위로 4 잘린다 —
// 그래서 초점 · 드러내기로 칸을 옮길 때는 4 더 올려 멈춘다. 아래로 갈 때(Tab)도 같다 — 기본 셈은 컨트롤 아랫변을 칸 아랫변에
// 맞춰 고리 아랫변이 칸 아래로 4 잘리므로 4 더 내려 멈춘다(바닥 바로 위 본문 아래 안쪽 4 가 맨 끝의 고리 자리).
//
// 여유는 시트 부품(본문 스크롤 위치) 한 곳에 있다 — 초점을 옮긴 정책이 어느 묶음(본문 · 줄 안 꺾쇠 묶음 · 바닥)에 있어도 같다.
//
// 시트는 모달이라 초점이 끝 ↔ 처음을 돌아간다. Flutter 순회는 가는 방향 쪽으로만 드러내라고 부르는데(Tab = keepVisibleAtEnd,
// Shift+Tab = keepVisibleAtStart), 넘어간 칸은 반대쪽에 숨어 있다 — 같은 본문 스크롤 위치가 반대쪽에 숨은 칸도 드러낸다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_parent_item.dart';

const _count = 16;

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

/// 버튼 줄 — Button small 36 을 사이 12 로 쌓는다(본문이 넘친다).
Widget _buttons() => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  spacing: PSpacing.x3,
  children: [
    for (var i = 0; i < _count; i++)
      PButton(
        key: ValueKey('b$i'),
        label: '버튼 $i',
        size: PButtonSize.small,
        onPressed: () {},
      ),
  ],
);

/// 하위 줄을 접는 부모 줄 — 줄마다 꺾쇠 단추 · 줄을 제 초점 묶음(OrderedTraversalPolicy)에 둔다.
Widget _parents() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (var i = 0; i < _count; i++)
      PListParentItem(
        key: ValueKey('p$i'),
        title: '카테고리 $i',
        expandLabel: '카테고리 $i 하위 카테고리',
        onTap: () {},
      ),
  ],
);

PBottomSheetContent _content(Widget body, {bool flush = false}) =>
    PBottomSheetContent(
      title: '기간',
      closeLabel: '닫기',
      flushBody: flush,
      body: body,
      footer: [PButton(label: '적용', size: PButtonSize.large, onPressed: () {})],
    );

/// 본문 스크롤 칸(뷰포트).
Finder get _scrollable => find.descendant(
  of: find.byKey(const ValueKey('p-bottom-sheet-body')),
  matching: find.byType(Scrollable),
);

Rect _scrollBox(WidgetTester tester) => tester.getRect(_scrollable);

double _offset(WidgetTester tester) =>
    tester.state<ScrollableState>(_scrollable).position.pixels;

/// 지금 초점이 있는 컨트롤의 자리.
Rect _focused() => FocusManager.instance.primaryFocus!.rect;

/// 그려진 초점 고리 — 버튼의 고리는 보이는 상자 바깥 4 다.
Rect _ring(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('focus-ring')).first);

void _setUp(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
}

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// 머리 닫기 단추에 초점이 있나.
bool _closeFocused(WidgetTester tester) {
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return false;
  final target = find.byKey(const ValueKey('p-bottom-sheet-close')).evaluate();
  return target.isNotEmpty && _isUnder(c, target.single);
}

/// 바닥 단추.
Rect _footer(WidgetTester tester) =>
    tester.getRect(find.widgetWithText(PButton, '적용'));

/// 시트를 라우트로 띄운다.
Future<void> _openSheet(WidgetTester tester) async {
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => _content(_buttons()),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

bool _isUnder(BuildContext context, Element target) {
  if (context == target) return true;
  var found = false;
  context.visitAncestorElements((a) {
    found = a == target;
    return !found;
  });
  return found;
}

/// [key] 안에서 Tab 으로 닿는 초점 노드들(트리 차례).
List<FocusNode> _nodesIn(Key key) {
  final target = find.byKey(key).evaluate().first;
  return FocusManager.instance.rootScope.descendants
      .where(
        (n) =>
            n is! FocusScopeNode &&
            n.context != null &&
            n.canRequestFocus &&
            !n.skipTraversal &&
            _isUnder(n.context!, target),
      )
      .toList();
}

/// [key] 안의 마지막 초점 노드에 초점을 준다.
void _focusIn(Key key) => _nodesIn(key).last.requestFocus();

/// 초점이 [key] 안에 있나.
bool _focusUnder(Key key) {
  final c = FocusManager.instance.primaryFocus?.context;
  return c != null && _isUnder(c, find.byKey(key).evaluate().first);
}

/// 맨 아래 컨트롤에서 Shift+Tab 으로 맨 위까지 오르며 칸이 움직인 걸음마다 [check] 한다. 움직인 걸음 수를 돌려준다.
Future<int> _climb(
  WidgetTester tester, {
  required Key first,
  required void Function(double scrollTop) check,
}) async {
  var moved = 0;
  for (var i = 0; i < 4 * _count; i++) {
    final before = _offset(tester);
    await _tab(tester, back: true);
    if (_offset(tester) != before) {
      moved++;
      check(_scrollBox(tester).top);
    }
    if (_focusUnder(first) &&
        FocusManager.instance.primaryFocus == _nodesIn(first).first) {
      break;
    }
  }
  return moved;
}

void main() {
  group('버튼 본문', () {
    testWidgets('Shift+Tab 으로 위로 돌아오면 고리 윗변이 칸 윗변 안에 든다 — 맨 위는 오프셋 0', (
      tester,
    ) async {
      _setUp(tester);
      await tester.pumpWidget(
        _app(Scaffold(body: PBottomSheetView(content: _content(_buttons())))),
      );
      // 맨 아래 버튼으로 — 본문이 끝까지 내려간다
      _focusIn(ValueKey('b${_count - 1}'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(ValueKey('b${_count - 1}')));
      await tester.pump();
      expect(_offset(tester), greaterThan(100));

      final moved = await _climb(
        tester,
        first: const ValueKey('b0'),
        check: (top) {
          // 고리 윗변 − 칸 윗변 = 0(잘리지 않는다, 4 더 올리지도 않는다)
          expect(_ring(tester).top - top, 0);
          expect(_focused().top - top, PSpacing.x1);
        },
      );
      expect(moved, greaterThan(3));
      // 맨 위 버튼 — 본문 위 안쪽 4 가 있으니 오프셋 0 이다(전에는 4 에서 멈춰 고리가 4 잘렸다)
      expect(_offset(tester), 0);
      expect(_ring(tester).top - _scrollBox(tester).top, 0);
    });

    testWidgets('Tab 으로 내려갈 때는 4 더 내려 멈춘다 — 고리 아랫변이 칸 아랫변에 붙는다', (
      tester,
    ) async {
      _setUp(tester);
      await tester.pumpWidget(
        _app(Scaffold(body: PBottomSheetView(content: _content(_buttons())))),
      );
      _focusIn(const ValueKey('b0'));
      await tester.pump();
      // 오프셋 0 에서 첫 버튼에 초점 — 움직이지 않고 고리가 칸 안에 든다
      expect(_offset(tester), 0);
      expect(_ring(tester).top - _scrollBox(tester).top, 0);

      var moved = 0;
      for (var i = 1; i < _count; i++) {
        final before = _offset(tester);
        await _tab(tester);
        if (_offset(tester) != before) {
          moved++;
          // 고리 아랫변 − 칸 아랫변 = 0(잘리지 않는다), 컨트롤 아랫변은 칸 아랫변 4 위
          expect(_ring(tester).bottom - _scrollBox(tester).bottom, 0);
          expect(_scrollBox(tester).bottom - _focused().bottom, PSpacing.x1);
        }
      }
      expect(moved, greaterThan(3));
      // 맨 아래 버튼 — 끝까지 내려가고(본문 아래 안쪽 4 가 고리 자리) 고리가 칸 안에 든다
      final pos = tester.state<ScrollableState>(_scrollable).position;
      expect(_offset(tester), pos.maxScrollExtent);
      expect(_ring(tester).bottom - _scrollBox(tester).bottom, 0);
    });

    testWidgets('라우트로 띄운 시트도 같다(본문 스크롤 컨트롤러)', (tester) async {
      _setUp(tester);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => PBottomSheet.show<void>(
                    context,
                    builder: (_) => _content(_buttons()),
                  ),
                  child: const Text('열기'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      _focusIn(ValueKey('b${_count - 1}'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(ValueKey('b${_count - 1}')));
      await tester.pump();
      expect(_offset(tester), greaterThan(100));

      final moved = await _climb(
        tester,
        first: const ValueKey('b0'),
        check: (top) => expect(_ring(tester).top - top, 0),
      );
      expect(moved, greaterThan(3));
      expect(_offset(tester), 0);
      expect(_ring(tester).top - _scrollBox(tester).top, 0);
    });
  });

  testWidgets('줄 안 꺾쇠 묶음(OrderedTraversalPolicy)에서 옮겨도 4 더 올려 멈춘다', (
    tester,
  ) async {
    _setUp(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: PBottomSheetView(content: _content(_parents(), flush: true)),
        ),
      ),
    );
    _focusIn(ValueKey('p${_count - 1}'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(ValueKey('p${_count - 1}')));
    await tester.pump();
    expect(_offset(tester), greaterThan(100));

    final moved = await _climb(
      tester,
      first: const ValueKey('p0'),
      // 꺾쇠 단추 · 줄 — 드러난 컨트롤 윗변이 칸 윗변에서 4 아래다
      check: (top) => expect(_focused().top - top, PSpacing.x1),
    );
    expect(moved, greaterThan(3));
    expect(_offset(tester), 0);
  });

  group('끝 ↔ 처음 넘김 — 넘어간 칸도 드러낸다', () {
    testWidgets('끝에서 Tab — 바닥 단추에서는 본문이 그대로, 처음 칸으로 넘어오면 고리까지 칸 안', (
      tester,
    ) async {
      _setUp(tester);
      await _openSheet(tester);
      // 본문 맨 아래 버튼 — 본문이 끝까지 내려간다
      _focusIn(ValueKey('b${_count - 1}'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(ValueKey('b${_count - 1}')));
      await tester.pump();
      final bottom = _offset(tester);
      expect(bottom, greaterThan(100));

      // 바닥 단추(본문 밖) — 본문을 움직이지 않는다
      await _tab(tester);
      expect(_focusUnder(const ValueKey('b0')), isFalse);
      expect(FocusManager.instance.primaryFocus!.rect, _footer(tester));
      expect(_offset(tester), bottom);

      // 끝 → 처음: 머리 닫기(머리 → 본문 → 바닥 차례의 처음) — 본문은 아직 그대로
      await _tab(tester);
      expect(_closeFocused(tester), isTrue);
      expect(_offset(tester), bottom);

      // 머리 → 본문 첫 버튼. 전에는 오프셋이 그대로라 칸 위(−132)에 숨었다
      await _tab(tester);
      expect(
        FocusManager.instance.primaryFocus,
        _nodesIn(const ValueKey('b0')).first,
      );
      final box = _scrollBox(tester);
      expect(_offset(tester), 0);
      expect(_ring(tester).top - box.top, 0);
      expect(_focused().top - box.top, PSpacing.x1);
      expect(_ring(tester).bottom, lessThanOrEqualTo(box.bottom));
    });

    testWidgets('처음에서 Shift+Tab — 머리 닫기 → 바닥 단추 → 끝 칸이 칸 안 · 바닥 단추에 가리지 않는다', (
      tester,
    ) async {
      _setUp(tester);
      await _openSheet(tester);
      _focusIn(const ValueKey('b0'));
      await tester.pump();
      expect(_offset(tester), 0);

      // 본문 첫 칸 → 머리 닫기(보이는 차례 머리 → 본문 → 바닥을 거꾸로)
      await _tab(tester, back: true);
      expect(_closeFocused(tester), isTrue);
      expect(_offset(tester), 0);

      // 머리 처음 → 끝: 바닥 단추 — 본문은 그대로다
      await _tab(tester, back: true);
      expect(FocusManager.instance.primaryFocus!.rect, _footer(tester));
      expect(_offset(tester), 0);

      // 바닥 → 본문 끝: 본문 마지막 버튼. 전에는 오프셋 0 그대로라 바닥 단추 뒤 · 칸 아래(860)에 남았다
      await _tab(tester, back: true);
      expect(_focusUnder(ValueKey('b${_count - 1}')), isTrue);
      final box = _scrollBox(tester);
      expect(_offset(tester), greaterThan(100));
      // 아래로 갈 때(Tab)와 같은 자리 — 고리 아랫변이 칸 아랫변에 붙는다(컨트롤 아랫변은 4 위, 본문 아래 안쪽 4 · 스크롤 여유 4)
      expect(_ring(tester).bottom - box.bottom, 0);
      expect(box.bottom - _focused().bottom, PSpacing.x1);
      expect(_ring(tester).top, greaterThanOrEqualTo(box.top));
      expect(_focused().bottom, lessThanOrEqualTo(_footer(tester).top));
    });
  });
}
