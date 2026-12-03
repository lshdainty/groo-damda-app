// Input — 음수를 받는 금액(부호 단추, groo-design #283 input.md "음수를 받는 금액" · input.yaml signToggle · signToggleFocusRing).
//
// 앞 붙이개 자리의 "+" · "−"(U+2212) — 값과 같은 글자 · 색, 바탕 상자 없음, 폭은 두 글자 중 넓은 쪽. 누르면 부호만 바뀌고 초점은
// 칸에 남는다. 칸에 친 · 붙여 넣은 부호는 단추로 옮기고 칸에는 숫자만. 0 · 빈 값이어도 부호는 그대로. 막힘 · 읽기 전용은 부호만 보인다.
// 읽는 이름은 "음수" 로 고정 + toggled, 키보드 초점은 칸 바로 앞, 링은 Button 과 같다(보이는 글 상자 둘레).
import 'package:flutter/material.dart';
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

/// 부호 단추를 감싼 링(PFocusRing).
Finder _signFocusRing() =>
    find.ancestor(of: _sign, matching: find.byType(PFocusRing)).first;
