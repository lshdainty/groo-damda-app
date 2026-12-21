// PSliderSkeleton — slider.md "값을 받는 동안"(groo-design #324). 트랙 + 손잡이 전체가 값 조각 하나(손잡이 높이 20 × 트랙 폭,
// 모서리 full)이고, 양 끝 표식은 글 그대로, 자리(말풍선 자리 · 손잡이 줄 44 · 표식 줄)는 PSlider 와 같다 — 값이 와도 밀리지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/slider/p_slider.dart';

import '../../support/plain_text.dart';

Widget _app(Widget child) => MaterialApp(
  theme: GrooTheme.light(),
  locale: const Locale('ko'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 342, child: child),
    ),
  ),
);

void main() {
  for (final bubble in [true, false]) {
    testWidgets(
      'bubbleSpace $bubble — PSlider 와 같은 높이 · 조각 하나 342 × 20 알약 · 양 끝 표식 글',
      (tester) async {
        await tester.pumpWidget(
          _app(
            PSlider(
              value: 70,
              min: 50,
              max: 100,
              step: 5,
              label: '기준',
              bubbleSpace: bubble,
              formatValue: (v) => '${v.round()}%',
              onChanged: (_) {},
            ),
          ),
        );
        final real = tester.getSize(find.byType(PSlider));
        final realMarkers = tester.getRect(
          find.byKey(const ValueKey('slider-markers')),
        );

        await tester.pumpWidget(
          _app(
            PSliderSkeleton(
              markers: const ['50%', '100%'],
              bubbleSpace: bubble,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1200));
        expect(tester.getSize(find.byType(PSliderSkeleton)), real);
        expect(
          tester.getRect(find.byKey(const ValueKey('slider-markers'))),
          realMarkers,
        );
        final mark = find.byKey(const ValueKey('slider-skeleton'));
        expect(mark, findsOneWidget);
        expect(tester.getSize(mark), const Size(342, 20));
        expect(tester.widget<PSkeleton>(mark).radius, PSkeletonRadius.full);
        // 조각은 손잡이 줄 44 의 가운데
        final control = tester.getRect(
          find.byKey(const ValueKey('slider-skeleton-control')),
        );
        expect(control.height, 44);
        expect(tester.getCenter(mark).dy, control.center.dy);
        expect(findText('50%'), findsOneWidget);
        expect(findText('100%'), findsOneWidget);
        // 손잡이가 없다 — 슬라이더 노드 · 포커스가 없다
        expect(
          find.descendant(
            of: find.byType(PSliderSkeleton),
            // 조각의 보이기 상자(Visibility)가 두는 ExcludeFocus 의 Focus 는 포커스를 받지 않는다
            matching: find.byWidgetPredicate(
              (w) => w is Focus && w.canRequestFocus != false,
            ),
          ),
          findsNothing,
        );
      },
    );
  }
}
