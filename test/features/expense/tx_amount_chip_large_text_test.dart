// QA 5차 10 — 금액 한 단계 시트(거래 상세 → Edit → Amount)의 밑줄 금액 칸 + 통화 칩, 아주 큰 글자.
//
// 고치기 전: 칩은 칸 끝에 얹고, 칸은 칩 자리만큼(글자 배율로 자라는 em 공백 5개) 뒤를 비웠다. 큰 글자에서 칩 자리가 칸 폭 대부분을 먹어
// 값 칸이 좁아진다 — iOS AX5(53/17) 402 에서 "12,000" 이 "00" 만 보였고(값 칸 63.4 < 글 173.9), 320 · 글자 3.0 에서는 값 칸이
// 0 폭에 줄이 넘쳤다(AX5 19px · 3.0 8px).
//
// 판정 C(줄 안) — 칩을 칸 안 끝(뒤 붙이개 자리)에 실제 폭으로 두고, 값이 남은 폭보다 길면 칸 안에서 가로로 스크롤한다
// (input.md "값이 칸보다 길 때"). 값이 다 보이지 않을 수 있지만 넘침은 0 이고 캐럿 자리가 보인다.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_form_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

import '../../support/real_fonts.dart';

const _cases = <(String, double, TextScaler)>[
  ('iOS AX5 402', 402, TextScaler.linear(53 / 17)),
  ('iOS AX5 320', 320, TextScaler.linear(53 / 17)),
  ('글자 3.0 402', 402, TextScaler.linear(3)),
  ('글자 3.0 320', 320, TextScaler.linear(3)),
  ('글자 200% 360', 360, TextScaler.linear(2)),
  ('글자 200% 402', 402, TextScaler.linear(2)),
  ('글자 130% 320', 320, TextScaler.linear(1.3)),
  ('글자 100% 320', 320, TextScaler.noScaling),
];

Future<List<String>> _pump(
  WidgetTester tester,
  double width,
  TextScaler scaler,
  TextEditingController ctrl,
) async {
  tester.view.physicalSize = Size(width * 3, 1200 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final focus = FocusNode();
  addTearDown(focus.dispose);
  final errors = <String>[];
  final old = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(d.exceptionAsString());
  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: scaler),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TxUnderlineAmount(
              controller: ctrl,
              focusNode: focus,
              semanticLabel: 'Amount',
              formatters: const [],
              suffixText: 'KRW',
              chip: PChip(
                key: const ValueKey('tx-currency-chip'),
                label: '₩ KRW',
                size: PChipSize.small,
                variant: PChipVariant.solid,
                suffixIcon: LucideIcons.chevronDown,
                semanticLabel: 'Currency KRW',
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  } finally {
    FlutterError.onError = old;
  }
  return errors;
}

void main() {
  setUpAll(loadRealFonts);

  for (final (name, width, scaler) in _cases) {
    testWidgets('$name — 값 칸이 남고 캐럿이 보이며 넘침 0', (tester) async {
      final ctrl = TextEditingController(text: '12,000');
      addTearDown(ctrl.dispose);
      final errors = await _pump(tester, width, scaler, ctrl);
      // 칸에 초점 — 캐럿을 끝에 두면 칸이 캐럿 자리로 가로 스크롤한다
      ctrl.selection = const TextSelection.collapsed(offset: 6);
      await tester.showKeyboard(find.byType(EditableText).first);
      ctrl.selection = const TextSelection.collapsed(offset: 6);
      await tester.pumpAndSettle();
      final editable = tester.allRenderObjects
          .whereType<RenderEditable>()
          .first;
      final boxWidth = editable.size.width;
      expect(errors.where((e) => e.contains('overflowed')), isEmpty);
      // 값 칸이 0 폭이 아니고(글자 세 자 이상), 캐럿(끝)이 칸 안에 보인다 — 긴 값은 칸 안 가로 스크롤
      expect(boxWidth, greaterThan(0));
      final caret = editable.getLocalRectForCaret(
        const TextPosition(offset: 6),
      );
      expect(
        caret.right - editable.offset.pixels,
        lessThanOrEqualTo(boxWidth + 0.5),
      );
      // 칩은 값과 겹치지 않는다
      final chip = tester.getRect(
        find.byKey(const ValueKey('tx-currency-chip')),
      );
      final field = tester.getRect(find.byType(EditableText).first);
      expect(chip.overlaps(field.deflate(0.5)), isFalse);
      // 칩은 값과 같은 줄, 칸 여백에 겹치지 않는다(input.md "통화를 고르는 금액" · input.yaml currencyChip, groo-design #327)
      final box = tester.getRect(find.byType(PInput));
      expect(chip.top, greaterThanOrEqualTo(box.top + 8 - 0.5));
      expect(chip.bottom, lessThanOrEqualTo(box.bottom - 8 + 0.5));
      expect(chip.center.dy, moreOrLessEquals(field.center.dy, epsilon: 1));
      // 칸 높이 — 보통 글자는 밑줄 large 8 + 32 + 8 = 48, 큰 글자는 값 줄 · 칩 가운데 높은 쪽 + 16
      if (scaler == TextScaler.noScaling) {
        expect(box.height, moreOrLessEquals(48, epsilon: 0.5));
      } else {
        final line = math.max(field.height, chip.height);
        expect(
          box.height,
          moreOrLessEquals(math.max(48, line + 16), epsilon: 0.5),
        );
      }
    });
  }
}
