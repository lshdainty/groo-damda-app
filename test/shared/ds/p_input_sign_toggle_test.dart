// Input — 음수를 받는 금액(부호 단추, groo-design #283 input.md "음수를 받는 금액" · input.yaml signToggle · signToggleFocusRing).
//
// 앞 붙이개 자리의 "+" · "−"(U+2212) — 값과 같은 글자 · 색, 바탕 상자 없음, 폭은 두 글자 중 넓은 쪽. 누르면 부호만 바뀌고 초점은
// 칸에 남는다. 칸에 친 · 붙여 넣은 부호는 단추로 옮기고 칸에는 숫자만. 0 · 빈 값이어도 부호는 그대로. 막힘 · 읽기 전용은 부호만 보인다.
// 읽는 이름은 "음수" 로 고정 + toggled, 키보드 초점은 칸 바로 앞, 링은 Button 과 같다(보이는 글 상자 둘레).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/amount_input_formatter.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/input/text_control.dart';

import '../../support/design_spec.dart';

final _input = DesignSpec.load('input');

const _minus = '−';
const _signKey = ValueKey('input-sign-toggle');

/// 부호를 쥔 견본 — 실제 화면처럼 부르는 쪽이 부호를 든다(제어형).
class _Host extends StatefulWidget {
  const _Host({
    super.key,
    this.initialNegative = false,
    this.initialValue = '1,234',
    this.variant = PInputVariant.outline,
    this.size = PInputSize.large,
    this.disabled,
    this.readOnly,
    this.changes,
  });

  final bool initialNegative;
  final String initialValue;
  final PInputVariant variant;
  final PInputSize size;
  final bool? disabled;
  final bool? readOnly;
  final List<bool>? changes;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late bool negative = widget.initialNegative;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PField(
        label: '예수금',
        child: PInput(
          variant: widget.variant,
          size: widget.size,
          initialValue: widget.initialValue,
          suffixText: '원',
          keyboardType: TextInputType.number,
          inputFormatters: const [AmountInputFormatter()],
          disabled: widget.disabled,
          readOnly: widget.readOnly,
          signToggle: true,
          negative: negative,
          onNegativeChanged: (v) {
            widget.changes?.add(v);
            setState(() => negative = v);
          },
        ),
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness mode = Brightness.light,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: mode == Brightness.dark ? GrooTheme.dark() : GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Center(child: SizedBox(width: 320, child: child)),
          ),
        ),
      ),
    ),
  );
  // 라이트 ↔ 다크를 바꾸면 테마가 잠깐 섞인다 — 끝난 뒤에 잰다
  await tester.pump(const Duration(milliseconds: 300));
}

Finder get _sign => find.byKey(_signKey);

String _signText(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _sign, matching: find.byType(Text)))
    .data!;

TextStyle _signStyle(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _sign, matching: find.byType(Text)))
    .style!;

