// groo-design #307 Typography 규칙 ① — 하이픈 뒤는 보통 줄바꿈 자리다(웹 UAX #14 — keep-all + break-word 는 "already-" /
// "recorded" 로 꺾는다). keepAll(폭을 보지 않는 기본 처리)도 하이픈 뒤에 끊는 자리(너비 0 공백)를 두어, 한 줄에는 들지만 앞 줄 남은
// 자리에는 안 드는 하이픈 낱말이 웹처럼 하이픈 뒤에서 꺾인다. 머리 판정(가장 긴 낱말)도 하이픈 조각으로 재어 웹 min-content 와 같다.
//
// 자리가 아닌 하이픈(맨 앞 · 숫자 앞 · 잇기 글자)은 #737 과 같다. ko 는 바뀌지 않는다(한글 문구에는 하이픈 자리가 없다).
//
// 웹 값은 크로미움 실측이다 — Google Chrome 159.0.8154.112 headless(배율 1), 앱에 묶인 PretendardVariable.ttf(@font-face),
// `word-break: keep-all; overflow-wrap: break-word`, 같은 칸 폭 · 글자 크기(토큰 × 배율) · 굵기. 줄은 글자마다
// Range.getClientRects 의 top 으로 갈랐고, 머리는 웹 머리와 같은 flex(`flex-wrap`, 제목 `grow basis-1/2 min-w-auto max-w-full`,
// 동작 `ml-auto`)에 같은 폭 · 사이 · 동작 폭을 넣어 동작이 제목 아래로 내려가는지 쟀다(2026-12-19).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/header_row/p_header_row.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit_text.dart';
import 'package:groo_damda_app/shared/forms/step_done.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);
final _en = lookupAppLocalizations(const Locale('en'));
final _ko = lookupAppLocalizations(const Locale('ko'));

Widget _app(Widget home, {TextScaler scaler = _ax5, Locale? locale}) =>
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale ?? const Locale('en'),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: scaler),
        child: child!,
      ),
      home: home,
    );

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  TextScaler scaler = _ax5,
}) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Align(alignment: Alignment.topLeft, child: body),
      ),
      scaler: scaler,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// 글을 실제 칸 폭으로 놓았을 때의 줄들(이음 문자 · 너비 0 공백은 걷는다).
