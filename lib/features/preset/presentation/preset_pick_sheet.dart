import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/preset/domain/expense_template.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/forms/search_match.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

/// 내역 추가 시트의 "프리셋 고르기"(I-20 C 20) 본문 — 칩 줄 끝 "모두 보기" 를 누르면 거래 시트 안 한 단계로 뜬다(I-21 21-2,
/// `add_tx_sheet.dart` 의 `_buildPresetAll`). 밑줄 검색칸(이름 · 기본 내역에서 찾는다) + 지금 종류의 프리셋 모두(사용 많은 순).
/// 줄은 프리셋 관리 목록과 같은 부품([PresetListRow])이다. 고르면 [PresetPickBody.onPick] — 채우고 내역으로 돌아오는 일은 부른
/// 쪽이 한다. "새 프리셋" 줄은 없다(폼 시트 위에 또 입력 폼을 띄울 수 없다).
///
/// 검색칸으로 거르는 고르기 목록이라 Searchable List 꼴이다(DESIGN.desk.md 「콤보박스」 — 긴 목록은 Searchable List,
/// searchable-list.md 「끝 흐림은 결과에만」) — 검색칸은 흐림 밖 위에 붙고, 결과만 스크롤하며 결과에 `overlayBody` 흐림을 건다.
/// 그러려면 높이가 정해진 자리여야 한다 — 부르는 쪽이 시트 본문 끝 흐림을 끄고 본문 높이를 다른 고르기 시트와 같은 셈
/// (`pickerBodyHeight`)으로 정해 준다. 높이가 정해지지 않은 자리면 검색칸 · 줄이 한 줄로 서고 바깥 스크롤이 함께 움직인다.
///
/// 줄은 `PSearchableListItem` 이 아니다 — 프리셋 줄은 오른쪽에 금액 열(suffix)을 두는데 Searchable List 줄에는 그 자리가
/// 없다(라디오만). 그래서 구조(고정 검색칸 + 결과만 스크롤 + 결과 흐림)만 같게 짠다.
class PresetPickBody extends ConsumerStatefulWidget {
  const PresetPickBody({
    super.key,
    required this.presets,
    required this.onPick,
  });

  /// 지금 종류의 프리셋 전부.
  final List<ExpenseTemplate> presets;

  /// 고르면 부른다 — 시트를 닫지 않는다(거래 시트 안 한 단계).
  final ValueChanged<ExpenseTemplate> onPick;

  @override
  ConsumerState<PresetPickBody> createState() => _PresetPickBodyState();
}

class _PresetPickBodyState extends ConsumerState<PresetPickBody> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _build(context, bounded: constraints.hasBoundedHeight),
    );
  }

  Widget _build(BuildContext context, {required bool bounded}) {
    final l = AppLocalizations.of(context);
    final catsAsync = ref.watch(categoriesProvider);
    final masked = ref.watch(hideCardProvider('etc.preset'));
    if (!catsAsync.hasValue) {
      // 검색칸이 없는 자리 — 높이가 정해져 있으면 넘칠 때 이 안에서 스크롤한다(큰 글자 · 키보드)
      final Widget state;
      if (catsAsync.loadFailed) {
        state = Padding(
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
              loading: catsAsync.loadRetrying,
              onPressed: () => ref.invalidate(categoriesProvider),
            ),
          ),
        );
      } else {
        state = loadingRegion(
          Column(
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PSpacing.globalGutter,
                    vertical: PSpacing.x3,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: PSpacing.x3,
                    children: [
                      const PSkeleton(
                        width: PListTile.size,
                        height: PListTile.size,
                        radius: PSkeletonRadius.r12,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: PSpacing.x1,
                          children: [
                            PSkeleton.text(PTypography.t5, width: 140),
                            PSkeleton.text(PTypography.t3, width: 100),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      }
      if (!bounded) return state;
      // 줄 스켈레톤은 결과 자리에 줄이 있는 것이라 결과처럼 끝 흐림을 건다 — 실패 안내에는 걸지 않는다(searchable-list.md
      // 「끝 흐림은 결과에만」)
      return catsAsync.loadFailed
          ? SingleChildScrollView(child: state)
          : PScrollFog(
              key: const ValueKey('preset-pick-skeleton'),
              use: PScrollFogUse.overlayBody,
              child: state,
            );
    }
    final categories = catsAsync.requireValue;
    final shown = [
      for (final p in widget.presets)
        if (_query.trim().isEmpty ||
            matchesSearch(
              p.templateName,
              _query,
              aliases: [if (p.merchant != null) p.merchant!],
            ))
          p,
    ]..sort((a, b) => (b.useCount ?? 0).compareTo(a.useCount ?? 0));
    final Widget results;
    if (shown.isEmpty) {
      // 검색 0건 — 결과 자리에 Result Section medium(result-section.md 「검색 0건」 — search-x · 버튼 없음, 제목은 검색어로
      // 만든다. 바뀌면 보조 기술이 한 번 읽는다). Searchable List 의 0건과 같은 글이다. 결과 자리 안이라 높이가 정해진 자리에서
      // 내용이 남는 높이보다 길면(큰 글자 · 키보드) 그 안에서 스크롤한다 — 검색칸은 위에 붙어 있다
      final empty = PResultSection(
        kind: PResultKind.empty,
        size: PResultSize.medium,
        icon: LucideIcons.searchX,
        title: l.assetSearchEmpty(_query.trim()),
      );
      results = bounded
          ? SingleChildScrollView(
              key: const ValueKey('preset-pick-empty'),
              child: empty,
            )
          : empty;
    } else {
      final list = PList(
        semanticLabel: l.presetPickTitle,
        children: [
          for (final p in shown)
            PresetListRow(
              key: ValueKey('preset-pick-${p.rowId}'),
              preset: p,
              category: p.categoryRowId == null
                  ? null
                  : categories
                        .where((x) => x.rowId == p.categoryRowId)
                        .firstOrNull,
              masked: masked,
              onTap: () => widget.onPick(p),
            ),
        ],
      );
      // 결과만 스크롤하고 그 위 · 아래에 시트 본문과 같은 끝 흐림(searchable-list.md 「끝 흐림은 결과에만」)
      results = bounded
          ? PScrollFog(
              key: const ValueKey('preset-pick-results'),
              use: PScrollFogUse.overlayBody,
              child: list,
            )
          : list;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 검색칸 — 흐림 밖 위에 붙는다. 머리 바로 아래 · 결과와 사이 8(searchable-list.yaml root.gap)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PSpacing.globalGutter,
            0,
            PSpacing.globalGutter,
            PSpacing.x2,
          ),
          child: PInput(
            variant: PInputVariant.underline,
            placeholder: l.presetSearch,
            semanticLabel: l.presetSearch,
            prefixIcon: LucideIcons.search,
            clearable: true,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        bounded ? Flexible(child: results) : results,
      ],
    );
  }
}
