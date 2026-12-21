import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/core/format/stock_name.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/stock_master_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/stock_market_label.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 종목 추가 시트가 돌려주는 것 — 검색에서 찾은 종목([found]) 또는 검색어 그대로 직접 추가([manualName]).
class StockPick {
  const StockPick.found(StockMasterItem this.found) : manualName = null;
  const StockPick.manual(String this.manualName) : found = null;

  final StockMasterItem? found;
  final String? manualName;
}

const _manual = '__manual__';

/// 종목 추가(I-17 20) — "종목 추가" 단추가 여는 검색 시트. 서버 검색은 마지막 입력 뒤 300ms 에 한 번.
///
/// 줄은 "고르면 그 종목을 더한다"(오른쪽 라디오는 Searchable List 줄의 모양 그대로). 이미 담은 연동 종목은 목록에서 빼고, 검색어가 있으면 맨 아래에
/// "'{검색어}' 직접 추가 — 평가액 입력" 줄이 선다. 고르면 시트가 닫히고 [StockPick] 이 돌아온다(취소하면 null).
Future<StockPick?> showStockAddPicker(
  BuildContext context, {
  required Set<String> excludeSymbols,
}) {
  final focus = FocusNode(debugLabel: 'stock search');
  return PBottomSheet.show<StockPick>(
    context,
    initialFocus: focus,
    fixedHeight: true,
    builder: (_) =>
        StockAddSheet(excludeSymbols: excludeSymbols, searchFocus: focus),
  ).whenComplete(focus.dispose);
}

class StockAddSheet extends ConsumerStatefulWidget {
  const StockAddSheet({
    super.key,
    required this.excludeSymbols,
    required this.searchFocus,
  });

  final Set<String> excludeSymbols;
  final FocusNode searchFocus;

  @override
  ConsumerState<StockAddSheet> createState() => _StockAddSheetState();
}

class _StockAddSheetState extends ConsumerState<StockAddSheet> {
  /// 친 대로의 검색어(직접 추가 줄에 쓴다)와 서버로 보낸 검색어(300ms 뒤).
  String _typed = '';
  String _sent = '';

  /// 마지막으로 받은 응답 — 다음 검색어를 받는 동안 1초까지 둔다(searchable-list.md 「서버 검색은 300ms 기다립니다」).
  List<StockMasterItem> _last = const [];

  /// 10초 실패 뒤 다시 시도한 횟수 — 기다리는 시계를 처음부터 다시 잰다.
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final query = _typed.trim();
    final async = ref.watch(stockSearchProvider(_sent));
    // 친 글자가 아직 안 나갔으면(마지막 입력 뒤 300ms — 한글 조합으로 글자가 바뀌는 것도 입력이다) 받는 중이다 — 지금
    // 보이는 응답은 옛 검색어의 것이라 "없음" 이 아니다. 입력이 멈추면 조합 중인 글자 그대로 보내고 받은 결과를 보인다
    final waiting = query != _sent.trim();
    final fresh = waiting ? null : async.value;
    if (fresh != null) _last = fresh;
    List<StockMasterItem> visible(List<StockMasterItem> all) => [
      for (final s in all)
        if (!widget.excludeSymbols.contains(s.symbol)) s,
    ].take(6).toList();
    final results = visible(fresh ?? const []);
    // 실패는 0건이 아니다 — 지금 검색어가 실패했으면 실패 갈래(다시 시도)를 보인다(searchable-list.md 실패).
    // 다시 시도하는 동안에도 실패 안내를 두고 버튼만 로딩이다(카드 상품 시트와 같다)
    final failed = !waiting && async.hasError && !async.hasValue;
    final retrying = failed && async.isLoading;
    final loading = !failed && fresh == null;

