import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/bottom_sheet/bottom_sheet_parts.dart'
    show PHeaderActionBleed;
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart'
    show kTextButtonPaddingX;

/// 폼 시트 안 한 단계의 머리 오른쪽 "완료" — 친 글을 넣고 줄 칸으로 돌아간다(I-09 29 · I-20 C 19). 닫기 원 자리에 선다
/// ([PBottomSheetContent.headerAction] 에 넣고 `showCloseButton: false`). 끝 블리드 14 — 글자 끝이 화면 여백 24 에 선다
/// ([PHeaderActionBleed], Card 머리 글 동작과 같다). 폭은 글 그대로다 — 시트 머리가 그 폭을 제목 옆에 비우고, 큰 글자에서 제목 줄의
/// 절반을 넘거나 제목의 가장 긴 낱말이 옆에 들지 않으면 제목 아래 줄 오른쪽 끝으로 내린다.
class StepDoneButton extends StatelessWidget implements PHeaderActionBleed {
  const StepDoneButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  /// 끝 블리드 14 — 글 버튼의 안쪽 여백만큼 바깥으로 내어 글자 끝이 화면 여백 24 에 선다(Card 머리 글 동작과 같다).
  @override
  double get headerActionBleed => kTextButtonPaddingX;

  @override
  Widget build(BuildContext context) {
    return PButton(
      label: label,
      variant: PButtonVariant.ghost,
      ghostColor: PButtonGhostColor.neutral,
      size: PButtonSize.small,
      onPressed: onPressed,
    );
  }
}
