// 카드 줄 메타 줄(카드사 · 신용|체크 · 혜택 유형) — Tag Group truncate 에서 카드사 이름만 줄고, 카드 종류 · 혜택 유형은 짧은 분류
// 값이라 줄지 않는다(tag-group.md "말줄임으로 줄이는 것은 이름 항목뿐"). 실제 글꼴로 가장 좁은 자리(폭 320 · 글자 200%)를 ko · en 으로 돈다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/presentation/widgets/card_row.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';

import '../todo/todo_test_support.dart';
import '../../support/real_fonts.dart';

const _long = CardCatalogSummary(
  rowId: 1,
  company: CardCompany(name: '아주 긴 이름의 지어낸 카드사 주식회사'),
  cardName: '지어낸 카드',
  cardType: 'CREDIT',
  benefitType: 'MILEAGE',
);

const _noIssuer = CardCatalogSummary(
  rowId: 2,
  cardName: '지어낸 카드',
  cardType: 'CHECK',
  benefitType: 'DISCOUNT',
);

/// 메타 줄(첫 Tag Group)의 항목 글 — 말줄임했는가.
Map<String, bool> _ellipsized(WidgetTester tester, Finder group) {
  final items = tester.widget<PTagGroup>(group).items;
  return {
    for (final item in items)
      item.label: tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: group,
              matching: find.byWidgetPredicate(
                (w) => w is RichText && w.text.toPlainText() == item.label,
              ),
            ),
          )
          .didExceedMaxLines,
  };
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => Intl.defaultLocale = null);

  for (final locale in ['ko', 'en']) {
    testWidgets('$locale 320 · 200% — 카드사만 줄고 카드 종류 · 혜택 유형은 그대로', (
      tester,
    ) async {
      Intl.defaultLocale = locale;
      await pumpApp(
        tester,
        Scaffold(
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CardRow(card: _long, onTap: () {}),
              CardRow(card: _noIssuer, onTap: () {}),
            ],
          ),
        ),
        textScale: 2,
        locale: locale,
        size: const Size(320, 1600),
      );
      expect(tester.takeException(), isNull);
      final groups = find.byType(PTagGroup);

      final meta = groups.at(0);
      final items = tester.widget<PTagGroup>(meta).items;
      expect(items.map((t) => t.shrink), [1, 0, 0]);
      final cut = _ellipsized(tester, meta);
      expect(cut[items[0].label], isTrue, reason: '카드사는 줄어 "…"');
      expect(cut[items[1].label], isFalse, reason: '카드 종류는 그대로');
      expect(cut[items[2].label], isFalse, reason: '혜택 유형은 그대로');

      // 카드사가 없으면 앞 항목도 분류 값이라 줄지 않는다
      final bare = tester.widget<PTagGroup>(groups.at(2)).items;
      expect(bare.map((t) => t.shrink), [0, 0]);
    });
  }
}
