// Bottom Sheet 본문 드러내기의 단위 — 초점 요소가 Field 안이면 Field 한 벌(라벨 · 필수 표시 · 보조 액션 → 입력 → 설명 · 오류 ·
// 글자 수)을 가까운 쪽으로 드러낸다(DESIGN.md 화면 키보드 "초점 칸 전체가 … 보입니다"). 입력만 드러내면 위로 옮길 때(Shift+Tab ·
// 끝에서 처음으로 넘김) 입력 윗변이 칸 위 4 에 서고 그 위 라벨(22) · 사이 8 은 칸 위로 가려졌다. Field 가 칸보다 크면(긴 여러 줄
// 입력) 입력 기준이다. 넘김 · 일반 Tab / Shift+Tab · 키보드가 닫힌 뒤 다시 드러내기(#648)가 모두 같은 기준이다.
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
import 'package:groo_damda_app/shared/ds/textarea/p_textarea.dart';

const _count = 8;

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

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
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

/// 고르기 칸(Field 안 단추) + 라벨 · 필수 점 · 설명이 있는 칸 [_count] 개 + [tail].
Future<List<FocusNode>> _open(WidgetTester tester, {Widget? tail}) async {
  tester.view.physicalSize = const Size(390, 700);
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
  final nodes = [for (var i = 0; i < _count; i++) FocusNode(debugLabel: 'f$i')];
  for (final n in nodes) {
    addTearDown(n.dispose);
  }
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
                        key: const ValueKey('pick'),
                        label: '고르기',
                        child: PButton(
                          key: const ValueKey('pick-button'),
                          label: '고르기 단추',
                          size: PButtonSize.small,
                          onPressed: () {},
                        ),
                      ),
                      for (var i = 0; i < _count; i++)
                        PField(
                          key: ValueKey('f$i'),
                          label: '칸 $i',
                          indicator: PFieldIndicator.required,
                          description: '설명 $i',
                          child: PInput(focusNode: nodes[i]),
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
  return nodes;
}

/// 칸 [i] 의 라벨 윗변이 칸 윗변 + 4 안 · Field 아랫변이 칸 안.
void _expectFieldShown(WidgetTester tester, int i) {
  final box = _box(tester);
  expect(
    _label(tester, 'f$i').top,
    greaterThanOrEqualTo(box.top + PSpacing.x1),
    reason: '칸 $i 라벨이 칸 위로 가려지지 않는다',
  );
  expect(_field(tester, 'f$i').bottom, lessThanOrEqualTo(box.bottom));
}

