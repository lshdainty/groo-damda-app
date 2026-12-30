// Button 라벨 — 한 줄이 기본이고, 놓인 폭을 다 써도 들지 않을 때만 낱말 사이에서 줄을 바꾼다("…" 없음). 나란한 두 버튼
// (PResponsivePair)은 넘치면 먼저 세로로 쌓고(주 버튼이 위), 쌓아도 넘칠 때만 줄을 바꾼다(button.md "긴 라벨").
// 폭 320 화면(좌우 여백 24 — 칸 272) · 글자 100% · 200% · 300% · 안드로이드 200%(비선형).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/button/p_responsive_pair.dart';

import '../../support/android_font_scale.dart';

const _scalers = <(String, TextScaler)>[
  ('100%', TextScaler.noScaling),
  ('200%', TextScaler.linear(2)),
  ('300%', TextScaler.linear(3)),
  ('안드로이드 200%', AndroidNonlinearTextScaler()),
];

const _long = '그루 계정으로 로그인하고 시작하기';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required TextScaler scaler,
  double screen = 320,
}) async {
  tester.view.physicalSize = Size(screen, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: MediaQuery(
        data: MediaQueryData(size: Size(screen, 900), textScaler: scaler),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(alignment: Alignment.topCenter, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 버튼 [button] 의 라벨 — 잘리지 않고 버튼 상자 안에 든다. 줄 수를 돌려준다.
int _expectLabelInside(
  WidgetTester tester,
  Finder button,
  String label,
  String reason,
) {
  final text = find.descendant(
    of: button,
    matching: find.byWidgetPredicate((w) => w is Text && w.data == label),
  );
  expect(text, findsOneWidget, reason: reason);
  final rp = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)),
  );
  expect(rp.didExceedMaxLines, isFalse, reason: '$reason 잘리지 않는다');
  expect(rp.maxLines, isNull, reason: reason);
  expect(rp.textAlign, TextAlign.center, reason: '$reason 가운데 맞춤');
  final box = tester.getRect(
    find.descendant(of: button, matching: find.byType(Container)).first,
  );
  final r = tester.getRect(text);
  expect(r.left, greaterThanOrEqualTo(box.left - 0.01), reason: '$reason 왼쪽');
  expect(r.right, lessThanOrEqualTo(box.right + 0.01), reason: '$reason 오른쪽');
  expect(r.top, greaterThanOrEqualTo(box.top - 0.01), reason: '$reason 위');
  expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.01), reason: '$reason 아래');
  final style = rp.text.style!;
  final line = rp.textScaler.scale(style.fontSize!) * style.height!;
  return (rp.size.height / line).round();
}

/// 라벨 [label] 이 놓인 줄마다의 글(이음 문자 · 줄 끝 띄어쓰기는 걷는다).
List<String> _linesOf(WidgetTester tester, String label) {
  final rp = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(label), matching: find.byType(RichText)),
  );
  final text = rp.text.toPlainText();
  final lines = <String>[];
  var top = double.negativeInfinity;
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '\u2060' || text[i].trim().isEmpty) {
      if (text[i] == ' ' && lines.isNotEmpty) lines.last += ' ';
      continue;
    }
    final box = rp
        .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
        .first;
    if (box.top > top + 1) lines.add('');
    top = box.top;
    lines.last += text[i];
  }
  return [for (final l in lines) l.trim()];
}

