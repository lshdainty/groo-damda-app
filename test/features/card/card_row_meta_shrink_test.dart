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

/// 항목 글 칸.
Rect _rectOf(WidgetTester tester, Finder group, String label) => tester.getRect(
  find.descendant(
    of: group,
    matching: find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText() == label,
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  String locale,
  double width,
  double scale,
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
    textScale: scale,
    locale: locale,
    size: Size(width, 1600),
  );
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => Intl.defaultLocale = null);

  for (final locale in ['ko', 'en']) {
    testWidgets('$locale 390 · 100% — 한 줄(넘기지 않는다)', (tester) async {
      await _pump(tester, locale, 390, 1);
      final meta = find.byType(PTagGroup).at(0);
      final items = tester.widget<PTagGroup>(meta).items;
      expect(items.map((t) => t.shrink), [1, 0, 0]);
      final tops = {for (final t in items) _rectOf(tester, meta, t.label).top};
      expect(tops, hasLength(1), reason: '세 항목이 한 줄');
    });

    testWidgets('$locale 320 · 200% — 카드사만 줄고, 분류 값은 잘리지 않고 항목째 다음 줄로', (
      tester,
    ) async {
      await _pump(tester, locale, 320, 2);
      final meta = find.byType(PTagGroup).at(0);
      final items = tester.widget<PTagGroup>(meta).items;
      final box = tester.getRect(meta);
      final cut = _ellipsized(tester, meta);
      expect(cut[items[0].label], isTrue, reason: '카드사는 줄어 "…"');
      final first = _rectOf(tester, meta, items[0].label);
      var wrapped = false;
      for (final kind in items.skip(1)) {
        expect(cut[kind.label], isFalse, reason: '${kind.label} 에 … 가 없다');
        final r = _rectOf(tester, meta, kind.label);
        // 칸 밖으로 잘리지 않는다 — 글 전체가 묶음 안
        expect(r.right, lessThanOrEqualTo(box.right + 0.5), reason: kind.label);
        if (r.top > first.top + 0.5) {
          wrapped = true;
          expect(r.left, closeTo(box.left, 0.5), reason: '다음 줄 첫머리');
        }
      }
      expect(wrapped, isTrue, reason: '분류 값이 항목째 다음 줄로');

      // 카드사가 없으면 앞 항목도 분류 값이라 줄지 않는다
      final bareGroup = find.byType(PTagGroup).at(2);
      final bare = tester.widget<PTagGroup>(bareGroup).items;
      expect(bare.map((t) => t.shrink), [0, 0]);
      final bareCut = _ellipsized(tester, bareGroup);
      expect(bareCut.values, everyElement(isFalse));
    });
  }
}
