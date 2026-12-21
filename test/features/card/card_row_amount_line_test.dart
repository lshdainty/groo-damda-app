// 카드 줄 금액 줄(연회비 · 실적) — ds Tag Group(줄바꿈). 줄이 바뀌면 구분 "·" 는 앞 줄 끝에 남고(groo-design #325 · #326), 실적 항목은
// 통째로 다음 줄로 넘어간다(웹 #796 CardRow). 실제 글꼴로 폭 320 · 390 × 글자 100% · 200% × ko · en 을 돈다. `OFFLINE_SHOT_OUT` 을
// 주면 그림을 남긴다(전/후 비교).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/presentation/widgets/card_row.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../todo/todo_test_support.dart';
import '../../support/offline_shot.dart';
import '../../support/real_fonts.dart';

/// 그린 글의 줄(이음 문자 · 너비 0 공백은 걷고 U+00A0 은 띄어쓰기로).
List<String> _linesOf(RenderParagraph p) {
  final shown = p.text.toPlainText(includeSemanticsLabels: false);
  final out = <String>[];
  final cur = StringBuffer();
  double? lastY;
  for (var i = 0; i < shown.length; i++) {
    final y = p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;
    if (lastY != null && y > lastY + 1) {
      out.add(cur.toString());
      cur.clear();
    }
    cur.write(shown[i]);
    lastY = y;
  }
  out.add(cur.toString());
  return [
    for (final l in out) withoutJoiners(l).replaceAll('\u00a0', ' ').trim(),
  ];
}

const _cards = [
  CardCatalogSummary(
    rowId: 1,
    cardName: '삼성카드 taptap O',
    cardType: 'CREDIT',
    annualFee: CardAnnualFee(label: '국내 10000원 해외 12000원'),
    performance: CardPerformance(requiredAmount: 300000, isRequired: 'Y'),
  ),
  CardCatalogSummary(
    rowId: 2,
    cardName: 'the Green Edition2',
    cardType: 'CREDIT',
    annualFee: CardAnnualFee(amount: 15000),
    performance: CardPerformance(requiredAmount: 1500000, isRequired: 'Y'),
  ),
];

void main() {
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });
  tearDown(() => Intl.defaultLocale = null);

  for (final locale in ['ko', 'en']) {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 2.0]) {
        final tag = '$locale-${width.toInt()}-${(scale * 100).toInt()}';
        testWidgets('카드 줄 금액 줄 — $tag', (tester) async {
          Intl.defaultLocale = locale;
          await pumpApp(
            tester,
            Scaffold(
              body: RepaintBoundary(
                key: offlineShotKey,
                child: ColoredBox(
                  color: Colors.white,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in _cards) CardRow(card: c, onTap: () {}),
                    ],
                  ),
                ),
              ),
            ),
            textScale: scale,
            locale: locale,
            size: Size(width, 1600),
          );
          expect(tester.takeException(), isNull);
          // 금액 줄 = 두 번째 Tag Group(줄바꿈)
          final groups = find.byType(PTagGroup);
          expect(groups, findsNWidgets(_cards.length * 2));
          for (var k = 0; k < _cards.length; k++) {
            final group = groups.at(k * 2 + 1);
            final line = tester.widget<PTagGroup>(group);
            expect(line.overflow, PTagGroupOverflow.wrap);
            final perf = line.items.last.srLabel!;
            final p = tester.renderObject<RenderParagraph>(
              find.descendant(of: group, matching: find.byType(RichText)),
            );
            final lines = _linesOf(p);
            // "·" 는 줄 첫머리에 오지 않고, 실적 항목은 칸에 들면 한 줄에 통째로 있다
            expect(
              lines.where((l) => l.startsWith('·')),
              isEmpty,
              reason: '$lines',
            );
            final perfFits = !lines.any(
              (l) => l.contains(perf.split(' ').first) && !l.contains(perf),
            );
            final box = tester.getSize(group).width;
            final tp = TextPainter(
              text: TextSpan(text: perf, style: p.text.style),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
            )..layout();
            if (tp.width <= box) expect(perfFits, isTrue, reason: '$lines');
            tp.dispose();
            // 읽는 이름은 원래 글을 ", " 로
            expect(
              find.bySemanticsLabel('${line.items.first.label}, $perf'),
              findsOneWidget,
            );
          }
          await offlineShot(tester, 'card_row_amount_$tag');
        });
      }
    }
  }
}
