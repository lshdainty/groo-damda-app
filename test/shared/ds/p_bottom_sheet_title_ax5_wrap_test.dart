// iOS AX5(53/17) en 시트 머리 제목의 줄바꿈(QA 실기기 — 거래 입력 1단계 "Add tran / saction").
//
// groo-design #307 Typography: 줄은 낱말 사이에서만 바꾸고, 한 줄보다 긴 낱말만 새 줄 맨 앞에서 시작한 뒤 칸 끝에서 끊는다
// (웹 · 앱 같음). 시트 머리 제목은 공용 부품(PBottomSheetContent 머리)의 KeepAllFitText(keepAllFit)를 지난다 — 고치기 전에는
// keepAll 만 거쳐 Flutter 가 앞 줄 남은 자리부터 채웠다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/real_fonts.dart';

const _ax5 = 53 / 17;
const _title = ValueKey('p-bottom-sheet-title');

/// 제목 글을 실제 칸 폭으로 놓았을 때의 줄들(이음 문자 · 줄바꿈 문자는 걷는다).
List<String> _lines(WidgetTester tester) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.byKey(_title),
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  );
  final tp = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  final text = p.text.toPlainText();
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(text.substring(r.start, r.end).replaceAll('⁠', '').trim());
    start = r.end;
    while (start < text.length && (text[start] == ' ' || text[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return out;
}

/// 칸 폭 · 낱말 폭(같은 글자 · 같은 배율).
(double, double) _widths(WidgetTester tester, String word) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.byKey(_title),
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  );
  final tp = TextPainter(
    text: TextSpan(text: word, style: (p.text as TextSpan).style),
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return (p.constraints.maxWidth, w);
}

Future<void> _open(
  WidgetTester tester, {
  required String title,
  String? eyebrow,
  TextScaler scaler = const TextScaler.linear(_ax5),
  Widget? headerAction,
}) async {
  // iPhone 16 Pro 402 × 874
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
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
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                form: true,
                builder: (_) => PBottomSheetContent(
                  title: title,
                  eyebrow: eyebrow,
                  closeLabel: 'Close',
                  headerAction: headerAction,
                  body: const SizedBox(height: 40),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(loadRealFonts);
  final l = lookupAppLocalizations(const Locale('en'));

  testWidgets(
    'AX5 en 거래 입력 1단계 제목 — "transaction" 은 새 줄 맨 앞에서 시작한다(앞 줄 "Add tran" 이 아니다)',
    (tester) async {
      await _open(tester, title: l.expAdd, eyebrow: l.txfStepMeta('1', '2'));
      final lines = _lines(tester);
      final (box, word) = _widths(tester, 'transaction');
      // 실측 — 제목 칸 314(402 − 24 − 닫기 자리 40 − 24), "transaction"(t8 · 700 × 3.12) 368.7 로 한 줄보다 길다
      expect(box, 314);
      expect(word, greaterThan(box));
      // 새 줄 맨 앞에서 시작해 칸 끝에서 끊긴다 — 고치기 전 [Add tran, saction](앞 줄 남은 자리부터 채웠다)
      expect(lines, ['Add', 'transacti', 'on']);
    },
  );

  testWidgets('AX5 en 시트 제목 — 칸에 드는 낱말은 끊기지 않는다(머리 동작 버튼이 있어도)', (
    tester,
  ) async {
    const title = 'Edit saving goal';
    await _open(
      tester,
      title: title,
      headerAction: PButton.icon(
        icon: Icons.more_vert,
        semanticLabel: 'More',
        variant: PButtonVariant.ghost,
        size: PButtonSize.small,
        onPressed: () {},
      ),
    );
    final lines = _lines(tester);
    final whole = {for (final line in lines) ...line.split(' ')};
    for (final w in title.split(' ')) {
      final (box, width) = _widths(tester, w);
      if (width <= box) expect(whole, contains(w), reason: '$w · $lines');
    }
  });

  testWidgets('글자 100% 에서는 한 줄 그대로', (tester) async {
    await _open(
      tester,
      title: l.expAdd,
      eyebrow: l.txfStepMeta('1', '2'),
      scaler: TextScaler.noScaling,
    );
    expect(_lines(tester), [l.expAdd]);
  });
}
