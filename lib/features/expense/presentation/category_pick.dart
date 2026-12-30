import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/category/presentation/category_tile.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/category_pick_groups.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/forms/pick_list.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

/// 카테고리 고르기 시트(I-20 C 19 — 폼 시트 위 고르기) — 고른 카테고리의 rowId 가 돌아온다. 다시 받는 중에는 Skeleton, 못 받으면
/// 시트 안 실패 Result Section + 다시 시도(앱 빨간 원문을 두지 않는다). 폼 줄 값은 그대로다.
Future<int?> showCategoryPickSheet(
  BuildContext context, {
  required String kind,
  required int? selectedRowId,
}) {
  return PBottomSheet.show<int>(
    context,
    builder: (sheetContext) {
      final l = AppLocalizations.of(sheetContext);
      return PBottomSheetContent(
        title: l.expCategory,
        closeLabel: l.actionClose,
        flushBody: true,
        scrollFog: true,
        body: CategoryPickBody(kind: kind, selectedRowId: selectedRowId),
      );
    },
  );
}

/// 카테고리 고르기 본문 — 거래 추가 · 수정, 반복, 프리셋, 거래 나누기가 모두 이 본문을 쓴다. 최상위마다 그 이름의 목록 제목 한
/// 묶음(사용자가 정한 차례) — 하위가 있으면 제목 아래 하위 줄들(최상위는 고를 수 없다 — 서버 `EXPENSE_CATEGORY_NOT_LEAF`),
/// 없으면 제목 아래 같은 이름의 줄 하나다. 묶음 나누기는 [categoryPickGroups]. 줄은 타일 40 + 이름, 누르면 바로 넣고 닫힌다.
class CategoryPickBody extends ConsumerWidget {
  const CategoryPickBody({
    super.key,
    required this.kind,
    required this.selectedRowId,
  });

  final String kind;
  final int? selectedRowId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final async = ref.watch(categoriesProvider);
    if (!async.hasValue) {
      // 실패면 실패 화면 — 다시 받는 동안은 실패를 그대로 두고 단추에 진행 원(skeleton.md:139). 처음 받는 중만 Skeleton
      if (async.loadFailed) {
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PSpacing.globalGutter,
          ),
          child: PResultSection(
            kind: PResultKind.failure,
            size: PResultSize.medium,
            title: l.presetCategoryLoadFailed,
            description: l.dashFailDesc,
            primaryAction: PResultAction(
              label: l.actionRetry,
              loading: async.loadRetrying,
              onPressed: () => ref.invalidate(categoriesProvider),
            ),
          ),
        );
      }
      return loadingRegionWithText(
        Column(
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PSpacing.globalGutter,
                  vertical: PSpacing.x3,
                ),
                child: Row(
                  spacing: PSpacing.x3,
                  children: [
                    const PSkeleton(
                      width: PListTile.size,
                      height: PListTile.size,
                      radius: PSkeletonRadius.r12,
                    ),
                    PSkeleton.text(PTypography.t5, width: 140),
                  ],
                ),
              ),
          ],
        ),
        bleed: true,
      );
    }

    final groups = categoryPickGroups(async.requireValue, kind);
    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PSpacing.globalGutter,
          vertical: PSpacing.x3,
        ),
        child: PText(
          l.presetNoCategoryOfKind,
          textAlign: TextAlign.center,
          style: PTypography.t4.copyWith(color: c.fgNeutralSubtle),
        ),
      );
    }

    // 묶음마다 목록 제목(머리말 3 — 시트 제목의 아래) + 줄. 제목이 아래 목록의 읽는 이름이라 목록에 이름을 따로 주지 않는다.
    // 둘째 묶음부터 제목 위를 16 늘린다(기본 8 + 16), 묶음 사이 선은 없다
    final blocks = <Widget>[
      for (final (i, group) in groups.indexed)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PListHeader(
              title: group.top.categoryName,
              headingLevel: 3,
              topInset: i == 0 ? null : PSpacing.x2 + PSpacing.x4,
            ),
            PickList<int>(
              label: group.top.categoryName,
              selected: selectedRowId,
              items: [
                for (final cat in group.items)
                  PickItem<int>(
                    value: cat.rowId,
                    title: cat.categoryName,
                    prefix: categoryTile(context, cat),
                  ),
              ],
            ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }
}
