import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/asset/presentation/pickers/picker_sheet.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/presentation/card_fee_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/image_frame/p_card_art.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 카드 상품 고르기(I-17 19) — 칸의 Input Button 이 여는 검색 시트.
///
/// 서버 검색은 마지막 입력 뒤 300ms 에 한 번(Searchable List 의 `onSearch`), 요청은 시트를 열 때 시작한다. [cardType] 은 고른
/// 종류(`CREDIT` · `CHECK`)로 거른다. 검색칸 바로 아래 스위치 줄이 단종 카드를 목록에 넣고 뺀다(누르면 목록이 바로 바뀐다).
/// 돌려주는 값은 고른 상품이다(취소하면 null).
Future<CardCatalogSummary?> showCardProductPicker(
  BuildContext context, {
  required String cardType,
  required int? currentRowId,
}) {
  final focus = FocusNode(debugLabel: 'card search');
  return PBottomSheet.show<CardCatalogSummary>(
    context,
    initialFocus: focus,
    builder: (_) => CardProductSheet(
      cardType: cardType,
      currentRowId: currentRowId,
      searchFocus: focus,
    ),
  ).whenComplete(focus.dispose);
}

class CardProductSheet extends ConsumerStatefulWidget {
  const CardProductSheet({
    super.key,
    required this.cardType,
    required this.currentRowId,
    required this.searchFocus,
  });

  final String cardType;
  final int? currentRowId;
  final FocusNode searchFocus;

  @override
  ConsumerState<CardProductSheet> createState() => _CardProductSheetState();
}

class _CardProductSheetState extends ConsumerState<CardProductSheet> {
  /// 친 대로의 검색어와 서버로 보낸 검색어 — 보낸 쪽은 마지막 입력 뒤 300ms 에 한 번 바뀐다.
  String _typed = '';
  String _sent = '';
  bool _includeDiscontinued = false;

  /// 마지막으로 받은 응답 — 다음 응답을 받는 동안 1초까지 둔다(searchable-list.md 「서버 검색은 300ms 기다립니다」).
  List<CardCatalogSummary> _last = const [];

  /// 10초 실패 뒤 다시 시도한 횟수 — 기다리는 시계를 처음부터 다시 잰다.
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final key = defaultCardSearchKey(
      keyword: _sent.trim().isEmpty ? null : _sent.trim(),
      cardType: widget.cardType,
      includeDiscontinued: _includeDiscontinued ? true : null,
      page: 0,
      size: 40,
    );
    final async = ref.watch(cardCatalogPageProvider(key));
    // 친 글자가 아직 안 나갔으면(마지막 입력 뒤 300ms — 한글 조합으로 글자가 바뀌는 것도 입력이다) 받는 중이다 — 지금
    // 보이는 응답은 옛 검색어의 것이라 "없음" 이 아니다
    final waiting = _typed.trim() != _sent.trim();
    final fresh = waiting ? null : async.value?.content;
    if (fresh != null) _last = fresh;
    // 실패는 0건이 아니다 — 지금 검색어가 실패했으면 실패 갈래(다시 시도). 다시 시도하는 동안에도 안내를 두고 버튼만 로딩이다
    final failed = !waiting && async.hasError && !async.hasValue;

    Widget list(List<CardCatalogSummary> items) => PSearchableListResults(
      scrollFog: true,
      semanticLabel: l.assetCardProduct,
      children: [
        for (final c in items)
          PSearchableListItem(
            value: '${c.rowId}',
            title: c.cardName,
            prefix: PCardArt(
              issuer: c.company?.name ?? '',
              name: c.cardName,
              image: c.imgUrl != null && c.imgUrl!.isNotEmpty
                  ? NetworkImage(c.imgUrl!)
                  : null,
              width: 56,
            ),
            detailChild: _Detail(item: c),
          ),
      ],
    );

