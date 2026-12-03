// 끝 흐림 본문의 키보드 드러내기 여유 위 20 · 아래 80 — bottom-sheet.yaml body.scrollPadding(180줄, 2026-10-03 부터). 본문 스크롤
// 위치([PBottomSheetBodyScrollController])가 Tab · 넘김 · 키보드가 오르내린 뒤 · 터치 다시 드러내기에서 이 여유를 쓴다 — 키보드로
// 옮긴 칸(Field 한 벌 — 설명 줄까지)이 아래 흐림 80 · 위 흐림 20 띠에 멈추지 않는다. 띠 밖에 다 든 칸은 그대로다. 전에는 끝 흐림
// 본문만 여유 0 이라 칸 아랫변이 칸 끝에 붙어 설명 줄이 흐림 아래 남았다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

const _count = 8;
const _keyboardHeight = 300.0;

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 760);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  _keyboard(tester, 0);
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => PBottomSheetContent(
                  title: '저축 목표',
                  closeLabel: '닫기',
                  scrollFog: true,
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: PSpacing.x6,
                    children: [
                      for (var i = 0; i < _count; i++)
                        PField(
                          key: ValueKey('f$i'),
                          label: '칸 $i',
                          description: '설명 $i',
                          child: const PInput(),
                        ),
                      PButton(
                        key: const ValueKey('last'),
                        label: '맨 아래 버튼',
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
}

void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    top: 24,
    bottom: (24 - height).clamp(0, 24),
  );
}

Future<void> _moveKeyboard(WidgetTester tester, double from, double to) async {
  const frames = 18;
  for (var i = 1; i <= frames; i++) {
    final t = Curves.fastOutSlowIn.transform(i / frames);
    _keyboard(tester, from + (to - from) * t);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
}

/// 끝 흐림 본문의 스크롤 칸.
Finder get _scrollable => find
    .ancestor(
      of: find.byKey(const ValueKey('f0')),
      matching: find.byType(Scrollable),
    )
    .first;

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_scrollable).position;

Rect _box(WidgetTester tester) => tester.getRect(_scrollable);

Rect _rect(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(EditableText),
);

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

/// 지금 초점이 든 칸(Field 또는 맨 아래 버튼)의 열쇠.
String? _focusedKey() {
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return null;
  String? key;
  c.visitAncestorElements((e) {
    final k = e.widget.key;
    if (k is ValueKey<String> &&
        (k.value == 'last' || RegExp(r'^f\d$').hasMatch(k.value))) {
      key = k.value;
      return false;
    }
    return true;
  });
  return key;
}

void main() {
  testWidgets('Tab 으로 내려가면 Field 한 벌(설명 줄까지) · 맨 아래 버튼이 아래 흐림 80 위에 멈춘다', (
    tester,
  ) async {
    await _open(tester);
    tester
        .state<EditableTextState>(_input('f0'))
        .widget
        .focusNode
        .requestFocus();
    await tester.pumpAndSettle();
    var moved = 0;
    for (var guard = 0; guard < 20; guard++) {
      final before = _position(tester).pixels;
      await _tab(tester);
      final key = _focusedKey();
      if (key == null) break; // 바닥 단추로 넘어갔다
      final bottom = _rect(tester, key).bottom;
      if (_position(tester).pixels != before) {
        moved++;
        expect(
          bottom,
          moreOrLessEquals(_box(tester).bottom - 80),
          reason: '$key 아랫변 = 칸 아랫변 − 80',
        );
      } else {
        expect(bottom, lessThanOrEqualTo(_box(tester).bottom - 80));
      }
      if (key == 'last') break;
    }
    expect(moved, greaterThan(2));
    expect(_focusedKey(), 'last', reason: '맨 아래 버튼까지 갔다');
  });

  testWidgets('Shift+Tab 으로 올라가면 Field 한 벌이 위 흐림 20 아래에 멈춘다', (tester) async {
    await _open(tester);
    final pos = _position(tester);
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byKey(const ValueKey('last')),
              matching: find.byType(GestureDetector),
            )
            .first,
      ),
    ).requestFocus();
    await tester.pumpAndSettle();
    var moved = 0;
    for (var guard = 0; guard < 20; guard++) {
      final before = _position(tester).pixels;
      await _tab(tester, back: true);
      final key = _focusedKey();
      if (key == null) break;
      final top = _rect(tester, key).top;
      if (_position(tester).pixels != before) {
        moved++;
        expect(
          top,
          moreOrLessEquals(_box(tester).top + 20),
          reason: '$key 윗변 = 칸 윗변 + 20',
        );
      } else {
        expect(top, greaterThanOrEqualTo(_box(tester).top + 20));
      }
      if (key == 'f0') break;
    }
    expect(moved, greaterThan(2));
    expect(_position(tester).pixels, 0);
  });

  testWidgets('흐림 띠 밖에 다 든 칸은 Tab 으로 와도 그대로', (tester) async {
    await _open(tester);
    tester
        .state<EditableTextState>(_input('f0'))
        .widget
        .focusNode
        .requestFocus();
    await tester.pumpAndSettle();
    expect(_rect(tester, 'f1').bottom, lessThan(_box(tester).bottom - 80));
    await _tab(tester);
    expect(_focusedKey(), 'f1');
    expect(_position(tester).pixels, 0);
  });

  testWidgets('키보드가 떠 있는 채 흐림 띠에 걸친 칸을 탭하면 Field 한 벌이 아래 흐림 80 위에 선다', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    final pos = _position(tester);
    // f2 의 입력 아랫변을 칸 아래 끝에서 40 위(흐림 띠 안)에 — 설명 줄은 띠 안 · 칸 밖
    pos.jumpTo(
      pos.pixels +
          tester.getRect(_input('f2')).bottom -
          _box(tester).bottom +
          40,
    );
    await tester.pumpAndSettle();
    await tester.tap(_input('f2'));
    await tester.pumpAndSettle();
    expect(
      _rect(tester, 'f2').bottom,
      moreOrLessEquals(_box(tester).bottom - 80),
      reason: 'f2 아랫변 = 칸 아랫변 − 80',
    );
  });

  testWidgets('키보드가 떠 있는 채 Tab 으로 내려가도 · 키보드가 닫힌 뒤에도 초점 칸이 아래 흐림 80 위에 선다', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    var moved = 0;
    for (var i = 1; i < _count; i++) {
      final before = _position(tester).pixels;
      await _tab(tester);
      expect(_focusedKey(), 'f$i');
      if (_position(tester).pixels != before) {
        moved++;
        expect(
          _rect(tester, 'f$i').bottom,
          moreOrLessEquals(_box(tester).bottom - 80),
          reason: 'f$i 아랫변 = 칸 아랫변 − 80',
        );
      }
    }
    expect(moved, greaterThan(2));
    await _moveKeyboard(tester, _keyboardHeight, 0);
    expect(
      _rect(tester, 'f${_count - 1}').bottom,
      lessThanOrEqualTo(_box(tester).bottom - 80),
    );
  });
}
