import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

/// 고르기 시트 안 한 줄 — [value] 가 돌아온다.
class PickItem<T> {
  const PickItem({
    required this.value,
    required this.title,
    this.detail,
    this.prefix,
    this.enabled = true,
  });

  final T value;
  final String title;

  /// 막힌 줄이면 까닭을 말한다.
  final String? detail;

  /// 앞 붙이개 — 카테고리 타일.
  final Widget? prefix;
  final bool enabled;
}

/// 고르기 시트 안의 한 목록 — 누르면 바로 고르고 시트를 닫는다(웹 `pick-list.tsx`). 고른 줄은 오른쪽 체크 + selected.
/// 시트 본문은 [PBottomSheetContent] 의 `flushBody: true` 안에 둔다(줄이 제 좌우 24 를 갖는다).
///
/// 열 때 고른 줄을 스크롤 칸의 가운데로 둔다(끝 쪽 줄이면 칸 끝까지) — input-button.md "열면 고른 것이 보이게 스크롤합니다",
/// searchable-list.md "가운데로 스크롤". 처음 한 번뿐이다 — 열린 뒤 다시 옮기지 않고, 초점도 옮기지 않는다.
class PickList<T> extends StatefulWidget {
  const PickList({
    super.key,
    required this.label,
    required this.items,
    required this.selected,
  });

  final String label;
  final List<PickItem<T>> items;
  final T? selected;

  @override
  State<PickList<T>> createState() => _PickListState<T>();
}

class _PickListState<T> extends State<PickList<T>> {
  /// 열 때 고른 값의 줄 — 그 줄만 이 키를 갖는다(값이 바뀌어도 옮기지 않는다).
  late final T? _opened = widget.selected;
  final _openedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (_opened == null) return;
    // 시트 본문은 줄을 모두 만들어 두는 스크롤 상자라 첫 그림 뒤 바로 잴 수 있다. 시트가 열리는 중이라 움직임 없이 옮긴다
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerOpened());
  }

  void _centerOpened() {
    final object = _openedKey.currentContext?.findRenderObject();
    if (!mounted || object == null) return;
    final position = Scrollable.maybeOf(context)?.position;
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (position == null || viewport == null) return;
    position.jumpTo(
      viewport
          .getOffsetToReveal(object, 0.5)
          .offset
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PList(
      children: [
        for (final item in widget.items)
          PListButtonItem(
            key: _opened != null && item.value == _opened ? _openedKey : null,
            title: item.title,
            detail: item.detail,
            prefix: item.prefix,
            selected: widget.selected == item.value,
            suffix: widget.selected == item.value
                ? Icon(LucideIcons.check500, color: c.fgNeutral)
                : null,
            onTap: item.enabled
                ? () => PBottomSheet.of(context).close(item.value)
                : null,
          ),
      ],
    );
  }
}
