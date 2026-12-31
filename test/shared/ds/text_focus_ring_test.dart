// 단추가 아닌 글의 초점 링 — 두께 2 · 띄움 2 · 모서리 4, 글을 감싼 만큼(줄이 바뀌면 줄 전체를 하나로). 키보드로 왔을 때만 그리고, 마우스 ·
// 손가락이면 초점만 옮긴다. 링이 없을 때 배치는 그대로다.
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_text_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';

import '../../support/real_fonts.dart';
import '../../support/text_ring.dart';

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
  });

  Future<FocusNode> pump(
    WidgetTester tester,
    String text, {
    double scale = 1,
    Color? color,
    String? head,
  }) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            // 늘린 열 — 글의 상자는 줄 폭을 다 차지한다
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PFocusPlace(
                  ringColor: color,
                  child: Text(text, key: const ValueKey('name')),
                ),
                if (head != null) PListHeader(title: head),
                TextButton(onPressed: () {}, child: const Text('단추')),
              ],
            ),
          ),
        ),
      ),
    );
    return Focus.of(tester.element(find.byKey(const ValueKey('name'))));
  }

  Rect? ring(WidgetTester tester) =>
      textRingOf(tester.element(find.byType(PFocusPlace)));

  testWidgets('키보드 — 글 폭에 4 씩 바깥, 줄 폭으로 퍼지지 않는다', (tester) async {
    final node = await pump(tester, '총 순자산');
    expect(ring(tester), isNull);
    final before = tester.getRect(find.byKey(const ValueKey('name')));
    expect(before.width, 312, reason: '글 상자는 줄 폭');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    node.requestFocus();
    await tester.pump();
    final r = ring(tester)!;
    expect(r.left, closeTo(before.left - 4, 0.5));
    expect(r.top, closeTo(before.top - 4, 0.5));
    expect(r.bottom, closeTo(before.bottom + 4, 0.5));
    expect(r.width, lessThan(100));
    expect(tester.getRect(find.byKey(const ValueKey('name'))), before);
    expect(
      find.byType(PFocusPlace),
      paints..rrect(
        color: PColors.light.strokeFocusRing,
        strokeWidth: 2,
        style: PaintingStyle.stroke,
      ),
    );
    node.unfocus();
    await tester.pumpAndSettle();
    expect(ring(tester), isNull, reason: '초점이 떠나면 걷는다');
  });

  testWidgets('읽는 이름이 따로 있는 목록 머리 — 보이는 글 끝까지 두른다', (tester) async {
    await pump(tester, '위', head: '데이터 종류 — 3개 선택됨');
    final text = find.byKey(const ValueKey('plist-header-title'));
    final node = Focus.of(tester.element(text));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    node.requestFocus();
    await tester.pump();
    final r = textRingOf(node.context!)!;
    final box = tester.getRect(text);
    expect(r.left, closeTo(box.left - 4, 0.5));
    expect(r.right, closeTo(box.right + 4, 1), reason: '글 폭만큼 놓인 머리');
  });

  testWidgets('큰 글자에서 줄이 바뀌면 줄 전체를 하나로 — 화면 안', (tester) async {
    final node = await pump(tester, '아주 긴 이름의 영역 제목이 두 줄로 바뀐다', scale: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    node.requestFocus();
    await tester.pump();
    final text = tester.getRect(find.byKey(const ValueKey('name')));
    final r = ring(tester)!;
    expect(r.top, closeTo(text.top - 4, 0.5));
    expect(r.bottom, closeTo(text.bottom + 4, 0.5));
    expect(r.height, greaterThan(60));
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('${kind.name} — 초점만 옮기고 링은 없다', (tester) async {
      final node = await pump(tester, '총 순자산');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.tap(find.text('단추'), kind: kind);
      await tester.pump();
      node.requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      expect(ring(tester), isNull);
    });
  }

  testWidgets('색 — 브랜드 채움 위는 준 색(흰색)', (tester) async {
    await pump(tester, '순자산', color: PColors.light.staticWhite);
    expect(
      tester
          .renderObject<RenderPTextFocusRing>(find.byType(PTextFocusRing))
          .color,
      PColors.light.staticWhite,
    );
  });
}
