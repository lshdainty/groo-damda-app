// 아이콘 고르기 시트는 검색 시트와 같이 처음부터 화면 높이의 90% 로 고정이다(2026-12-04 사용자 결정 — fixedHeight, 손잡이
// 없음). 키보드가 올라오면 시트는 그 위 · 위 안전 영역 아래까지로 줄고(bottom-sheet.md 키보드(폰)), 찾기 칸 아래 격자 스크롤
// 상자도 함께 줄어 마지막 줄 · 끝 흐림이 키보드 위에 남는다. 찾지 않음 · 결과 · 0건 사이에 찾기 칸이 움직이지 않는다.
//
// 고치기 전에는 본문을 화면 높이의 60% 로 못 박아(SizedBox) 키보드가 올라와도 격자 스크롤 상자가 줄지 않았다 — 키보드 300
// 에서 상자 아래 끝이 y 623 으로 키보드 윗변(544)보다 79 아래였고, 마지막 줄 · 끝 흐림이 키보드 밑에 깔렸다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/bottom_sheet_parts.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/category_icons.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/p_icon_picker.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';

import '../../support/real_fonts.dart';

// iPhone 15 와 같은 논리 크기
const _screen = Size(390, 844);

// 키보드가 올라온 폰 — 위 안전 영역 47 · 키보드 300. 시트 한도는 844 − 300 − 47 = 497(90% 보다 작다)
const _topInset = 47.0;
const _keyboard = 300.0;
const _keyboardTop = 844 - _keyboard;

final _sheet = find.byKey(const ValueKey('p-bottom-sheet-root'));
final _handle = find.byKey(const ValueKey('p-bottom-sheet-handle'));
final _field = find.byType(EditableText);
final _box = find.byType(PScrollFog);

Future<List<String>> _open(WidgetTester tester) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final picks = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showPIconPickerSheet(
              ctx,
              value: 'coffee',
              onChanged: picks.add,
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return picks;
}

Future<void> _keyboardUp(WidgetTester tester) async {
  tester.view.padding = const FakeViewPadding(top: _topInset);
  tester.view.viewPadding = const FakeViewPadding(top: _topInset);
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(_field, query);
  await tester.pumpAndSettle();
}

/// 시트 높이 · 윗변 · 찾기 칸 위치 한 벌.
typedef _Frame = ({double height, double top, double field});

_Frame _frame(WidgetTester tester) {
  final sheet = tester.getRect(_sheet);
  return (
    height: sheet.height,
    top: sheet.top,
    field: tester.getTopLeft(_field).dy,
  );
}

/// 세 상태(찾지 않음 · 결과 · 0건)의 자리 — 상태마다 [check] 를 부른다.
Future<Map<String, _Frame>> _states(
  WidgetTester tester, {
  void Function(String state)? check,
}) async {
  final frames = <String, _Frame>{'찾지 않음': _frame(tester)};
  check?.call('찾지 않음');
  await _search(tester, '커피');
  expect(find.byKey(const ValueKey('icon-coffee')), findsOneWidget);
  frames['"커피"'] = _frame(tester);
  check?.call('"커피"');
  await _search(tester, '유니콘');
  expect(find.byType(PResultSection), findsOneWidget);
  frames['"유니콘"(0건)'] = _frame(tester);
  check?.call('"유니콘"(0건)');
  return frames;
}

