// 이어지는 달의 달 이름 줄 — 한 줄에 들지 않으면 낱말 사이에서 줄을 바꾸고("December" / "2026"), 줄은 최소 48 에서 글을 따라
// 늘어난다. 높이를 다시 셈해 보던 달을 지킨다(date-picker.md "머리 · 요일 · 날짜 칸" · 연 · 월 제목).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';

import '../../support/real_fonts.dart';

final _today = DateTime(2026, 12, 15);

Widget _app({
  required double scale,
  required double width,
  required String lang,
}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: Locale(lang),
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: c!,
  ),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        height: 640,
        child: Builder(
          builder: (context) => PDatePicker.single(
            labels: PDatePickerLabels.of(context),
            today: _today,
            visibleRange: PDateVisibleRange.continuous,
          ),
        ),
      ),
    ),
  ),
);

Finder _month(DateTime d) =>
    find.byKey(ValueKey('date-month-${monthNumber(d)}'));
Finder _labelOf(DateTime d) => find.descendant(
  of: _month(d),
  matching: find.byKey(const ValueKey('date-month-label')),
);

/// 달 이름이 놓인 줄들 — 이음 문자를 걷은 글.
List<String> _lines(WidgetTester tester, DateTime d) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: _labelOf(d), matching: find.byType(RichText)),
  );
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final lines = <double, StringBuffer>{};
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) == 0x2060) continue;
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    (lines[boxes.first.top.roundToDouble()] ??= StringBuffer()).write(text[i]);
  }
  return [for (final l in lines.values) l.toString().trim()];
}

void _expectAtTop(WidgetTester tester, DateTime d, String reason) => expect(
  tester.getTopLeft(_month(d)).dy,
  moreOrLessEquals(
    tester.getTopLeft(find.byKey(const ValueKey('date-scroll'))).dy,
    epsilon: 0.5,
  ),
  reason: reason,
);

void main() {
  setUpAll(loadRealFonts);

  void viewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 2.0, 3.1]) {
      for (final lang in ['ko', 'en']) {
        testWidgets('폭 $width · 글자 ${(scale * 100).round()}% · $lang — 달 이름이 '
            '낱말 사이에서만 꺾이고 줄 안에 다 보인다', (tester) async {
          viewport(tester);
          await tester.pumpWidget(_app(scale: scale, width: width, lang: lang));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final whole = lang == 'en' ? 'December 2026' : '2026년 12월';
          final lines = _lines(tester, _today);
          expect(lines.join(' '), whole);
          if (scale == 3.1 && lang == 'en') {
            expect(lines, ['December', '2026']);
          }
          if (scale == 1) expect(lines, [whole]);

          final label = tester.getRect(_labelOf(_today));
          final text = tester.getRect(
            find.descendant(
              of: _labelOf(_today),
              matching: find.byType(RichText),
            ),
          );
          expect(
            text.height,
            moreOrLessEquals(22 * scale * lines.length, epsilon: 0.5),
          );
          expect(text.top, greaterThanOrEqualTo(label.top - 0.01));
          expect(text.bottom, lessThanOrEqualTo(label.bottom + 0.01));
          expect(text.right, lessThanOrEqualTo(label.right + 0.01));
          expect(
            label.height,
            greaterThanOrEqualTo(
              // 글자 엔진이 줄 높이를 정수로 맞춘다(68.2 → 68)
              math.max(48, 22 * scale * lines.length) - 0.5,
            ),
          );
          // 달 높이 = 이름 줄 + 5주 × 48 + 16 — 위치 셈과 그린 높이가 같다
          expect(
            tester.getSize(_month(_today)).height,
            moreOrLessEquals(label.height + 5 * 48 + 16, epsilon: 0.01),
          );
          _expectAtTop(tester, _today, '연 달이 맨 위');
        });
      }
    }
  }

  testWidgets('글자 크기 · 폭이 바뀌어 이름 줄이 두 줄이 되어도 보던 달(옮겨 간 달)이 맨 위에 남는다', (
    tester,
  ) async {
    viewport(tester);
    await tester.pumpWidget(_app(scale: 1, width: 360, lang: 'en'));
    await tester.pumpAndSettle();
    // 석 달 아래로 옮겨 본다 — 처음 연 달이 아닌 달을 지키는지
    final seen = DateTime(2027, 3);
    final scroll = tester
        .widget<ListView>(find.byKey(const ValueKey('date-scroll')))
        .controller!;
    var down = 0.0;
    for (final d in [_today, DateTime(2027), DateTime(2027, 2)]) {
      down += 48 + weeksInMonth(d.year, d.month) * 48 + 16;
    }
    scroll.jumpTo(scroll.offset + down);
    await tester.pumpAndSettle();
    _expectAtTop(tester, seen, '준비');

    await tester.pumpWidget(_app(scale: 3.1, width: 320, lang: 'en'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_labelOf(seen)).height, greaterThan(22 * 3.1 * 1.5));
    _expectAtTop(tester, seen, '글자 100 → 310%');

    // 폭만 넓어진다(회전) — 한 줄로 돌아온다
    await tester.pumpWidget(_app(scale: 3.1, width: 700, lang: 'en'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(_labelOf(seen)).height,
      moreOrLessEquals(22 * 3.1, epsilon: 0.5),
    );
    _expectAtTop(tester, seen, '폭 320 → 700');

    await tester.pumpWidget(_app(scale: 1, width: 360, lang: 'en'));
    await tester.pumpAndSettle();
    expect(tester.getSize(_labelOf(seen)).height, 48);
    _expectAtTop(tester, seen, '글자 310 → 100%');
  });

  testWidgets('두 줄 이름에서도 키로 옮긴 날이 안개 위에 보인다', (tester) async {
    viewport(tester);
    await tester.pumpWidget(_app(scale: 3.1, width: 320, lang: 'en'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final d = _today.add(const Duration(days: 42));
    final day = tester.getRect(find.byKey(ValueKey('date-${dayKey(d)}')));
    final list = tester.getRect(find.byKey(const ValueKey('date-scroll')));
    expect(day.top, greaterThanOrEqualTo(list.top - 0.5));
    expect(day.bottom, lessThanOrEqualTo(list.bottom - 96 + 0.5));
  });
}
