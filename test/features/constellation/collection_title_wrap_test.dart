// QA 12-25 F9 — 도감 머리(제목 "별자리 도감" + 모은 수 "4/89 collected")를 한 줄에 묶어 두어, 큰 글자 en 에서 모은 수가
// 자리를 다 차지하고 제목이 두 글자씩 세로로 쌓였다. 머리는 카드 · 목록 머리와 같은 PHeaderRow 로 — 모은 수가 머리 폭의 절반을
// 넘으면 제목 아래 줄 오른쪽 끝으로 내려간다(03-G 4A).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/features/constellation/presentation/collection_card.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

import '../../support/real_fonts.dart';

const _info = ConstellationInfo(
  rowId: 1,
  constellationKey: 'cass',
  name: '카시오페이아',
  nameEn: 'Cassiopeia',
  description: '밤하늘에서 W 자 모양으로 보이는 별자리예요.',
  descriptionEn: null,
  colorKey: 'blue',
  starCount: 5,
  starMapRaw:
      '{"pts":[[10,20],[30,35],[50,30],[70,50],[90,80]],"edges":[[0,1],[1,2],[2,3],[3,4]]}',
  sortOrder: 1,
);

Future<void> _pump(
  WidgetTester tester, {
  required String locale,
  required double width,
  required double scale,
}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(locale),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: CollectionCard(
            collection: ConstellationCollectionData(
              entries: [
                for (var i = 0; i < 89; i++)
                  CollectionEntry(
                    constellation: _info,
                    collectCount: i < 4 ? 1 : 0,
                    lastCollectedDate: null,
                  ),
              ].take(3).toList(),
              collectedKinds: 2,
              totalCollected: 2,
            ),
            todayKey: 'cass',
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadRealFonts);

  for (final loc in ['ko', 'en']) {
    for (final width in [320.0, 402.0]) {
      for (final scale in [1.0, 2.0, 3.12]) {
        testWidgets(
          '$loc · $width · 글자 ${(scale * 100).round()}% — 제목이 낱말 단위로만 꺾이고 모은 수는 화면 안',
          (tester) async {
            await _pump(tester, locale: loc, width: width, scale: scale);
            expect(tester.takeException(), isNull);
            final title = tester.getRect(
              find.byKey(const ValueKey('collection-title')),
            );
            final progress = tester.getRect(
              find.byKey(const ValueKey('collection-progress')),
            );
            expect(title.left, 24);
            expect(progress.right, lessThanOrEqualTo(width - 24 + 0.5));
            // 제목은 낱말 둘 — 세 줄 이하(낱말 하나가 줄보다 넓을 때만 그 낱말 안에서 꺾인다 — 320 · 312% en
            // "Constellation"). 두 글자씩 쌓이면 열 줄을 넘는다
            final line = 22 * scale;
            expect(title.height, lessThan(line * 3.5));
            if (scale == 1.0) {
              // 평소에는 한 줄 — 모은 수는 제목과 같은 줄 오른쪽 끝
              expect(progress.top, lessThan(title.bottom));
            }
          },
        );
      }
    }
  }
}
