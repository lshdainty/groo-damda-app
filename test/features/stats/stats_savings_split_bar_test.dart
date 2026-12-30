// 통계 › 저축률 카드의 지출 · 저축 나눔 막대 — 실제로 보이는 높이(8)와 비율대로의 폭. 조각이 자식 없는 색 상자라 Row 의
// 교차축(세로)을 채우지 않으면 높이 0 으로 접혀 보이지 않는다. 높이 8 은 웹 카드(`stats-savings-bar` h-[8px])와 같다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/mask_flags.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_trend_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

Future<void> _pump(WidgetTester tester, MaskFlags flags) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatsSavingsRateSection(
            period: StatsPeriod.thisMonth(DateTime(2026, 11, 17)),
            // 지출 35% · 저축 65%
            buckets: const [
              RangeMonthlyBucket(
                year: 2026,
                month: 11,
                totalIncome: 2000000,
                totalExpense: 700000,
              ),
            ],
            flags: flags,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 막대 조각 — 끝이 둥근 [color] 상자(범례 점은 원이라 빠진다).
Finder _piece(Color color) => find.byWidgetPredicate((w) {
  final deco = w is DecoratedBox ? w.decoration : null;
  return deco is BoxDecoration &&
      deco.shape == BoxShape.rectangle &&
      deco.color == color;
});

void main() {
  testWidgets('안 가리면 지출 · 저축 조각이 높이 8 로, 비율대로 보인다', (tester) async {
    await _pump(tester, const MaskFlags.cardOnly(false));
    final c = tester.element(find.byType(StatsSavingsRateSection)).colors;
    final spend = tester.getRect(_piece(c.fgCritical));
    final save = tester.getRect(_piece(c.fgBrand));
    expect(spend.height, 8);
    expect(save.height, 8);
    expect(save.left - spend.right, 2);
    expect(spend.width / (spend.width + save.width), closeTo(0.35, 0.01));
  });

  testWidgets('가리면 나눔 없이 빈 바탕 하나, 높이는 같은 8', (tester) async {
    await _pump(
      tester,
      const MaskFlags(
        card: false,
        expense: true,
        income: false,
        transfer: false,
      ),
    );
    final c = tester.element(find.byType(StatsSavingsRateSection)).colors;
    expect(_piece(c.fgCritical), findsNothing);
    expect(_piece(c.fgBrand), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey('savings-bar-track'))).height,
      8,
    );
  });
}
