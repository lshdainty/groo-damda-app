import 'package:flutter/widgets.dart';

/// 시트에서 고르는 중인 값(초안)을 쥔다 — 고르는 동안 칸 값은 그대로이고 "완료" 에 들어가는 시트(날짜 · 시각 · 달 · 기간 ·
/// 여럿 고르기)가 쓴다.
///
/// [PBottomSheet.show] 의 builder 는 화면 값(회전 · 테마 · 글자 크기)이 바뀔 때마다 다시 불린다. 고르는 값을 builder 안의
/// 지역 변수에 두면 다시 불릴 때 처음 값으로 돌아가 "완료" 가 옛 값을 넣는다(QA 12-25 A2). 값은 이 위젯의 State 에 두어
/// builder 가 다시 불려도 남는다. [initial] 은 처음 한 번만 읽는다.
class SheetDraft<T> extends StatefulWidget {
  const SheetDraft({super.key, required this.initial, required this.builder});

  final T initial;

  /// [draft] 는 지금 고른 값, [update] 로 바꾼다.
  final Widget Function(BuildContext context, T draft, ValueChanged<T> update)
  builder;

  @override
  State<SheetDraft<T>> createState() => _SheetDraftState<T>();
}

class _SheetDraftState<T> extends State<SheetDraft<T>> {
  late T _draft = widget.initial;

  void _update(T next) => setState(() => _draft = next);

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _draft, _update);
}
