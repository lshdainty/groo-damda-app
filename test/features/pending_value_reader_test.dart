// "…" 로 보이는 값의 읽는 글(디자인시스템 판정 2026-12-31) — 저장된 값이 있는데 목록이 없으면 보이는 글은 "…" 그대로이고, 받는
// 중이면 "불러오는 중", 못 받았으면 "불러오지 못했어요" 로 읽힌다. "카테고리, …" 로 읽히면 값이 없는 것처럼 들린다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/asset/presentation/card_add_dialog.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/expense_split/data/expense_split_repository.dart';
import 'package:groo_damda_app/features/expense_split/presentation/split_step.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/notification/data/user_preferences_repository.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_edit_dialog.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_form.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/forms/step_probe.dart';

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
const _expense = Expense(
  rowId: 77,
  categoryRowId: 2,
  categoryName: '통신',
  assetRowId: 1,
  expenseType: 'EXPENSE',
  amount: 12000,
  merchant: '가게',
  expenseDate: '2026-12-10T12:00:00',
);
const _transfer = AssetTransfer(
  rowId: 31,
  fromAssetRowId: 1,
  toAssetRowId: 3,
  amount: 120000,
  transferDate: '2026-09-15T08:28:00',
);
const _card = Asset(
  rowId: 9,
  assetName: '카드',
  assetType: 'CREDIT_CARD',
  paymentDay: 25,
  paymentAssetRowId: 1,
);
final _recurring = rec(1, '통신비', 55000);
final _recurringTransfer = rec(
  2,
  '적금',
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

/// 환경설정 — 응답이 오지 않는다(이 시험은 보지 않는다. 진짜는 요청을 낸다).
class _Prefs extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() => Completer<UserPreferences>().future;
}

enum _Load { loading, failed, done }

Future<T> _as<T>(_Load s, T value) => switch (s) {
  _Load.loading => Completer<T>().future,
  _Load.failed => Future<T>.error(Exception('x')),
  _Load.done => Future.value(value),
};

Future<void> _open(
  WidgetTester tester,
  _Load load,
  Future<void> Function(BuildContext) open, {
  String locale = 'ko',
}) async {
  tester.view.physicalSize = const Size(390 * 2, 1300 * 2);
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
        expenseSplitsProvider.overrideWith((ref, id) async => const []),
        userPreferencesProvider.overrideWith(_Prefs.new),
        cardCatalogPageProvider.overrideWith(
          (ref, key) => Completer<Never>().future,
        ),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(locale),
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

/// 이름이 [title] 로 시작하는 단추가 읽는 글 — 이름 · 값 · 설명을 이은 것.
String _read(String title) {
  final nodes = find.semantics
      .byPredicate((n) {
        final d = n.getSemanticsData();
        return d.flagsCollection.isButton &&
            '${plainOf(d.label)}\n'.startsWith('$title\n');
      })
      .evaluate()
      .toList();
  expect(nodes, hasLength(1), reason: title);
  final d = nodes.single.getSemanticsData();
  return [
    plainOf(d.label),
    d.value,
    d.hint,
  ].where((t) => t.isNotEmpty).join('\n').replaceAll('\n', ', ');
}

final _forms =
    <String, (Future<void> Function(BuildContext), Map<String, String>)>{
      '거래 수정': (
        (c) async => showAddTxSheet(c, edit: _expense),
        {'카테고리': '통신', '계좌 · 카드': '주거래'},
      ),
      '이체 수정': (
        (c) async => showAddTxSheet(c, editTransfer: _transfer),
        {'보내는 계좌': '주거래', '받는 계좌': '비상금'},
      ),
      '반복 거래': (
        (c) => showRecurringFormSheet(c, recurring: _recurring),
        {'카테고리': '통신', '계좌 · 카드': '주거래'},
      ),
      '반복 이체': (
        (c) => showRecurringFormSheet(c, recurring: _recurringTransfer),
        {'보내는 계좌': '주거래', '받는 계좌': '비상금'},
      ),
      '프리셋': (
        (c) => showPresetEditDialog(c, edit: _preset),
        {'카테고리': '통신', '계좌 · 카드': '주거래'},
      ),
      '프리셋 이체': (
        (c) => showPresetEditDialog(c, edit: _presetTransfer),
        {'보내는 계좌': '주거래', '받는 계좌': '비상금'},
      ),
      '카드': ((c) => showCardEditDialog(c, _card), {'결제 출금계좌 선택': '주거래'}),
    };

void main() {
  setUpAll(loadOfflineShotFonts);

  for (final MapEntry(key: form, value: (open, rows)) in _forms.entries) {
    for (final load in _Load.values) {
      testWidgets('$form — ${load.name}', (tester) async {
        final handle = tester.ensureSemantics();
        await _open(tester, load, open);
        await offlineShot(tester, '${form.replaceAll(' ', '_')}_${load.name}');
        final read = {for (final t in rows.keys) t: _read(t)};
        if (offlineShotOut != null) debugPrint('READ $form ${load.name} $read');
        for (final MapEntry(key: title, value: name) in rows.entries) {
          expect(
            read[title],
            '$title, ${switch (load) {
              _Load.loading => '불러오는 중',
              _Load.failed => '불러오지 못했어요',
              _Load.done => name,
            }}',
          );
        }
        // 보이는 글은 그대로 "…"
        expect(
          findText('…'),
          load == _Load.done ? findsNothing : findsNWidgets(rows.length),
        );
        handle.dispose();
      });
    }
  }

  testWidgets('영어 — Loading · Couldn\'t load', (tester) async {
    final handle = tester.ensureSemantics();
    Future<void> open(BuildContext c) =>
        showRecurringFormSheet(c, recurring: _recurring);
    await _open(tester, _Load.loading, open, locale: 'en');
    expect(_read('Category'), 'Category, Loading');
    await tester.pumpWidget(const SizedBox());
    await _open(tester, _Load.failed, open, locale: 'en');
    expect(_read('Category'), "Category, Couldn't load");
    handle.dispose();
  });

  testWidgets('내역 분할 — 받는 중인 줄의 이름 · 태그도 "불러오는 중"', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(
      tester,
      _Load.loading,
      (c) => PBottomSheet.show<void>(
        c,
        builder: (_) => SplitStepFlow(
          expense: _expense,
          probe: StepProbe(),
          onBack: () {},
          overrideTotal: 12000,
          initialSplits: const [
            SplitInput(categoryRowId: 2, amount: 12000, sortOrder: 0),
          ],
          onReconciled: (_) {},
        ),
      ),
    );
    // 줄 제목(이름을 적지 않은 항목은 카테고리 이름) + 태그 — 둘 다 "…" 로 읽히지 않는다
    final labels = [
      for (final n
          in find.semantics.byPredicate((n) => n.label.isNotEmpty).evaluate())
        plainOf(n.label),
    ];
    expect(labels.where((t) => t.contains('…')), isEmpty);
    expect('불러오는 중'.allMatches(labels.join('\n')).length, 2, reason: '$labels');

    await tester.tap(find.byKey(const ValueKey('split-item-0')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_read('카테고리'), '카테고리, 불러오는 중');
    handle.dispose();
  });

  testWidgets('새 카드 — 계좌를 못 받았으면 "입출금 계좌가 없어요" 라고 하지 않는다', (tester) async {
    await _open(tester, _Load.failed, (c) => showCardAddDialog(c));
    expect(findText('입출금 계좌가 없어요'), findsNothing);
  });
}
