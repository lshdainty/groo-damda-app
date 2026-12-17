// I-29 웹 · 앱 같은 장면 — P2 거래 시각 규칙(웹 txTimeLabel 과 같다).
// ko 는 "18:05" 그대로, en 은 다른 en 시각처럼 "6:05 PM"(숫자와 PM 사이 U+00A0 — 디자인시스템 판정 2026-12-16).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/transfer_row.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

const _flags = MaskFlags(
  card: false,
  expense: false,
  income: false,
  transfer: false,
);

const _transfer = AssetTransfer(
  rowId: 1,
  fromAssetRowId: 1,
  fromAssetName: 'A',
  toAssetRowId: 2,
  toAssetName: 'B',
  amount: 10000,
  transferDate: '2026-11-02T18:05:00',
);

Future<void> _pumpTransfer(WidgetTester tester, String lang) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      home: const Scaffold(
        body: TransferRow(transfer: _transfer, flags: _flags),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('P2 거래 시각 — ko HH:mm, 00:00 · 날짜만 · 없음이면 숨긴다', () {
    expect(txTimeLabel('2026-10-28T12:30:00', en: false), '12:30');
    expect(txTimeLabel('2026-10-28T18:05:00', en: false), '18:05');
    expect(txTimeLabel('2026-10-28T00:00:00', en: false), isNull);
    expect(txTimeLabel('2026-10-28', en: false), isNull);
    expect(txTimeLabel(null, en: false), isNull);
  });

  test('P2 거래 시각 — en 12시간 "6:05 PM"(숫자와 PM 사이 U+00A0)', () {
    expect(txTimeLabel('2026-10-28T18:05:00', en: true), '6:05\u00A0PM');
    expect(txTimeLabel('2026-10-28T08:30:00', en: true), '8:30\u00A0AM');
    expect(txTimeLabel('2026-10-28T12:00:00', en: true), '12:00\u00A0PM');
    expect(txTimeLabel('2026-10-28T00:30:00', en: true), '12:30\u00A0AM');
    expect(txTimeLabel('2026-10-28T00:00:00', en: true), isNull);
  });

  testWidgets('이체 줄도 같은 규칙 — en "6:05 PM" · ko "18:05"', (tester) async {
    await _pumpTransfer(tester, 'en');
    expect(find.text('6:05\u00A0PM'), findsOneWidget);
    expect(find.text('18:05'), findsNothing);
    await _pumpTransfer(tester, 'ko');
    expect(find.text('18:05'), findsOneWidget);
  });
}
