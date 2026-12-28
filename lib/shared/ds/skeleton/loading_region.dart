import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

/// 화면의 loading 분기에서 스켈레톤을 [PLoadingRegion] 으로 감싸는 한 줄 — 호출처는
/// `loading: () => loadingRegion(const _Skeleton())` 처럼 바꾼다.
///
/// 0 ~ 1초는 스켈레톤을 보이지 않게 그려 높이만 지키고(틀만), 1초부터 스켈레톤, 5초부터 오래 걸림 글이 스켈레톤 위에
/// 붙는다. 앱 맨 위의 [PLoadingAnnouncer] 가 1초 "불러오는 중…" · 5초 "평소보다 오래 걸리고 있어요." 를 보조 기술에
/// 한 번씩 읽는다. 내용이 오면 이 위젯이 트리에서 빠지므로 기다림이 끝난 것으로 알려진다(announcer 가 처음부터 다시 센다).
///
/// 한 화면에 기다리는 영역(쿼리)이 여럿이면 영역마다 한 번씩 감싼다 — 읽는 글은 announcer 가 한 번만 읽는다.
///
/// 이 헬퍼는 부속 영역(카드 하나 · 섹션 하나)이다 — 5초 글을 화면에 두지 않고 보조 기술 알림만 한다. 화면(시트)이 통째로
/// 기다릴 때 그 화면을 대신하는 첫 영역은 [loadingRegionWithText] 로 감싼다(skeleton.md "오래 걸림 글" — 한 화면에 한 번).
///
/// 폭이 정해진 자리(Column · ListView 안)에서 쓴다 — 기다리는 영역은 폭을 채우고 스켈레톤은 왼쪽 맞춤으로 제 폭을 지킨다.
///
/// [bleed] — 영역이 화면 끝에서 끝까지 놓이는 자리면 5초 글을 화면 여백 24 에 세운다([PLoadingRegion.bleed]). 스켈레톤이
/// 화면 끝까지 그려지는 자리(캘린더 달 격자)와, 목록 줄 스켈레톤이 줄마다 여백 24 를 스스로 갖는 자리(목록 카드 · 화면 목록) 둘 다다 —
/// 글이 첫 스켈레톤과 같은 세로선에 서고 좌우 24 를 갖는다(skeleton.md "오래 걸림 글", 웹 `noteClassName="px-global-gutter"`).
/// 영역이 이미 여백 안(내용 카드 · 여백을 준 칸)이면 주지 않는다.
Widget loadingRegion(
  Widget skeleton, {
  bool slowText = false,
  bool bleed = false,
}) => PLoadingRegion(
  pending: true,
  showSlowText: slowText,
  bleed: bleed,
  // 영역의 틀은 폭을 채우되 스켈레톤은 제 폭 그대로(고정 폭 조각이 늘어나지 않게) 왼쪽에 놓는다
  fallback: Align(alignment: AlignmentDirectional.topStart, child: skeleton),
  child: const SizedBox.shrink(),
);

/// 화면의 첫 영역 — 화면이 통째로 기다릴 때 그 화면을 대신해 기다리는 영역. 5초에 화면에도 "평소보다 오래 걸리고 있어요." 를
/// 더한다. 한 화면에 한 번이고 고르기 · 상세 시트도 열려 있는 동안은 시트가 곧 화면이다(skeleton.md "오래 걸림 글").
/// 이미 다른 내용이 떠 있는데 이 자리만 기다리는 부속 영역(통계 열지도처럼 섹션 하나)은 [loadingRegion](보조 기술 알림만) —
/// 보이는 글이 떠 있는 아래 내용을 밀었다가 되돌리기 때문이다.
Widget loadingRegionWithText(Widget skeleton, {bool bleed = false}) =>
    loadingRegion(skeleton, slowText: true, bleed: bleed);

/// 값 조각(줄 끝 · 달력 칸 안 · 글 옆 숫자 자리) — 폭이 정해지지 않은 Row 에서도 선다. 0~1초 보이지 않고, 알림 · 5초 글은 없다.
Widget loadingInline(Widget skeleton) =>
    PLoadingRegion.inline(fallback: skeleton);

/// 화면 한 장을 채우는 스켈레톤(스크롤 본문 자리) — 영역이 높이를 재야 해서 Column 으로 그린 스켈레톤이 화면 높이보다
/// 길어도(큰 글자 · 작은 폰) 넘치지 않도록 스크롤 가능한 상자에 둔다. 당겨 새로고침도 그대로 받는다.
/// 본문 전체를 대신하므로 화면의 첫 영역이다 — 5초 글을 더한다.
/// [bleed] 는 [loadingRegion] 과 같다.
Widget loadingRegionScroll(Widget skeleton, {bool bleed = false}) =>
    SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: loadingRegionWithText(skeleton, bleed: bleed),
    );
