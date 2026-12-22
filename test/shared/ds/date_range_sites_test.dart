// 날짜 구간을 보이는 자리(웹 #792 DateRangeText 를 쓴 자리의 앱 짝) — 별자리 주간 보고 머리 · 카드 이용 기간(KvRow) ·
// 고정지출 일괄 설명 · 하루 시트 일정 줄. 줄은 구간 기호 뒤에서 먼저 바뀐다: 기호가 줄 첫머리에 오지 않고, 칸에 드는 뒤 날짜는
// 한 줄에 통째로 있다. 읽는 이름은 원래 글(U+00A0 · 이음 문자 없음)이다.
//
// 실제 글꼴로 폭 320 · 390 × 글자 100% · 200% × ko · en 을 돈다. `OFFLINE_SHOT_OUT` 을 주면 그림을 남긴다(전/후 비교).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/constellation/presentation/forest_report_screen.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_range.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';

import '../../features/todo/todo_test_support.dart';
import '../../support/offline_shot.dart';
import '../../support/real_fonts.dart';

/// 그린 글의 줄(이음 문자 · 너비 0 공백은 걷고 U+00A0 은 띄어쓰기로).
List<String> _linesOf(WidgetTester tester, Finder text) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)).first,
  );
  final shown = p.text.toPlainText();
  // 줄이 바뀌는 자리 — 캐럿의 세로 위치가 아래로 내려가는 글자
  final out = <String>[];
  final cur = StringBuffer();
  double? lastY;
  for (var i = 0; i < shown.length; i++) {
    final y = p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;
    if (lastY != null && y > lastY + 1) {
      out.add(cur.toString());
      cur.clear();
    }
    cur.write(shown[i]);
    lastY = y;
  }
  out.add(cur.toString());
  for (var i = 0; i < out.length; i++) {
    out[i] = withoutJoiners(out[i]).replaceAll('\u00a0', ' ').trim();
  }
  return [
    for (final l in out)
      if (l.isNotEmpty) l,
  ];
}

/// 구간 기호 규칙 — 줄 첫머리에 기호가 없고, 기호가 든 줄은 기호로 끝나거나(기호 뒤에서 꺾임) 구간 전체가 한 줄에 있다.
/// 뒤 날짜가 칸에 들면 한 줄 안에 통째로 있다.
void _expectRangeBreak(
  List<String> lines,
  String sep,
  String end,
  bool endFits,
) {
  for (final l in lines) {
    expect(l.startsWith(sep), isFalse, reason: '줄 첫머리 기호 — $lines');
  }
  if (endFits) {
    expect(
      lines.any((l) => l.contains(end)),
      isTrue,
      reason: '뒤 날짜 "$end" 가 한 줄에 없다 — $lines',
    );
  }
}

double _width(String s, TextStyle style, double scale) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

void main() {
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });
  tearDown(() => Intl.defaultLocale = null);

  for (final locale in ['ko', 'en']) {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 2.0]) {
        final tag = '$locale-${width.toInt()}-${(scale * 100).toInt()}';
        testWidgets('날짜 구간 자리 — $tag', (tester) async {
          Intl.defaultLocale = locale;
          // 해를 넘는 기간(가장 긴 글) · 같은 해 기간
          final from = DateTime(2025, 12, 22);
          final to = DateTime(2026, 1, 4);
          final sameFrom = DateTime(DateTime.now().year, 11, 29);
          final sameTo = DateTime(DateTime.now().year, 12, 2);
          final label = dateRange(from, to);
          final sep = rangeSeparator();
          final ends = dateRangeEnds(from, to);
          final sameLabel = dateRange(sameFrom, sameTo);
          final sameEnds = dateRangeEnds(sameFrom, sameTo);
          final desc = locale == 'ko'
              ? '${dateRangeShown(sameFrom, sameTo)} 기간의 거래예요. 매달 같은 이름으로 나가는 돈은 한 줄로 묶여 있어요.'
              : 'Transactions in ${dateRangeShown(sameFrom, sameTo)}. Items with the same name are grouped.';
          await pumpApp(
            tester,
            Scaffold(
              body: RepaintBoundary(
                key: offlineShotKey,
                child: ColoredBox(
                  color: Colors.white,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ForestWeekPicker(
                        key: const ValueKey('week'),
                        label: label,
                        shownLabel: dateRangeShown(from, to),
                        canPrev: true,
                        canNext: true,
                        onPrev: () {},
                        onNext: () {},
                      ),
                      KvRow(
                        key: const ValueKey('kv'),
                        label: locale == 'ko' ? '이용 기간' : 'Usage period',
                        value: dateRangeShown(sameFrom, sameTo),
                        valueLabel: sameLabel,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: PText(
                          desc,
                          key: const ValueKey('desc'),
                          semanticsLabel: desc.replaceAll('\u00a0', ' '),
                          style: PTypography.t3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            textScale: scale,
            locale: locale,
            size: Size(width, 900),
          );
          expect(tester.takeException(), isNull);

          final week = find.descendant(
            of: find.byKey(const ValueKey('week')),
            matching: find.byType(PText),
          );
          final weekBox = tester.getSize(week).width;
          final weekStyle = PTypography.t5.copyWith(
            fontWeight: FontWeight.w700,
          );
          _expectRangeBreak(
            _linesOf(tester, week),
            sep,
            ends.end,
            _width(ends.end, weekStyle, scale) <= weekBox,
          );
          final kv = find
              .descendant(
                of: find.byKey(const ValueKey('kv')),
                matching: find.byType(Text),
              )
              .last;
          _expectRangeBreak(_linesOf(tester, kv), sep, sameEnds.end, true);
          _expectRangeBreak(
            _linesOf(tester, find.byKey(const ValueKey('desc'))),
            sep,
            sameEnds.end,
            true,
          );
          // 읽는 이름은 원래 글
          expect(find.bySemanticsLabel(label), findsOneWidget);
          // 키-값 줄은 키와 값이 한 이름으로 읽힌다(ds 값 노드) — 그 안에 원래 글이 든다
          expect(
            find.bySemanticsLabel(
              RegExp(
                '^${locale == 'ko' ? '이용 기간' : 'Usage period'}\\s+'
                '${RegExp.escape(sameLabel)}\$',
              ),
            ),
            findsOneWidget,
          );
          await offlineShot(tester, 'date_range_sites_$tag');
        });
      }
    }
  }
}
