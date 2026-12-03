// 시트 본문 안의 글 입력 칸은 자기가 든 본문의 스크롤 여유(bottom-sheet.yaml body.scrollPadding)로 커서를 드러낸다 —
// 끝 흐림 없는 본문 위 4 · 아래 4(groo-design #281), 끝 흐림 본문 위 20 · 아래 80. 여유는 웹 scroll-padding 처럼 보이는 입력칸
// 상자 끝에서 잰다(Flutter 는 커서 둘레에 여유를 두므로 글 줄 ↔ 상자 끝 사이를 더한다). 키보드 위 여유는 더하지 않는다(시트가 키보드
// 위로 올라간다). 전에는 시트 안이면 본문을 가리지 않고 커서 아래 100(20 + 끝 흐림 80)이라, 끝 흐림 없는 시트에서 이미 다 보이는
// 칸(저축 목표 금액)을 눌러도 본문이 움직였다(디자인 판정 F, 약 8.3). 시트 밖 입력 칸은 사방 20(Flutter 기본) 그대로다.
//
// Flutter 는 선택 손잡이를 다룰 수 있는 칸이면 커서 아래 여유를 손잡이 높이와 견줘 큰 쪽을 쓴다(안드로이드 39 · iOS 13, 누름 종류와
// 상관없다 — 프레임워크 몫). 시험 기본 플랫폼은 안드로이드라 Field 없는 칸의 4 는 iOS 로 잰다.
import 'package:flutter/gestures.dart' show PointerDeviceKind;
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
import 'package:groo_damda_app/shared/ds/input/text_control.dart'
    show PTextFrame;

const _count = 8;
const _keyboardHeight = 300.0;

