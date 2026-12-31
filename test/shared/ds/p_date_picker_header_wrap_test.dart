// 달력 머리 제목은 자르지 않고 낱말 사이에서 줄을 바꾼다(date-picker.md "글자 크기 설정" · DESIGN.md "읽어야 하는 글은 자르지 않는다").
//
// 320 시트 · 글자 200% — "2026년" / "12월 ⌄" · en "December" / "2026 ⌄". 셰브론은 마지막 낱말에 붙어 다니고, 머리는 줄 수만큼
// 늘어나며(groo-design #334), 이전 · 다음은 40 그대로 첫 줄 띠(위 48) 가운데에 남는다. 누르는 자리는 늘어난 제목 전체다. 100% 는 한 줄 48.
//
// en 머리 제목 · 달 알림은 달 이름을 다 쓴다 — "December 2026"(`MMMM yyyy`, 웹과 같다). 연 · 월 휠 항목만 짧은 이름("Dec")이다.
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

final _today = DateTime(2026, 12, 22);

/// 시트 속 달력 — 시트 폭 − 좌우 24(inset 기본). 실제 글꼴로 잰다.
Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required double scale,
  Locale locale = const Locale('ko'),
  bool continuous = false,
}) async {
  tester.view.physicalSize = Size(width * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (ctx) => continuous
              ? SizedBox(
                  height: 600,
                  child: PDatePicker.range(
                    labels: PDatePickerLabels.of(ctx),
                    today: _today,
                    visibleRange: PDateVisibleRange.continuous,
                  ),
                )
              : PDatePicker.single(
                  labels: PDatePickerLabels.of(ctx),
                  value: _today,
                  today: _today,
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

RenderParagraph _para(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byKey(const ValueKey('date-title-text')),
            matching: find.byType(RichText),
          )
          .first,
    );

/// 제목 글의 [word] 가 그려진 자리(전역).
Rect _wordRect(WidgetTester tester, String word) {
  // 마지막 낱말은 셰브론과 한 자리(WidgetSpan)에 묶인 글이다
  final last = find.byKey(const ValueKey('date-title-last'));
  if (tester.widget<Text>(last).data!.replaceAll('\u2060', '') == word) {
    return tester.getRect(last);
  }
  final para = _para(tester);
  final plain = para.text.toPlainText(includePlaceholders: false);
  // 보이는 글에는 낱말 안 이음 문자(U+2060)가 끼어 있다 — 글자마다 그 사이를 건너뛰며 찾는다
  final chars = word.split('');
  final pattern = RegExp(chars.map(RegExp.escape).join('\u2060?'));
  final m = pattern.firstMatch(plain)!;
  final boxes = para.getBoxesForSelection(
    TextSelection(baseOffset: m.start, extentOffset: m.end),
    // 줄 상자(줄 높이 22 × 배율) — 마지막 낱말 자리(Text 상자)와 같은 자로 잰다
    boxHeightStyle: BoxHeightStyle.strut,
  );
  final local = boxes
      .map((b) => b.toRect())
      .reduce((a, b) => a.expandToInclude(b));
  return local.shift(para.localToGlobal(Offset.zero));
}

double _lineHeight(double scale) => 22 * scale;

void main() {
  setUpAll(loadRealFonts);

  // en 은 "December 2026" — 320 · 200% 에서 ko 와 같이 낱말 사이로 꺾인다
  for (final (locale, scale, first, last) in [
    (const Locale('ko'), 2.0, '2026년', '12월'),
    (const Locale('en'), 2.0, 'December', '2026'),
  ]) {
    final pct = '${(scale * 100).round()}%';
    group('320 시트 · 글자 $pct · ${locale.languageCode}', () {
      testWidgets('제목은 말줄임 없이 "$first" / "$last ⌄" 두 줄이다 — 낱말 가운데서 끊지 않는다', (
        tester,
      ) async {
        await _pump(tester, width: 320, scale: scale, locale: locale);
        final para = _para(tester);
        expect(para.didExceedMaxLines, isFalse);
        expect(para.maxLines, isNull);
        expect(para.overflow, isNot(TextOverflow.ellipsis));

        final a = _wordRect(tester, first);
        final b = _wordRect(tester, last);
        // 낱말마다 한 줄 안에 있다(가운데서 끊기면 낱말 상자가 두 줄 높이가 된다)
        expect(a.height, lessThanOrEqualTo(_lineHeight(scale) + 0.5));
        expect(b.height, lessThanOrEqualTo(_lineHeight(scale) + 0.5));
        expect(
          b.top - a.top,
          closeTo(_lineHeight(scale), 1),
          reason: '"$last" 는 다음 줄',
        );
        // 셰브론은 마지막 낱말과 같은 줄, 그 뒤 4
        final icon = tester.getRect(
          find.byKey(const ValueKey('date-title-icon')),
        );
        expect(icon.center.dy, closeTo(b.center.dy, 1.5));
        expect(icon.left - b.right, closeTo(4, 0.6));
        expect(icon.width, closeTo(20, 0.1), reason: '셰브론은 px 그대로');
      });

      testWidgets('머리는 줄 수만큼 늘어나고, 이전 · 다음은 40 그대로 첫 줄 띠 가운데, 누르는 자리는 제목 전체', (
        tester,
      ) async {
        await _pump(tester, width: 320, scale: scale, locale: locale);
        final header = tester.getRect(
          find.byKey(const ValueKey('date-header')),
        );
        // 머리 = max(48, 줄 수 × 줄 높이) — 두 줄이면 2 × 22 × 배율(웹 레시피 min-h-48 · items-center 와 같다)
        final band = math.max(48.0, _lineHeight(scale));
        expect(
          header.height,
          closeTo(math.max(48.0, 2 * _lineHeight(scale)), 0.5),
        );

        final buttons = find.byType(PButton);
        expect(buttons, findsNWidgets(2));
        for (final i in [0, 1]) {
          final r = tester.getRect(buttons.at(i));
          expect(r.size, const Size(40, 40));
          expect(r.center.dy - header.top, closeTo(band / 2, 0.5));
        }
        expect(tester.getRect(buttons.at(1)).right, header.right);

        // 첫 줄은 머리 맨 위에서 시작한다 — 이전 · 다음은 그 첫 줄 띠(위 48)에 남는다
        expect(_wordRect(tester, first).top, closeTo(header.top, 0.5));

        // 누르는 자리 — 머리 높이 전체(두 줄), 둘째 줄을 눌러도 연 · 월 휠이 열린다
        final title = tester.getRect(find.byKey(const ValueKey('date-title')));
        expect(title.top, header.top);
        expect(title.height, closeTo(header.height, 0.5));
        await tester.tapAt(_wordRect(tester, last).center);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('date-wheel')), findsOneWidget);
      });
    });
  }

  for (final (locale, width) in [
    (const Locale('ko'), 390.0),
    (const Locale('en'), 390.0),
    (const Locale('ko'), 320.0),
    (const Locale('en'), 320.0),
  ]) {
    testWidgets(
      '${width.toInt()} · 100% · ${locale.languageCode} — 한 줄 48, 이전 · 다음 위 4(지금과 같다)',
      (tester) async {
        await _pump(tester, width: width, scale: 1, locale: locale);
        final header = tester.getRect(
          find.byKey(const ValueKey('date-header')),
        );
        expect(header.height, 48);
        expect(
          tester
              .getSize(
                find
                    .descendant(
                      of: find.byKey(const ValueKey('date-title')),
                      matching: find.byType(RichText),
                    )
                    .first,
              )
              .height,
          closeTo(22, 0.5),
          reason: '한 줄',
        );
        expect(tester.getRect(find.byType(PButton).first).top - header.top, 4);
        expect(
          tester.getRect(find.byKey(const ValueKey('date-title'))).height,
          48,
        );
      },
    );
  }

  group('en 달 이름 — 머리 제목 · 달 알림은 "December 2026"(MMMM yyyy)', () {
    testWidgets(
      '머리 제목은 "December 2026" 으로 보이고 읽히며, 달을 넘기면 "January 2027" 을 알린다',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, width: 390, scale: 1, locale: const Locale('en'));
        final plain = _para(
          tester,
        ).text.toPlainText(includePlaceholders: false).replaceAll('\u2060', '');
        final last = tester
            .widget<Text>(find.byKey(const ValueKey('date-title-last')))
            .data!
            .replaceAll('\u2060', '');
        expect('${plain.trimRight()} $last', 'December 2026');
        expect(
          tester.getSemantics(find.byKey(const ValueKey('date-title'))),
          isSemantics(
            label: 'December 2026',
            isButton: true,
            isLiveRegion: true,
            hasExpandedState: true,
            isExpanded: false,
            hasTapAction: true,
          ),
        );

        await tester.tap(find.byType(PButton).at(1));
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(find.byKey(const ValueKey('date-title'))),
          isSemantics(
            label: 'January 2027',
            isButton: true,
            isLiveRegion: true,
            hasExpandedState: true,
            isExpanded: false,
            hasTapAction: true,
          ),
        );
        semantics.dispose();
      },
    );

    testWidgets('연 · 월 휠 항목은 짧은 이름 그대로("Dec") — 휠 이름만 "December 2026"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, width: 390, scale: 1, locale: const Locale('en'));
      await tester.tap(find.byKey(const ValueKey('date-title')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('date-wheel')), findsOneWidget);
      expect(find.text('Dec'), findsWidgets);
      expect(find.text('December'), findsNothing);
      expect(find.bySemanticsLabel('December 2026'), findsWidgets);
      semantics.dispose();
    });

    testWidgets('이어지는 달 — 보이는 달 알림(liveRegion) · 달 이름이 "December 2026"', (
      tester,
    ) async {
      await _pump(
        tester,
        width: 390,
        scale: 1,
        locale: const Locale('en'),
        continuous: true,
      );
      final live = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((w) => w.properties.liveRegion ?? false)
          .map((w) => w.properties.label)
          .toList();
      expect(live, ['December 2026']);
      expect(findText('December 2026'), findsOneWidget);
      expect(findText('Dec 2026'), findsNothing);
    });
  });
}
