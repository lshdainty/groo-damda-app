// 밤하늘 카드 — 큰 글자에서 글자를 줄이지 않고 낱말 가운데서 끊지 않는다(디자인시스템 판정 18-가, QA iOS en AX5
// "constellatio / n" · "starlig / ht"). 왼쪽 글 칸에서 가장 긴 낱말이 한 줄에 들지 않으면 별자리 그림을 글 아래 줄 오른쪽 끝으로
// 내리고 글이 카드 안 폭을 다 쓴다(카드 머리의 큰 글자 규칙 card.md 와 같은 판정). 별빛 개수 덩어리("12/16 starlight")는 한 줄에
// 들 때만 묶고, 안 들면 띄어쓰기에서 넘긴다. 보통 글자에서는 지금 모양 그대로.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/features/constellation/presentation/night_sky_hero.dart';

import '../todo/todo_test_support.dart';
import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

ConstellationToday _today(String name) => ConstellationToday(
  constellation: ConstellationInfo(
    rowId: 1,
    constellationKey: 'lyr',
    name: name,
    nameEn: name,
    description: '',
    descriptionEn: null,
    colorKey: 'blue',
    starCount: 16,
    starMapRaw:
        '{"pts":[[10,20],[30,35],[50,30],[70,50],[90,80]],"edges":[[0,1],[1,2],[2,3],[3,4]]}',
    sortOrder: 1,
  ),
  points: 12,
  goal: 16,
  collected: false,
  todoPoints: 10,
  memoPoints: 2,
  streak: 3,
  guardCount: 1,
  totalCollected: 2,
);

Future<void> _pump(
  WidgetTester tester,
  double scale, {
  String name = 'Lyra',
  String locale = 'en',
  double width = 393,
}) => pumpApp(
  tester,
  Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Align(
      alignment: Alignment.topCenter,
      child: NightSkyHero(today: _today(name), doneToday: 3),
    ),
  ),
  locale: locale,
  textScale: scale,
  size: Size(width, 2400),
);

Finder _textWith(String part) => find.byWidgetPredicate(
  (x) =>
      x is Text &&
      plainOf(x.data ?? x.textSpan?.toPlainText() ?? '').contains(part),
);

final _target = find.byWidgetPredicate(
  (x) =>
      x is Text &&
      x.data != null &&
      ['Today\'s', '오늘의'].any(plainOf(x.data!).startsWith),
);
final _title = _textWith('12/16');
final _thumb = find.byKey(const ValueKey('night-sky-thumb'));
final _card = find.byKey(const ValueKey('night-sky-hero'));

RenderParagraph _paragraph(WidgetTester tester, Finder of) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: of, matching: find.byType(RichText)).first,
    );

/// 줄이 바뀐 자리 중 낱말 가운데인 것 — 그려진 글(읽는 이름이 아니라 이음 문자 · › 자리 포함)의 캐럿으로 센다.
List<String> _midWordBreaks(WidgetTester tester, Finder of) {
  final paragraph = _paragraph(tester, of);
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final bad = <String>[];
  double? lastY;
  for (var i = 0; i < text.length; i++) {
    final y = paragraph
        .getOffsetForCaret(TextPosition(offset: i), Rect.zero)
        .dy;
    if (lastY != null && y > lastY + 1) {
      final before = text[i - 1];
      final after = text[i];
      final spaceLike = RegExp(r'[\s\u200B\uFFFC]');
      if (!spaceLike.hasMatch(before) && !spaceLike.hasMatch(after)) {
        bad.add(
          plainOf(
            '${text.substring(math.max(0, i - 3), i)}|'
            '${text.substring(i, math.min(text.length, i + 3))}',
          ),
        );
      }
    }
    lastY = y;
  }
  return bad;
}

/// [word] 가 시작하는 자리 — 그려진 글에는 낱말 안 이음 문자(U+2060)가 끼어 있어 그대로는 못 찾는다.
int _at(String text, String word) {
  for (var i = 0; i < text.length; i++) {
    var j = i;
    var k = 0;
    while (j < text.length && k < word.length) {
      if (text[j] == '\u2060') {
        j++;
        continue;
      }
      if (text[j] != word[k]) break;
      j++;
      k++;
    }
    if (k == word.length) return i;
  }
  throw StateError('"$word" 없음: $text');
}