Widget _app(Widget home, {TargetPlatform? platform}) => MaterialApp(
  theme: GrooTheme.light().copyWith(platform: platform),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

/// 칸 [_count] 개 — [bare] 면 Field 없이 입력칸만.
Widget _fields({bool bare = false}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: PSpacing.x6,
  children: [
    for (var i = 0; i < _count; i++)
      bare
          ? PInput(key: ValueKey('f$i'), semanticLabel: '칸 $i')
          : PField(
              key: ValueKey('f$i'),
              label: '칸 $i',
              description: '설명 $i',
              child: const PInput(),
            ),
  ],
);

Future<void> _open(
  WidgetTester tester, {
  bool fog = false,
  bool bare = false,
  TargetPlatform? platform,
}) async {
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
                  title: '저축 목표',
                  closeLabel: '닫기',
                  scrollFog: fog,
                  body: _fields(bare: bare),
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
      platform: platform,
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

/// 키보드 높이 — 안드로이드처럼 padding.bottom 은 viewPadding 에서 키보드가 먹은 만큼 빠진다.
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

Finder get _scrollable => find
    .descendant(
      of: find.byKey(const ValueKey('p-bottom-sheet-body')),
      matching: find.byType(Scrollable),
    )
    .first;

/// 끝 흐림 본문의 스크롤 칸 — 끝 흐림 본문은 'p-bottom-sheet-body' 열쇠가 없다.
Finder get _fogScrollable => find
    .ancestor(
      of: find.byKey(const ValueKey('f0')),
      matching: find.byType(Scrollable),
    )
    .first;

ScrollPosition _position(WidgetTester tester, [Finder? s]) =>
    tester.state<ScrollableState>(s ?? _scrollable).position;

Rect _box(WidgetTester tester, [Finder? s]) => tester.getRect(s ?? _scrollable);

Rect _field(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

/// 칸 [key] 의 보이는 입력칸 상자.
Rect _frame(WidgetTester tester, String key) => tester.getRect(
  find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(PTextFrame),
  ),
);

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(EditableText),
);

EdgeInsets _scrollPadding(WidgetTester tester, Finder input) =>
    tester.widget<EditableText>(input).scrollPadding;

/// 마우스 누름(키보드 없이 초점만).
Future<void> _click(WidgetTester tester, Finder f) async {
  final g = await tester.startGesture(
    tester.getCenter(f),
    kind: PointerDeviceKind.mouse,
  );
  await g.up();
  await g.removePointer();
  await tester.pumpAndSettle();
}

void main() {
  // 여유 = 본문 여유 + 글 줄 ↔ 입력칸 상자 끝 사이 — 상자 끝에서 잰 값이 본문 여유다
  void expectBoxPadding(WidgetTester tester, double top, double bottom) {
    final pad = _scrollPadding(tester, _input('f0'));
    final line = tester.getRect(_input('f0'));
    final frame = _frame(tester, 'f0');
    expect(pad.left, 20);
    expect(pad.right, 20);
    expect(pad.top - (line.top - frame.top), top);
    expect(pad.bottom - (frame.bottom - line.bottom), bottom);
  }

  testWidgets('글 입력 칸의 scrollPadding — 끝 흐림 없는 본문 상자 끝에서 위 4 · 아래 4', (
    tester,
  ) async {
    await _open(tester);
    await _click(tester, _input('f0'));
    expectBoxPadding(tester, PSpacing.x1, PSpacing.x1);
  });

  testWidgets('글 입력 칸의 scrollPadding — 끝 흐림 본문 상자 끝에서 위 20 · 아래 80', (
    tester,
  ) async {
    await _open(tester, fog: true);
    await _click(tester, _input('f0'));
    expectBoxPadding(tester, 20, 80);
  });

  testWidgets('시트 밖 글 입력 칸은 사방 20 그대로', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: SingleChildScrollView(child: PInput(semanticLabel: '칸')),
        ),
      ),
    );
    expect(
      _scrollPadding(tester, find.byType(EditableText)),
      const EdgeInsets.all(20),
    );
  });

  testWidgets('끝 흐림 없는 시트에서 이미 다 보이는 칸을 누르면 본문이 움직이지 않는다', (tester) async {
    await _open(tester);
    final pos = _position(tester);
    // 칸 아래 끝에서 4 띄운 자리에 놓을 수 있는 칸 — 다 보이고, 전의 아래 100 이면 움직였을 자리다
    String? key;
    for (var i = _count - 1; i >= 0; i--) {
      final to =
          pos.pixels + _field(tester, 'f$i').bottom - _box(tester).bottom + 4;
      // 아래로 더 내릴 자리가 남아야 움직임이 잡힌다(끝이면 끝에서 깎인다)
      if (to >= 0 && to <= pos.maxScrollExtent - 100) {
        key = 'f$i';
        pos.jumpTo(to);
        break;
      }
    }
    expect(key, isNotNull, reason: '본문이 넘쳐야 시험이 된다');
    await tester.pumpAndSettle();
    final before = pos.pixels;
    expect(_field(tester, key!).bottom, _box(tester).bottom - 4);
    await _click(tester, _input(key));
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<PField>()
          ?.key,
      ValueKey(key),
    );
    expect(_position(tester).pixels, before, reason: '오프셋 변화 0');
  });

  testWidgets('끝 흐림 없는 시트 — 키보드가 떠 있는 채 다 보이는 다른 칸을 손가락으로 탭하면 그대로', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    final pos = _position(tester);
    // f1 을 칸 아래 끝에서 40 띄운 자리에 — 손잡이 여유(안드로이드 39)로도 움직이지 않는 다 보이는 칸
    pos.jumpTo(
      pos.pixels + _field(tester, 'f1').bottom - _box(tester).bottom + 40,
    );
    await tester.pumpAndSettle();
    final before = pos.pixels;
    expect(_field(tester, 'f1').top, greaterThan(_box(tester).top));
    await tester.tap(_input('f1'));
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, before, reason: '오프셋 변화 0');
  });

  testWidgets('키보드 Tab 으로 아래에 숨은 칸에 넘어가면 칸 아래 4 띄우고 멈춘다', (tester) async {
    await _open(tester);
    await _click(tester, _input('f0'));
    // f0 → f1 → … 아래로 숨은 칸이 나올 때까지
    for (var i = 1; i < _count; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      if (_position(tester).pixels > 0) {
        expect(
          _field(tester, 'f$i').bottom,
          moreOrLessEquals(_box(tester).bottom - PSpacing.x1),
          reason: 'f$i 아랫변 = 칸 아랫변 − 4 (커서 드러내기가 더 올리지 않는다)',
        );
        return;
      }
    }
    fail('본문이 넘치지 않았다');
  });

  testWidgets('키보드가 떠 있는 채 아래에 걸친 칸을 탭하면 칸 아래 4 띄우고 멈춘다', (tester) async {
    await _open(tester);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    // f2 의 입력 아랫변을 칸 아랫변 2 위에 — 입력은 보이고 설명이 칸 아래로 걸친다
    const key = 'f2';
    final pos = _position(tester);
    pos.jumpTo(
      pos.pixels + tester.getRect(_input(key)).bottom - _box(tester).bottom + 2,
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(_input(key)).bottom, lessThan(_box(tester).bottom));
    expect(_field(tester, key).bottom, greaterThan(_box(tester).bottom));
    await tester.tap(_input(key));
    await tester.pumpAndSettle();
    expect(
      _field(tester, key).bottom,
      moreOrLessEquals(_box(tester).bottom - PSpacing.x1),
      reason: '$key 아랫변 = 칸 아랫변 − 4',
    );
  });

  testWidgets('끝 흐림 본문 — 흐림에 걸친 칸을 누르면 입력칸 상자가 칸 아래 끝에서 80 위에 선다', (
    tester,
  ) async {
    await _open(tester, fog: true);
    final box = _box(tester, _fogScrollable);
    String? key;
    for (var i = 0; i < _count; i++) {
      final input = tester.getRect(_input('f$i'));
      if (input.bottom > box.bottom - 80 + 4 && input.bottom < box.bottom - 4) {
        key = 'f$i';
        break;
      }
    }
    expect(key, isNotNull, reason: '흐림 띠에 걸린 칸이 있어야 시험이 된다');
    await _click(tester, _input(key!));
    expect(
      _frame(tester, key).bottom,
      moreOrLessEquals(_box(tester, _fogScrollable).bottom - 80),
      reason: '상자 아랫변 = 칸 아랫변 − 80',
    );
  });

  testWidgets('끝 흐림 본문 — 키보드가 떠 있는 채 흐림에 걸친 칸을 탭하면 입력칸 상자가 칸 아래 끝에서 80 위에 선다', (
    tester,
  ) async {
    await _open(tester, fog: true);
    await tester.tap(_input('f0'));
    await tester.pump();
    await _moveKeyboard(tester, 0, _keyboardHeight);
    final pos = _position(tester, _fogScrollable);
    // f2 의 입력 아랫변을 칸 아래 끝에서 40 위(흐림 띠 안)에
    pos.jumpTo(
      pos.pixels +
          tester.getRect(_input('f2')).bottom -
          _box(tester, _fogScrollable).bottom +
          40,
    );
    await tester.pumpAndSettle();
    await tester.tap(_input('f2'));
    await tester.pumpAndSettle();
    expect(
      _frame(tester, 'f2').bottom,
      moreOrLessEquals(_box(tester, _fogScrollable).bottom - 80),
      reason: 'f2 상자 아랫변 = 칸 아랫변 − 80',
    );
  });

  // Field 가 없으면 본문 스크롤 위치는 글 줄을 4 띄워 드러내고(상자 아래 15 는 칸 밖), 커서 드러내기가 상자 끝에서 잰 4 로 마저
  // 올린다 — 같은 쪽(위로)이라 다투지 않는다
  testWidgets('Field 없는 입력칸 — Tab 으로 아래에 숨은 칸에 넘어가면 입력칸 상자 아래 4 띄우고 멈춘다', (
    tester,
  ) async {
    await _open(tester, bare: true, platform: TargetPlatform.iOS);
    await _click(tester, _input('f0'));
    for (var i = 1; i < _count; i++) {
      final frame = _frame(tester, 'f$i');
      final box = _box(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      if (frame.bottom + PSpacing.x1 <= box.bottom) continue;
      expect(
        _frame(tester, 'f$i').bottom,
        moreOrLessEquals(box.bottom - PSpacing.x1),
        reason: 'f$i 상자 아랫변 = 칸 아랫변 − 4 (초점 고리가 칸 안)',
      );
      return;
    }
    fail('본문이 넘치지 않았다');
  });
}