/// 모든 상태에서 시트 높이 · 윗변 · 찾기 칸 자리가 같고, 높이는 [height] 다.
void _expectSteady(Map<String, _Frame> frames, double height) {
  final first = frames.entries.first;
  for (final MapEntry(key: state, value: f) in frames.entries) {
    expect(
      f.height,
      moreOrLessEquals(height, epsilon: 0.5),
      reason: '$state — 시트는 처음부터 고정 높이다',
    );
    expect(
      f.top,
      moreOrLessEquals(first.value.top, epsilon: 0.01),
      reason: '$state — 시트 윗변이 ${first.key} 와 같다',
    );
    expect(
      f.field,
      moreOrLessEquals(first.value.field, epsilon: 0.01),
      reason: '$state — 찾기 칸이 ${first.key} 와 같은 자리다',
    );
  }
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('키보드가 없으면 처음부터 화면 높이의 90% — 세 상태에서 찾기 칸이 그대로다', (tester) async {
    await _open(tester);
    expect(_handle, findsNothing, reason: '고정 높이 시트는 손잡이가 없다');
    final frames = await _states(tester);
    _expectSteady(frames, 844 * kBottomSheetMaxHeightFactor);
    expect(tester.takeException(), isNull);
  });

  testWidgets('키보드 300 — 시트 아래 끝이 키보드 윗변에 붙고 세 상태에서 찾기 칸이 그대로다', (
    tester,
  ) async {
    await _open(tester);
    await _keyboardUp(tester);
    final frames = await _states(
      tester,
      check: (state) {
        expect(
          tester.getRect(_sheet).bottom,
          moreOrLessEquals(_keyboardTop, epsilon: 0.5),
          reason: '$state — 시트는 키보드 위에 선다',
        );
        // 격자 스크롤 상자(끝 흐림 포함)는 시트 안 · 키보드 위에서 끝난다
        expect(
          tester.getRect(_box).bottom,
          lessThanOrEqualTo(_keyboardTop),
          reason: '$state — 격자 스크롤 상자 아래 끝이 키보드 밑으로 내려가지 않는다',
        );
      },
    );
    _expectSteady(frames, 844 - _keyboard - _topInset);
    expect(
      frames['찾지 않음']!.top,
      moreOrLessEquals(_topInset, epsilon: 0.5),
      reason: '키보드가 올라오면 위 안전 영역 아래까지 선다',
    );
    // 0건 안내는 찾기 칸 바로 아래(격자 자리 위 — 흐림 여백 20 아래) — 남은 자리의 세로 가운데로 내리지 않고 키보드 위에서 보인다
    final empty = tester.getRect(find.byType(PResultSection));
    final padStart = scrollFogMetrics(PScrollFogUse.overlayBody).padStart;
    expect(empty.top, greaterThanOrEqualTo(tester.getRect(_field).bottom));
    expect(
      empty.top,
      moreOrLessEquals(tester.getRect(_box).top + padStart, epsilon: 0.5),
      reason: '0건 안내는 격자 자리 맨 위에서 시작한다',
    );
    expect(empty.bottom, lessThanOrEqualTo(_keyboardTop));
    expect(tester.takeException(), isNull);
  });

  testWidgets('키보드 300 — 격자를 끝까지 내리면 마지막 줄이 키보드 위에 오고 누를 수 있다', (tester) async {
    final picks = await _open(tester);
    await _keyboardUp(tester);
    final last = kCategoryIcons.last.id;
    final cell = find.byKey(ValueKey('icon-$last'));
    // 손가락으로 끝까지 밀어 올린다
    for (var i = 0; i < 12; i++) {
      await tester.fling(_box, const Offset(0, -600), 3000);
      await tester.pumpAndSettle();
    }
    final box = tester.getRect(_box);
    final rect = tester.getRect(cell);
    final fogEnd = scrollFogMetrics(PScrollFogUse.overlayBody).fogEnd;
    // 끝까지 내리면 아래 흐림(80)은 빈 여백 위에 놓이고, 마지막 줄은 흐림 위 · 키보드 위에 또렷이 보인다
    expect(
      rect.bottom,
      lessThanOrEqualTo(box.bottom - fogEnd + 0.5),
      reason: '마지막 줄이 아래 흐림 위에서 멈춘다',
    );
    expect(
      rect.bottom,
      lessThanOrEqualTo(_keyboardTop - fogEnd),
      reason: '마지막 줄과 아래 흐림이 모두 키보드 위에 있다',
    );
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(picks, [last], reason: '마지막 칸을 눌러 고를 수 있다');
    expect(_sheet, findsNothing, reason: '고르면 바로 닫힌다');
  });
}