EditableText _editable(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

double _glyphWidth(String glyph, TextStyle style, double scale) {
  final p = TextPainter(
    text: TextSpan(text: glyph, style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = p.width;
  p.dispose();
  return w;
}

void main() {
  group('스펙 값', () {
    for (final mode in Brightness.values) {
      testWidgets(
        '${mode.name} — 모양 × 크기의 글자 · 굵기 · 색(값과 같다), 막힘은 fg-disabled',
        (tester) async {
          final failures = <String>[];
          for (final variant in PInputVariant.values) {
            for (final size in PInputSize.values) {
              for (final state in ['enabled', 'disabled']) {
                final combo = {'variant': variant.name, 'size': size.name};
                final want = _input.resolve(combo, state);
                await _pump(
                  tester,
                  _Host(
                    key: UniqueKey(),
                    variant: variant,
                    size: size,
                    disabled: state == 'disabled',
                  ),
                  mode: mode,
                );
                final where = '${mode.name} $combo $state';
                final style = _signStyle(tester);
                final typo = want['signToggle.typography']! as Map;
                if (style.fontSize != typo['fontSize'] ||
                    ((style.fontSize! * style.height!) -
                                (typo['lineHeight'] as num))
                            .abs() >
                        0.01) {
                  failures.add('$where 글자 ${style.fontSize}/${style.height}');
                }
                if (style.fontWeight?.value != want['signToggle.fontWeight']) {
                  failures.add('$where 굵기 ${style.fontWeight}');
                }
                final color = specColor(
                  pickMode(want['signToggle.foreground'], mode),
                );
                if (!sameColor(color, style.color!)) {
                  failures.add('$where 색 ${colorHex(style.color!)}');
                }
                // 값과 같은 글자 · 색(부호도 값의 일부다)
                final value = _editable(tester).style;
                if (value.fontSize != style.fontSize ||
                    (state == 'enabled' && value.color != style.color)) {
                  failures.add('$where 값과 다르다');
                }
              }
            }
          }
          expect(failures, isEmpty, reason: failures.join('\n'));
        },
      );
    }

    testWidgets('바탕 상자를 그리지 않는다 · 폭은 + · − 중 넓은 글자 폭으로 고정(큰 글자에서도)', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await _pump(tester, _Host(key: UniqueKey()), textScale: scale);
        final style = _signStyle(tester);
        final want = [
          _glyphWidth('+', style, scale),
          _glyphWidth(_minus, style, scale),
        ].reduce((a, b) => a > b ? a : b);
        final plusWidth = tester.getSize(_sign).width;
        expect(plusWidth, closeTo(want, 0.01), reason: '글자 크기 $scale');
        await tester.tap(_sign);
        await tester.pump();
        expect(_signText(tester), _minus);
        expect(
          tester.getSize(_sign).width,
          plusWidth,
          reason: '부호를 바꿔도 숫자가 밀리지 않는다',
        );
        expect(
          find.descendant(
            of: find.byType(PInput),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color != null &&
                  (w.decoration as BoxDecoration).color!.a > 0,
            ),
          ),
          findsNothing,
          reason: '호버 · 누름 바탕 상자를 그리지 않는다',
        );
      }
    });

    testWidgets('포커스 링 — Button 과 같은 2 · 2 · stroke-focus-ring', (
      tester,
    ) async {
      final want = _input.resolve({}, 'enabled');
      expect(want['signToggleFocusRing.width'], kFocusRingWidth);
      expect(want['signToggleFocusRing.offset'], kFocusRingOffset);
      for (final mode in Brightness.values) {
        await _pump(tester, _Host(key: UniqueKey()), mode: mode);
        final ctx = tester.element(_sign);
        final wantColor = specColor(
          pickMode(want['signToggleFocusRing.color'], mode),
        );
        expect(
          sameColor(wantColor, ctx.colors.strokeFocusRing),
          isTrue,
          reason:
              '${mode.name} 스펙 ${colorHex(wantColor)} · 실제 ${colorHex(ctx.colors.strokeFocusRing)}',
        );
      }
    });
  });

  group('동작', () {
    testWidgets('기본은 + — 누르면 부호만 바뀌고 초점은 칸에 남는다(화면 키보드가 내려가지 않는다)', (
      tester,
    ) async {
      final changes = <bool>[];
      await _pump(tester, _Host(changes: changes));
      expect(_signText(tester), '+');

      await tester.showKeyboard(find.byType(EditableText));
      await tester.pump();
      final focus = _editable(tester).focusNode;
      expect(focus.hasFocus, isTrue);

      await tester.tap(_sign);
      await tester.pump();
      expect(_signText(tester), _minus);
      expect(changes, [true]);
      expect(focus.hasFocus, isTrue, reason: '단추가 초점을 가져가지 않는다');
      expect(tester.testTextInput.isVisible, isTrue, reason: '키보드가 그대로다');
      expect(_editable(tester).controller.text, '1,234', reason: '값은 그대로');

      await tester.tap(_sign);
      await tester.pump();
      expect(_signText(tester), '+');
      expect(changes, [true, false]);
      expect(focus.hasFocus, isTrue);
    });

    testWidgets('초점이 없을 때 누르면 부호만 바뀌고 초점을 가져가지 않는다', (tester) async {
      await _pump(tester, const _Host());
      await tester.tap(_sign);
      await tester.pump();
      expect(_signText(tester), _minus);
      expect(_editable(tester).focusNode.hasFocus, isFalse);
    });

    testWidgets('누르는 영역 44 — 보이는 글 옆을 눌러도 부호가 바뀌고 캐럿은 그대로, 44 밖은 칸을 누른다', (
      tester,
    ) async {
      await _pump(tester, const _Host());
      final glyph = tester.getRect(_sign);
      final half = (PTouch.min - glyph.width) / 2;
      // 오른쪽으로 넓힌 자리(사이 10 을 지나 입력 글의 왼쪽 끝을 덮는다) — 부호가 바뀐다
      await tester.tapAt(Offset(glyph.right + half - 1, glyph.center.dy));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_signText(tester), _minus);
      expect(
        _editable(tester).focusNode.hasFocus,
        isFalse,
        reason: '넓힌 자리는 입력이 아니라 단추가 받는다 — 캐럿을 옮기지 않는다',
      );
      // 44 밖 — 입력이 받는다
      await tester.tapAt(Offset(glyph.right + half + 4, glyph.center.dy));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_signText(tester), _minus);
      expect(_editable(tester).focusNode.hasFocus, isTrue);
    });

    testWidgets("칸에서 '-' 를 치면 −, '+' 를 치면 + — 칸에는 숫자만 남는다", (tester) async {
      await _pump(tester, const _Host(initialValue: ''));
      await tester.showKeyboard(find.byType(EditableText));
      tester.testTextInput.enterText('12-');
      await tester.pump();
      expect(_signText(tester), _minus);
      expect(_editable(tester).controller.text, '12');

      tester.testTextInput.enterText('12+');
      await tester.pump();
      expect(_signText(tester), '+');
      expect(_editable(tester).controller.text, '12');
    });

    testWidgets('"−1,234" · "-1234" 를 붙여 넣으면 − 와 숫자만(쉼표는 칸이 찍는다)', (
      tester,
    ) async {
      for (final pasted in ['${_minus}1,234', '-1234']) {
        await _pump(tester, _Host(key: UniqueKey(), initialValue: ''));
        await tester.enterText(find.byType(EditableText), pasted);
        await tester.pump();
        expect(_signText(tester), _minus, reason: pasted);
        expect(_editable(tester).controller.text, '1,234', reason: pasted);
      }
    });

    testWidgets(
      'iOS 하드웨어 delete 를 잇달아 눌러 비운 뒤 붙여 넣어도 옛 글이 섞이지 않는다 — 늦게 닿은 쉼표 고침이 플랫폼 사본을 덮으면 다시 맞춘다',
      (tester) async {
        await _pump(tester, const _Host());
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pump();
        final engine = _FakeEngine(tester)..receive();
        expect(engine.value.text, '1,234');

        // UIKit 이 하드웨어 delete 다섯 번을 잇달아 처리한다 — 프레임워크의 쉼표 고침("1,23" → "123")이 닿기 전에 다음 delete 가
        // 제 사본에서 돈다(QA 3123: press_key delete)
        for (var i = 0; i < 5; i++) {
          await engine.hardwareDelete(selectFirst: i > 0);
        }
        expect(_editable(tester).controller.text, '');
        // 밀린 고침이 이제 닿는다 — 마지막 고침("1")이 플랫폼 사본을 덮는다
        engine.receive();
        expect(engine.value.text, '1', reason: '고치기 전 코드도 여기까지는 같다(플랫폼 쪽 일)');

        // 편집이 멎은 뒤 칸이 지금 값을 다시 보낸다
        await tester.pump(const Duration(milliseconds: 300));
        engine.receive();
        expect(_editable(tester).controller.text, '');

        // 시스템 메뉴로 붙여 넣기 — 플랫폼이 제 사본에 붙여 보낸다
        await engine.paste('${_minus}1,234');
        await tester.pump();
        expect(
          _editable(tester).controller.text,
          '1,234',
          reason: '옛 사본("1")에 붙으면 "11,234" 가 된다',
        );
        expect(_signText(tester), _minus);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('플랫폼 사본 맞추기는 칸의 값 · 캐럿을 바꾸지 않는다', (tester) async {
      await _pump(tester, const _Host());
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pump();
      final engine = _FakeEngine(tester)..receive();
      await engine.hardwareDelete(selectFirst: false);
      await engine.hardwareDelete(selectFirst: true);
      final controller = _editable(tester).controller;
      final before = controller.value;
      final notified = <TextEditingValue>[];
      void listen() => notified.add(controller.value);
      controller.addListener(listen);
      await tester.pump(const Duration(milliseconds: 300));
      controller.removeListener(listen);
      // 한 번 다시 보냈다(기울기만 잠깐 바꿨다 되돌린다)
      expect(notified, hasLength(2));
      expect(_editable(tester).controller.value, before);
      engine.receive();
      expect(engine.value.text, before.text);
      expect(engine.value.selection.baseOffset, before.selection.baseOffset);
      // 다시 보낸 뒤로는 조용하다 — 한 번만 보낸다
      final sent = tester.testTextInput.log.length;
      await tester.pump(const Duration(seconds: 1));
      expect(tester.testTextInput.log.length, sent);
      expect(notified.last, before);
    });

    testWidgets('0 · 빈 값이어도 부호는 그대로', (tester) async {
      await _pump(tester, const _Host(initialNegative: true));
      await tester.enterText(find.byType(EditableText), '0');
      await tester.pump();
      expect(_signText(tester), _minus);
      await tester.enterText(find.byType(EditableText), '');
      await tester.pump();
      expect(_signText(tester), _minus);
      await tester.enterText(find.byType(EditableText), '500');
      await tester.pump();
      expect(_signText(tester), _minus);
    });

    testWidgets('막힘 · 읽기 전용 — 부호만 보이고 누를 수 없다(막힘은 fg-disabled)', (
      tester,
    ) async {
      for (final (disabled, readOnly) in [(true, null), (null, true)]) {
        final changes = <bool>[];
        await _pump(
          tester,
          _Host(
            key: UniqueKey(),
            initialNegative: true,
            disabled: disabled,
            readOnly: readOnly,
            changes: changes,
          ),
        );
        expect(_signText(tester), _minus);
        await tester.tap(_sign, warnIfMissed: false);
        await tester.pump();
        expect(_signText(tester), _minus);
        expect(changes, isEmpty);
        final ctx = tester.element(_sign);
        expect(
          _signStyle(tester).color,
          disabled == true ? ctx.colors.fgDisabled : ctx.colors.fgNeutral,
        );
        // 키보드로도 오지 않는다
        expect(
          tester
              .widget<Focus>(
                find.ancestor(of: _sign, matching: find.byType(Focus)).first,
              )
              .canRequestFocus,
          isFalse,
        );
      }
    });

    testWidgets('Semantics — 이름 "음수" · 단추 · toggled, 부호 글은 읽지 않는다', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const _Host());
      expect(
        tester.getSemantics(_sign),
        matchesSemantics(
          label: '음수',
          isButton: true,
          hasToggledState: true,
          isToggled: false,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('음수'));
      await tester.pump();
      expect(_signText(tester), _minus);
      expect(
        tester.getSemantics(_sign),
        matchesSemantics(
          label: '음수',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      // "+" · "−" 를 따로 읽는 노드가 없다
      expect(find.semantics.byLabel('+'), findsNothing);
      expect(find.semantics.byLabel(_minus), findsNothing);
      semantics.dispose();
    });

    testWidgets(
      '보조 기술의 초점 영역 = 누르는 영역 44 — 보이는 글 상자를 가운데 두고 넓히고, 칸 상자 밖은 자른다(밑줄형은 위아래만, iOS · Android 같은 트리)',
      (tester) async {
        final semantics = tester.ensureSemantics();
        for (final variant in PInputVariant.values) {
          for (final size in PInputSize.values) {
            final where = '${variant.name} · ${size.name}';
            await _pump(
              tester,
              _Host(key: UniqueKey(), variant: variant, size: size),
            );
            final glyph = tester.getRect(_sign);
            final frame = tester.getRect(find.byType(PTextFrame));
            // 누르는 영역과 같은 셈 — 보이는 상자를 44 까지 넓히고 칸 상자 안까지만. 밑줄형은 상자가 위아래만 자른다 —
            // 왼쪽은 상자 밖까지 나간다(input.md Clear Button, 좌우 여백 0)
            final clip = variant == PInputVariant.underline
                ? Rect.fromLTRB(
                    double.negativeInfinity,
                    frame.top,
                    double.infinity,
                    frame.bottom,
                  )
                : frame;
            final want = Rect.fromCenter(
              center: glyph.center,
              width: math.max(PTouch.min, glyph.width),
              height: math.max(PTouch.min, glyph.height),
            ).intersect(clip);
            final node = tester.getSemantics(_sign);
            final got = _globalRect(tester, node);
            if (variant == PInputVariant.underline) {
              expect(got.left, lessThan(frame.left), reason: where);
            }
            expect(got.left, moreOrLessEquals(want.left), reason: where);
            expect(got.top, moreOrLessEquals(want.top), reason: where);
            expect(got.right, moreOrLessEquals(want.right), reason: where);
            expect(got.bottom, moreOrLessEquals(want.bottom), reason: where);
            // 이름 · 토글 상태는 그대로 이 노드에 있다
            expect(
              node,
              containsSemantics(
                label: '음수',
                isButton: true,
                hasToggledState: true,
                hasTapAction: true,
              ),
              reason: where,
            );
          }
        }
        // 앱의 칸(large 상자 52)은 위아래가 44 그대로 — 왼쪽은 상자 끝(여백 16)을 넘지 않는다(글이 좁으면 거기서 잘린다)
        await _pump(tester, _Host(key: UniqueKey()));
        final large = _globalRect(tester, tester.getSemantics(_sign));
        expect(large.height, moreOrLessEquals(PTouch.min));
        expect(
          large.left,
          greaterThanOrEqualTo(tester.getRect(find.byType(PTextFrame)).left),
        );
        // medium(상자 40) — 높이는 상자가 자른 40
        await _pump(tester, _Host(key: UniqueKey(), size: PInputSize.medium));
        expect(
          _globalRect(tester, tester.getSemantics(_sign)).height,
          moreOrLessEquals(40),
        );
        // 읽는 자리의 안쪽 끝을 눌러도 부호가 바뀐다 — 초점 테두리 안 어디든 누르는 영역이다
        await _pump(tester, _Host(key: UniqueKey()));
        for (final at in [
          large.topLeft + const Offset(1, 1),
          large.bottomRight - const Offset(1, 1),
        ]) {
          final before = _signText(tester);
          await tester.tapAt(at);
          await tester.pump(const Duration(milliseconds: 500));
          expect(_signText(tester), isNot(before), reason: '$at');
          expect(_editable(tester).focusNode.hasFocus, isFalse);
        }
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'Android(TalkBack) 도 같은 의미 노드 · 같은 44 다',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, const _Host());
        final glyph = tester.getRect(_sign);
        final frame = tester.getRect(find.byType(PTextFrame));
        final want = Rect.fromCenter(
          center: glyph.center,
          width: PTouch.min,
          height: PTouch.min,
        ).intersect(frame);
        final got = _globalRect(tester, tester.getSemantics(_sign));
        expect(got.left, moreOrLessEquals(want.left));
        expect(got.top, moreOrLessEquals(want.top));
        expect(got.right, moreOrLessEquals(want.right));
        expect(got.bottom, moreOrLessEquals(want.bottom));
        expect(got.height, moreOrLessEquals(PTouch.min));
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('키보드 — 칸 바로 앞에서 초점을 받고 Space · Enter 로 바꾼다, 그때만 링', (
      tester,
    ) async {
      await _pump(tester, const _Host());
      Finder ring() => find.descendant(
        of: _signFocusRing(),
        matching: find.byKey(const ValueKey('focus-ring')),
      );
      expect(ring(), findsNothing);
      // Tab 으로 첫 초점 — 부호 단추, 다음 Tab 이 칸
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_editable(tester).focusNode.hasFocus, isFalse);
      expect(ring(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(_signText(tester), _minus);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_signText(tester), '+');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_editable(tester).focusNode.hasFocus, isTrue);
      expect(ring(), findsNothing);
    });

    testWidgets('앞 붙이개가 있으니 왼쪽 여백은 입력으로 넘기지 않는다', (tester) async {
      await _pump(tester, const _Host());
      final frame = tester.getRect(find.byType(PTextFrame));
      expect(
        frame.left,
        lessThan(tester.getRect(_sign).left),
        reason: '부호는 상자 안 앞 붙이개 자리다',
      );
      expect(
        tester.getRect(_sign).right,
        lessThan(tester.getRect(find.byType(EditableText)).left),
      );
    });
  });
}

/// 플랫폼(iOS UITextInput)의 칸 사본 흉내 — 편집은 제 사본에서 하고 보내며, 프레임워크가 보낸 값(setEditingState)은
/// [receive] 를 부를 때 차례로 받는다(그 사이 밀린 메시지). 선택이 없으면 맨 앞(0)으로 본다(엔진 clampSelectionFromBase).
class _FakeEngine {
  _FakeEngine(this.tester);

  final WidgetTester tester;
  TextEditingValue value = TextEditingValue.empty;
  int _seen = 0;

  void receive() {
    final log = tester.testTextInput.log;
    for (; _seen < log.length; _seen++) {
      final call = log[_seen];
      if (call.method != 'TextInput.setEditingState') continue;
      final next = TextEditingValue.fromJSON(
        (call.arguments as Map).cast<String, dynamic>(),
      );
      value = next.copyWith(
        selection: next.selection.isValid
            ? next.selection
            : const TextSelection.collapsed(offset: 0),
        composing: TextRange.empty,
      );
    }
  }

  Future<void> _send(TextEditingValue next) async {
    value = next;
    tester.testTextInput.updateEditingValue(next);
    // 메시지 하나를 다 처리한다(마이크로태스크까지) — 시간은 흐르지 않는다
    await tester.pump();
  }

  /// 하드웨어 delete — 두 번째부터는 지울 글자를 먼저 고르고(선택만 보낸다) 지운다(시뮬레이터 실측 순서).
  Future<void> hardwareDelete({required bool selectFirst}) async {
    final at = value.selection.baseOffset;
    if (at <= 0) return;
    if (selectFirst) {
      await _send(
        value.copyWith(
          selection: TextSelection(baseOffset: at - 1, extentOffset: at),
        ),
      );
    }
    await _send(
      TextEditingValue(
        text: value.text.replaceRange(at - 1, at, ''),
        selection: TextSelection.collapsed(offset: at - 1),
      ),
    );
  }

  /// 시스템 메뉴 붙여넣기 — 제 사본의 선택 자리에 넣는다.
  Future<void> paste(String text) async {
    final sel = value.selection;
    await _send(
      TextEditingValue(
        text: value.text.replaceRange(sel.start, sel.end, text),
        selection: TextSelection.collapsed(offset: sel.start + text.length),
      ),
    );
  }
}

/// 의미 노드의 화면 자리(논리 px) — 부모 쪽 변환을 차례로 씌우고(기기 배율까지 들어 있다) 배율로 나눈다.
Rect _globalRect(WidgetTester tester, SemanticsNode node) {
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

/// 부호 단추를 감싼 링(PFocusRing).
Finder _signFocusRing() =>
    find.ancestor(of: _sign, matching: find.byType(PFocusRing)).first;
