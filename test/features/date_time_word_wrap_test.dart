// 날짜 · 시각 글은 낱말 사이에서만 줄이 바뀐다 — 거래 · 이체 상세 "오 / 후 12:30", 반복 상세 "10:3 / 0예요." 로 갈리던 자리(360 ·
// 393, 가장 큰 글자). 장 상태 줄 · 체결 시각 칸도 같다. 보통 글자에서는 전과 같다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/transfer_detail_sheet.dart';
import 'package:groo_damda_app/features/expense/presentation/tx_detail_dialog.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_schedule.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_detail_sheet.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/stocks_broker_parts.dart';
import 'package:groo_damda_app/features/stocks/presentation/toss_stocks_view.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../support/plain_text.dart';
import 'todo/todo_test_support.dart';

const _ax5 = 53 / 17;
const _banks = [
  Asset(
    rowId: 3,
    assetName: '생활비 통장',
    institution: '하늘은행',
    assetType: 'BANK_ACCOUNT',
    balance: 1000000,
  ),
  Asset(
    rowId: 4,
    assetName: '비상금 통장',
    institution: '하늘은행',
    assetType: 'BANK_ACCOUNT',
    balance: 1000000,
  ),
];

const _tx = Expense(
  rowId: 5,
  assetRowId: 3,
  assetName: '생활비 통장',
  expenseType: 'EXPENSE',
  amount: 12000,
  merchant: '골목 찌개집',
  expenseDate: '2026-12-28T12:30:00',
);
const _transfer = AssetTransfer(
  rowId: 31,
  fromAssetRowId: 3,
  fromAssetName: '생활비 통장',
  toAssetRowId: 4,
  toAssetName: '비상금 통장',
  amount: 300000,
  transferDate: '2026-12-28T12:30:00',
);
const _rec = RecurringTransaction(
  rowId: 9,
  assetRowId: 3,
  assetName: '생활비 통장',
  expenseType: 'EXPENSE',
  amount: 55000,
  merchant: '통신비',
  frequency: 'MONTHLY',
  intervalValue: 1,
  dayOfMonth: 28,
  executionTime: '10:30:00',
  startDate: '2026-01-25',
  executedCount: 9,
  nextExecutionDate: '2027-01-28',
  isActive: 'Y',
  autoLog: true,
);

List<Override> _overrides() => [
  assetsProvider.overrideWith((ref) async => _banks),
  categoriesProvider.overrideWith((ref) async => const []),
  expenseSplitsProvider.overrideWith((ref, id) async => const []),
  merchantMonthExpensesProvider.overrideWith((ref, key) async => const []),
  recurringListProvider.overrideWith((ref) async => const [_rec]),
  dutchPayListProvider.overrideWith((ref) async => const []),
  presetListProvider.overrideWith((ref) async => const []),
];

/// [part] 가 든 글의 줄마다의 글 — 이음 문자는 걷고 U+00A0 은 띄어쓰기로. 줄 끝 띄어쓰기는 남긴다(낱말 사이에서 바뀌었는지 본다).
List<String> _rows(WidgetTester t, String part) {
  final p = t.renderObject<RenderParagraph>(findRichPlain(part).last);
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final rows = <int, StringBuffer>{};
  double? top;
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '\n') {
      if (top != null) rows[top.round()]!.write(' ');
      continue;
    }
    final b = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    // 줄 끝 띄어쓰기는 상자가 없을 수 있다 — 앞 줄 끝으로 본다
    final y = b.isEmpty ? top : b.first.top;
    if (y == null) continue;
    top = y;
    (rows[y.round()] ??= StringBuffer()).write(text[i]);
  }
  return [
    for (final k in rows.keys.toList()..sort())
      withoutJoiners(rows[k]!.toString()).replaceAll('\u00a0', ' '),
  ];
}

/// 낱말 가운데서 갈린 자리.
List<String> _broken(List<String> rows) => [
  for (var i = 0; i + 1 < rows.length; i++)
    if (!rows[i].endsWith(' ') && !rows[i + 1].startsWith(' '))
      '${rows[i]}|${rows[i + 1]}',
];

