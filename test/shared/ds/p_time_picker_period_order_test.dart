// 시각 칸 글의 오전 · 오후 자리(International v106 · CLDR) — ko "오후 10:07", en "10:07 PM". 거래 입력의 날짜 · 시각 칸 · 일정 폼의
// 시작 · 종료 조각 · 일정 상세가 모두 formatTimeValue + PTimePickerLabels.of(context) 를 쓰고, 조각 이름(낭독)도 같은 글이다.
// QA 앱 238 — en 거래 입력에 "Tue, Dec 15  PM 10:07" 이 나왔다(오전 · 오후가 앞).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';

Future<PTimePickerLabels> _labels(WidgetTester tester, {String? lang}) async {
  late PTimePickerLabels out;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: lang == null
          ? null
          : AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: lang == null ? null : Locale(lang),
      home: Builder(
        builder: (c) {
          out = PTimePickerLabels.of(c);
          return const SizedBox();
        },
      ),
    ),
  );
  return out;
}

void main() {
  testWidgets('영어 — 시각 뒤에 AM · PM(CLDR h:mm a)', (tester) async {
    final en = await _labels(tester, lang: 'en');
    String f(int h, int m) => formatTimeValue(PTimeValue(h, m), labels: en);
    expect(f(22, 7), '10:07\u00A0PM');
    expect(f(0, 0), '12:00\u00A0AM');
    expect(f(9, 5), '9:05\u00A0AM');
    expect(f(12, 0), '12:00\u00A0PM');
    expect(f(23, 55), '11:55\u00A0PM');
    expect(formatTimeValue(null, labels: en), '');
  });

  testWidgets('한국어 — 오전 · 오후가 시각 앞(a h:mm), 그대로', (tester) async {
    final ko = await _labels(tester, lang: 'ko');
    String f(int h, int m) => formatTimeValue(PTimeValue(h, m), labels: ko);
    expect(f(22, 7), '오후 10:07');
    expect(f(0, 0), '오전 12:00');
    expect(f(9, 5), '오전 9:05');
    expect(f(12, 0), '오후 12:00');
  });

  testWidgets('로케일이 없는 호스트 — 한국어 한 벌로 돌아간다', (tester) async {
    final none = await _labels(tester);
    expect(formatTimeValue(const PTimeValue(22, 7), labels: none), '오후 10:07');
    expect(formatTimeValue(const PTimeValue(22, 7)), '오후 10:07');
  });
}