void main() {
  testWidgets('끝 칸에서 Tab 넘김(바닥 → 머리 → 본문 첫 칸) — 첫 칸 라벨 윗변이 칸 윗변 + 4', (
    tester,
  ) async {
    final nodes = await _open(tester);
    nodes.last.requestFocus();
    await tester.pumpAndSettle();
    // 바닥 단추 → 머리 닫기 → 본문 첫 칸(고르기) → 칸 0
    for (var i = 0; i < 6 && !nodes.first.hasFocus; i++) {
      await _tab(tester);
    }
    expect(nodes.first.hasFocus, isTrue);
    final box = _box(tester);
    expect(_position(tester).pixels, 0);
    expect(_label(tester, 'f0').top, greaterThanOrEqualTo(box.top + 4));
    _expectFieldShown(tester, 0);
  });

  testWidgets('일반 Shift+Tab 으로 위 칸 — 칸마다 라벨까지 보이고, Field 윗변 + 4 에 멈춘다', (
    tester,
  ) async {
    final nodes = await _open(tester);
    nodes.last.requestFocus();
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, greaterThan(0));
    var moved = false;
    for (var i = _count - 2; i >= 0; i--) {
      final before = _position(tester).pixels;
      await _tab(tester, back: true);
      expect(nodes[i].hasFocus, isTrue);
      _expectFieldShown(tester, i);
      if (_position(tester).pixels != before) {
        moved = true;
        // 위로 옮긴 만큼만 — Field 윗변이 칸 윗변 + 4(위 여유)
        final pos = _position(tester);
        if (pos.pixels > pos.minScrollExtent) {
          expect(
            _field(tester, 'f$i').top - _box(tester).top,
            moreOrLessEquals(PSpacing.x1),
          );
        }
      }
    }
    expect(moved, isTrue, reason: '위로 옮기는 경우를 지났다');
  });

  testWidgets('이미 보이는 칸으로 옮기면 오프셋 그대로', (tester) async {
    final nodes = await _open(tester);
    nodes.first.requestFocus();
    await tester.pumpAndSettle();
    expect(_position(tester).pixels, 0);
    // 칸 1 은 처음부터 다 보인다
    final box = _box(tester);
    expect(_field(tester, 'f1').bottom, lessThanOrEqualTo(box.bottom));
    await _tab(tester);
    expect(nodes[1].hasFocus, isTrue);
    expect(_position(tester).pixels, 0);
    await _tab(tester, back: true);
    expect(nodes.first.hasFocus, isTrue);
    expect(_position(tester).pixels, 0);
  });

  testWidgets('아래 칸으로 Tab — Field 아랫변(설명 줄)이 칸 아랫변 − 4', (tester) async {
    final nodes = await _open(tester);
    nodes.first.requestFocus();
    await tester.pumpAndSettle();
    for (var i = 1; i < _count; i++) {
      await _tab(tester);
      expect(nodes[i].hasFocus, isTrue);
      _expectFieldShown(tester, i);
    }
  });

  testWidgets('키보드가 닫힌 뒤 다시 드러내기 — Field 안 단추도 Field 기준(라벨까지)', (tester) async {
    final nodes = await _open(tester);
    nodes.last.requestFocus();
    await tester.pumpAndSettle();
    // 맨 위 고르기 단추까지 Shift+Tab 으로 올라간다
    for (var i = 0; i < 20; i++) {
      await _tab(tester, back: true);
      if (_focusIn(const ValueKey('pick-button'))) break;
    }
    expect(_focusIn(const ValueKey('pick-button')), isTrue);
    expect(
      _label(tester, 'pick').top,
      greaterThanOrEqualTo(_box(tester).top + PSpacing.x1),
    );
    // 라벨만 칸 위로 밀린 자리(단추는 보인다) — 드러낸 칸을 기억한 채 오프셋만 옮긴다
    final pos = _position(tester);
    pos.jumpTo(pos.pixels + 10);
    await tester.pump();
    expect(_label(tester, 'pick').top, lessThan(_box(tester).top));
    expect(
      tester.getRect(find.byKey(const ValueKey('pick-button'))).top,
      greaterThan(_box(tester).top + PSpacing.x1),
    );
    // 칸 높이가 바뀌면(키보드) 다시 드러낸다 — Field 윗변까지 올라온다
    _keyboard(tester, 100);
    await tester.pumpAndSettle();
    expect(
      _label(tester, 'pick').top,
      greaterThanOrEqualTo(_box(tester).top + PSpacing.x1),
    );
    _keyboard(tester, 0);
    await tester.pumpAndSettle();
    expect(
      _label(tester, 'pick').top,
      greaterThanOrEqualTo(_box(tester).top + PSpacing.x1),
    );
  });

  testWidgets('키보드 뜬 글 칸에서 Shift+Tab, 키보드가 닫힌 뒤에도 위 칸 라벨이 보인다', (tester) async {
    final nodes = await _open(tester);
    nodes[_count - 1].requestFocus();
    await tester.pump();
    _keyboard(tester, 300);
    await tester.pumpAndSettle();
    await _tab(tester, back: true);
    expect(nodes[_count - 2].hasFocus, isTrue);
    _expectFieldShown(tester, _count - 2);
    // 키보드가 여러 프레임에 걸쳐 닫힌다
    const frames = 18;
    for (var i = 1; i <= frames; i++) {
      _keyboard(tester, 300 * (1 - Curves.fastOutSlowIn.transform(i / frames)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    _expectFieldShown(tester, _count - 2);
  });

  // 넘김 · Tab 으로 글 입력에 들어가면 글 입력이 제 캐럿을 다시 드러내므로(EditableText) 시트의 셈만 따로 잰다 — 초점 순회가
  // 부르는 것과 같은 자리(초점 노드의 RenderObject)를 본문 스크롤 위치에 직접 드러내라고 한다.
  testWidgets('칸보다 큰 Field(긴 여러 줄 입력)는 입력 기준 · 칸 안에 드는 여러 줄 입력은 Field 기준', (
    tester,
  ) async {
    final long = FocusNode(debugLabel: 'long');
    final short = FocusNode(debugLabel: 'short');
    addTearDown(long.dispose);
    addTearDown(short.dispose);
    await _open(
      tester,
      tail: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x6,
        children: [
          PField(
            key: const ValueKey('short'),
            label: '짧은 메모',
            description: '짧게 적습니다',
            child: PTextarea(focusNode: short, autoSize: false, height: 120),
          ),
          PField(
            key: const ValueKey('long'),
            label: '긴 메모',
            description: '길게 적습니다',
            child: PTextarea(focusNode: long, autoSize: false, height: 700),
          ),
        ],
      ),
    );
    final pos = _position(tester);
    expect(_field(tester, 'long').height, greaterThan(pos.viewportDimension));
    expect(_field(tester, 'short').height, lessThan(pos.viewportDimension));

    // 칸보다 큰 Field — 입력 윗변이 칸 윗변 + 4(라벨은 칸 위에 있다)
    pos.jumpTo(0);
    await tester.pump();
    await pos.ensureVisible(long.context!.findRenderObject()!);
    await tester.pump();
    final input = long.context!.findRenderObject()! as RenderBox;
    final inputTop = input.localToGlobal(Offset.zero).dy;
    expect(inputTop - _box(tester).top, moreOrLessEquals(PSpacing.x1));
    expect(_label(tester, 'long').top, lessThan(_box(tester).top));

    // 칸 안에 드는 Field — 라벨 윗변(Field 윗변)이 칸 윗변 + 4
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pump();
    await pos.ensureVisible(short.context!.findRenderObject()!);
    await tester.pump();
    expect(
      _field(tester, 'short').top - _box(tester).top,
      moreOrLessEquals(PSpacing.x1),
    );
    expect(
      _label(tester, 'short').top,
      greaterThanOrEqualTo(_box(tester).top + PSpacing.x1),
    );
  });
}
