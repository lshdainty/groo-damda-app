// 할 일 [밤하늘] 안의 두 단추 — 글자 크기가 바뀌어 한 줄 ↔ 쌓임이 바뀌어도 키보드 초점이 그 단추에 남는다(짝 버튼과 같다).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/features/todo/presentation/todo_screen.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import 'todo_test_support.dart';

const _report = LucideIcons.telescope;
const _sky = LucideIcons.sparkles;

/// 밤하늘 안의 단추 — 펼치는 단추도 글 · 아이콘이 같은 [밤하늘] 이라 뒤엣것이다.
Finder _link(IconData icon) =>
    find.byWidgetPredicate((w) => w is PButton && w.prefixIcon == icon).last;

bool _focused(WidgetTester tester, IconData icon) => identical(
  FocusManager.instance.primaryFocus?.context
      ?.findAncestorWidgetOfExactType<PButton>(),
  tester.widget(_link(icon)),
);

void main() {
  setUpAll(loadRealFonts);

  for (final (locale, open) in [('ko', '밤하늘'), ('en', 'Night sky')]) {
    for (final (name, icon) in [('관측 리포트', _report), ('밤하늘', _sky)]) {
      testWidgets('$locale — [$name] 의 초점이 쌓이고 풀려도 남는다', (tester) async {
        final overrides = todoOverrides(
          todos: [todo(1, '할 일', due: today())],
          sky: constToday(),
        );
        Future<void> at(double scale) => pumpApp(
          tester,
          const TodoScreen(),
          overrides: overrides,
          locale: locale,
          textScale: scale,
          // 영어는 360 에서 처음부터 쌓인다
          size: const Size(430, 900),
        );
        bool stacked() =>
            tester.getRect(_link(_sky)).top >=
            tester.getRect(_link(_report)).bottom;

        await at(1);
        await tester.tap(findText(open).first);
        await tester.pumpAndSettle();
        expect(stacked(), isFalse);
        for (var i = 0; i < 40 && !_focused(tester, icon); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(_focused(tester, icon), isTrue);

        await at(3);
        expect(stacked(), isTrue);
        expect(_focused(tester, icon), isTrue);

        await at(1);
        expect(stacked(), isFalse);
        expect(_focused(tester, icon), isTrue);
      });
    }
  }
}