void main() {
  testWidgets('긴 라벨 — 칸 폭에 들지 않으면 줄을 바꾸고 버튼 밖으로 나가지 않는다', (tester) async {
    for (final (name, scaler) in _scalers) {
      await _pump(
        tester,
        SizedBox(
          width: double.infinity,
          child: PButton(
            label: _long,
            size: PButtonSize.large,
            onPressed: () {},
          ),
        ),
        scaler: scaler,
      );
      expect(tester.takeException(), isNull, reason: '$name 넘침');
      final lines = _expectLabelInside(
        tester,
        find.byType(PButton),
        _long,
        name,
      );
      if (scaler != TextScaler.noScaling) {
        expect(lines, greaterThan(1), reason: '$name 줄을 바꾼다');
      }
      // 보조 기술은 이음 문자 없는 원래 라벨을 읽는다
      expect(find.bySemanticsLabel(_long), findsOneWidget, reason: name);
    }
  });

  testWidgets('아이콘이 있는 긴 라벨 — 아이콘은 크기 그대로 첫 줄 가운데, 라벨이 줄을 바꾼다', (tester) async {
    for (final (name, scaler) in _scalers) {
      await _pump(
        tester,
        SizedBox(
          width: double.infinity,
          child: PButton(
            label: _long,
            size: PButtonSize.large,
            prefixIcon: LucideIcons.upload,
            onPressed: () {},
          ),
        ),
        scaler: scaler,
      );
      expect(tester.takeException(), isNull, reason: '$name 넘침');
      final lines = _expectLabelInside(
        tester,
        find.byType(PButton),
        _long,
        name,
      );
      final icon = find.descendant(
        of: find.byType(PButton),
        matching: find.byType(Icon),
      );
      final box = tester.getRect(
        find
            .descendant(
              of: find.byType(PButton),
              matching: find.byType(Container),
            )
            .first,
      );
      final ir = tester.getRect(icon);
      expect(ir.size, const Size.square(22), reason: '$name 아이콘 22 px(large)');
      final label = tester.getRect(find.text(_long));
      expect(
        ir.center.dy,
        closeTo(label.top + label.height / lines / 2, 0.51),
        reason: '$name 첫 줄 가운데',
      );
      expect(ir.left, greaterThanOrEqualTo(box.left), reason: name);
      expect(ir.right, lessThanOrEqualTo(box.right), reason: name);
    }
  });

  testWidgets('폭을 주지 않은 버튼(줄 안 내용 폭) — 오류 없이 라벨을 다 보인다', (tester) async {
    for (final (name, scaler) in _scalers) {
      await _pump(
        tester,
        Row(
          children: [
            PButton(
              label: '삭제',
              variant: PButtonVariant.ghost,
              size: PButtonSize.large,
              onPressed: () {},
            ),
          ],
        ),
        scaler: scaler,
      );
      expect(tester.takeException(), isNull, reason: '$name 넘침');
      expect(
        _expectLabelInside(tester, find.byType(PButton), '삭제', name),
        1,
        reason: '$name 한 줄',
      );
    }
  });

  // 문자 붙여넣기 화면의 버튼(좌우 여백 24 · 앞 아이콘) — 실제 글꼴 · iOS 가장 큰 글자(53/17)
  testWidgets('버튼보다 긴 낱말 — 앞 낱말 옆이 아니라 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다', (
    tester,
  ) async {
    final font = File('assets/fonts/PretendardVariable.ttf').readAsBytesSync();
    await tester.runAsync(
      () => (FontLoader(
        'Pretendard',
      )..addFont(Future.value(ByteData.sublistView(font)))).load(),
    );
    const cases = [
      ('클립보드에서 붙여넣기', 402.0, ['클립보드에', '서 붙여넣기']),
      ('클립보드에서 붙여넣기', 360.0, ['클립보드', '에서', '붙여넣기']),
      ('Paste from clipboard', 402.0, ['Paste', 'from', 'clipboard']),
      ('Paste from clipboard', 360.0, ['Paste', 'from', 'clipboar', 'd']),
      ('Paste from clipboard', 320.0, ['Paste', 'from', 'clipboa', 'rd']),
    ];
    for (final (label, screen, lines) in cases) {
      await _pump(
        tester,
        SizedBox(
          width: screen - 48,
          child: PButton(
            label: label,
            size: PButtonSize.large,
            prefixIcon: LucideIcons.clipboard,
            onPressed: () {},
          ),
        ),
        scaler: const TextScaler.linear(53 / 17),
        screen: screen,
      );
      expect(tester.takeException(), isNull, reason: '$label $screen 넘침');
      expect(_linesOf(tester, label), lines, reason: '$label $screen');
    }
  });

  group('짝 버튼', () {
    Widget pair(String secondary, String primary) => PResponsivePair(
      secondary: PButton(
        label: secondary,
        variant: PButtonVariant.neutralWeak,
        size: PButtonSize.large,
        onPressed: () {},
      ),
      primary: PButton(
        label: primary,
        size: PButtonSize.large,
        onPressed: () {},
      ),
    );

    testWidgets('넘치면 세로로 쌓고(주 버튼이 위) 나란하면 라벨은 한 줄', (tester) async {
      for (final (name, scaler) in _scalers) {
        await _pump(tester, pair('취소', '저장하기'), scaler: scaler);
        expect(tester.takeException(), isNull, reason: '$name 넘침');
        // 100% 는 한 줄에 반씩, 큰 글자는 "저장하기" 가 반(132)을 넘어 쌓인다
        final stacked = scaler != TextScaler.noScaling;
        expect(
          find.byKey(const ValueKey('pair-column')),
          stacked ? findsOneWidget : findsNothing,
          reason: '$name 쌓임',
        );
        expect(
          find.byKey(const ValueKey('pair-row')),
          stacked ? findsNothing : findsOneWidget,
          reason: '$name 한 줄',
        );
        final save = find.ancestor(
          of: find.text('저장하기'),
          matching: find.byType(PButton),
        );
        final cancel = find.ancestor(
          of: find.text('취소'),
          matching: find.byType(PButton),
        );
        if (stacked) {
          expect(
            tester.getRect(save).top,
            lessThan(tester.getRect(cancel).top),
            reason: '$name 주 버튼이 위',
          );
        }
        final lines = [
          _expectLabelInside(tester, save, '저장하기', name),
          _expectLabelInside(tester, cancel, '취소', name),
        ];
        if (!stacked) expect(lines, [1, 1], reason: '$name 나란하면 한 줄');
      }
    });

    testWidgets('쌓아도 버튼 폭을 넘는 라벨은 줄을 바꾼다', (tester) async {
      for (final (name, scaler) in _scalers) {
        await _pump(tester, pair('취소', _long), scaler: scaler);
        expect(tester.takeException(), isNull, reason: '$name 넘침');
        expect(
          find.byKey(const ValueKey('pair-column')),
          findsOneWidget,
          reason: name,
        );
        final long = find.ancestor(
          of: find.text(_long),
          matching: find.byType(PButton),
        );
        final lines = _expectLabelInside(tester, long, _long, name);
        if (scaler != TextScaler.noScaling) {
          expect(lines, greaterThan(1), reason: '$name 줄을 바꾼다');
        }
      }
    });
  });
}