List<String> _lines(RenderParagraph p) {
  final tp = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(withoutJoiners(text.substring(r.start, r.end)).trim());
    start = r.end;
    while (start < text.length && (text[start] == ' ' || text[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return out;
}

RenderParagraph _paragraph(WidgetTester tester, Key key) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byKey(key),
            matching: find.byType(RichText),
            matchRoot: true,
          )
          .first,
    );

/// 고치기 전 keepAll — 낱말 안 글자 사이에 모두 이음 문자(하이픈 뒤도 잇는다). ko 가 바뀌지 않았는지 대는 기준.
String _joinerOnly(String text) {
  bool breakable(String g) {
    if (g == '\r\n') return true;
    final r = g.runes.first;
    return r == 0x20 || r == 0x0A || r == 0x09 || r == 0x3000 || r == 0x200B;
  }

  bool joiner(String g) => g.runes.first == 0x2060;
  final out = StringBuffer();
  String? prev;
  for (final g in text.characters) {
    if (prev != null &&
        !breakable(prev) &&
        !breakable(g) &&
        !joiner(prev) &&
        !joiner(g)) {
      out.writeCharCode(0x2060);
    }
    out.write(g);
    prev = g;
  }
  return out.toString();
}

void main() {
  setUpAll(loadRealFonts);

  group('한 줄에는 들지만 앞 줄 남은 자리에는 안 드는 하이픈 낱말 — 웹처럼 하이픈 뒤에서 꺾는다', () {
    // (이름, 글자 배율, 글, 모양, 칸 폭, 웹 줄)
    final cases =
        <(String, TextScaler, String, TextStyle, double, List<String>)>[
          (
            '100% en 반복 삭제 확인(t4 · 300)',
            TextScaler.noScaling,
            _en.recurringDeleteConfirm('Rent'),
            PTypography.t4,
            300,
            [
              'Delete the "Rent" recurring setting? Already-',
              "recorded transactions remain. This can't be",
              'undone.',
            ],
          ),
          (
            'AX5 en 목록 제목(t5 · 400 — "already-recorded" 387.8 은 한 줄에 든다)',
            _ax5,
            'All already-recorded transactions',
            PTypography.t5,
            400,
            ['All already-', 'recorded', 'transactions'],
          ),
        ];
    for (final (name, scaler, text, style, width, web) in cases) {
      testWidgets('$name — Text(keepAll)', (tester) async {
        await _pump(
          tester,
          SizedBox(
            width: width,
            child: Text(
              keepAll(text),
              key: const ValueKey('t'),
              semanticsLabel: text,
              style: style,
            ),
          ),
          scaler: scaler,
        );
        expect(_lines(_paragraph(tester, const ValueKey('t'))), web);
      });

      testWidgets('$name — KeepAllFitText', (tester) async {
        await _pump(
          tester,
          SizedBox(
            width: width,
            child: KeepAllFitText(
              text,
              textKey: const ValueKey('t'),
              style: style,
            ),
          ),
          scaler: scaler,
        );
        expect(_lines(_paragraph(tester, const ValueKey('t'))), web);
      });
    }
  });

  group('ko 는 바뀌지 않는다', () {
    test('대표 ko 문구 — keepAll 결과가 고치기 전(이음 문자만)과 같다', () {
      for (final s in [
        _ko.recurringDeleteConfirm('월세'),
        _ko.categoryMoveTxEntry,
        _ko.dashUpcoming,
        _ko.todoDeleteConfirm('장보기'),
        '카드대금 1,234,567원 · 10월 1일~10월 31일',
      ]) {
        expect(keepAll(s), _joinerOnly(s), reason: s);
      }
    });

    test('ko 문구 전체 — 하이픈 자리가 생기는 것은 라틴 글자 사이(D-DAY · sk-ant-)뿐이다', () {
      final arb =
          jsonDecode(File('lib/l10n/app_ko.arb').readAsStringSync())
              as Map<String, dynamic>;
      final changed = <String>[
        for (final e in arb.entries)
          if (!e.key.startsWith('@') &&
              e.value is String &&
              keepAll(e.value as String) != _joinerOnly(e.value as String))
            e.key,
      ]..sort();
      expect(changed, [
        'assistantErrAssist005',
        'assistantKeyHelp',
        'assistantKeyInvalidFormat',
        'assistantKeyPlaceholder',
        'calDetailDday',
      ]);
    });
  });

  group('머리 판정 — 가장 긴 낱말을 하이픈 조각으로 잰다(웹 min-content 와 같은 판정)', () {
    // 카드 · 목록 머리(PHeaderRow) — 폭 354 · 사이 8 · 동작 120, 제목 t5 · 700 · AX5. 웹 줄 판정(크로미움).
    const web = <String, bool>{
      'Already-recorded': true,
      'Sub-category': true,
      'Two-factor': true,
      'Check-in': true,
      'Transactions': false,
      'All already-recorded transactions': false,
    };
    final style = PTypography.t5.copyWith(fontWeight: FontWeight.w700);
    for (final fit in [true, false]) {
      for (final e in web.entries) {
        testWidgets(
          '${fit ? 'KeepAllFit 제목(카드 · 아코디언)' : 'Text 제목(목록 · 예산 머리)'} "${e.key}" — ${e.value ? '한 줄' : '내려간다'}',
          (tester) async {
            final title = Text(
              keepAll(e.key),
              semanticsLabel: e.key,
              style: style,
              key: const ValueKey('title'),
            );
            await _pump(
              tester,
              SizedBox(
                width: 354,
                child: PHeaderRow(
                  title: fit ? KeepAllFit(child: title) : title,
                  action: const SizedBox(
                    key: ValueKey('action'),
                    width: 120,
                    height: 10,
                  ),
                ),
              ),
            );
            final t = tester.getRect(find.byKey(const ValueKey('title')));
            final a = tester.getRect(find.byKey(const ValueKey('action')));
            expect(a.top < t.bottom, e.value);
          },
        );
      }
    }

    // 시트 머리 — ← + 제목(t8 · 700 · AX5) + [Done], 닫기 없음, 402. 제목 줄 318(60 ~ 378) · [Done] 보이는 폭 135.5 · 끝
    // 블리드 14 · 사이 12 — 웹은 같은 값의 flex(사이 12 · 동작 121.5)로 쟀다.
    const sheetWeb = <String, bool>{
      'Edit to-do': true,
      'Add to-do': true,
      'Delete to-do': false,
      'Re-enter': true,
      'Pre-auth': true,
      'Edit': true,
      'Amount': false,
    };
    for (final e in sheetWeb.entries) {
      testWidgets(
        '시트 머리 "${e.key}" — ${e.value ? '[Done] 이 옆' : '[Done] 이 아래'}',
        (tester) async {
          tester.view.physicalSize = const Size(402, 874) * 3;
          tester.view.devicePixelRatio = 3;
          tester.view.padding = const FakeViewPadding(top: 186, bottom: 102);
          tester.view.viewPadding = const FakeViewPadding(
            top: 186,
            bottom: 102,
          );
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            _app(
              Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: TextButton(
                      onPressed: () => PBottomSheet.show<void>(
                        context,
                        form: true,
                        builder: (c) {
                          final l = AppLocalizations.of(c);
                          return PBottomSheetContent(
                            title: e.key,
                            closeLabel: l.actionClose,
                            showCloseButton: false,
                            onBack: () {},
                            backLabel: l.actionBack,
                            headerAction: StepDoneButton(
                              label: l.actionDone,
                              onPressed: () {},
                            ),
                            flushBody: true,
                            scrollFog: true,
                            body: const SizedBox(height: 80),
                          );
                        },
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final title = tester.getRect(
            find.byKey(const ValueKey('p-bottom-sheet-title')),
          );
          final done = tester.getRect(
            find.descendant(
              of: find.byKey(const ValueKey('p-bottom-sheet-header-action')),
              matching: find.byType(PButton),
            ),
          );
          // 웹을 잰 값과 같은 자리(제목 줄 60 · [Done] 135.5 — 리눅스 CI 는 글자 폭이 0.02 남짓 다르다)
          expect(title.left, closeTo(60, 0.01));
          expect(done.width, closeTo(135.5, 0.1));
          expect(done.top < title.bottom, e.value);
        },
      );
    }
  });
}
