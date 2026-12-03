// Input 밑줄형 — 단추(지우기 · 부호)의 누르는 영역 44 가 좌우로 상자 밖까지 나간다(groo-design #283 input.md Clear Button
// "밑줄형은 상자가 위아래만 자르므로 … 누르는 영역이 좌우로 상자 밖까지 나갈 수 있습니다").
//
// 밑줄형은 좌우 여백이 0 이라 지우기 원(22)이 상자 오른쪽 끝에 붙는다 — 44 로 넓힌 자리의 오른쪽 11 이 상자 밖이다. 그 몫도
// 보조 기술의 자리(44 × 40)이고, 눌러도 지운다. 부모(Padding · Focus 의 Semantics)가 hitTest 를 상자 크기로 잘라도 받는다.
// 상자형은 그대로 상자가 사방을 자른다(medium 44 × 40).
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/input/text_control.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

/// 실제 자리처럼 — 검색 시트(PSearchableListInput)는 좌우 24 여백 안, 아이콘 고르기는 그 사이에 Focus(의미 노드 상자)가 있다.
/// 부모들의 상자는 칸 상자와 폭이 같다 — 상자 밖 누름을 부모가 hitTest 에서 자른다.
Widget _app(Widget field, {List<Widget> overlay = const []}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 360,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PSpacing.x6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [Focus(canRequestFocus: false, child: field)],
              ),
            ),
            ...overlay,
          ],
        ),
      ),
    ),
  ),
);

PInput _search({
  PInputVariant variant = PInputVariant.underline,
  PInputSize size = PInputSize.large,
  TextEditingController? controller,
}) => PInput(
  variant: variant,
  size: size,
  controller: controller,
  initialValue: controller == null ? '삼성' : null,
  semanticLabel: '종목 검색',
  prefixIcon: LucideIcons.search,
  clearable: true,
);

Finder get _clearIcon => find.byIcon(LucideIcons.circleX);

Rect _frame(WidgetTester tester) => tester.getRect(find.byType(PTextFrame));

String _value(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

/// 의미 노드의 화면 자리(논리 px) — 부모 쪽 변환을 차례로 씌우고 기기 배율로 나눈다.
Rect _semanticsRect(WidgetTester tester, SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? n = node;
  while (n != null) {
    final t = n.transform;
    if (t != null) rect = MatrixUtils.transformRect(t, rect);
    n = n.parent;
  }
  final dpr = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    rect.left / dpr,
    rect.top / dpr,
    rect.right / dpr,
    rect.bottom / dpr,
  );
}

