// 자산 줄 메타 — 투자 자산은 보유 칸을 늘 둔다(웹 AssetRow f0ea78d9 와 같음). 보유가 비면 "보유 종목 없음" 은 이름이 아니라 상태 글이라
// 줄지 않고(shrink 0), 자리가 모자라면 항목째 다음 줄로 넘어간다(tag-group.md · groo-design#344). 보유가 있으면 "{첫 보유} 외 N종목"
// (shrink 1). 투자 자산에는 메모를 넣지 않는다. 실제 글꼴로 가장 좁은 자리(폭 320 · 글자 200%)를 ko · en 으로 돈다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_parts.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';

import '../todo/todo_test_support.dart';
import '../../support/real_fonts.dart';

const _inst = '아주 긴 이름의 지어낸 증권사';

const _empty = Asset(
  rowId: 1,
  assetName: '지어낸 투자 계좌',
  assetType: 'INVESTMENT',
  institution: _inst,
  balance: 0,
);

const _memo = Asset(
  rowId: 2,
  assetName: '지어낸 메모 계좌',
  assetType: 'INVESTMENT',
  institution: _inst,
  balance: 0,
  memo: '지어낸 메모',
);

const _held = Asset(
  rowId: 3,
  assetName: '지어낸 보유 계좌',
  assetType: 'INVESTMENT',
  institution: _inst,
  balance: 0,
  holdings: [
    AssetHolding(holdingName: '지어낸 종목'),
    AssetHolding(holdingName: '다른 종목'),
  ],
);

const _bank = Asset(
  rowId: 4,
  assetName: '지어낸 예금',
  assetType: 'BANK_ACCOUNT',
  institution: _inst,
  balance: 0,
  memo: '지어낸 메모',
);

Finder _meta(int rowId) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AssetRow && w.asset.rowId == rowId),
  matching: find.byType(PTagGroup),
);

List<PTag> _items(WidgetTester tester, int rowId) =>
    tester.widget<PTagGroup>(_meta(rowId)).items;

Finder _label(int rowId, String label) => find.descendant(
  of: _meta(rowId),
  matching: find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText() == label,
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
          for (final a in const [_empty, _memo, _held, _bank])
            AssetRow(asset: a, cardMasked: false, onTap: () {}),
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

  for (final (locale, none, rep) in [
    ('ko', '보유 종목 없음', '지어낸 종목 외 1종목'),
    ('en', 'No holdings', '지어낸 종목 +1 more'),
  ]) {
    testWidgets('$locale 보유가 없으면 상태 글 — 줄지 않는다(shrink 0)', (tester) async {
      await _pump(tester, locale, 390, 1);
      expect(_items(tester, 1).map((t) => (t.label, t.shrink)), [
        (_inst, 2),
        (none, 0),
      ]);
    });

    testWidgets('$locale 메모가 있는 투자 자산 — 메모 대신 보유 칸', (tester) async {
      await _pump(tester, locale, 390, 1);
      expect(_items(tester, 2).map((t) => (t.label, t.shrink)), [
        (_inst, 2),
        (none, 0),
      ]);
      // 보유가 있으면 "{첫 보유} 외 N종목" 은 이름이라 줄어든다
      final held = _items(tester, 3);
      expect(held.map((t) => t.shrink), [2, 1]);
      expect(held[1].label, isNot(none));
      // 투자가 아닌 자산은 그대로 메모
      expect(_items(tester, 4).map((t) => (t.label, t.shrink)), [
        (_inst, 2),
        ('지어낸 메모', 1),
      ]);
    });

    testWidgets('$locale 320 · 200% — 상태 글은 잘리지 않고 항목째 다음 줄로', (tester) async {
      await _pump(tester, locale, 320, 2);
      final box = tester.getRect(_meta(1));
      final inst = tester.getRect(_label(1, _inst));
      final status = _label(1, none);
      expect(status, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(status).didExceedMaxLines,
        isFalse,
        reason: '$none 에 … 가 없다',
      );
      final r = tester.getRect(status);
      expect(r.right, lessThanOrEqualTo(box.right + 0.5));
      expect(r.top, greaterThan(inst.top + 0.5), reason: '다음 줄로 넘어간다');
      expect(r.left, closeTo(box.left, 0.5), reason: '다음 줄 첫머리');
    });
  }
}
