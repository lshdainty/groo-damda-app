// 관측 리포트 "못다 켠 별" — 남은 할 일이 없을 때, 모은 날만 "오늘 하늘의 별을 모두 켰어요"(QA 12-25 안드 A6 · 웹 F6).
// 못 모은 오늘(0/5)은 "남은 할 일이 없어요." — 디자인시스템 판정.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/constellation/application/constellation_providers.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/features/constellation/presentation/forest_report_screen.dart';

import '../todo/todo_test_support.dart';
import '../../support/plain_text.dart';

const _allLit = '오늘 하늘의 별을 모두 켰어요. 남은 별빛은 내일 밤으로!';
const _noneLeft = '남은 할 일이 없어요.';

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
  testWidgets('모은 날 + 남은 할 일 0 → "별을 모두 켰어요"', (tester) async {
    await pumpApp(
      tester,
      const ForestReportScreen(),
      overrides: _ov(constToday(collected: true, points: 5)),
    );
    expect(findText(_allLit), findsOneWidget);
    expect(findText(_noneLeft), findsNothing);
  });

  testWidgets('못 모은 오늘(0/5) + 남은 할 일 0 → "남은 할 일이 없어요."', (tester) async {
    await pumpApp(
      tester,
      const ForestReportScreen(),
      overrides: _ov(constToday(collected: false, points: 0)),
    );
    expect(findText(_noneLeft), findsOneWidget);
    expect(findText(_allLit), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en — 못 모은 오늘은 "No to-dos left."', (tester) async {
    await pumpApp(
      tester,
      const ForestReportScreen(),
      locale: 'en',
      overrides: _ov(constToday(collected: false, points: 0)),
    );
    expect(findText('No to-dos left.'), findsOneWidget);
    expect(findTextContaining('You lit every star'), findsNothing);
  });
}
