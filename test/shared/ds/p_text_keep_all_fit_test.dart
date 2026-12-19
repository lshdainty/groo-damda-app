// groo-design #307 Typography — PText 가 칸 폭을 보고 줄바꿈 자리를 고른다(KeepAllFit, 설계안 B). 한 줄보다 긴 낱말은 새 줄 맨
// 앞에서 시작하고(하이픈이 있으면 하이픈 뒤에서 먼저 꺾는다 — 웹 UAX #14), 그래도 넘치면 칸 끝에서 끊는다. 화면 44파일 · 88곳은
// 고치지 않고 PText 하나로 옮긴다.
//
// 지키는 것
// 1. 읽는 이름은 원래 글 그대로 — 맞춘 글(줄바꿈 · U+2060 · U+200B)이 semantics label 에 섞이지 않는다(#712).
// 2. 한 줄 자리(maxLines 1 · softWrap false — 직접 주었거나 DefaultTextStyle 에서 물려받았거나)는 맞추지 않는다. 긴 낱말을
//    새 줄로 보내면 "Move transa…" 가 "Move…" 가 된다. 화면 세 곳(stocks_parts · todo_row · forest_report)을 고정한다.
// 3. 선택 · 복사 — SelectionArea 안의 PText 는 디버그 assert 로 막는다(맞춘 글이 복사되지 않게). lib 에 선택 가능한 글이 없다.
// 4. PText.amount 는 금액 상자 규칙(한 줄보다 긴 금액은 새 줄 맨 앞, 쉼표 뒤 줄바꿈).
// 5. 고유 높이 = 실제 높이(Table IntrinsicColumnWidth · PHeaderRow · 목록 줄 설명).
// 6. 글자 100% · ko 는 전과 같다(그리는 글 = keepAll · keepAllAmount 결과).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/header_row/p_header_row.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/widgets/p_day_group.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);
const _k = ValueKey('ptext');

final _en = lookupAppLocalizations(const Locale('en'));
final _ko = lookupAppLocalizations(const Locale('ko'));

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  TextScaler scaler = _ax5,
  Locale locale = const Locale('en'),
}) async {
  // iPhone 16 Pro 402 × 874
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: scaler),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: body,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _rich([Key key = _k]) => find.descendant(
  of: find.byKey(key),
  matching: find.byType(RichText),
  matchRoot: true,
);

RenderParagraph _paragraph(WidgetTester tester, [Key key = _k]) =>
    tester.renderObject<RenderParagraph>(_rich(key).first);

String _plain(RenderParagraph p) =>
    p.text.toPlainText(includeSemanticsLabels: false);

/// PText 가 KeepAllFit 으로 감쌌는지(칸 폭에 맞추는지).
bool _fits(WidgetTester tester, [Key key = _k]) => find
    .ancestor(of: _rich(key).first, matching: find.byType(KeepAllFit))
    .evaluate()
    .isNotEmpty;

