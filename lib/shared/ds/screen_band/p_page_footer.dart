import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

/// 전체 화면의 바닥 고정 버튼 자리 — 화면 아래에 버튼을 고정할 때는 늘 이것으로 둔다(시트는 `PBottomSheetContent` 의 바닥).
///
/// 스낵바가 피할 자리로 스스로 알린다(snackbar.md "바닥 고정 버튼 위 8"). 화면마다 감싸게 두면 새 화면에서 빠져, 떠 있는 띠가
/// [저장] 을 덮고 [저장] 을 누르면 띠의 [다시 시도] 가 눌렸다(QA 12-31). 띠는 버튼 윗변 위 8, 위에 선이 있으면([divided]) 그 선 위
/// 8 에 선다(띠가 선을 가로지르지 않게 — 웹 구독 · 금액 가리기의 바닥 띠와 같다).
///
/// 좌우 24 · 안전 영역(홈 표시줄) 위. 위아래 여백은 화면마다 스펙이 달라 [top] · [bottom] 으로 받는다.
class PPageFooter extends StatelessWidget {
  const PPageFooter({
    super.key,
    this.divided = false,
    this.top = PSpacing.x3,
    this.bottom = PSpacing.x4,
    required this.child,
  });

  /// 위에 끝까지 닿는 선 + 흰 면
  final bool divided;
  final double top;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(width: double.infinity, child: child);
    final padded = SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          PSpacing.globalGutter,
          top,
          PSpacing.globalGutter,
          bottom,
        ),
        child: divided ? button : PSnackbarAvoidOverlap(child: button),
      ),
    );
    if (!divided) return padded;
    final c = context.colors;
    return PSnackbarAvoidOverlap(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.bgLayerDefault,
          border: Border(top: BorderSide(color: c.strokeNeutralSubtle)),
        ),
        child: padded,
      ),
    );
  }
}
