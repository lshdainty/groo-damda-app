import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input_button/p_input_button.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 시트 안 한 단계로 뜨는 검색 자리의 높이 — 시트가 낼 수 있는 높이에서 머리 · 본문 안쪽 여백을 뺀 만큼(내역 추가 시트의
/// "프리셋 모두 보기"). 따로 여는 검색 시트는 `PBottomSheet.show(fixedHeight: true)` 로 열어 본문이 남는 높이를 그대로 받으므로
/// 이 셈을 쓰지 않는다 — 시트 안 한 단계는 시트를 고정 높이로 열 수 없어 같은 높이를 여기서 잰다(검색 시트는 90% 고정 —
/// 거르기 · 받는 중 · 0건 · 실패 동안 높이를 바꾸지 않는다). 부르는 쪽은 본문을 이 높이로 고정한다(`SizedBox`).
///
/// 검색칸이 머리 아래에 붙고 결과만 스크롤하려면 본문 높이가 정해져 있어야 한다(searchable-list.md 「끝 흐림은 결과에만」).
/// 이 높이가 시트가 실제로 내주는 자리보다 크면 시트 본문(바깥 스크롤)이 그 차이만큼 스크롤하게 되고, 검색칸이 그 안에 있어
/// 결과와 함께 밀려 올라간다(QA app3131 Android — 키보드가 올라온 폰에서 위 안전 영역 + 16 만큼 넘쳐 검색칸이 사라지고, 그 뒤로는
/// 보이는 자리가 다 결과 목록이라 아래로 끌어도 돌아오지 않았다). 그래서 시트와 같은 셈으로 뺀다 —
/// - 시트 높이 한도: 화면 90%, 키보드가 올라오면 그 위 · 위 안전 영역 아래까지(시트 라우트와 같은 식). 아래 안전 영역은 시트가 더한다
/// - 머리: 위 24 + 제목(t8 · 700 — 글자 배율 · 줄바꿈 그대로 잰다, 오른쪽 닫기 자리 40 · 왼쪽 ← 자리를 뺀 폭) + 아래 12
/// - 본문 안쪽: 위 4 · 아래 16(바닥 · 끝 흐림 없는 본문 — [PBottomSheetContent])
///
/// [title] 은 시트 제목 그대로다. [back] 은 머리에 ← 가 있는 단계(제목이 그만큼 좁아 줄을 더 바꿀 수 있다).
double pickerBodyHeight(
  BuildContext context, {
  required String title,
  bool back = false,
}) {
  final media = MediaQuery.of(context);
  final screen = media.size.height;
  final avail = math.min(
    screen * kBottomSheetMaxHeightFactor,
    screen - media.viewInsets.bottom - media.viewPadding.top,
  );
  final safeBottom = math.max(
    0.0,
    media.viewPadding.bottom - media.viewInsets.bottom,
  );
  // 좌우 안전 영역은 다 뺀다 — 폭을 좁게 잡으면 제목이 높게 재여 본문이 작아지는 쪽(넘치지 않는 쪽)으로 틀린다
  final titleWidth =
      math.min(
        media.size.width - media.padding.horizontal,
        kBottomSheetMaxWidth,
      ) -
      2 * PSpacing.globalGutter -
      PSpacing.x10 -
      // ← 자리 — 원 40 + 사이 4 중 화면 여백 24 안쪽으로 들어온 8 을 뺀 36([PBottomSheetContent] 의 제목 왼쪽 여백)
      (back
          ? kBottomSheetBackSize +
                kBottomSheetBackGap -
                (kBottomSheetBackSize - kBottomSheetBackIcon) / 2
          : 0);
  final painter = TextPainter(
    text: TextSpan(
      text: keepAll(title),
      style: DefaultTextStyle.of(
        context,
      ).style.merge(PTypography.t8.copyWith(fontWeight: FontWeight.w700)),
    ),
    textDirection: Directionality.of(context),
    textScaler: media.textScaler,
  )..layout(maxWidth: math.max(0, titleWidth));
  final titleHeight = painter.height;
  painter.dispose();
  final chrome =
      PSpacing.x6 + // 머리 위 24
      titleHeight +
      PSpacing.x4 + // 머리 아래 12 + 본문 위 안쪽 4
      PSpacing.x4 + // 본문 아래 안쪽 16(바닥 없음)
      safeBottom;
  return math.max(120, avail - chrome);
}

/// 고르는 칸 — Field 라벨 + Input Button. 누르면 [onOpen] 이 고르기 시트를 열고, 열려 있는 동안 `expanded` 를 알린다.
///
/// 값은 고른 이름 그대로이고 길면 한 줄 말줄임(input-button.md). 뒤에 아래 화살표(`chevron-down`)를 단다.
class PickerField extends StatefulWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.placeholder,
    required this.value,
    required this.onOpen,
    this.indicator = PFieldIndicator.none,
    this.description,
    this.invalid = false,
    this.errorMessage,
    this.disabled,
    this.focusNode,
  });

  final String label;
  final String placeholder;
  final String? value;

  /// 시트를 열고 닫힐 때까지 기다린다.
  final Future<void> Function() onOpen;
  final PFieldIndicator indicator;
  final String? description;
  final bool invalid;
  final String? errorMessage;
  final bool? disabled;
  final FocusNode? focusNode;

  @override
  State<PickerField> createState() => _PickerFieldState();
}

class _PickerFieldState extends State<PickerField> {
  bool _open = false;

  Future<void> _show() async {
    setState(() => _open = true);
    try {
      await widget.onOpen();
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PField(
      label: widget.label,
      indicator: widget.indicator,
      description: widget.description,
      invalid: widget.invalid,
      errorMessage: widget.errorMessage,
      child: PInputButton(
        placeholder: widget.placeholder,
        value: widget.value,
        suffixIcon: LucideIcons.chevronDown,
        expanded: _open,
        disabled: widget.disabled,
        focusNode: widget.focusNode,
        onPressed: _show,
      ),
    );
  }
}
