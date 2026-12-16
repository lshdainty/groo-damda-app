// 증감 낭독 문장 — 웹 · 앱이 같은 목록(test/fixtures/delta_sentence_cases.json, 웹 src/shared/ds/card/delta-sentence.cases.json)으로
// 맞춘다. 한국어는 자연스러운 어순 "지난달보다 11.78% 줄었어요" · "지난달과 같아요"(보이는 "▼ 11.78% 지난달 대비" 와 달라도 된다),
// 영어만 보이는 순서 "Down 11.78% vs. last month". 변화액은 문장 끝 괄호("지난달보다 4.56% 늘었어요(114,000원)").
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

PDeltaDirection _dir(String d) => switch (d) {
  'up' => PDeltaDirection.up,
  'down' => PDeltaDirection.down,
  _ => PDeltaDirection.flat,
};

void main() {
  final cases =
      (jsonDecode(
                File(
                  'test/fixtures/delta_sentence_cases.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>)['cases']
          as List<dynamic>;

  group('증감 낭독 — 웹 · 앱 같은 목록', () {
    for (final raw in cases) {
      final c = raw as Map<String, dynamic>;
      test('${c['lang']} ${c['key']} → "${c['expected']}"', () {
        final l10n = lookupAppLocalizations(Locale(c['lang'] as String));
        expect(
          deltaSentence(
            _dir(c['direction'] as String),
            c['value'] as String?,
            c['text'] as String?,
            basis: c['basis'] as String?,
            amount: c['amount'] as String?,
            l10n: l10n,
          ),
          c['expected'],
        );
      });
    }
  });

  testWidgets('값 뒤 괄호로 보이는 변화액(amountShown) — 보이는 글은 그대로, 읽기는 문장 끝 한 번', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: const Scaffold(
          body: PDelta(
            direction: PDeltaDirection.up,
            value: '4.56%',
            amount: '111,950원',
            amountShown: true,
            text: '지난달 대비',
            basis: '지난달',
          ),
        ),
      ),
    );
    final shown = tester.widget<Text>(
      find.byKey(const ValueKey('delta-value')),
    );
    expect(withoutJoiners(shown.data!), '▲ 4.56% (111,950원)');
    expect(find.bySemanticsLabel('지난달보다 4.56% 늘었어요(111,950원)'), findsOneWidget);
    expect(find.bySemanticsLabel('111,950원'), findsNothing);
    handle.dispose();
  });
}