void main() {
  group('밑줄형 지우기 — 넓힌 자리가 좌우로 상자 밖까지', () {
    testWidgets('보조 기술의 자리 44 × 40 — 원을 가운데 두고 오른쪽 11 이 상자 밖이다', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final where = defaultTargetPlatform.name;
      for (final (size, height) in [
        (PInputSize.large, 40.0),
        // medium(밑줄 34) — 위아래는 상자가 자른 34
        (PInputSize.medium, 34.0),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(_search(size: size)));
        final icon = tester.getRect(_clearIcon);
        final frame = _frame(tester);
        // 밑줄형은 좌우 여백 0 — 원이 상자 오른쪽 끝에 붙는다
        expect(icon.right, moreOrLessEquals(frame.right), reason: where);
        final got = _semanticsRect(tester, tester.getSemantics(_clearIcon));
        expect(got.width, moreOrLessEquals(PTouch.min), reason: where);
        expect(got.height, moreOrLessEquals(height), reason: where);
        expect(got.center.dx, moreOrLessEquals(icon.center.dx), reason: where);
        expect(got.top, moreOrLessEquals(frame.top), reason: where);
        expect(got.bottom, moreOrLessEquals(frame.bottom), reason: where);
        expect(
          got.right - frame.right,
          moreOrLessEquals((PTouch.min - icon.width) / 2),
          reason: where,
        );
        expect(
          tester.getSemantics(_clearIcon),
          matchesSemantics(label: '지우기', isButton: true, hasTapAction: true),
          reason: where,
        );
      }
      semantics.dispose();
    }, variant: _platforms);

    testWidgets(
      '상자 오른쪽 끝 밖 약 11 을 누르면 지운다 — 부모가 hitTest 를 잘라도, 초점은 칸에 남는다',
      (tester) async {
        final controller = TextEditingController(text: '삼성');
        addTearDown(controller.dispose);
        await tester.pumpWidget(_app(_search(controller: controller)));
        final icon = tester.getRect(_clearIcon);
        final frame = _frame(tester);
        final reach = (PTouch.min - icon.width) / 2; // 11
        // 초점이 칸에 있을 때 — 칸 밖 탭으로 보지 않는다(초점 · 키보드를 놓지 않는다)
        await tester.tap(find.byType(EditableText));
        await tester.pump();
        expect(controller.text, '삼성');
        final focus = tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode;
        expect(focus.hasFocus, isTrue);
        await tester.tapAt(Offset(frame.right + reach - 1, frame.center.dy));
        await tester.pump();
        expect(controller.text, isEmpty);
        expect(focus.hasFocus, isTrue);
        // 초점이 없을 때도 지우고 칸에 초점을 둔다(상자 안 지우기와 같다)
        focus.unfocus();
        controller.text = '현대차';
        await tester.pump();
        expect(focus.hasFocus, isFalse);
        // 위 · 아래 끝(상자 높이 안)도 받는다
        await tester.tapAt(Offset(frame.right + reach - 1, frame.top + 1));
        await tester.pump();
        expect(controller.text, isEmpty);
        expect(focus.hasFocus, isTrue);
      },
      variant: _platforms,
    );

    testWidgets('넓힌 자리 밖 · 상자 위아래 밖은 지우지 않는다, 끌면 지우지 않는다', (tester) async {
      final controller = TextEditingController(text: '삼성');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(_search(controller: controller)));
      final icon = tester.getRect(_clearIcon);
      final frame = _frame(tester);
      final reach = (PTouch.min - icon.width) / 2;
      for (final at in [
        Offset(frame.right + reach + 2, frame.center.dy),
        Offset(frame.right + reach - 1, frame.top - 2),
        Offset(frame.right + reach - 1, frame.bottom + 2),
      ]) {
        await tester.tapAt(at);
        await tester.pump();
        expect(controller.text, '삼성', reason: '$at');
      }
      // 끌기(문턱 넘음)는 탭이 아니다
      final gesture = await tester.startGesture(
        Offset(frame.right + reach - 1, frame.center.dy),
      );
      await gesture.moveBy(const Offset(0, 40));
      await gesture.up();
      await tester.pump();
      expect(controller.text, '삼성');
    }, variant: _platforms);

    testWidgets('그 자리에 다른 위젯이 있으면 그쪽 몫이다', (tester) async {
      final controller = TextEditingController(text: '삼성');
      addTearDown(controller.dispose);
      var other = 0;
      await tester.pumpWidget(
        _app(
          _search(controller: controller),
          overlay: [
            // 여백(24) 위에 덮인 단추 — 칸 오른쪽 밖 자리를 덮는다
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: PSpacing.x6,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => other++,
              ),
            ),
          ],
        ),
      );
      final frame = _frame(tester);
      await tester.tapAt(Offset(frame.right + 5, frame.center.dy));
      await tester.pump();
      expect(other, 1);
      expect(controller.text, '삼성');
    }, variant: _platforms);
  });

  group('밑줄형 부호 단추 — 왼쪽도 같은 규칙', () {
    Widget host(ValueNotifier<bool> negative) => ValueListenableBuilder<bool>(
      valueListenable: negative,
      builder: (context, value, _) => PInput(
        variant: PInputVariant.underline,
        initialValue: '1,234',
        semanticLabel: '예수금',
        suffixText: '원',
        signToggle: true,
        negative: value,
        onNegativeChanged: (v) => negative.value = v,
      ),
    );
    const sign = ValueKey('input-sign-toggle');

    testWidgets('보조 기술의 자리가 왼쪽으로 상자 밖까지 · 위아래는 상자 40', (tester) async {
      final semantics = tester.ensureSemantics();
      final negative = ValueNotifier(false);
      addTearDown(negative.dispose);
      await tester.pumpWidget(_app(host(negative)));
      final glyph = tester.getRect(find.byKey(sign));
      final frame = _frame(tester);
      expect(glyph.left, moreOrLessEquals(frame.left));
      final got = _semanticsRect(tester, tester.getSemantics(find.byKey(sign)));
      expect(got.width, moreOrLessEquals(math.max(PTouch.min, glyph.width)));
      expect(got.height, moreOrLessEquals(40));
      expect(got.left, lessThan(frame.left));
      expect(got.center.dx, moreOrLessEquals(glyph.center.dx));
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('상자 왼쪽 끝 밖을 누르면 부호가 바뀐다', (tester) async {
      final negative = ValueNotifier(false);
      addTearDown(negative.dispose);
      await tester.pumpWidget(_app(host(negative)));
      final glyph = tester.getRect(find.byKey(sign));
      final frame = _frame(tester);
      final reach = (PTouch.min - glyph.width) / 2;
      await tester.tapAt(Offset(frame.left - reach + 1, frame.center.dy));
      await tester.pump();
      expect(negative.value, isTrue);
      // 넓힌 자리 밖은 아니다
      await tester.tapAt(Offset(frame.left - reach - 2, frame.center.dy));
      await tester.pump();
      expect(negative.value, isTrue);
    }, variant: _platforms);
  });

  group('상자형은 그대로 — 상자가 사방을 자른다', () {
    testWidgets('보조 기술의 자리는 상자 안 — large 44 × 44 · medium 44 × 40', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final (size, height) in [
        (PInputSize.large, PTouch.min),
        (PInputSize.medium, 40.0),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(_search(variant: PInputVariant.outline, size: size)),
        );
        final icon = tester.getRect(_clearIcon);
        final frame = _frame(tester);
        final want = Rect.fromCenter(
          center: icon.center,
          width: PTouch.min,
          height: PTouch.min,
        ).intersect(frame);
        final got = _semanticsRect(tester, tester.getSemantics(_clearIcon));
        expect(got.left, moreOrLessEquals(want.left));
        expect(got.top, moreOrLessEquals(want.top));
        expect(got.right, moreOrLessEquals(want.right));
        expect(got.bottom, moreOrLessEquals(want.bottom));
        expect(got.width, moreOrLessEquals(PTouch.min));
        expect(got.height, moreOrLessEquals(height));
      }
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('상자 밖을 눌러도 지우지 않는다', (tester) async {
      final controller = TextEditingController(text: '삼성');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(_search(variant: PInputVariant.outline, controller: controller)),
      );
      final frame = _frame(tester);
      await tester.tapAt(Offset(frame.right + 5, frame.center.dy));
      await tester.pump();
      expect(controller.text, '삼성');
      // 상자 안 넓힌 자리(원 옆)는 그대로 지운다
      final icon = tester.getRect(_clearIcon);
      await tester.tapAt(icon.centerRight + const Offset(8, 0));
      await tester.pump();
      expect(controller.text, isEmpty);
    }, variant: _platforms);
  });

  testWidgets('밑줄형 → 상자형으로 바뀌면 상자 밖 누름을 더 받지 않는다', (tester) async {
    final controller = TextEditingController(text: '삼성');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_search(controller: controller)));
    await tester.pumpWidget(
      _app(_search(variant: PInputVariant.outline, controller: controller)),
    );
    final frame = _frame(tester);
    await tester.tapAt(Offset(frame.right + 5, frame.center.dy));
    await tester.pump();
    expect(controller.text, '삼성');
    expect(_value(tester), '삼성');
  });
}
