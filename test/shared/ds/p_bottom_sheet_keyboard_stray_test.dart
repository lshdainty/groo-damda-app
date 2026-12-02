// 시트에서 초점이 글 입력 칸을 떠난 뒤 화면 키보드가 남는 경우 — QA 2026-12-02(#649 후속, 안드로이드 저축 목표 추가).
//
// 이름 칸(키보드 뜸)에서 Shift+Tab 을 0.3초 간격으로 두 번 누르면 초점은 바닥 [추가]인데 키보드가 남았다(0.7초 간격이면 정상).
// 첫 이동(이름 → 닫기)은 Flutter 가 입력 연결을 닫으며 키보드를 내린다. 키보드가 내려가는 동안(안드로이드 약 0.3초) 누른 두 번째
// 키는 입력기(IME)를 먼저 지나는데, 엔진은 키보드가 보이는 동안 입력기를 다시 시작하지 않아 입력기가 그 키에 스스로 다시 뜬다
// (에뮬레이터 logcat — ImeTracker `onRequestShow at ORIGIN_IME reason SHOW_SOFT_INPUT_FROM_IME`). 두 번째 이동(닫기 → [추가])은
// 글 입력 칸이 아닌 칸끼리라 Flutter 가 보낼 것이 없고, 입력기가 키를 삼키면 초점조차 옮겨지지 않는다 — 키보드가 그대로 남았다.
//
// 여기서는 그 입력기를 흉내 낸다 — TextInput.show / hide 로 뜨고 내리며, 내려가는 중에 키가 오면 스스로 다시 뜬다.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

const _frame = Duration(milliseconds: 16);

/// 안드로이드 화면 키보드 흉내 — 높이 300, 뜨고 내려가는 데 25 프레임(약 0.4초, 에뮬레이터 실측 닫힘 약 0.33초).
class _FakeIme {
  static const double height = 300;
  static const double step = height / 25;

  bool visible = false;
  double inset = 0;
  final calls = <String>[];

  /// 내려가는 중 — 이때 하드웨어 키가 오면 입력기가 스스로 다시 뜬다.
  bool get closing => !visible && inset > 0;

  /// show · hide · clearClient 만(키보드를 띄우고 내리는 호출).
  List<String> get keyboardCalls => calls
      .where(
        (c) =>
            c == 'TextInput.show' ||
            c == 'TextInput.hide' ||
            c == 'TextInput.clearClient',
      )
      .toList();

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (call) async {
        calls.add(call.method);
        if (call.method == 'TextInput.show') visible = true;
        if (call.method == 'TextInput.hide') visible = false;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        null,
      ),
    );
  }

  /// [duration] 동안 프레임마다 키보드 높이를 한 걸음씩 옮긴다(안드로이드 IME 애니메이션처럼).
  Future<void> run(WidgetTester tester, Duration duration) async {
    final frames = duration.inMilliseconds ~/ _frame.inMilliseconds;
    for (var i = 0; i < frames; i++) {
      inset = visible
          ? math.min(height, inset + step)
          : math.max(0, inset - step);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(_frame);
    }
  }
}

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

