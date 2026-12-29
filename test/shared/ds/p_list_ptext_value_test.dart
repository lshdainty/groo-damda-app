// QA 12-25 F1 — List 뒤 붙이개의 낱말 단위 글(PText)도 값이다. 조작 요소로 보면 큰 글자에서 줄 끝에 남아 본문 칸이 좁아지고
// "Signed-in devices" 가 한 글자씩 세로로 쌓이며 넘쳤다(계정 "로그인된 기기" 줄, AX5 · en). 값은 맨 Text 처럼 좁은 줄에서
// 설명 아래 왼쪽으로 내려간다(list.md "큰 글자에서 값을 본문 아래로").
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/list_row.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

Widget _host(Widget child, double width, double scale) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  builder: (c, ch) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
    child: ch!,
  ),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: SingleChildScrollView(child: child),
      ),
    ),
  ),
);

Widget _row() => PList(
  children: [
    PListButtonItem(
      prefix: const Icon(LucideIcons.monitor),
      title: 'Signed-in devices',
      suffix: const PListSuffix(
        children: [
          PText(
            'This device',
            key: ValueKey('value'),
            textAlign: TextAlign.end,
          ),
          Icon(LucideIcons.chevronRight),
        ],
      ),
      onTap: () {},
    ),
  ],
);

void main() {
  setUpAll(loadRealFonts);
  test('splitListSuffix — PText 는 값, 아이콘은 조작 요소', () {
    final r = splitListSuffix(
      const PListSuffix(
        children: [PText('This device'), Icon(LucideIcons.chevronRight)],
      ),
    );
    expect(r.values, hasLength(1));
    expect(r.values.single, isA<PText>());
    expect(r.controls, hasLength(1));
  });

  test('alignListValueStart — 끝 맞춤 PText 는 시작 맞춤으로(글 · 읽는 이름 그대로)', () {
    const end = PText('a', textAlign: TextAlign.end, semanticsLabel: 'A');
    final start = alignListValueStart(end) as PText;
    expect(start.textAlign, TextAlign.start);
    expect(start.data, 'a');
    expect(start.semanticsLabel, 'A');
    const plain = PText('b');
    expect(identical(alignListValueStart(plain), plain), isTrue);
  });

  for (final width in [320.0, 402.0]) {
    for (final scale in [2.0, 3.12]) {
      testWidgets(
        '$width · 글자 ${(scale * 100).round()}% — 값이 설명 아래 왼쪽, 넘침 0 · 제목이 세로로 쌓이지 않는다',
        (tester) async {
          tester.view.physicalSize = Size(width, 1200);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_host(_row(), width, scale));
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('plist-value-below')),
            findsOneWidget,
          );
          final title = tester.getRect(findText('Signed-in devices'));
          final value = tester.getRect(find.byKey(const ValueKey('value')));
          expect(value.top, greaterThanOrEqualTo(title.bottom));
          expect(value.left, title.left, reason: '본문 칸 안 왼쪽 맞춤');
          // 제목 줄 수 — 낱말 사이 · 붙임표 뒤에서만 꺾여 세 줄 이하("Signed-" / "in" / "devices"). 한 글자씩 쌓이면 열 줄을 넘는다
          final lineHeight = 22 * scale;
          expect(title.height, lessThan(lineHeight * 3.5));
        },
      );
    }
  }
}
