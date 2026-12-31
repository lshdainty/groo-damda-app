// 카테고리 · 계좌 목록을 받지 못한 채 수정 폼을 열면 저장된 값은 "…" 로 보인다 — 고르지 않은 때의 글("카테고리 선택" · "계좌 · 카드
// 없음")로 말하지 않는다(거래 수정 폼과 같다). 고르지 않은 칸은 받지 못했어도 그대로 고르지 않은 때의 글이다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_edit_dialog.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_form.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/forms/pending_value.dart';
import 'package:groo_damda_app/shared/forms/picker_row.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';
import 'recurring/recurring_test_support.dart' show rec;

const _cat = ExpenseCategory(
  rowId: 2,
  categoryName: '통신',
  expenseType: 'EXPENSE',
);
const _assets = [
  Asset(rowId: 1, assetName: '주거래', assetType: 'BANK_ACCOUNT'),
  Asset(rowId: 3, assetName: '비상금', assetType: 'BANK_ACCOUNT'),
];

enum _Load { loading, failed, done }

Future<T> _as<T>(_Load s, T value) => switch (s) {
  _Load.loading => Completer<T>().future,
  _Load.failed => Future<T>.error(Exception('x')),
  _Load.done => Future.value(value),
};

/// 줄의 값 — 이름을 아직 모르면 "…", 비었으면 고르지 않은 때의 글이 보인다.
String? _value(WidgetTester tester, String title) {
  final row = tester
      .widgetList<PickerRow>(find.byType(PickerRow))
      .firstWhere((r) => r.title == title);
  return row.pending != null ? kPendingValue : row.value;
}

Future<void> _open(
  WidgetTester tester,
  _Load load,
  Future<void> Function(BuildContext) open,
) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        recurringListProvider.overrideWith((ref) async => const []),
        presetListProvider.overrideWith((ref) async => const []),
        categoriesProvider.overrideWith((ref) => _as(load, const [_cat])),
        assetsProvider.overrideWith((ref) => _as(load, _assets)),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => open(ctx),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _expense = rec(1, '통신비', 55000);
final _transfer = rec(
  2,
  '적금 넣기',
  100000,
  type: 'TRANSFER',
).copyWith(toAssetRowId: 3, toAssetName: '비상금');
const _preset = ExpenseTemplate(
  rowId: 5,
  templateName: '점심',
  expenseType: 'EXPENSE',
  categoryRowId: 2,
  assetRowId: 1,
);
const _presetTransfer = ExpenseTemplate(
  rowId: 6,
  templateName: '모으기',
  expenseType: 'TRANSFER',
  assetRowId: 1,
  toAssetRowId: 3,
);

AppLocalizations _l(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(PickerRow).first));

void main() {
  setUpAll(loadOfflineShotFonts);

  for (final load in _Load.values) {
    String want(String name) => load == _Load.done ? name : '…';

    testWidgets('반복 거래 수정(지출) — ${load.name}', (tester) async {
      await _open(
        tester,
        load,
        (c) => showRecurringFormSheet(c, recurring: _expense),
      );
      await offlineShot(tester, 'recurring_${load.name}');
      final l = _l(tester);
      expect(_value(tester, l.expCategory), want('통신'));
      expect(_value(tester, l.recurringAssetCard), want('주거래'));
      if (load != _Load.done) {
        expect(findText('…'), findsNWidgets(2));
        expect(findText('카테고리 선택'), findsNothing);
      }
    });

    testWidgets('반복 거래 수정(이체) — ${load.name}', (tester) async {
      await _open(
        tester,
        load,
        (c) => showRecurringFormSheet(c, recurring: _transfer),
      );
      final l = _l(tester);
      expect(_value(tester, l.recTransferFrom), want('주거래'));
      expect(_value(tester, l.recTransferTo), want('비상금'));
    });

    testWidgets('프리셋 수정(지출) — ${load.name}', (tester) async {
      await _open(tester, load, (c) => showPresetEditDialog(c, edit: _preset));
      await offlineShot(tester, 'preset_${load.name}');
      final l = _l(tester);
      expect(_value(tester, l.expCategory), want('통신'));
      expect(_value(tester, l.presetAssetCard), want('주거래'));
    });

    testWidgets('프리셋 수정(이체) — ${load.name}', (tester) async {
      await _open(
        tester,
        load,
        (c) => showPresetEditDialog(c, edit: _presetTransfer),
      );
      final l = _l(tester);
      expect(_value(tester, l.presetFromAccount), want('주거래'));
      expect(_value(tester, l.presetToAccount), want('비상금'));
    });
  }

  testWidgets('새 반복 거래 — 고르지 않은 칸은 받지 못했어도 "카테고리 선택"', (tester) async {
    await _open(tester, _Load.failed, (c) => showRecurringFormSheet(c));
    final l = _l(tester);
    expect(_value(tester, l.expCategory), isNull);
    expect(_value(tester, l.recurringAssetCard), isNull);
    expect(findText('…'), findsNothing);
  });
}