/// [word] 가 끝나는 글자 자리.
int _lastOf(String text, String word) {
  final i = _at(text, word);
  var j = i;
  var k = 0;
  while (k < word.length) {
    if (text[j] != '\u2060') k++;
    j++;
  }
  return j - 1;
}

double _textBoxWidth(WidgetTester tester, Finder of) =>
    _paragraph(tester, of).constraints.maxWidth;

void main() {
  // 진짜 글꼴로 잰다 — 시험 글꼴(글자마다 1em)로는 낱말 폭이 실제와 달라 판정이 어긋난다
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });

  double top(RenderParagraph p, int i) =>
      p.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy;

  for (final (loc, name) in [('en', 'Lyra'), ('ko', '거문고자리')]) {
    testWidgets(
      '글자 최대(3.1 · $loc · 393) — 낱말 가운데 꺾임 0, 그림은 글 아래 줄 오른쪽 끝, 글은 카드 안 폭',
      (tester) async {
        await _pump(tester, 3.1, locale: loc, name: name);
        expect(tester.takeException(), isNull);
        expect(_midWordBreaks(tester, _target), isEmpty, reason: '목표 줄');
        expect(_midWordBreaks(tester, _title), isEmpty, reason: '이름 · 별빛 줄');
        final thumb = tester.getRect(_thumb);
        final card = tester.getRect(_card);
        expect(
          thumb.top,
          greaterThanOrEqualTo(tester.getRect(_title).bottom),
          reason: '그림이 글 아래 줄로 내려간다',
        );
        expect(
          thumb.right,
          closeTo(card.right - 20 + 4, 0.5),
          reason: '오른쪽 끝(안 여백에서 −4 — 글 옆일 때와 같은 끝)',
        );
        // 글이 카드 안 폭(393 − 40 − 40 = 313)을 다 쓴다 — 그림 옆 칸(313 − 84 − 12 = 217)이 아니다
        expect(_textBoxWidth(tester, _target), closeTo(313, 0.5));
      },
    );
  }

  testWidgets('글자 최대(3.1 · en · 393) — 별빛 개수 덩어리가 카드 폭에 들면 한 줄로 묶는다', (
    tester,
  ) async {
    await _pump(tester, 3.1);
    final p = _paragraph(tester, _title);
    final text = p.text.toPlainText(includeSemanticsLabels: false);
    expect(top(p, _at(text, 'starlight')), top(p, _at(text, '12/16')));
  });

  testWidgets(
    '글자 최대(3.1 · en · 320) — 덩어리가 카드 폭에도 안 들면 띄어쓰기에서 넘긴다("12/16" / "starlight")',
    (tester) async {
      await _pump(tester, 3.1, width: 320);
      expect(tester.takeException(), isNull);
      final p = _paragraph(tester, _title);
      final text = p.text.toPlainText(includeSemanticsLabels: false);
      final word = _at(text, 'starlight');
      expect(
        top(p, word),
        greaterThan(top(p, _at(text, '12/16'))),
        reason: '"starlight" 는 다음 줄',
      );
      expect(
        top(p, _lastOf(text, 'starlight')),
        top(p, word),
        reason: '"starlight" 는 한 줄 — 낱말 안에서 끊지 않는다',
      );
    },
  );

  // 한국어 이름 전부 — 웹에서 "오리온자 / 리" 로 꺾였다. 카드 안 폭에 드는 이름은 한 줄로 서고, 폭보다 넓은 이름만 칸 끝에서 끊긴다.
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('글자 최대(3.1 · ko · $width) — 카드 안 폭에 드는 별자리 이름은 하나도 끊기지 않는다', (
      tester,
    ) async {
      final names = [
        for (final c
            in (jsonDecode(
                  File('test/fixtures/i11_1_star_map.json').readAsStringSync(),
                )['constellations']
                as List))
          (c as Map<String, dynamic>)['name'] as String,
      ];
      final inner = width - 2 * 20 - 2 * PSpacing.x5;
      final broken = <String>[];
      var fits = 0;
      for (final name in names) {
        await _pump(tester, 3.1, locale: 'ko', name: name, width: width);
        expect(tester.takeException(), isNull, reason: name);
        final painter = TextPainter(
          text: TextSpan(
            text: name,
            style: PTypography.t8.copyWith(fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
          textScaler: const TextScaler.linear(3.1),
        )..layout();
        final wide = painter.width > inner;
        painter.dispose();
        if (wide) continue;
        fits++;
        if (_midWordBreaks(tester, _title).isNotEmpty) broken.add(name);
      }
      expect(fits, greaterThan(0));
      expect(broken, isEmpty);
    });
  }

  // 별빛 개수 자리(웹과 같은 조건) — 이름 전체 + › + 별빛이 한 줄에 들면 옆, 이름이 두 줄이 되면 아랫줄. 글자 크기와 상관없이 같다.
  for (final (label, scale, loc, name, width, beside) in [
    ('보통 글자 · 한 줄 이름', 1.0, 'ko', '오리온자리', 393.0, true),
    ('보통 글자 · 두 줄 이름', 1.0, 'en', 'Triangulum Australe', 393.0, false),
    ('글자 최대 · 두 줄 이름', 3.1, 'ko', '켄타우루스자리', 393.0, false),
  ]) {
    testWidgets('별빛 개수 자리 — $label("$name")은 ${beside ? '이름 옆' : '아랫줄'}', (
      tester,
    ) async {
      await _pump(tester, scale, locale: loc, name: name, width: width);
      expect(tester.takeException(), isNull);
      final p = _paragraph(tester, _title);
      final text = p.text.toPlainText(includeSemanticsLabels: false);
      final count = _at(text, '12/16');
      // 글자 상자로 본다 — 같은 줄이면 이름 끝 글자의 위아래 안에 든다
      Rect boxOf(int i) => p
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          )
          .first
          .toRect();
      final last = boxOf(_lastOf(text, name.split(' ').last));
      final first = boxOf(count);
      if (beside) {
        expect(first.center.dy, lessThan(last.bottom));
        expect(first.left, greaterThan(last.right));
      } else {
        expect(first.center.dy, greaterThan(last.bottom));
        expect(first.left, closeTo(0, 1));
      }
    });
  }

  // 낱말이 글 칸보다 넓어 끊긴 이름 — 마지막 조각 뒤에 자리가 있으면 그 줄 끝, 없으면 › 는 별빛 줄(두 줄이면 마지막 낱말) 끝.
  for (final (loc, name, width, afterCount) in [
    ('ko', '켄타우루스자리', 393.0, false),
    ('en', 'Microscopium', 320.0, true),
    ('en', 'Coma Berenices', 360.0, false),
  ]) {
    testWidgets(
      '› 자리(끊긴 "$name" x3.1 · $width) — ${afterCount ? '별빛 줄 끝' : '이름 마지막 줄 끝'}',
      (tester) async {
        await _pump(tester, 3.1, locale: loc, name: name, width: width);
        expect(tester.takeException(), isNull);
        final p = _paragraph(tester, _title);
        final text = p.text.toPlainText(includeSemanticsLabels: false);
        Rect boxOf(int i) => p
            .getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1),
            )
            .first
            .toRect();
        final chevron = boxOf(text.indexOf('\uFFFC'));
        final tail = boxOf(
          _lastOf(text, afterCount ? 'starlight' : name.split(' ').last),
        );
        expect(chevron.center.dy, inInclusiveRange(tail.top, tail.bottom));
        expect(chevron.left, greaterThanOrEqualTo(tail.right - 0.5));
      },
    );
  }

  // 한 줄보다 긴 낱말은 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다(DESIGN.md 줄바꿈) — "Coma B" / "erenices" 가 아니다.
  testWidgets(
    '글자 최대(3.1 · en · 360) — "Coma" 다음 줄에서 "Berenices" 가 시작하고 › 는 끊긴 끝 조각 옆',
    (tester) async {
      await _pump(tester, 3.1, name: 'Coma Berenices', width: 360);
      expect(tester.takeException(), isNull);
      final p = _paragraph(tester, _title);
      final text = p.text.toPlainText(includeSemanticsLabels: false);
      Rect boxOf(int i) => p
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          )
          .first
          .toRect();
      final coma = boxOf(_at(text, 'Coma'));
      final start = boxOf(_at(text, 'Berenices'));
      final end = boxOf(_lastOf(text, 'Berenices'));
      expect(start.left, closeTo(0, 1), reason: '새 줄 맨 앞');
      expect(start.center.dy, greaterThan(coma.bottom));
      expect(end.center.dy, greaterThan(start.bottom), reason: '칸 끝에서 끊긴다');
      final chevron = boxOf(text.indexOf('\uFFFC'));
      expect(chevron.center.dy, inInclusiveRange(end.top, end.bottom));
      expect(chevron.left, greaterThanOrEqualTo(end.right - 0.5));
    },
  );

  // 줄 앞 아이콘(반짝임 · 구름) — 글자가 커져도 첫 줄의 가운데에 선다(웹과 같게, 글이 두 줄이어도 첫 줄).
  for (final scale in [1.0, 1.3, 2.0, 3.1]) {
    testWidgets('줄 앞 아이콘은 첫 줄 가운데 — 글자 $scale', (tester) async {
      await _pump(tester, scale, locale: 'ko', name: '오리온자리');
      for (final icon in [LucideIcons.sparkles, LucideIcons.cloud]) {
        final row = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(Row),
        );
        final text = find.descendant(
          of: row.first,
          matching: find.byWidgetPredicate((w) => w is Text),
        );
        final firstLine = 18 * scale;
        expect(
          tester.getRect(find.byIcon(icon)).center.dy,
          closeTo(tester.getRect(text).top + firstLine / 2, 0.5),
        );
      }
    });
  }

  // › 가 혼자 별빛 앞에 서지 않는다(웹과 같은 조건) — 마지막 낱말 + › 가 한 줄에 들면 그 낱말과 함께 내려가고,
  // 낱말은 드는데 › 까지는 안 들면 별빛 줄의 끝에 선다.
  for (final (scale, loc, name, width, withWord) in [
    (3.1, 'ko', '오리온자리', 393.0, false),
    (3.1, 'en', 'Equuleus', 393.0, false),
    (1.0, 'en', 'Triangulum Australe', 393.0, true),
    (1.3, 'en', 'Big Dipper', 320.0, true),
  ]) {
    testWidgets(
      '› 자리("$name" x$scale) — ${withWord ? '마지막 낱말과 함께 아랫줄' : '별빛 줄 끝'}',
      (tester) async {
        await _pump(tester, scale, locale: loc, name: name, width: width);
        expect(tester.takeException(), isNull);
        final p = _paragraph(tester, _title);
        final text = p.text.toPlainText(includeSemanticsLabels: false);
        Rect boxOf(int i) => p
            .getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + 1),
            )
            .first
            .toRect();
        final chevron = boxOf(text.indexOf('\uFFFC'));
        final word = name.split(' ').last;
        final tail = boxOf(
          _lastOf(text, withWord ? word : (loc == 'ko' ? '별빛' : 'starlight')),
        );
        expect(chevron.center.dy, inInclusiveRange(tail.top, tail.bottom));
        expect(chevron.left, greaterThanOrEqualTo(tail.right - 0.5));
        final wordTop = boxOf(_at(text, word)).center.dy;
        // 마지막 낱말은 끊기지 않는다
        expect(boxOf(_lastOf(text, word)).center.dy, closeTo(wordTop, 1));
        if (withWord) {
          expect(wordTop, greaterThan(boxOf(0).bottom));
          expect(boxOf(_at(text, '12/16')).top, greaterThan(chevron.top));
        }
      },
    );
  }

  for (final scale in [1.0, 1.3]) {
    for (final (loc, name) in [('en', 'Lyra'), ('ko', '거문고자리')]) {
      testWidgets('보통 글자($scale · $loc) — 그림은 글 오른쪽 위(지금 모양 그대로)', (
        tester,
      ) async {
        await _pump(tester, scale, locale: loc, name: name);
        final thumb = tester.getRect(_thumb);
        final card = tester.getRect(_card);
        expect(thumb.top, closeTo(card.top + 20 - 4, 0.5));
        expect(thumb.right, closeTo(card.right - 20 + 4, 0.5));
        expect(_textBoxWidth(tester, _target), closeTo(217, 0.5));
      });
    }
  }
}
