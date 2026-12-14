import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

/// 금 추가 시트가 돌려주는 것 — 고른 금현물 상품([product]) 또는 직접 입력([manual]).
class GoldPick {
  const GoldPick.product(StockMasterItem this.product) : manual = false;
  const GoldPick.manual() : product = null, manual = true;

  final StockMasterItem? product;
  final bool manual;
}

/// 금 추가 — 보유 칸의 [금 추가] 단추가 여는 고르기 시트. KRX 금시장 두 상품(금 99.99_1Kg · 미니금 99.99_100g)을 목록 API
/// (`GET /stocks?marketCode=KRX_GOLD`)로 받아 줄로 보이고, 맨 아래 "직접 입력" 줄은 늘 둔다 — 금 시세 연결이 없거나 상품을
/// 못 받아도 금을 적을 수 있다. 줄을 누르면 시트가 닫히고 [GoldPick] 이 돌아온다(취소하면 null).
///
/// [excludeSymbols] — 이미 연동 줄로 담은 상품은 뺀다(주식의 종목 추가 시트와 같다). [linkable] 은 고른 상품을 시세 × g 로
/// 평가할 수 있나(금 시세 연결) — 상품 줄 설명이 그에 따라 "시세 × 수량(g)으로 평가해요" · "평가액을 직접 입력해요" 로 갈린다.
Future<GoldPick?> showGoldAddPicker(
  BuildContext context, {
  required Set<String> excludeSymbols,
  required bool linkable,
}) {
  return PBottomSheet.show<GoldPick>(
    context,
    builder: (sheetContext) {
      final l = AppLocalizations.of(sheetContext);
      return PBottomSheetContent(
        title: l.assetHoldingAddGold,
        closeLabel: l.actionClose,
        flushBody: true,
        body: GoldAddBody(excludeSymbols: excludeSymbols, linkable: linkable),
      );
    },
  );
}

/// 금 추가 시트 본문 — 상품 줄(받는 중 스켈레톤 · 실패 + 다시 시도) + 직접 입력 줄.
class GoldAddBody extends ConsumerWidget {
  const GoldAddBody({
    super.key,
    required this.excludeSymbols,
    required this.linkable,
  });

  final Set<String> excludeSymbols;
  final bool linkable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(goldProductsProvider);

    // 직접 입력 — 상품을 못 받아도 · 시세 연결이 없어도 늘 남는다(수동 금 줄: 이름 · 평가액을 직접 적는다)
    final manualRow = PListButtonItem(
      key: const ValueKey('gold-add-manual'),
      title: l.assetGoldManualTitle,
      detail: l.assetGoldManualDetail,
      prefix: const Icon(LucideIcons.plus),
      onTap: () => PBottomSheet.of(context).close(const GoldPick.manual()),
    );

    final Widget products;
    if (async.hasValue) {
      final items = [
        for (final s in async.requireValue)
          if (!excludeSymbols.contains(s.symbol)) s,
      ];
      products = PList(
        semanticLabel: l.assetHoldingAddGold,
        children: [
          for (final s in items)
            PListButtonItem(
              key: ValueKey('gold-product-${s.symbol}'),
              // 상품 이름은 언어별 마스터 이름(앱 언어 순서 — 보유 줄 · 상세와 같은 함수)
              title: pickStockName(
                nameKr: s.nameKr,
                nameEn: s.nameEn,
                symbol: s.symbol,
              ),
              detail: linkable
                  ? l.assetGoldProductLinkedDetail
                  : l.assetGoldProductManualDetail,
              onTap: () => PBottomSheet.of(context).close(GoldPick.product(s)),
            ),
          manualRow,
        ],
      );
    } else if (async.loadFailed) {
      // 실패는 "상품 없음" 이 아니다 — 그 자리 실패 + [다시 시도]. 다시 받는 동안에도 안내를 두고 버튼만 로딩이다.
      // 직접 입력 줄은 아래에 남긴다(주식 종목 추가 시트가 실패에도 직접 추가 줄을 남기는 것과 같다)
      products = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PSpacing.globalGutter,
            ),
            child: PResultSection(
              key: const ValueKey('gold-products-failure'),
              kind: PResultKind.failure,
              size: PResultSize.medium,
              title: l.assetGoldProductsFailed,
              description: l.dashFailDesc,
              primaryAction: PResultAction(
                label: l.actionRetry,
                loading: async.loadRetrying,
                onPressed: () => ref.invalidate(goldProductsProvider),
              ),
            ),
          ),
          PList(semanticLabel: l.assetHoldingAddGold, children: [manualRow]),
        ],
      );
    } else {
      // 처음 받는 중 — 상품 줄 둘의 자리(제목 · 설명 글 줄)만 스켈레톤, 직접 입력 줄은 바로 누를 수 있다
      products = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          loadingRegionWithText(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 2; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PSpacing.globalGutter,
                      vertical: PSpacing.x3,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: PSpacing.x1,
                      children: [
                        PSkeleton.text(PTypography.t5, width: 140),
                        PSkeleton.text(PTypography.t3, width: 180),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          PList(semanticLabel: l.assetHoldingAddGold, children: [manualRow]),
        ],
      );
    }
    return products;
  }
}
