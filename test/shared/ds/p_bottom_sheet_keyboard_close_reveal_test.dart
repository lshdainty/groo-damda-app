// 키보드가 떠 있는 시트에서 키보드 순회 — QA 2026-12-02(#646 · #647 후속, 안드로이드 글자 2.0 저축 목표 추가).
//
// A) 이름 칸(키보드 뜸)에서 Shift+Tab 으로 끝 줄로 넘기면 키보드가 닫힌다. 드러냄은 키보드가 떠 있던 칸으로 셈했고, 키보드가
//    닫히는 마지막 구간에 시트가 최대 높이(90%)에 닿으면 아래 안전 영역만큼 칸이 다시 줄어든다 — 스크롤 위치는 칸이 커질 때만
//    깎이고 줄어들 때는 그대로라 끝 줄 아래 · 고리 아랫변이 바닥 단추 뒤에 남았다. 칸 높이가 바뀌면 초점 칸을 한 번 더 드러낸다.
// B) 키보드로 칸이 작아지면 본문 아래쪽 칸이 바닥 단추 아래로 밀려나 읽는 차례(화면 위치)에서 바닥 단추가 앞에 섰다(목표 금액
//    에서 Tab → [추가]). 본문을 초점 묶음 하나로 둔다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

const _count = 8;

/// 아래 안전 영역(홈 표시줄) — 키보드가 떠 있으면 시트가 키보드 위에 서므로 더하지 않는다.
const _navBar = 24.0;

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

/// 본문 스크롤 칸 — 글 입력 칸도 제 Scrollable 을 가지므로 가장 바깥 것.
Finder get _scrollable => find
    .descendant(
      of: find.byKey(const ValueKey('p-bottom-sheet-body')),
      matching: find.byType(Scrollable),
    )
    .first;

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_scrollable).position;

Rect _focused() => FocusManager.instance.primaryFocus!.rect;

Rect _ring(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('focus-ring')).first);

Rect _footer(WidgetTester tester) =>
    tester.getRect(find.widgetWithText(PButton, '추가'));

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// 키보드 높이 — 안드로이드처럼 padding.bottom 은 viewPadding 에서 키보드가 먹은 만큼 빠진다.
void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    top: 24,
    bottom: (_navBar - height).clamp(0, _navBar),
  );
}

/// 초점이 [key] 위젯 안에 있나.
bool _focusIn(Key key) {
  final target = find.byKey(key).evaluate().single;
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return false;
  if (c == target) return true;
  var found = false;
  c.visitAncestorElements((e) {
    found = e == target;
    return !found;
  });
  return found;
}

