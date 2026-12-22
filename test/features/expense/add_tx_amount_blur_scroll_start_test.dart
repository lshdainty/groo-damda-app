// 거래 추가 시트 1단계 금액 칸(밑줄 + 통화 칩) — 값이 칸보다 길 때(input.md Behavior "값이 칸보다 길 때", groo-design #331).
//
// 320 · 글자 200% 에서 칩 137.8 · 값 칸 124.2 · "1,234,567" 160.4 — 값이 칸보다 길다. 입력하는 동안은 캐럿을 따라 끝이 보이고,
// 초점이 빠지면 처음으로 돌아가 앞자리가 보인다. 고치기 전에는 초점을 빼도 밀린 자리(38.1)가 남아 "234,567" 만 보였다.
// 채워진 채 열린 칸(고치기 화면)도 처음부터 보인다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_form_parts.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _width = 320.0;
const _scale = TextScaler.linear(2);

Finder get _amount => find
    .descendant(
      of: find.byType(TxUnderlineAmount),
      matching: find.byType(EditableText),
    )
    .first;

RenderEditable _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(_amount).renderEditable;

double _textWidth(RenderEditable re) {
  final tp = TextPainter(
    text: re.text,
    textDirection: TextDirection.ltr,
    textScaler: re.textScaler,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

void _view(WidgetTester tester) {
  tester.view.physicalSize = const Size(_width * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  builder: (c, child) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: _scale),
    child: child!,
  ),
  home: home,
);

/// 금액 칸 하나 — 시트에서 쓰는 그대로(칩을 뒤 붙이개 자리에).
Widget _field(TextEditingController ctrl, FocusNode focus) => Scaffold(
  body: Column(
    children: [
      TxUnderlineAmount(
        controller: ctrl,
        focusNode: focus,
        semanticLabel: '금액',
        formatters: const [],
        chip: PChip(
          key: const ValueKey('tx-currency-chip'),
          label: '₩ KRW',
          size: PChipSize.small,
          variant: PChipVariant.solid,
          suffixIcon: LucideIcons.chevronDown,
          semanticLabel: '통화 KRW',
          onPressed: () {},
        ),
      ),
      const Expanded(child: SizedBox(key: ValueKey('outside'))),
    ],
  ),
);

void main() {
  setUpAll(loadRealFonts);

  testWidgets('거래 추가 시트 320 · 200% — "1,234,567" 입력 중엔 끝, 초점을 빼면 앞이 보인다', (
    tester,
  ) async {
    _view(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          defaultCurrencyProvider.overrideWith((ref) => 'KRW'),
          categoriesProvider.overrideWith((ref) async => const []),
          assetsProvider.overrideWith((ref) async => const []),
          presetListProvider.overrideWith((ref) async => const []),
          expenseRepositoryProvider.overrideWith(
            (ref) async => ExpenseRepository(Dio()),
          ),
        ],
        child: _app(
          Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showAddTxSheet(ctx),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(findText('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tx-currency-chip')), findsOneWidget);

    await tester.enterText(_amount, '1234567');
    await tester.pumpAndSettle();
    final focus = tester.widget<EditableText>(_amount).focusNode;
    final re = _editable(tester);
    final text = tester.widget<EditableText>(_amount).controller.text;
    expect(plainOf(text), contains('1,234,567'));
    expect(_textWidth(re), greaterThan(re.size.width), reason: '값이 칸보다 길다');
    // 입력하는 동안 — 캐럿(끝)을 따라 밀려 끝이 보인다
    expect(focus.hasFocus, isTrue);
    expect(re.offset.pixels, greaterThan(0));
    final caret = re.getLocalRectForCaret(TextPosition(offset: text.length));
    expect(
      caret.right - re.offset.pixels,
      lessThanOrEqualTo(re.size.width + 0.5),
    );

    // 초점을 뺀다(키보드 내리기 · 빈 곳 탭과 같은 길 — 초점이 범위로 간다)
    focus.unfocus(disposition: UnfocusDisposition.scope);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(re.offset.pixels, 0, reason: '초점이 빠지면 앞자리가 보인다');
  });

  testWidgets('금액 칸 320 · 200% — 채워진 채 열면 앞이 보이고, 초점을 주면 끝 · 빼면 다시 앞', (
    tester,
  ) async {
    _view(tester);
    final ctrl = TextEditingController(text: '1,234,567');
    final focus = FocusNode();
    addTearDown(ctrl.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(_app(_field(ctrl, focus)));
    await tester.pumpAndSettle();
    final re = _editable(tester);
    expect(_textWidth(re), greaterThan(re.size.width), reason: '값이 칸보다 길다');
    expect(focus.hasFocus, isFalse);
    expect(re.offset.pixels, 0, reason: '채워진 채 열린 칸은 처음부터 보인다');

    await tester.showKeyboard(_amount);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(re.offset.pixels, greaterThan(0), reason: '초점이 있는 동안은 캐럿(끝)을 따른다');

    // 칸 밖을 누른다
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('outside'))));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(re.offset.pixels, 0);
  });
}
