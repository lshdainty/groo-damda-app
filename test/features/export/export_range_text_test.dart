// 내보내기 기간 — 상자의 날짜 구간은 "~" 뒤에서 먼저 꺾이고 읽는 이름은 원래 글이다. 사용자 지정의 기간 칸은 버튼으로 읽히고
// 고른 기간 전체가 값에 든다. 영어 구간은 상자 · 칸이 같은 글이다("Dec 1–31").
import 'dart:ui' show CheckedState;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/date_picker/date_picker_dates.dart';
import 'package:groo_damda_app/shared/ds/input_button/p_input_button.dart';
import 'package:groo_damda_app/shared/ds/select_box/p_select_box.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:intl/intl.dart' show Intl;

import '../../support/offline_shot.dart';
import '../../support/real_fonts.dart';

final _now = DateTime(2026, 12, 31);

class _Repo extends ExportRepository {
  _Repo() : super(Dio());

  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async =>
      const [ExportTypeCount(type: 'expense', count: 12)];

  @override
  Future<List<ExportPreviewTable>> preview(Map<String, dynamic> body) async =>
      const [];
}

Future<void> _open(
  WidgetTester tester,
  String locale, {
  double scale = 1,
  double width = 360,
}) async {
  formatNow = () => _now;
  addTearDown(() => formatNow = DateTime.now);
  Intl.defaultLocale = locale;
  addTearDown(() => Intl.defaultLocale = null);
  tester.view.physicalSize = Size(width * 2, 1500 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(() => _now),
        exportRepositoryProvider.overrideWith((ref) async => _Repo()),
      ],
      child: RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GrooTheme.light(),
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const ExportScreen(),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

Finder _box(String value) => find.byWidgetPredicate(
  (w) => w is PRadioSelectBox<String> && w.value == value,
);

Finder _description(String value) => find.descendant(
  of: _box(value),
  matching: find.byKey(const ValueKey('select-box-description')),
);

/// 그려진 줄들 — 이음 문자를 걷고 U+00A0 은 띄어쓰기로 본다.
List<String> _lines(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)),
  );
  final s = p.text.toPlainText(includeSemanticsLabels: false);
  final lines = <double, StringBuffer>{};
  for (var i = 0; i < s.length; i++) {
    final b = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (b.isEmpty) continue;
    lines
        .putIfAbsent(b.first.top.roundToDouble(), StringBuffer.new)
        .write(s[i]);
  }
  return [
    for (final l in lines.values)
      withoutJoiners(l.toString()).replaceAll('\u00a0', ' ').trim(),
  ];
}

void main() {
  // 줄이 꺾이는 자리를 재므로 늘 실제 글꼴로 그린다
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });

  for (final (locale, range, custom) in [
    ('ko', '12월 1일~12월 31일', '직접 선택'),
    ('en', 'Dec 1–31', 'Choose dates'),
  ]) {
    testWidgets('사용자 지정 칸 — $locale 버튼으로 읽히고 값에 고른 기간 전체', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, locale);
      final l = AppLocalizations.of(tester.element(find.byType(ExportScreen)));

      // 고르기 전 — 펼치지 않은 칸은 읽히지 않는다
      bool isField(SemanticsNode n) =>
          n.label == l.exportPeriodTitle && n.value == range;
      expect(find.semantics.byPredicate(isField), findsNothing);

      await tester.tap(_box('CUSTOM'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await offlineShot(tester, 'custom_${locale}_100');
      expect(
        tester.widget<PRadioSelectBox<String>>(_box('CUSTOM')).description,
        custom,
      );

      final field = find.semantics.byPredicate(isField);
      expect(field, findsOneWidget);
      final data = field.evaluate().single.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      // 상자는 그대로 하나의 라디오 — 이름은 제목 + 설명, 펼친 칸의 글은 섞이지 않는다
      final radio = find.semantics.byPredicate(
        (n) => n.label == '${l.exportPeriodCustom}, $custom',
      );
      expect(radio, findsOneWidget);
      expect(
        radio.evaluate().single.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      handle.dispose();
    });
  }

  testWidgets('영어 — 기간 상자와 사용자 지정 칸이 같은 글', (tester) async {
    await _open(tester, 'en');
    await tester.tap(_box('CUSTOM'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.widget<PRadioSelectBox<String>>(_box('THIS_MONTH')).description,
      tester.widget<PInputButton>(find.byType(PInputButton).first).value,
    );
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('기간 상자 — 폭 $width · 최대 글자에서 "~" 뒤에서 꺾이고 읽는 이름은 원래 글', (
      tester,
    ) async {
      await _open(tester, 'ko', scale: 3.1, width: width);
      await offlineShot(tester, 'range_ko_${width.toInt()}');
      final lines = _lines(tester, _description('THIS_MONTH'));
      expect(lines.length, greaterThan(1));
      expect(
        lines.where((t) => t.contains('~') && !t.endsWith('~')),
        isEmpty,
        reason: '$lines',
      );
      expect(
        tester.widget<Text>(_description('THIS_MONTH')).semanticsLabel,
        '12월 1일~12월 31일',
      );
    });
  }

  group('formatRangeValue 영어 — 웹 i18n.test.ts 와 같은 값', () {
    setUp(() => Intl.defaultLocale = 'en');
    tearDown(() => Intl.defaultLocale = null);
    final oct = DateTime(2026, 10, 15);
    // 오늘은 부르는 쪽이 넘긴 날이다 — 전역 시각(formatNow)을 보지 않는다
    for (final (a, b, today, want) in [
      (DateTime(2026, 10, 1), DateTime(2026, 10, 31), oct, 'Oct 1–31'),
      (DateTime(2026, 10, 29), DateTime(2026, 11, 4), oct, 'Oct 29–Nov 4'),
      (
        DateTime(2026, 12, 28),
        DateTime(2027, 1, 3),
        oct,
        'Dec 28, 2026–Jan 3, 2027',
      ),
      (
        DateTime(2020, 3, 1),
        DateTime(2020, 3, 9),
        DateTime(2020, 5),
        'Mar 1–9',
      ),
    ]) {
      test(want, () {
        expect(formatRangeValue(PDateRange(start: a, end: b), today), want);
      });
    }
  });
}
