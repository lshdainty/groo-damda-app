import 'package:flutter/widgets.dart';

/// 두 단계 시트의 초점이 어디 있는지 — 단계 제목 자리([PStepFocus])면 'title', 아니면 초점 자리 안 첫 글.
/// 단계 초점 시험(bottom-sheet.md "초점 · 뒤로 가기")이 함께 쓴다.
String focusedStepLabel() {
  final node = FocusManager.instance.primaryFocus;
  if (node?.debugLabel == 'PStepTitle') return 'title';
  final ctx = node?.context;
  if (ctx == null) return '-';
  String? found;
  void visit(Element e) {
    final w = e.widget;
    if (found == null && w is Text)
      found = (w.data ?? w.textSpan?.toPlainText())?.replaceAll('\u2060', '');
    e.visitChildren(visit);
  }

  visit(ctx as Element);
  return found ?? '?';
}
