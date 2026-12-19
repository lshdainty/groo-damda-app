// 손가락 탭으로 라벨이 가린 채 들어간 글 칸도 키보드가 올라올 때 · 키보드가 닫힌 뒤(초점이 남아 있으면) Field 한 벌을 가까운
// 쪽으로 드러낸다(DESIGN.md 화면 키보드 첫 줄 — 초점 칸 전체가 키보드 · 바닥 버튼 위에 보인다, 초점이 어떻게 왔는지 가리지
// 않는다). Field 가 칸보다 크면(긴 여러 줄 입력) 입력 기준 · 이미 다 보이는 칸은 그대로 · 마우스(키보드 없음)는 그대로.
// QA 2026-12-03 관찰 E: 할 일 추가 제목 칸을 탭(라벨 −33)하고 키보드를 닫아도 라벨이 가린 채 남았다 — 다시 드러내기(#648 ·
// #652)가 키보드 순회로 드러낸 칸만 기억하고 글 입력 칸은 빼 두었다.
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/textarea/p_textarea.dart';

const _count = 8;
const _keyboardHeight = 300.0;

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

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_scrollable).position;

Rect _box(WidgetTester tester) => tester.getRect(_scrollable);

Rect _field(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

/// Field [key] 의 라벨 — 머리 왼쪽 첫 글.
Rect _label(WidgetTester tester, String key) => tester.getRect(
  find
      .descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(RichText),
      )
      .first,
);

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(EditableText),
);

/// 키보드 높이 — 안드로이드처럼 padding.bottom 은 viewPadding 에서 키보드가 먹은 만큼 빠진다.
void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    top: 24,
    bottom: (24 - height).clamp(0, 24),
  );
}