/// 글을 실제 칸 폭으로 놓았을 때의 줄들(이음 문자 · 너비 0 공백은 걷는다).
List<String> _lines(RenderParagraph p) {
  final tp = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  final text = _plain(p);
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

const _longTitle = 'All already-recorded transactions';
const _longPlain = 'Your internationalization settings';

void main() {
  setUpAll(loadRealFonts);

  group('AX5 en — 웹(크로미움)과 같은 줄(고치기 전: 앞 줄 남은 자리부터 채웠다)', () {
    // 웹 줄 — Google Chrome 159.0.8154.112 headless, 배율 1, Pretendard Variable(앱에 묶인 같은 파일), 글자 크기 × 53/17,
    // word-break: keep-all; overflow-wrap: break-word, 글자마다 Range.getClientRects 의 top 으로 줄을 갈랐다.
    // 하이픈 뒤는 keepAll 이 이미 끊는 자리로 둔다(#739) — 맞춘 뒤에도 웹과 같은지 지킨다
    testWidgets('하이픈 낱말 — 하이픈 뒤에서 먼저 꺾는다(t5 · 354)', (tester) async {
      await _pump(
        tester,
        const PText(_longTitle, key: _k, style: PTypography.t5),
      );
      final p = _paragraph(tester);
      expect(p.constraints.maxWidth, 354);
      expect(_lines(p), ['All already-', 'recorded', 'transactions']);
    });

    testWidgets('붙임표 없는 긴 낱말 — 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다(t5 · 286)', (
      tester,
    ) async {
      await _pump(
        tester,
        const SizedBox(
          width: 286,
          child: PText(_longPlain, key: _k, style: PTypography.t5),
        ),
      );
      expect(_lines(_paragraph(tester)), [
        'Your',
        'international',
        'ization',
        'settings',
      ]);
    });
  });

  group('글자 100% en · AX5 ko 는 전과 같다(그리는 글 = keepAll 결과)', () {
    for (final (name, scaler, l) in [
      ('100% en', TextScaler.noScaling, _en),
      ('AX5 ko', _ax5, _ko),
    ]) {
      testWidgets(name, (tester) async {
        final texts = [
          l.recurringDeleteConfirm('Rent'),
          l.categoryMoveTxEntry,
          l.dashUpcoming,
          if (l == _en) _longTitle,
        ];
        await _pump(
          tester,
          Column(
            children: [
              for (var i = 0; i < texts.length; i++)
                PText(texts[i], key: ValueKey('t$i'), style: PTypography.t5),
            ],
          ),
          scaler: scaler,
          locale: Locale(l.localeName),
        );
        for (var i = 0; i < texts.length; i++) {
          final p = _paragraph(tester, ValueKey('t$i'));
          expect(_plain(p), keepAll(texts[i]), reason: texts[i]);
        }
      });
    }

    testWidgets('100% PText.amount — keepAllAmount 그대로(쉼표 뒤 자리)', (
      tester,
    ) async {
      const text = 'Limit 1,234,567원';
      await _pump(
        tester,
        const PText.amount(text, key: _k, style: PTypography.t5),
        scaler: TextScaler.noScaling,
      );
      expect(_plain(_paragraph(tester)), keepAllAmount(text));
    });
  });

  // 하이픈 낱말은 keepAll 이 이미 하이픈 뒤에서 꺾어(맞춘 글 = keepAll) 맞추기 전후가 같다 — 맞춘 글이 실제로 그려지는 붙임표 없는
  // 긴 낱말 · 금액으로 본다.
  group('읽는 이름은 원래 글 그대로 — 맞추기 전후 같다(#712)', () {
    for (final (name, widget, label) in [
      (
        '붙임표 없는 긴 낱말',
        const PText(_longPlain, key: _k, style: PTypography.t5),
        _longPlain,
      ),
      (
        '금액',
        const PText.amount(
          'Limit 1,234,567,890,123,456',
          key: _k,
          style: PTypography.t5,
        ),
        'Limit 1,234,567,890,123,456',
      ),
      (
        // groo-design #319 — 긴 숫자 구간은 구간 기호 뒤에서 먼저 꺾는다(맞춘 글에 줄바꿈이 든다)
        '숫자 구간',
        const PText('Rows 6,172,701–6,172,800', key: _k, style: PTypography.t5),
        'Rows 6,172,701–6,172,800',
      ),
      (
        '읽는 이름을 따로 준 글',
        const PText(
          _longPlain,
          key: _k,
          style: PTypography.t5,
          semanticsLabel: 'Region settings',
        ),
        'Region settings',
      ),
    ]) {
      testWidgets(name, (tester) async {
        final handle = tester.ensureSemantics();
        Future<String> read(TextScaler scaler) async {
          await tester.pumpWidget(const SizedBox.shrink());
          await _pump(
            tester,
            SizedBox(width: 286, child: widget),
            scaler: scaler,
          );
          return tester
              .getSemantics(
                find
                    .descendant(
                      of: find.byKey(_k),
                      matching: find.byType(Semantics),
                    )
                    .first,
              )
              .label;
        }

        final fitted = await read(_ax5);
        // 맞춘 글이 실제로 그려졌다(전제)
        expect(_plain(_paragraph(tester)), isNot(keepAll(widget.data)));
        expect(_plain(_paragraph(tester)), isNot(keepAllAmount(widget.data)));
        final plain = await read(TextScaler.noScaling);
        expect(fitted, plain);
        expect(fitted, label);
        expect(fitted.contains(RegExp('[\u2060\u200B\n]')), isFalse);
        handle.dispose();
      });
    }
  });

  group('한 줄 자리(maxLines 1 · softWrap false)는 맞추지 않는다', () {
    testWidgets('"Move transa…" 가 "Move…" 가 되지 않는다', (tester) async {
      const text = 'Move transactions';
      await _pump(
        tester,
        const SizedBox(
          width: 250,
          child: PText(
            text,
            key: _k,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PTypography.t5,
          ),
        ),
      );
      final p = _paragraph(tester);
      // 맞췄다면 "transactions" 앞에 줄바꿈이 들어 첫 줄이 "Move" 만 남는다
      expect(
        keepAllFit(
          text,
          style: PTypography.t5,
          scaler: _ax5,
          maxWidth: 250,
        ).contains('\n'),
        isTrue,
        reason: '전제: 이 칸에서 맞추면 줄바꿈이 든다',
      );
      expect(_fits(tester), isFalse);
      expect(_plain(p), keepAll(text));
      expect(p.didExceedMaxLines, isTrue);
    });

    testWidgets('stocks_parts — 종목 검색 입구(maxLines 1 · 말줄임)', (tester) async {
      await _pump(
        tester,
        Row(
          children: [
            const Icon(Icons.search, size: 24),
            const SizedBox(width: PSpacing.x2),
            Expanded(
              child: PText(
                _en.stocksSearchPlaceholder,
                key: _k,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PTypography.t6,
              ),
            ),
          ],
        ),
      );
      expect(_fits(tester), isFalse);
      expect(_plain(_paragraph(tester)), keepAll(_en.stocksSearchPlaceholder));
    });

    testWidgets('todo_row — 날짜 머리 끝 "3/10 done"(maxLines 1 · softWrap false)', (
      tester,
    ) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => SizedBox(
            width: 120,
            child: PText(
              _en.tdmDoneRatio(3, 10),
              key: _k,
              maxLines: 1,
              softWrap: false,
              style: PDayHeaderRow.textStyle(context.colors),
            ),
          ),
        ),
      );
      expect(_fits(tester), isFalse);
      expect(_plain(_paragraph(tester)), keepAll(_en.tdmDoneRatio(3, 10)));
    });

    testWidgets('forest_report — 도장 "streak!"(softWrap false · 넘침 상자)', (
      tester,
    ) async {
      await _pump(
        tester,
        SizedBox(
          width: 48,
          height: 48,
          child: OverflowBox(
            maxWidth: double.infinity,
            child: PText(
              _en.frpStampLabel,
              key: _k,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: PTypography.t1.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
      expect(_fits(tester), isFalse);
      expect(_plain(_paragraph(tester)), keepAll(_en.frpStampLabel));
    });

    testWidgets('DefaultTextStyle 에서 물려받은 한 줄 자리도 거른다', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            DefaultTextStyle.merge(
              maxLines: 1,
              child: const PText(_longTitle, key: ValueKey('a')),
            ),
            DefaultTextStyle.merge(
              softWrap: false,
              child: const PText(_longTitle, key: ValueKey('b')),
            ),
            const PText(_longTitle, key: ValueKey('c'), maxLines: 2),
          ],
        ),
      );
      expect(_fits(tester, const ValueKey('a')), isFalse);
      expect(_fits(tester, const ValueKey('b')), isFalse);
      // 여러 줄(2줄까지)은 맞춘다
      expect(_fits(tester, const ValueKey('c')), isTrue);
    });
  });

  group('선택 · 복사 — 맞춘 글이 복사되지 않게 SelectionArea 안 PText 를 막는다', () {
    testWidgets('SelectionArea 안에 두면 디버그 assert', (tester) async {
      await _pump(
        tester,
        const SelectionArea(child: PText(_longTitle, key: _k)),
      );
      final error = tester.takeException();
      expect(error, isA<AssertionError>());
      expect('$error', contains('SelectionArea'));
    });

    testWidgets('선택을 끈 자리(SelectionContainer.disabled)는 괜찮다', (tester) async {
      await _pump(
        tester,
        const SelectionArea(
          child: SelectionContainer.disabled(child: PText(_longTitle, key: _k)),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    test(
      'lib 에 선택 가능한 글(SelectionArea · SelectableRegion · SelectableText)이 없다',
      () {
        final hits = <String>[];
        for (final f in Directory('lib').listSync(recursive: true)) {
          if (f is! File || !f.path.endsWith('.dart')) continue;
          final lines = f.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i].trimLeft();
            if (line.startsWith('//')) continue;
            if (RegExp(
              r'\b(SelectionArea|SelectableRegion|SelectableText)(\.\w+)?\(',
            ).hasMatch(line)) {
              hits.add('${f.path}:${i + 1}');
            }
          }
        }
        expect(
          hits,
          isEmpty,
          reason:
              '선택 가능한 글을 들이면 PText(맞춘 글)가 복사된다 — 그 안의 글은 원래 글로 그리고 이 시험의 목록에 이유를 적는다',
        );
      },
    );
  });

  group('PText.amount — 금액 상자 규칙(한 줄보다 긴 금액은 새 줄 맨 앞, 쉼표 뒤 줄바꿈)', () {
    testWidgets('AX5 en 긴 금액', (tester) async {
      const text = 'Limit 1,234,567,890,123,456';
      await _pump(
        tester,
        const SizedBox(
          width: 286,
          child: PText.amount(text, key: _k, style: PTypography.t5),
        ),
      );
      final p = _paragraph(tester);
      expect(
        _plain(p),
        keepAllFit(text, style: PTypography.t5, scaler: _ax5, maxWidth: 286),
      );
      final lines = _lines(p);
      expect(lines.first, 'Limit', reason: '금액은 새 줄 맨 앞에서: $lines');
      for (final l in lines.skip(1).take(lines.length - 2)) {
        expect(l.endsWith(','), isTrue, reason: '쉼표 뒤에서 줄이 바뀐다: $lines');
      }
    });
  });

  group('고유 높이 = 실제 높이', () {
    void expectIntrinsicMatches(WidgetTester tester, Key key) {
      final box = tester.renderObject<RenderBox>(
        find.ancestor(of: _rich(key).first, matching: find.byType(KeepAllFit)),
      );
      final w = box.size.width;
      expect(box.getMinIntrinsicHeight(w), box.size.height, reason: '$key');
      expect(box.getMaxIntrinsicHeight(w), box.size.height, reason: '$key');
      expect(
        box.getDryLayout(BoxConstraints(maxWidth: w)).height,
        box.size.height,
        reason: '$key',
      );
    }

    testWidgets('Table(IntrinsicColumnWidth)', (tester) async {
      await _pump(
        tester,
        Table(
          columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
          children: [
            const TableRow(
              children: [
                PText('Note', key: ValueKey('k'), style: PTypography.t5),
                PText(_longPlain, key: ValueKey('v'), style: PTypography.t5),
              ],
            ),
          ],
        ),
      );
      expect(
        _plain(_paragraph(tester, const ValueKey('v'))),
        isNot(keepAll(_longPlain)),
      );
      expectIntrinsicMatches(tester, const ValueKey('v'));
      expectIntrinsicMatches(tester, const ValueKey('k'));
      final row = tester.getSize(find.byType(Table)).height;
      expect(row, tester.getSize(find.byKey(const ValueKey('v'))).height);
    });

    testWidgets('PHeaderRow 제목', (tester) async {
      await _pump(
        tester,
        PHeaderRow(
          key: const ValueKey('row'),
          title: const PText(_longPlain, key: _k, style: PTypography.t5),
          action: const Text('Edit'),
        ),
      );
      expect(_plain(_paragraph(tester)), isNot(keepAll(_longPlain)));
      expectIntrinsicMatches(tester, _k);
      final row = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('row')),
      );
      expect(row.getMinIntrinsicHeight(row.size.width), row.size.height);
    });

    testWidgets('목록 줄 설명(detailChild)', (tester) async {
      await _pump(
        tester,
        const PList(
          children: [
            PListItem(
              title: 'Memo',
              detailChild: PText(_longPlain, key: _k, style: PTypography.t3),
            ),
          ],
        ),
        scaler: const TextScaler.linear(4),
      );
      expect(_plain(_paragraph(tester)), isNot(keepAll(_longPlain)));
      expectIntrinsicMatches(tester, _k);
    });
  });
}