/// 하드웨어 Tab · Shift+Tab — 입력기를 먼저 지난다. 키보드가 내려가는 중이면 입력기가 스스로 다시 뜨고,
/// [swallowed] 면 입력기가 키를 삼켜 앱에 닿지 않는다.
Future<void> _key(
  WidgetTester tester,
  _FakeIme ime, {
  bool back = false,
  bool swallowed = false,
}) async {
  if (ime.closing) ime.visible = true; // SHOW_SOFT_INPUT_FROM_IME
  if (swallowed) return;
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

bool _focusIn(Finder finder) {
  final target = finder.evaluate().single;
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

final _add = find.widgetWithText(PButton, '추가');

/// 저축 목표 추가처럼 — 머리 닫기 · 글 입력 칸 셋 · 바닥 [추가]. 이름 칸을 눌러 키보드가 다 뜬 자리까지.
Future<(_FakeIme, FocusNode, FocusNode)> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  final ime = _FakeIme()..install(tester);
  final name = FocusNode(debugLabel: 'name');
  final amount = FocusNode(debugLabel: 'amount');
  addTearDown(name.dispose);
  addTearDown(amount.dispose);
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
                      PInput(key: const ValueKey('amount'), focusNode: amount),
                      const PInput(key: ValueKey('current')),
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
  name.requestFocus();
  await tester.pump();
  await ime.run(tester, const Duration(milliseconds: 600));
  expect(ime.visible, isTrue);
  expect(ime.inset, _FakeIme.height);
  ime.calls.clear();
  return (ime, name, amount);
}

void main() {
  testWidgets('이름 칸 → Shift+Tab ×2(0.3초) — 내려가던 키보드가 입력기에서 다시 떠도 [추가]에서 내려간다', (
    tester,
  ) async {
    final (ime, _, _) = await _open(tester);

    await _key(tester, ime, back: true); // 이름 → 닫기: Flutter 가 내린다
    expect(ime.visible, isFalse);
    await ime.run(tester, const Duration(milliseconds: 300));
    expect(ime.closing, isTrue, reason: '0.3초면 아직 내려가는 중');

    await _key(tester, ime, back: true); // 닫기 → [추가]: 입력기가 다시 뜬다
    expect(_focusIn(_add), isTrue);
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.visible, isFalse);
    expect(ime.inset, 0);
  });

  testWidgets('내려가는 중의 키를 입력기가 삼켜 초점이 그대로여도 — 다시 차오르는 키보드를 내린다', (
    tester,
  ) async {
    final (ime, _, _) = await _open(tester);

    await _key(tester, ime, back: true);
    await ime.run(tester, const Duration(milliseconds: 300));
    await _key(tester, ime, back: true, swallowed: true);
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.visible, isFalse);
    expect(ime.inset, 0);
  });

  testWidgets('글 입력 칸 → 글 입력 칸 → [추가](0.3초) — 마지막에 키보드가 내려간다', (tester) async {
    final (ime, _, amount) = await _open(tester);

    amount.requestFocus();
    await tester.pump();
    await ime.run(tester, const Duration(milliseconds: 300));
    await _key(tester, ime); // 금액 → 현재 금액(글 입력 칸)
    await ime.run(tester, const Duration(milliseconds: 300));
    await _key(tester, ime); // 현재 금액 → [추가]
    expect(_focusIn(_add), isTrue);
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.visible, isFalse);
    expect(ime.inset, 0);
  });

  testWidgets('0.7초 간격 — 키보드가 다 내려간 뒤라 더 보내지 않는다(Flutter 가 한 번 내린 그대로)', (
    tester,
  ) async {
    final (ime, _, _) = await _open(tester);

    await _key(tester, ime, back: true);
    await ime.run(tester, const Duration(milliseconds: 700));
    expect(ime.inset, 0);
    await _key(tester, ime, back: true);
    expect(_focusIn(_add), isTrue);
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.visible, isFalse);
    expect(ime.keyboardCalls, ['TextInput.clearClient', 'TextInput.hide']);
  });

  testWidgets('한 번 옮기기(글 입력 칸 → 닫기) — Flutter 가 내린 한 번뿐', (tester) async {
    final (ime, _, _) = await _open(tester);

    await _key(tester, ime, back: true);
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.visible, isFalse);
    expect(ime.inset, 0);
    expect(ime.keyboardCalls, ['TextInput.clearClient', 'TextInput.hide']);
  });

  testWidgets('글 입력 칸끼리(0.3초) — 내리기가 끼지 않아 키보드가 깜빡이지 않는다', (tester) async {
    final (ime, _, _) = await _open(tester);

    await _key(tester, ime); // 이름 → 금액
    await ime.run(tester, const Duration(milliseconds: 300));
    await _key(tester, ime); // 금액 → 현재 금액
    await ime.run(tester, const Duration(milliseconds: 300));
    expect(ime.visible, isTrue);
    expect(ime.inset, _FakeIme.height);
    expect(ime.keyboardCalls, isNot(contains('TextInput.hide')));
  });

  testWidgets('글 입력 칸을 누르면 — 키보드가 차오르는 동안 내리지 않는다', (tester) async {
    final (ime, name, _) = await _open(tester);

    // 키보드를 다 내린 뒤 다시 누른다
    name.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    await tester.pump();
    await ime.run(tester, const Duration(seconds: 1));
    expect(ime.inset, 0);
    ime.calls.clear();
    await tester.tap(find.byKey(const ValueKey('amount')));
    await tester.pump();
    await ime.run(tester, const Duration(milliseconds: 600));
    expect(ime.visible, isTrue);
    expect(ime.inset, _FakeIme.height);
    expect(ime.keyboardCalls, isNot(contains('TextInput.hide')));
  });
}