/// 키보드가 여러 프레임에 걸쳐 오르내린다.
Future<void> _moveKeyboard(WidgetTester tester, double from, double to) async {
  const frames = 18;
  for (var i = 1; i <= frames; i++) {
    final t = Curves.fastOutSlowIn.transform(i / frames);
    _keyboard(tester, from + (to - from) * t);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, {Widget? tail}) async {
  tester.view.physicalSize = const Size(390, 760);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
  _keyboard(tester, 0);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => PBottomSheetContent(
                  title: '할 일 추가',
                  closeLabel: '닫기',
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: PSpacing.x6,
                    children: [
                      for (var i = 0; i < _count; i++)
                        PField(
                          key: ValueKey('f$i'),
                          label: '칸 $i',
                          indicator: PFieldIndicator.required,
                          description: '설명 $i',
                          child: const PInput(),
                        ),
                      ?tail,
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

/// Field [key] 의 라벨만 칸 위로 가리고(입력은 보인다) 손으로 옮긴 자리처럼 둔다.
Future<void> _hideLabel(WidgetTester tester, String key) async {
  final pos = _position(tester);
  final input = tester.getRect(_input(key));
  // 입력 윗변이 칸 윗변에서 4 아래 — 라벨(22) · 사이(8)는 칸 위
  final to = pos.pixels + input.top - _box(tester).top - 4;
  expect(to, lessThanOrEqualTo(pos.maxScrollExtent));
  pos.jumpTo(to);
  await tester.pumpAndSettle();
  expect(
    _label(tester, key).top,
    lessThan(_box(tester).top),
    reason: '라벨이 가렸다',
  );
}

void _expectFieldShown(WidgetTester tester, String key) {
  final box = _box(tester);
  expect(
    _label(tester, key).top,
    greaterThanOrEqualTo(box.top + PSpacing.x1),
    reason: '$key 라벨 윗변 ≥ 칸 윗변 + 4',
  );
  expect(_field(tester, key).bottom, lessThanOrEqualTo(box.bottom));
}

/// 머리가 본문과 함께 스크롤되어 스크롤 칸 위로 밀려났다(bottom-sheet.md 키보드 규정).
void _expectHeaderPushed(WidgetTester tester) {
  const header = ValueKey('p-bottom-sheet-header');
  expect(
    find.descendant(of: _scrollable, matching: find.byKey(header)),
    findsOneWidget,
    reason: '머리가 본문 스크롤 안',
  );
  expect(
    tester.getRect(find.byKey(header)).bottom,
    lessThanOrEqualTo(_box(tester).top + 0.5),
    reason: '머리가 스크롤 칸 위로 밀려났다',
  );
}

void main() {
  testWidgets('탭으로 라벨 가린 칸 — 키보드가 올라올 때 · 닫힌 뒤 라벨 윗변 ≥ 칸 윗변 + 4', (
    tester,
  ) async {
    await _open(tester);
    await _hideLabel(tester, 'f2');
    final inputRect = tester.getRect(_input('f2'));
    await tester.tapAt(inputRect.center);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await _moveKeyboard(tester, 0, _keyboardHeight);
    _expectFieldShown(tester, 'f2');

    // 초점이 남은 채 키보드만 닫힌다(안드로이드 뒤로 · 키보드 내림 단추)
    await _moveKeyboard(tester, _keyboardHeight, 0);
    _expectFieldShown(tester, 'f2');
  });

  // groo-design #282 "초점 칸 전체 보이기는 손가락 탭이든 Tab 이든 같다" — 키보드가 이미 떠 있으면 키보드 높이 · 칸 높이가
  // 그대로라 키보드가 오를 때 드러내기를 지나지 않는다. 글 입력 칸이 제 커서만 드러내면(본문 scrollPadding 4) 라벨은 가린 채 남았다
  testWidgets('키보드가 떠 있는 채 라벨 가린 다른 칸을 탭 — 라벨 윗변 ≥ 칸 윗변 + 4', (tester) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    _expectFieldShown(tester, 'f0');

    await _hideLabel(tester, 'f3');
    await tester.tapAt(tester.getRect(_input('f3')).center);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<PField>()
          ?.key,
      const ValueKey('f3'),
    );
    _expectFieldShown(tester, 'f3');
  });

  testWidgets('키보드가 떠 있는 채 이미 다 보이는 다른 칸을 탭하면 그대로', (tester) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    // f1 을 칸 안 넉넉한 자리에 — 라벨 윗변을 칸 윗변 + 8 에. 글 입력 칸이 제 커서를 드러내는 여유(본문 scrollPadding 아래 4)도 칸 안이다
    final pos = _position(tester);
    pos.jumpTo(pos.pixels + _field(tester, 'f1').top - _box(tester).top - 8);
    await tester.pumpAndSettle();
    final before = pos.pixels;
    _expectFieldShown(tester, 'f1');
    expect(
      tester.getRect(_input('f1')).bottom + 20,
      lessThanOrEqualTo(_box(tester).bottom),
    );
    await tester.tap(_input('f1'));
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, before);
  });

  testWidgets('키보드가 떠 있는 채 칸보다 큰 Field(긴 여러 줄 입력)를 탭하면 입력 기준 — 라벨까지 끌어올리지 않는다', (
    tester,
  ) async {
    await _open(
      tester,
      tail: const PField(
        key: ValueKey('long'),
        label: '긴 메모',
        description: '길게 적습니다',
        child: PTextarea(autoSize: false, height: 700),
      ),
    );
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    await _hideLabel(tester, 'long');
    // 본문 칸 윗변 — 머리 바로 아래(보통 짜임)
    final bodyTop = _box(tester).top;
    await tester.tapAt(
      tester.getRect(_input('long')).topCenter + const Offset(0, 20),
    );
    await tester.pumpAndSettle();
    // 칸이 본문 자리보다 커 머리가 본문과 함께 스크롤되어 밀려난다(bottom-sheet.md 키보드 규정 — groo-design #313). 머리를
    // 밀어낸 뒤에도 칸이 스크롤 칸보다 크니 그다음은 지금 대비책(입력 기준) — 라벨은 머리가 비운 자리에 보일 뿐, 라벨에 맞춰
    // 끌어올리지 않는다(옛 본문 칸 윗변 위 그대로)
    _expectHeaderPushed(tester);
    expect(_label(tester, 'long').top, lessThan(bodyTop));
    final input = tester.getRect(_input('long'));
    expect(input.top, lessThan(_box(tester).bottom));
    expect(input.bottom, greaterThan(_box(tester).top));
  });

  testWidgets('이미 다 보이는 칸은 그대로 — 키보드가 오르내려도 오프셋 0', (tester) async {
    await _open(tester);
    expect(_position(tester).pixels, 0);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    expect(_position(tester).pixels, 0);
    _expectFieldShown(tester, 'f0');
    await _moveKeyboard(tester, _keyboardHeight, 0);
    expect(_position(tester).pixels, 0);
  });

  // 글 입력 칸이 제 커서를 드러내는 몫(본문 scrollPadding 4)만 움직이고 Field 한 벌까지 끌어올리지 않는다
  testWidgets('마우스로 라벨 가린 칸을 누르면(키보드 없음) Field 기준으로 드러내지 않는다', (tester) async {
    await _open(tester);
    await _hideLabel(tester, 'f2');
    final gesture = await tester.startGesture(
      tester.getRect(_input('f2')).center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_label(tester, 'f2').top, lessThan(_box(tester).top));
    // 다시 그려도(칸 높이 그대로) 그대로
    await tester.pump(const Duration(seconds: 1));
    expect(_label(tester, 'f2').top, lessThan(_box(tester).top));
  });

  testWidgets('칸보다 큰 Field(긴 여러 줄 입력)는 입력 기준 — 라벨까지 끌어올리지 않는다', (tester) async {
    await _open(
      tester,
      tail: const PField(
        key: ValueKey('long'),
        label: '긴 메모',
        description: '길게 적습니다',
        child: PTextarea(autoSize: false, height: 700),
      ),
    );
    await _hideLabel(tester, 'long');
    final bodyTop = _box(tester).top;
    await tester.tapAt(
      tester.getRect(_input('long')).topCenter + const Offset(0, 20),
    );
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    final pos = _position(tester);
    expect(_field(tester, 'long').height, greaterThan(pos.viewportDimension));
    // 머리가 먼저 밀려나고(키보드 규정), 그래도 칸이 스크롤 칸보다 커 입력 기준 — 라벨은 옛 본문 칸 윗변 위에 남고(머리가 비운
    // 자리) 입력(커서 자리)이 칸 안에 보인다
    _expectHeaderPushed(tester);
    expect(_label(tester, 'long').top, lessThan(bodyTop));
    final input = tester.getRect(_input('long'));
    expect(input.top, lessThan(_box(tester).bottom));
    expect(input.bottom, greaterThan(_box(tester).top));
    await _moveKeyboard(tester, _keyboardHeight, 0);
    expect(_label(tester, 'long').top, lessThan(_box(tester).top));
  });
}
