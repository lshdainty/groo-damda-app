// 날짜 · 시각을 고르는 칸은 누르면 무엇이 열리는지 뒤 아이콘으로 알린다(input-button.md "Prefix · Suffix") — 달력은 calendarDays 하나,
// 앞에는 두지 않는다. 실제 화면을 폭 320 으로 열어 본다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_clock.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_pay_create_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_filter.dart';
import 'package:groo_damda_app/features/expense/presentation/filter_dialog.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/features/todo/application/todo_providers.dart';
import 'package:groo_damda_app/features/todo/domain/todo.dart';
import 'package:groo_damda_app/features/todo/presentation/todo_edit_dialog.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/input_button/p_input_button.dart';
import 'package:groo_damda_app/shared/ds/select_box/p_select_box.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';
import '../../support/trade_form_sheet.dart';

final _now = DateTime(2026, 12, 31, 10);

class _Export extends ExportRepository {
  _Export() : super(Dio());
  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async =>
      const [ExportTypeCount(type: 'expense', count: 12)];
  @override
  Future<List<ExportPreviewTable>> preview(Map<String, dynamic> body) async =>
      const [];
}

class _Assets extends AssetRepository {
  _Assets() : super(Dio());
  @override
  Future<List<AssetTrade>> getTrades(int assetRowId) async => const [];
}

const _invest = Asset(
  rowId: 12,
  assetName: 'IBKR',
  assetType: 'INVESTMENT',
  balance: 5000000,
  isIncludedInTotal: 'Y',
);
const _holding = AssetHolding(
  rowId: 3,
  holdingType: AssetHoldingType.crypto,
  holdingName: '도지',
  quantity: '10',
);

Future<void> _pump(
  WidgetTester tester,
  Widget Function(BuildContext) home,
) async {
  formatNow = () => _now;
  calendarNow = () => _now;
  Intl.defaultLocale = 'ko';
  addTearDown(() {
    formatNow = DateTime.now;
    calendarNow = DateTime.now;
    Intl.defaultLocale = null;
  });
  tester.view.physicalSize = const Size(320 * 2, 1700 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(() => _now),
        exportRepositoryProvider.overrideWith((ref) async => _Export()),
        assetRepositoryProvider.overrideWith((ref) async => _Assets()),
        assetsProvider.overrideWith((ref) async => [_invest]),
        categoriesProvider.overrideWith((ref) async => const []),
        dutchPayListProvider.overrideWith((ref) async => const []),
        todoTagListProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GrooTheme.light(),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: home),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 시트를 여는 화면 — 'open' 을 눌러 연다.
Widget Function(BuildContext) _opener(void Function(BuildContext) open) =>
    (_) => Scaffold(
      body: Builder(
        builder: (c) => GestureDetector(
          key: const ValueKey('open'),
          behavior: HitTestBehavior.opaque,
          onTap: () => open(c),
          child: const SizedBox(width: 100, height: 100),
        ),
      ),
    );

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('open')));
  await _settle(tester);
}

/// 날짜 · 시각을 고르는 칸 — 화면에 뜬 [PInputButton] 가운데 [value] 를 그리는 것.
PInputButton _date(WidgetTester tester, bool Function(String value) value) =>
    tester.widget<PInputButton>(
      find
          .byWidgetPredicate((w) => w is PInputButton && value(w.value ?? ''))
          .first,
    );

void _expectCalendar(PInputButton field) {
  expect(field.prefixIcon, isNull, reason: '앞에는 두지 않는다');
  expect(field.suffixIcon, LucideIcons.calendarDays);
}

void main() {
  testWidgets('내보내기 사용자 지정 — 뒤 달력 아이콘, 폭 320 에서 올해 기간 한 줄', (tester) async {
    await loadRealFonts();
    await _pump(tester, (_) => const ExportScreen());
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PRadioSelectBox<String> && w.value == 'CUSTOM',
      ),
    );
    await _settle(tester);
    final field = _date(tester, (v) => v.contains('~'));
    _expectCalendar(field);
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.descendant(
          of: find.byWidget(field),
          matching: findText(field.value!),
        ),
        matching: find.byType(RichText),
      ),
    );
    expect(text.didExceedMaxLines, isFalse);
    expect(
      text.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(text.constraints.maxWidth),
    );
  });

  testWidgets('가계부 거르기 기간 — 뒤 달력 아이콘', (tester) async {
    await _pump(
      tester,
      _opener((c) => showFilterDialog(c, const ExpenseFilter())),
    );
    await _openSheet(tester);
    _expectCalendar(_date(tester, (v) => v.contains('~')));
  });

  testWidgets('더치페이 날짜 — 뒤 달력 아이콘', (tester) async {
    await _pump(tester, _opener(showDutchPayCreateDialog));
    await _openSheet(tester);
    _expectCalendar(_date(tester, (v) => v.contains('12월 31일')));
  });

  testWidgets('할 일 마감일 — 뒤 달력 아이콘', (tester) async {
    await _pump(
      tester,
      _opener(
        (c) => showTodoEditDialog(
          c,
          edit: const Todo(rowId: 7, title: '여권', dueDate: '2026-12-30'),
        ),
      ),
    );
    await _openSheet(tester);
    _expectCalendar(_date(tester, (v) => v.contains('12월 30일')));
  });

  testWidgets('매매 거래 일시 — 날짜는 뒤 달력, 시각은 뒤 시계', (tester) async {
    await _pump(
      tester,
      _opener((c) => showTradeFormSheet(c, asset: _invest, holding: _holding)),
    );
    await _openSheet(tester);
    _expectCalendar(_date(tester, (v) => v.contains('12월 31일')));
    final time = _date(tester, (v) => v.contains('10:00'));
    expect(time.prefixIcon, isNull);
    expect(time.suffixIcon, LucideIcons.clock);
  });
}