    // 검색어가 없으면 줄이 없다. 0건 안내가 먼저, 직접 추가 줄은 늘 맨 아래(I-17 20)
    final manualRow = PSearchableListItem(
      value: _manual,
      title: l.assetHoldingAddManual(query),
      prefix: const Icon(LucideIcons.plus, size: 20),
    );
    // 끝 흐림은 결과가 있을 때만(받는 동안 남긴 이전 결과 포함) — 0건 · 실패 안내 아래 직접 추가 줄만 남으면 흐림 없이
    // 스크롤만 한다. 키보드로 결과 자리가 짧아지면 직접 추가 줄이 아래 흐림에 덮인다(searchable-list.md 「끝 흐림은 결과에만」)
    Widget list(List<StockMasterItem> items) => PSearchableListResults(
      scrollFog: items.isNotEmpty,
      semanticLabel: l.assetHoldings,
      children: [
        for (final s in items)
          PSearchableListItem(
            value: '${s.marketCode}:${s.symbol}',
            title: pickStockName(
              nameKr: s.nameKr,
              nameEn: s.nameEn,
              symbol: s.symbol,
            ),
            detail:
                '${s.symbol}$metaSeparator${stockExchangeLabel(l, exchangeCode: s.exchangeCode, marketCode: s.marketCode)}',
          ),
        manualRow,
      ],
    );
    final previous = visible(_last);
    // 받는 동안 — 이전 결과가 있으면 1초까지만, 없으면 빈 자리, 1초가 넘으면 줄 스켈레톤 · 5초 글 · 10초 실패(0건 안내는 응답이
    // 0건일 때만)
    final List<Widget> body = query.isEmpty
        ? const []
        : loading
        ? [
            PSearchableListSkeleton(
              // 보낸 검색어마다 시계를 새로 잰다(1초 · 5초 · 10초)
              key: ValueKey('wait:$_sent#$_attempt'),
              // 줄 스켈레톤도 결과처럼 흐림을 건다(10초 실패로 바뀌면 걷는다)
              scrollFog: true,
              previous: previous.isEmpty ? null : list(previous),
              failure: PSearchableListError(
                title: l.assetSearchFailed,
                retryLabel: l.actionRetry,
                onRetry: () {
                  ref.invalidate(stockSearchProvider(_sent));
                  setState(() => _attempt++);
                },
              ),
            ),
          ]
        : [
            // 실패해도 손으로 더할 길(맨 아래 직접 추가 줄)은 남긴다(지시서 20)
            if (failed)
              PSearchableListError(
                title: l.assetSearchFailed,
                retryLabel: l.actionRetry,
                retrying: retrying,
                onRetry: () => ref.invalidate(stockSearchProvider(_sent)),
              )
            else if (results.isEmpty)
              PSearchableListEmpty(titleBuilder: (q) => l.assetSearchEmpty(q)),
            list(results),
          ];

    return PBottomSheetContent(
      title: l.assetAddStock,
      closeLabel: l.actionClose,
      flushBody: true,
      // 시트는 처음부터 90% 로 고정이고(fixedHeight) 본문이 남는 높이를 받는다 — 검색칸은 머리 아래에 붙고 결과만 스크롤한다
      body: PSearchableList(
        // 누르면 바로 더하는 목록 — 라디오 없음(17-1b Q4 = B)
        selectionMark: PSearchableListSelectionMark.off,
        focusNode: widget.searchFocus,
        query: _typed,
        onQueryChanged: (q) => setState(() => _typed = q),
        onSearch: (q) => setState(() => _sent = q),
        onValueChanged: (v) {
          if (v == _manual) {
            PBottomSheet.of(context).close(StockPick.manual(query));
            return;
          }
          // 받는 동안 1초까지 보이는 이전 결과도 고를 수 있다
          final s = [
            ...results,
            ...previous,
          ].where((r) => '${r.marketCode}:${r.symbol}' == v).firstOrNull;
          if (s != null) PBottomSheet.of(context).close(StockPick.found(s));
        },
        children: [
          PSearchableListInput(
            placeholder: l.assetHoldingSearchHint,
            semanticLabel: l.actionSearch,
          ),
          ...body,
        ],
      ),
    );
  }
}
