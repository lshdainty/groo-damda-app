// Icon Picker 의 화면 언어 — 묶음 머리 · 칸 이름 · 트리거 값 · 찾기가 지금 로케일을 따른다(icon-picker.md "이름 · 찾는 말은
// 번역 문구에 둡니다"). 고치기 전에는 en 에서도 표의 한국어("식비" · "식사" · 저축 목표의 "저금")가 그대로 나왔다(QA — 카테고리
// 편집 · 저축 목표). 찾기도 한국어 이름 · 찾는 말 · lucide 이름으로만 걸러 en 칸 이름과 맞지 않았다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/category_icons.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/p_icon_picker.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/tooltip/p_tooltip.dart';

final _hangul = RegExp(r'[ㄱ-ㆎ가-힣]');

Widget _app(Locale locale, Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  home: Scaffold(body: home),
);

Future<void> _openSheet(WidgetTester tester, Locale locale) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      locale,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () =>
              showPIconPickerSheet(ctx, value: 'coffee', onChanged: (_) {}),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(EditableText), query);
  await tester.pumpAndSettle();
}

/// 묶음 머리 글 — 격자 차례.
List<String> _headers(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('icon-group-'),
    ),
  ))
    t.data!.replaceAll('⁠', ''),
];

/// 칸 이름 — 칸의 툴팁 글(보조 기술 이름과 같은 글), 격자 차례.
List<String> _cellNames(WidgetTester tester) => [
  for (final tip in tester.widgetList<PTooltip>(
    find.descendant(
      of: find.byType(PIconPickerCell),
      matching: find.byType(PTooltip),
    ),
  ))
    tip.message,
];

Future<void> _trigger(WidgetTester tester, Locale locale, String value) =>
    tester.pumpWidget(
      _app(
        locale,
        Padding(
          padding: const EdgeInsets.all(24),
          child: PIconPicker(value: value, onChanged: (_) {}),
        ),
      ),
    );

void main() {
  group('en 로케일', () {
    const en = Locale('en');

    testWidgets('묶음 머리 · 칸 이름에 한글이 없다', (tester) async {
      await _openSheet(tester, en);
      final headers = _headers(tester);
      expect(headers, hasLength(kCategoryIconGroups.length));
      expect(headers.take(3), ['Food', 'Cafe', 'Transport']);
      for (final h in headers) {
        expect(h, isNot(matches(_hangul)));
      }
      final names = _cellNames(tester);
      expect(names, hasLength(kCategoryIcons.length));
      expect(names.first, 'Meal');
      for (final n in names) {
        expect(n, isNot(matches(_hangul)));
      }
    });

    testWidgets('찾기 "coffee" — 커피 아이콘이 영어 이름으로 걸린다', (tester) async {
      await _openSheet(tester, en);
      await _search(tester, 'coffee');
      expect(_cellNames(tester), ['Coffee', 'Coffee beans']);
      // lucide 이름이 아닌 영어 찾는 말로도
      await _search(tester, 'latte');
      expect(_cellNames(tester), ['Coffee']);
    });

    testWidgets('다른 로케일(한국어)의 이름 · 찾는 말로는 찾지 않는다', (tester) async {
      await _openSheet(tester, en);
      await _search(tester, '커피');
      expect(find.byType(PResultSection), findsOneWidget);
      await _search(tester, 'rent');
      expect(_cellNames(tester), ['Home']);
    });

    testWidgets('트리거 값 — 저축 목표의 돼지저금통은 "Savings", 빈 값은 "Tag"', (tester) async {
      await _trigger(tester, en, 'piggy-bank');
      expect(find.text('Savings'), findsOneWidget);
      expect(find.text('저금'), findsNothing);
      await _trigger(tester, en, '');
      expect(find.text('Tag'), findsOneWidget);
    });
  });

  group('ko 로케일 — 그대로', () {
    const ko = Locale('ko');

    testWidgets('묶음 머리 · 칸 이름이 표의 한국어 그대로다', (tester) async {
      await _openSheet(tester, ko);
      expect(_headers(tester), kCategoryIconGroups);
      // 표(yaml)는 " · " 를 보통 띄어쓰기로, 화면 문구(arb)는 앞 낱말에 붙인 U+00A0 꼴로 둔다(groo-design #326)
      expect(_cellNames(tester), [
        for (final i in kCategoryIcons) i.name.split(' · ').join('\u00a0· '),
      ]);
    });

    testWidgets('찾기 — "커피" → 커피 · 원두, "월세" → 집, lucide 이름 "coffee" 도 그대로', (
      tester,
    ) async {
      await _openSheet(tester, ko);
      await _search(tester, '커피');
      expect(_cellNames(tester), ['커피', '원두']);
      await _search(tester, '월세');
      expect(_cellNames(tester), ['집']);
      await _search(tester, 'coffee');
      expect(_cellNames(tester), ['커피']);
    });

    testWidgets('트리거 값 — 저축 목표의 돼지저금통은 "저금"', (tester) async {
      await _trigger(tester, ko, 'piggy-bank');
      expect(find.text('저금'), findsOneWidget);
    });
  });
}
