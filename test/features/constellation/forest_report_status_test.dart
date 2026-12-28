// 관측 리포트 관측 결과 — 오늘 목표를 다 채워 모았으면 밤하늘 화면과 같은 출처(오늘 하늘의 collected)로
// "수집!" 이다. 진행 중이 아니다(QA 12-25 안드 A7 · iOS 판단 필요 5 · 웹 F7).
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/features/constellation/application/constellation_providers.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/features/constellation/presentation/forest_report_screen.dart';

import '../todo/todo_test_support.dart';
import '../../support/plain_text.dart';

List<Override> _ov(ConstellationToday sky) => [
  ...todoOverrides(sky: sky),
  constellationCollectionProvider.overrideWith(
    (ref) async => const ConstellationCollectionData(
      entries: [],
      collectedKinds: 0,
      totalCollected: 0,
    ),
  ),
];

void main() {
  testWidgets('오늘 모았으면(5/5) "수집!" — "진행 중" 이 아니다', (tester) async {
    await pumpApp(
      tester,
      const ForestReportScreen(),
      overrides: _ov(constToday(collected: true, points: 5)),
    );
    expect(findText('카시오페이아 수집!'), findsOneWidget);
    expect(findTextContaining('진행 중'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('오늘 아직 못 모았으면 "n/m 진행 중"', (tester) async {
    await pumpApp(
      tester,
      const ForestReportScreen(),
      overrides: _ov(constToday(collected: false, points: 3)),
    );
    expect(findText('카시오페이아 3/5 진행 중'), findsOneWidget);
    expect(findTextContaining('수집!'), findsNothing);
  });

  testWidgets('en — 모았으면 "collected!"', (tester) async {
    // 별자리 이름 언어는 앱이 MaterialApp builder 에서 맞추는 Intl 기본 로케일을 따른다
    Intl.defaultLocale = 'en';
    addTearDown(() => Intl.defaultLocale = null);
    await pumpApp(
      tester,
      const ForestReportScreen(),
      locale: 'en',
      overrides: _ov(constToday(collected: true, points: 5)),
    );
    expect(findText('Cassiopeia collected!'), findsOneWidget);
    expect(findTextContaining('in progress'), findsNothing);
  });
}