    final Widget result;
    if (failed) {
      result = PSearchableListError(
        title: l.assetSearchFailed,
        retryLabel: l.actionRetry,
        retrying: async.isLoading,
        onRetry: () => ref.invalidate(cardCatalogPageProvider(key)),
      );
    } else if (fresh == null) {
      // 받는 동안 — 이전 결과가 있으면 1초까지만, 없으면 빈 자리, 1초가 넘으면 줄 스켈레톤 · 5초 글 · 10초 실패.
      // 보낸 질의(검색어 · 단종 포함)마다 시계를 새로 잰다
      result = PSearchableListSkeleton(
        key: ValueKey('wait:$key#$_attempt'),
        prefix: PSearchableListSkeletonPrefix.cardArt,
        previous: _last.isEmpty ? null : list(_last),
        failure: PSearchableListError(
          title: l.assetSearchFailed,
          retryLabel: l.actionRetry,
          onRetry: () {
            ref.invalidate(cardCatalogPageProvider(key));
            setState(() => _attempt++);
          },
        ),
      );
    } else if (fresh.isEmpty) {
      // 0건 안내는 지금 검색어의 응답이 실제로 0건일 때만
      result = PSearchableListEmpty(
        titleBuilder: (q) => l.assetSearchEmpty(q),
        description: l.assetCardEmptyHint,
      );
    } else {
      result = list(fresh);
    }
    final shown = fresh ?? _last;

    return PBottomSheetContent(
      title: l.assetPickCardTitle,
      closeLabel: l.actionClose,
      flushBody: true,
      // 내용만큼 서고 시트가 낼 수 있는 높이에서 멈춘다(bottom-sheet.md — 0건 · 적은 결과에서 빈 시트가 90% 로 서지 않는다)
      body: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: pickerBodyHeight(context, title: l.assetPickCardTitle),
        ),
        child: PSearchableList(
          focusNode: widget.searchFocus,
          defaultValue: widget.currentRowId?.toString(),
          onQueryChanged: (q) => setState(() => _typed = q),
          onSearch: (q) => setState(() => _sent = q),
          onValueChanged: (v) {
            // 받는 동안 1초까지 보이는 이전 결과도 고를 수 있다
            final picked = shown.where((c) => '${c.rowId}' == v).firstOrNull;
            if (picked != null) PBottomSheet.of(context).close(picked);
          },
          children: [
            PSearchableListInput(
              placeholder: l.assetCardSearchHint,
              semanticLabel: l.actionSearch,
            ),
            // 단종 카드도 보기 — 누르면 목록이 바로 바뀐다(Switch)
            PListSwitchItem(
              title: l.assetIncludeDiscontinued,
              checked: _includeDiscontinued,
              onChanged: (v) => setState(() => _includeDiscontinued = v),
            ),
            result,
          ],
        ),
      ),
    );
  }
}

/// 설명 줄 — "{발급사} · {신용 | 체크} · 연회비 {금액}원"(정보가 없으면 연회비를 뺀다) + 단종이면 끝에 배지(흐리게 하지 않는다).
class _Detail extends StatelessWidget {
  const _Detail({required this.item});

  final CardCatalogSummary item;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // 연회비 정보가 아예 없으면(annualFee == null) 목록에서 생략한다 — 정보가 있으면 금액이든 "무료"든 보인다
    final fee = item.annualFee == null
        ? ''
        : ' · ${l.assetAnnualFee} ${cardFeeValue(l, item.annualFee, preferLabel: false)}';
    final kind = item.cardType == 'CREDIT'
        ? l.assetCardShortCredit
        : l.assetCardShortCheck;
    final text = '${item.company?.name ?? '—'} · $kind$fee';
    return Wrap(
      spacing: PSpacing.x1_5,
      runSpacing: PSpacing.x0_5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(keepAll(text)),
        if (item.isDiscontinued == 'Y') PBadge(label: l.assetDiscontinued),
      ],
    );
  }
}
