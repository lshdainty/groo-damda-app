import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chart/p_chart.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

/// 12개월 순자산 추이 — ds 선 차트. **영역 채움 없이 선 + 데이터 점마다 점**(I-05 57, 사용자 고침 — chart.md 선 줄
/// "점이 적은 추이는 선 + 점도 된다"). 점은 지름 6 · 계열 색 · 테두리 없음(이 화면 값), 가리킨 점은 스펙 그대로.
///
/// 눈금 글자는 "400만" 로 줄이고 툴팁은 원까지(빼기 U+2212). 접근성은 차트 이름 + 표로 보기(03E-004b).
/// 이 차트만 제 쿼리로 불러오고 제 자리에서 실패한다(62) — 실패하면 이 자리에서 다시 시도한다.
class NetWorthChart extends ConsumerWidget {
  const NetWorthChart({
    super.key,
    this.height = 140,
    this.months = defaultMonths,
  });

  /// 자산 화면이 그리는 개월 수 — 당겨서 새로 고침이 같은 추이를 기다린다.
  static const int defaultMonths = 12;

  final double height;
  final int months;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final trendAsync = ref.watch(netWorthTrendProvider(months));
    final masked = ref.watch(hideCardProvider('asset.netWorth'));

    final points = trendAsync.value;
    if (points == null) {
      if (trendAsync.hasError) {
        return BudgetFailure(
          title: l.assetLoadFailedTrend,
          retrying: trendAsync.isLoading,
          onRetry: () => ref.invalidate(netWorthTrendProvider(months)),
        );
      }
      // 불러오는 중 — 차트 높이 그대로(옛 화면 전체 게이트가 아니라 이 자리만)
      return loadingRegion(PSkeleton(height: height));
    }
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            keepAll(l.assetTrendEmpty),
            semanticsLabel: l.assetTrendEmpty,
            textAlign: TextAlign.center,
            style: PTypography.t4.copyWith(color: c.fgNeutralSubtle),
          ),
        ),
      );
    }

    String won(num v) => masked ? kHideMask : formatWon(v);
    // 날짜 규칙 — 월은 앞 0 을 채우지 않고, 해가 바뀌는 첫 눈금에만 해를 붙인다(통계와 같은 규칙)
    final labels = monthTicks([
      for (final p in points) (year: p.year, month: p.month),
    ]);
    final latest = won(points.last.netWorth);
    final name = l.assetChartNetWorthName(latest);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PLineChart(
          label: name,
          height: height,
          categories: labels,
          // 연도는 보이는 눈금 기준 — 해가 바뀌는 칸이 건너뛰기로 빠지면 다음 보이는 눈금이 이어받는다
          xTicks: monthAxisTicks([
            for (final p in points) (year: p.year, month: p.month),
          ]),
          area: false,
          dots: true,
          series: [
            PChartSeries(
              key: 'netWorth',
              label: l.assetNetWorth,
              color: PChartColor.blue,
              values: [for (final p in points) p.netWorth.toDouble()],
            ),
          ],
          // 가리면 눈금도 점 — 안 가리면 ds 기본(한 축은 한 단위)
          axisFormatter: masked ? (_) => kHideMask : null,
          valueFormatter: won,
        ),
        PChartDataTable(
          caption: name,
          columns: [
            PChartDataColumn(l.assetChartTableMonth),
            PChartDataColumn(l.assetNetWorth),
          ],
          rows: [
            for (var i = 0; i < points.length; i++)
              [labels[i], won(points[i].netWorth)],
          ],
        ),
      ],
    );
  }
}
