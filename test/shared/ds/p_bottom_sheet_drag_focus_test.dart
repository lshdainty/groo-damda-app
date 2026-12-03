// 시트 본문을 끌어도 초점 · 키보드는 그대로, 빈 곳 탭은 입력 칸의 초점을 놓고 키보드를 내린다(groo-design #282, DESIGN.md
// 화면 키보드 — 바깥 누름은 손을 뗄 때, 끌지 않았을 때만). QA 2026-12-03 관찰 D(안드로이드 저축 목표 추가): 키보드로 칸을
// 옮긴 뒤 본문을 손가락으로 끌면 초점이 앞 칸으로 하나씩 물러났다(저축액 → 목표 금액 → 목표 이름 → 닫기), 키보드도 그대로 —
// 칸 밖 누름을 누르는 순간 직전 초점으로 되돌려 풀어 앞 칸이 초점을 가져갔다.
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

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

Finder get _scrollable => find
    .descendant(
      of: find.byKey(const ValueKey('p-bottom-sheet-body')),
      matching: find.byType(Scrollable),
    )
    .first;

class _Sheet {
  _Sheet(this.name, this.target, this.saved);
  final FocusNode name;
  final FocusNode target;
  final FocusNode saved;
  int addTaps = 0;
  bool get anyInputFocused =>
      name.hasFocus || target.hasFocus || saved.hasFocus;
}

Future<_Sheet> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sheet = _Sheet(
    FocusNode(debugLabel: 'name'),
    FocusNode(debugLabel: 'target'),
    FocusNode(debugLabel: 'saved'),
  );
  addTearDown(sheet.name.dispose);
  addTearDown(sheet.target.dispose);
  addTearDown(sheet.saved.dispose);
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
                      PField(
                        key: const ValueKey('f-name'),
                        label: '목표 이름',
                        child: PInput(focusNode: sheet.name),
                      ),
                      PField(
                        key: const ValueKey('f-target'),
                        label: '목표 금액',
                        child: PInput(focusNode: sheet.target),
                      ),
                      PField(
                        label: '저축액',
                        child: PInput(focusNode: sheet.saved),
                      ),
                      // 끌 수 있게 본문을 넘치게 하는 빈 곳
                      const SizedBox(height: 600, key: ValueKey('blank')),
                    ],
                  ),
                  footer: [
                    PButton(
                      label: '추가',
                      size: PButtonSize.large,
                      onPressed: () => sheet.addTaps++,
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
  // 열린 뒤 잠깐은 시트가 끌리지 않는다 — 본문 끌기만 재도록 그 뒤로
  await tester.pump(const Duration(seconds: 1));
  return sheet;
}

/// 목표 이름을 누르고 Tab 두 번 — 키보드 초점으로 저축액까지 옮긴다(직전 초점 = 앞 칸).
Future<void> _tabToSaved(WidgetTester tester, _Sheet sheet) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const ValueKey('f-name')),
      matching: find.byType(TextField),
    ),
  );
  await tester.pumpAndSettle();
  expect(sheet.name.hasFocus, isTrue);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpAndSettle();
  expect(sheet.saved.hasFocus, isTrue);
  expect(tester.testTextInput.isVisible, isTrue);
}

Offset _blankPoint(WidgetTester tester) {
  final box = tester.getRect(_scrollable);
  final blank = tester.getRect(find.byKey(const ValueKey('blank')));
  // 빈 곳 중 칸 안에 보이는 자리
  return Offset(box.center.dx, (blank.top + box.bottom) / 2);
}

void main() {
  testWidgets('키보드로 칸을 옮긴 뒤 본문을 끌어도 — 초점 · 키보드 그대로(3번)', (tester) async {
    final sheet = await _open(tester);
    await _tabToSaved(tester, sheet);
    final position = tester.state<ScrollableState>(_scrollable).position;
    for (var i = 0; i < 3; i++) {
      final before = position.pixels;
      await tester.timedDragFrom(
        _blankPoint(tester),
        Offset(0, i.isEven ? -120 : 60),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, isNot(before), reason: '본문이 끌렸다');
      expect(sheet.saved.hasFocus, isTrue, reason: '끌기 ${i + 1} — 초점 그대로');
      expect(sheet.target.hasFocus, isFalse);
      expect(sheet.name.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isTrue, reason: '키보드 그대로');
    }
  });

  testWidgets('빈 곳 탭 — 초점을 놓고(다른 칸으로 가지 않는다) 키보드가 내려간다 · Esc 는 시트에 닿는다', (
    tester,
  ) async {
    final sheet = await _open(tester);
    await _tabToSaved(tester, sheet);
    await tester.tapAt(_blankPoint(tester));
    await tester.pumpAndSettle();
    expect(sheet.anyInputFocused, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    // 한 번 더 눌러도 그대로
    await tester.tapAt(_blankPoint(tester));
    await tester.pumpAndSettle();
    expect(sheet.anyInputFocused, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PField), findsNothing, reason: 'Esc 로 시트가 닫혔다');
  });

  testWidgets('다른 입력 칸 탭 — 그 칸으로 초점이 간다', (tester) async {
    final sheet = await _open(tester);
    await _tabToSaved(tester, sheet);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('f-target')),
        matching: find.byType(TextField),
      ),
    );
    await tester.pumpAndSettle();
    expect(sheet.target.hasFocus, isTrue);
    expect(sheet.saved.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('단추 탭 — 단추는 한 번에 먹고 입력 칸의 초점은 놓인다', (tester) async {
    final sheet = await _open(tester);
    await _tabToSaved(tester, sheet);
    await tester.tap(find.byType(PButton).last);
    await tester.pumpAndSettle();
    expect(sheet.addTaps, 1);
    expect(sheet.anyInputFocused, isFalse);
  });
}