Future<void> _open(
  WidgetTester t,
  void Function(BuildContext) open, {
  required double width,
  double scale = _ax5,
}) async {
  await pumpApp(
    t,
    Scaffold(
      body: Builder(
        builder: (c) =>
            TextButton(onPressed: () => open(c), child: const Text('open')),
      ),
    ),
    overrides: _overrides(),
    textScale: scale,
    size: Size(width, 1240),
    snackbarHost: true,
  );
  await t.pumpAndSettle();
  await t.tap(findText('open'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);
  // 반복은 제 시계(recurringNow)로 올해를 가른다 — 둘을 같은 날로 고정한다
  setUp(() => recurringNow = formatNow = () => DateTime(2026, 12, 29, 13, 5));
  tearDown(() => recurringNow = formatNow = DateTime.now);

  for (final width in [360.0, 393.0]) {
    final w = width.toInt();
    testWidgets('거래 상세 · $w · 가장 큰 글자', (t) async {
      await _open(t, (c) => showTxDetailDialog(c, _tx), width: width);
      final rows = _rows(t, '12월 28일');
      expect(_broken(rows), isEmpty, reason: '$rows');
      expect(rows.last, endsWith('12:30'));
    });

    testWidgets('이체 상세 · $w · 가장 큰 글자', (t) async {
      await _open(
        t,
        (c) => showTransferDetailSheet(c, _transfer),
        width: width,
      );
      final rows = _rows(t, '12월 28일');
      expect(_broken(rows), isEmpty, reason: '$rows');
      expect(rows.last, endsWith('12:30'));
    });

    testWidgets('반복 상세 다음 회차 · $w · 가장 큰 글자 — "10:30예요." 는 한 낱말', (t) async {
      await _open(
        t,
        (c) => showRecurringDetailSheet(c, rowId: 9),
        width: width,
      );
      final rows = _rows(t, '다음은');
      expect(_broken(rows), isEmpty, reason: '$rows');
      expect(rows.last, endsWith('10:30예요.'));
      // 묶음은 새 줄 맨 앞에서 시작한다
      expect(rows.any((r) => r.startsWith('2027년')), isTrue, reason: '$rows');
    });
  }

  testWidgets('보통 글자 — 한 줄 그대로다', (t) async {
    await _open(t, (c) => showTxDetailDialog(c, _tx), width: 360, scale: 1);
    expect(_rows(t, '12월 28일'), ['12월 28일 (월) 오후 12:30']);
  });

  // 칸 폭 · 글자 크기를 조금씩 바꿔 가며 본다 — 어느 하나에서만 우연히 맞지 않게
  testWidgets('장 상태 줄 · 가장 큰 글자', (t) async {
    for (var width = 220.0; width <= 360; width += 20) {
      await pumpApp(
        t,
        Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const StocksMarketStatusLine(
                markets: [
                  (name: '국내', open: false, detail: '장 시작 전 · 오후 11:30'),
                ],
              ),
            ),
          ),
        ),
        textScale: _ax5,
      );
      final rows = _rows(t, '11:30');
      expect(_broken(rows), isEmpty, reason: '$width $rows');
    }
  });

  // 더 큰 글자에서는 시각 칸이 "12:30" 하나보다 좁아 어떻게 해도 갈린다(표 배치 — 따로 다룬다)
  testWidgets('체결 시각 칸 · 글자 100~150%', (t) async {
    for (var scale = 1.0; scale < 1.55; scale += 0.1) {
      await pumpApp(
        t,
        Scaffold(
          body: SingleChildScrollView(
            child: StocksQuotesCard(
              symbol: 'A100',
              currency: 'KRW',
              lastPrice: 1234000,
              changePct: 1,
              watchBook: (ref) => const AsyncData(null),
              watchTrades: (ref) => const AsyncData([
                SecuritiesTrade(
                  price: '1234000',
                  volume: '12',
                  timestamp: '12:30:00',
                ),
              ]),
            ),
          ),
        ),
        textScale: scale,
      );
      await t.tap(findText('체결').first);
      await t.pumpAndSettle();
      final rows = _rows(t, '12:30');
      expect(_broken(rows), isEmpty, reason: '$scale $rows');
      await t.pumpWidget(const SizedBox());
    }
  });
}
