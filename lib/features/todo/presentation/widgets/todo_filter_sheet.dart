import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/todo/application/todo_providers.dart';
import 'package:groo_damda_app/features/todo/domain/todo.dart';
import 'package:groo_damda_app/features/todo/domain/todo_ledger.dart';
import 'package:groo_damda_app/features/todo/domain/todo_meta.dart';
import 'package:groo_damda_app/features/todo/domain/todo_tag.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

/// 폰 거르기 시트(I-10 23) — ds Bottom Sheet(고르기). 바깥 누름 · 끌어내림으로 닫힌다.
///
/// 바꾸는 즉시 목록에 걸린다 — [onApply] 가 그때그때 화면에 값을 넘긴다. 바닥은 [초기화](걸린 것이 없으면 막힘) · [완료](닫기).
/// 본문은 태그 칩 묶음 · 우선순위 칩 묶음 · "완료한 할 일 숨기기" 스위치 줄. 칩에 색 점을 달지 않는다.
///
/// 태그 칩은 시트가 태그 목록([todoTagListProvider])을 지켜보며 그린다 — 시트를 연 뒤에 응답이 와도 그 자리에서 다시 그리고,
/// 기다리는 동안은 칩 자리에 스켈레톤을 둔다(0 ~ 1초 틀만). [todos] 는 설정에 없는 태그 이름 · "태그 없음" 을 찾는 데 쓴다.
Future<void> showTodoFilterSheet(
  BuildContext context, {
  required TodoFilterState initial,
  required List<Todo> todos,
  required ValueChanged<TodoFilterState> onApply,
}) => PBottomSheet.show<void>(
  context,
  builder: (_) =>
      _TodoFilterSheet(initial: initial, todos: todos, onApply: onApply),
);

/// 거르기 시트의 태그 칩 — 설정 태그 차례 → 할 일에만 남은 이름 → "태그 없음"(그런 할 일이 있을 때만, 맨 뒤).
List<String> todoFilterTagChoices(List<TodoTag> server, List<Todo> todos) {
  final names = <String>[for (final t in server) t.tagName];
  var hasNone = false;
  for (final x in todos) {
    final key = todoTagOf(x);
    if (key == kTodoNoTagKey) {
      hasNone = true;
    } else if (!names.contains(key)) {
      names.add(key);
    }
  }
  return [...names, if (hasNone) kTodoNoTagKey];
}

class _TodoFilterSheet extends ConsumerStatefulWidget {
  const _TodoFilterSheet({
    required this.initial,
    required this.todos,
    required this.onApply,
  });

  final TodoFilterState initial;
  final List<Todo> todos;
  final ValueChanged<TodoFilterState> onApply;

  @override
  ConsumerState<_TodoFilterSheet> createState() => _TodoFilterSheetState();
}

class _TodoFilterSheetState extends ConsumerState<_TodoFilterSheet> {
  late TodoFilterState _f = widget.initial;

  void _set(TodoFilterState next) {
    setState(() => _f = next);
    widget.onApply(next);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // 태그 목록을 지켜본다 — 시트를 연 뒤 온 응답도 그린다. 아직 없으면 기다림(스켈레톤), 못 받았으면 할 일에 있는 이름만
    final server = ref.watch(todoTagListProvider);
    final allTags = server.hasValue || server.hasError
        ? todoFilterTagChoices(server.value ?? const [], widget.todos)
        : null;
    return PBottomSheetContent(
      title: l.expFilter,
      closeLabel: l.actionClose,
      flushBody: true,
      body: TodoFilterBody(filter: _f, allTags: allTags, onChanged: _set),
      footer: [
        PButton(
          label: l.actionReset,
          size: PButtonSize.large,
          variant: PButtonVariant.neutralWeak,
          onPressed: _f.active ? () => _set(TodoFilterState.empty) : null,
        ),
        PButton(
          label: l.actionDone,
          size: PButtonSize.large,
          onPressed: () => PBottomSheet.of(context).close(),
        ),
      ],
    );
  }
}

/// 거르기 본문 — 태그 · 우선순위 · 완료 숨기기. 시트가 쓰고, 넓은 화면의 필터 바(10-2)도 같은 묶음을 쓴다.
class TodoFilterBody extends StatelessWidget {
  const TodoFilterBody({
    super.key,
    required this.filter,
    required this.allTags,
    required this.onChanged,
  });

  final TodoFilterState filter;

  /// 태그 칩 — null 이면 태그 목록을 기다리는 중이다(칩 자리에 스켈레톤).
  final List<String>? allTags;
  final ValueChanged<TodoFilterState> onChanged;

  static Set<String> _toggle(Set<String> set, String key, bool on) {
    final next = {...set};
    on ? next.add(key) : next.remove(key);
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: PSpacing.globalGutter),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PListHeader(title: l.tdmFilterTag),
        pad(
          allTags == null
              // 기다리는 동안 — 칩 자리(칩 높이 · 알약 모서리)만 스켈레톤, 머리 글은 그대로(skeleton.md "틀은 먼저")
              ? loadingRegion(const _TagChipsSkeleton())
              : PChipGroup(
                  semanticLabel: l.tdmFilterTag,
                  children: [
                    for (final tag in allTags!)
                      PChipToggle(
                        // sentinel 은 문구로 바꿔 그린다 — 그대로 그리면 안 보이는 글자 하나가 칩 안에 남는다.
                        label: todoTagLabel(l, tag),
                        checked: filter.tags.contains(tag),
                        onChanged: (on) => onChanged(
                          filter.copyWith(tags: _toggle(filter.tags, tag, on)),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: PSpacing.x4),
        PListHeader(title: l.todoPriorityLabel),
        pad(
          PChipGroup(
            semanticLabel: l.todoPriorityLabel,
            children: [
              for (final p in kTodoPrios)
                PChipToggle(
                  label: todoPrioLabel(l, p.code),
                  checked: filter.prios.contains(p.code),
                  onChanged: (on) => onChanged(
                    filter.copyWith(prios: _toggle(filter.prios, p.code, on)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: PSpacing.x4),
        PList(
          children: [
            PListSwitchItem(
              title: l.tdmHideDone,
              checked: filter.hideDone,
              onChanged: (v) => onChanged(filter.copyWith(hideDone: v)),
            ),
          ],
        ),
      ],
    );
  }
}

/// 태그 칩 자리 — 칩(medium) 높이의 알약 셋, 칩 사이 8. 높이는 글자 크기를 따라 커지는 칩과 같다([chipHeight]).
class _TagChipsSkeleton extends StatelessWidget {
  const _TagChipsSkeleton();

  @override
  Widget build(BuildContext context) {
    final height = chipHeight(
      PChipSize.medium,
      MediaQuery.textScalerOf(context),
    );
    return Wrap(
      key: const ValueKey('todo-filter-tags-skeleton'),
      spacing: PSpacing.betweenChips,
      runSpacing: PSpacing.betweenChips,
      children: [
        for (final w in const [72.0, 88.0, 64.0])
          PSkeleton(width: w, height: height, radius: PSkeletonRadius.full),
      ],
    );
  }
}
