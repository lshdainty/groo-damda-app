// 달 글 — 옆 단추와 한 줄에 들지 않으면(좁은 화면 · 큰 글자) 줄이거나 자르지 않고 낱말 사이에서 줄을 바꾼다. 꺾쇠는 마지막 낱말에
// 붙어 내려가고, 오른쪽 단추는 첫 줄 옆에 남는다(date-picker.md "글자 크기 설정"). 가계부 · 할 일(LedgerMonthNav) · 캘린더 · 예산(MonthRow).
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/ledger_header.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/text/tail_icon_text.dart';
import 'package:groo_damda_app/shared/forms/month_row.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  required double width,
  required double scale,
  required String lang,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey('$width-$scale-$lang'),
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: body),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    final l = FontLoader('Pretendard')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/PretendardVariable.ttf').readAsBytesSync(),
          ),
        ),
      );
    await l.load();
  });

  final month = DateTime(2026, 12);
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 2.0, 3.1]) {
      for (final lang in ['ko', 'en']) {
        final at = '$width · ${(scale * 100).round()}% · $lang';
        final line = PTypography.t6.fontSize! * PTypography.t6.height! * scale;

        void expectTitle(WidgetTester tester) {
          final title = tester.getRect(find.byType(TailIconText));
          final chevron = tester.getRect(find.byIcon(LucideIcons.chevronDown));
          expect(title.left, 24);
          // 글자를 줄이지 않는다 — 줄 높이가 배율 그대로인 한 줄 또는 두 줄
          final lines = title.height / line;
          expect(lines, closeTo(lines.roundToDouble(), 0.02), reason: at);
          // 앱의 가장 좁은 화면은 360 — 320 · 310% 는 "2026년" 하나가 칸보다 길어 칸 끝에서 한 번 더 끊긴다
          expect(
            lines.round(),
            inInclusiveRange(1, width < 360 && scale > 2 ? 3 : 2),
            reason: at,
          );
          // 꺾쇠는 px 16 그대로 마지막 줄 가운데
          expect(chevron.width, closeTo(16, 0.1));
          expect(chevron.right, lessThanOrEqualTo(width - 16));
          expect(chevron.center.dy, closeTo(title.bottom - line / 2, 1.5));
        }

        testWidgets('가계부 달 줄 $at', (tester) async {
          await _pump(
            tester,
            Align(
              alignment: Alignment.topCenter,
              child: LedgerMonthNav(
                label: yearMonth(month, en: lang == 'en'),
                onPick: () {},
                onOpenFilter: () {},
                onAddTx: () {},
              ),
            ),
            width: width,
            scale: scale,
            lang: lang,
          );
          expect(tester.takeException(), isNull);
          expectTitle(tester);
          final band = math.max(PTouch.min, line);
          for (final b in find.byType(PButton).evaluate()) {
            final r = tester.getRect(find.byWidget(b.widget));
            expect(r.center.dy, closeTo(band / 2, 0.5), reason: '첫 줄 가운데');
            expect(r.right, lessThanOrEqualTo(width));
          }
          expect(
            tester.getRect(find.byIcon(LucideIcons.plus)).right,
            width - 24,
          );
          expect(
            tester.getRect(find.byType(TailIconText)).right,
            lessThan(tester.getRect(find.byType(PButton).first).left + 0.5),
          );
        });

        testWidgets('캘린더 · 예산 달 줄 $at', (tester) async {
          await _pump(
            tester,
            Align(
              alignment: Alignment.topCenter,
              child: MonthRow(
                month: month,
                onPick: () {},
                trailing: const SizedBox(width: 94, height: 36),
                padding: const EdgeInsets.only(left: 14, right: 16),
                labelStyle: PTypography.t6,
              ),
            ),
            width: width,
            scale: scale,
            lang: lang,
          );
          expect(tester.takeException(), isNull);
          expectTitle(tester);
        });

        testWidgets('반복 줄 설명 — 구분까지 칸 안 $at', (tester) async {
          await _pump(
            tester,
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                key: const ValueKey('box'),
                // 줄 안 폭 = 화면 − 여백 48 − 타일 40 − 사이 12
                width: width - 100,
                child: Builder(
                  builder: (context) => recurringDescription(
                    context,
                    const RecurringTransaction(
                      rowId: 1,
                      expenseType: 'EXPENSE',
                      amount: 9900,
                      frequency: 'MONTHLY',
                      intervalValue: 1,
                      dayOfMonth: 20,
                      nextExecutionDate: '2099-01-20',
                      isActive: 'Y',
                    ),
                  ),
                ),
              ),
            ),
            width: width,
            scale: scale,
            lang: lang,
          );
          expect(tester.takeException(), isNull);
          final para = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(const ValueKey('box')),
              matching: find.byType(RichText),
            ),
          );
          // 읽는 이름이 아니라 그리는 글(이음 문자 · 줄바꿈 자리 포함)
          final plain = para.text.toPlainText(includeSemanticsLabels: false);
          final dot = plain.indexOf('·');
          expect(dot, greaterThan(0));
          double? top(int i) => para
              .getBoxesForSelection(
                TextSelection(baseOffset: i, extentOffset: i + 1),
              )
              .firstOrNull
              ?.top;
          // 어떤 낱말도 가운데서 끊기지 않고, "·" 는 앞 글자와 같은 줄 · 칸 안
          final glyph = RegExp(r'[0-9A-Za-z가-힣]');
          int? prev;
          for (var i = 0; i < plain.length; i++) {
            // 낱말 안 이음 문자(U+2060)는 건너뛴다 — 띄어쓰기 · 줄바꿈이 나오면 새 낱말이다
            if (plain.codeUnitAt(i) == 0x2060) continue;
            if (!glyph.hasMatch(plain[i])) {
              prev = null;
              continue;
            }
            if (prev != null) {
              expect(top(i), top(prev), reason: '$at "${plain[i]}"');
            }
            prev = i;
          }
          for (var i = 0; i <= dot; i++) {
            if (plain[i].trim().isEmpty) continue; // 줄 끝 띄어쓰기는 칸 밖에 걸려도 보이지 않는다
            for (final b in para.getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1),
            )) {
              expect(b.right, lessThanOrEqualTo(width - 100 + 0.5));
            }
          }
          expect(
            top(dot),
            closeTo(top(plain.lastIndexOf(RegExp(r'[0-9A-Za-z가-힣]'), dot))!, 3),
          );
        });
      }
    }
  }
}
