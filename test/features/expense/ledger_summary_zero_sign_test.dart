// 가계부 펼친 소비 요약(수입 · 지출 · 합계) — 0 은 부호 없이 "0원" · "₩0", 수입 0 의 색은 fg-brand 가 아니라 fg-neutral
// (content-placeholder.md "정말 0 이면 '0원'", DESIGN.desk.md 금액 색 — "+" 는 수입의 fg-brand 와 짝).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/ledger_header.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

import '../../support/plain_text.dart';

const _flags = MaskFlags(
  card: false,
  expense: false,
  income: false,
  transfer: false,
);

Future<void> _pump(
  WidgetTester tester, {
  required String locale,
  required int income,
  required int expense,
}) async {
  Intl.defaultLocale = locale;
  addTearDown(() => Intl.defaultLocale = null);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(locale),
      home: Scaffold(
        body: LedgerSummaryList(
          income: income,
          expense: expense,
          flags: _flags,
        ),
      ),
    ),
  );
  await tester.pump();
}

/// [title] 줄의 금액 글과 그 색.
(String, Color) _value(WidgetTester tester, String title) {
  final row = find.ancestor(
    of: findPlain(title),
    matching: find.byType(PListItem),
  );
  final rich = tester
      .widgetList<RichText>(
        find.descendant(of: row.first, matching: find.byType(RichText)),
      )
      .map((r) => (plainOf(r.text.toPlainText()), r.text.style?.color))
      .where((e) => e.$1 != plainOf(title))
      .first;
  return (rich.$1, rich.$2!);
}

void main() {
  for (final (locale, inTitle, outTitle, totalTitle, zero, plus, minus) in [
    ('ko', '수입', '지출', '합계', '0원', '+1,000원', '−1,000원'),
    ('en', 'Income', 'Expense', 'Total', '₩0', '+₩1,000', '−₩1,000'),
  ]) {
    group(locale, () {
      testWidgets('0 — 수입 · 지출 · 합계 모두 "$zero", 수입 색은 fg-neutral', (
        tester,
      ) async {
        await _pump(tester, locale: locale, income: 0, expense: 0);
        final c = Theme.of(
          tester.element(find.byType(LedgerSummaryList)),
        ).extension<PColors>()!;
        final (inText, inColor) = _value(tester, inTitle);
        expect(inText, zero);
        expect(inColor, c.fgNeutral);
        expect(_value(tester, outTitle).$1, zero);
        expect(_value(tester, totalTitle).$1, zero);
      });

      testWidgets('양수 · 음수 — "+" 는 fg-brand 와 짝, "−" 는 fg-neutral', (
        tester,
      ) async {
        await _pump(tester, locale: locale, income: 1000, expense: 2000);
        final c = Theme.of(
          tester.element(find.byType(LedgerSummaryList)),
        ).extension<PColors>()!;
        final (inText, inColor) = _value(tester, inTitle);
        expect(inText, plus);
        expect(inColor, c.fgBrand);
        final (outText, outColor) = _value(tester, outTitle);
        expect(outText, minus.replaceAll('1,000', '2,000'));
        expect(outColor, c.fgNeutral);
        // 합계 1,000 − 2,000 = −1,000
        expect(_value(tester, totalTitle).$1, minus);
      });
    });
  }
}