/// 저축 목표 추가처럼 — 글 입력 칸 셋 + 줄들 + 글 입력 칸 + 끝 줄 + 바닥 [추가].
Future<(FocusNode, FocusNode)> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: _navBar);
  _keyboard(tester, 0);
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  final name = FocusNode(debugLabel: 'name');
  final memo = FocusNode(debugLabel: 'memo');
  addTearDown(name.dispose);
  addTearDown(memo.dispose);
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => PBottomSheetContent(
                  title: '목표 추가',
                  closeLabel: '닫기',
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: PSpacing.x6,
                    children: [
                      PInput(key: const ValueKey('name'), focusNode: name),
                      const PInput(key: ValueKey('amount')),
                      const PInput(key: ValueKey('current')),
                      for (var i = 0; i < _count; i++)
                        PButton(
                          key: ValueKey('b$i'),
                          label: '버튼 $i',
                          size: PButtonSize.small,
                          onPressed: () {},
                        ),
                      PInput(key: const ValueKey('memo'), focusNode: memo),
                      PButton(
                        key: const ValueKey('last'),
                        label: '끝 줄',
                        size: PButtonSize.small,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  footer: [
                    PButton(
                      label: '추가',
                      size: PButtonSize.large,
                      onPressed: () {},
                    ),
                  ],
                ),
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
  return (name, memo);
}

/// 키보드가 닫힌다(안드로이드 IME 닫힘처럼 여러 프레임) — 마지막 구간에 시트가 최대 높이에 닿고 아래 안전 영역만큼 칸이 다시
/// 줄어든다. 그 줄어듦을 겪었는지 돌려준다.
Future<bool> _closeKeyboard(WidgetTester tester, double from) async {
  var shrank = false;
  var last = _position(tester).viewportDimension;
  const frames = 18;
  for (var i = 1; i <= frames; i++) {
    _keyboard(tester, from * (1 - Curves.fastOutSlowIn.transform(i / frames)));
    await tester.pump(const Duration(milliseconds: 16));
    final v = _position(tester).viewportDimension;
    if (v < last) shrank = true;
    last = v;
  }
  await tester.pumpAndSettle();
  return shrank;
}

/// 끝 줄 — 끝까지 내려가 고리 아랫변이 칸 아랫변 안(컨트롤 아랫변은 4 위), 바닥 단추 뒤에 가리지 않는다.
void _expectLastRevealed(WidgetTester tester) {
  expect(_focusIn(const ValueKey('last')), isTrue);
  final pos = _position(tester);
  final box = tester.getRect(_scrollable);
  expect(pos.pixels, pos.maxScrollExtent);
  expect(_ring(tester).bottom, lessThanOrEqualTo(box.bottom));
  expect(box.bottom - _focused().bottom, PSpacing.x1);
  expect(_ring(tester).bottom, lessThanOrEqualTo(_footer(tester).top));
}

void main() {
  testWidgets('A — 키보드 뜬 글 칸에서 Tab 으로 끝 줄, 키보드가 닫힌 뒤 끝 줄 고리가 칸 안 · 바닥 단추 위', (
    tester,
  ) async {
    final (_, memo) = await _open(tester);
    memo.requestFocus();
    await tester.pump();
    _keyboard(tester, 300);
    await tester.pumpAndSettle();

    // 글 칸 → 끝 줄: 키보드가 떠 있는 칸으로 드러낸 뒤 키보드가 닫힌다
    await _tab(tester);
    expect(_focusIn(const ValueKey('last')), isTrue);
    expect(
      await _closeKeyboard(tester, 300),
      isTrue,
      reason: '닫히는 끝에 칸이 다시 줄어드는 경우',
    );
    _expectLastRevealed(tester);
  });

  testWidgets('A — 키보드 뜬 첫 칸에서 Shift+Tab → 머리 닫기 → 바닥 단추 → 끝 줄이 칸 안', (
    tester,
  ) async {
    final (name, _) = await _open(tester);
    name.requestFocus();
    await tester.pump();
    _keyboard(tester, 300);
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, 0);

    // 본문 첫 칸 → 머리 닫기(보이는 차례를 거꾸로) — 글 칸을 떠나 키보드가 닫힌다
    await _tab(tester, back: true);
    expect(_focusIn(const ValueKey('p-bottom-sheet-close')), isTrue);
    expect(await _closeKeyboard(tester, 300), isTrue);
    // 머리 처음 → 끝: 바닥 단추, 한 번 더 → 본문 끝 줄
    await _tab(tester, back: true);
    expect(_focused(), _footer(tester));
    await _tab(tester, back: true);
    await tester.pumpAndSettle();
    _expectLastRevealed(tester);
  });

  testWidgets('A — 손으로 끈 뒤에는 칸 높이가 바뀌어도 되돌리지 않는다', (tester) async {
    await _open(tester);
    // 끝 줄까지 Tab(키보드 없음) — 끝까지 내려간다
    for (var i = 0; i < 8 + _count; i++) {
      await _tab(tester);
      if (_focusIn(const ValueKey('last'))) break;
    }
    expect(_focusIn(const ValueKey('last')), isTrue);
    expect(_position(tester).pixels, greaterThan(0));

    // 손으로 맨 위까지 끈다 → 칸 높이가 바뀌어도 그 자리 그대로
    await tester.drag(_scrollable, const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, 0);
    _keyboard(tester, 100);
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, 0);
  });

  testWidgets('B — 키보드로 칸이 작아도 Tab 은 본문 칸을 차례로 지나 마지막에 바닥 단추', (tester) async {
    final (name, _) = await _open(tester);
    name.requestFocus();
    await tester.pump();
    _keyboard(tester, 400);
    await tester.pumpAndSettle();
    // 본문 아래쪽 칸이 바닥 단추 아래로 밀려나 있다(재현 조건)
    final footerTop = _footer(tester).top;
    final hidden = tester.getRect(find.byKey(const ValueKey('last')));
    expect(hidden.top, greaterThan(footerTop));

    final order = <String>[
      'amount',
      'current',
      for (var i = 0; i < _count; i++) 'b$i',
      'memo',
      'last',
    ];
    for (final k in order) {
      await _tab(tester);
      await tester.pumpAndSettle();
      expect(_focusIn(ValueKey(k)), isTrue, reason: '$k 차례');
    }
    // 본문 끝 다음이 바닥 단추
    await _tab(tester);
    expect(_focused(), _footer(tester));
  });
}
