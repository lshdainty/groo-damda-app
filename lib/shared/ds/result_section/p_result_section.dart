import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/result_section/retry_on_reconnect.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text_button/p_text_button.dart';

/// 결과 — empty(비어 있음 · 처음, 기본 — 회색 아이콘) · failure(불러오기 실패 · 화면 오류 — 위험 색 느낌표, 첫 버튼은
/// "다시 시도") · done(완료 — 성공 색 체크).
enum PResultKind { empty, failure, done }

/// 크기 — large(기본, 화면 전체를 차지하는 결과: 제목 22/30 · 설명 16/22 · 사이 12 · 버튼 위 28) · medium(카드 · 섹션 ·
/// 시트 안의 결과: 제목 16/22 · 설명 14/19 · 사이 8 · 버튼 위 24).
enum PResultSize { large, medium }

/// 놓인 자리 — 좌우 여백이 갈린다. screen(기본 48) · card(카드 안 0 — 카드의 안 여백 24 가 가장자리를 맡는다, 둘 다 두면
/// 72 가 되어 좁은 카드에서 제목이 두 줄로 넘어간다) · listCard(목록 카드에 바로 둔 것 24 — 목록 카드는 줄마다 24 를
/// 가져 카드 여백이 없다). 웹은 카드 안인지를 CSS 조상 선택자로 알아내고, 앱은 놓는 쪽이 고른다(2026-10-09 사용자 결정).
enum PResultPlacement { screen, card, listCard }

/// 버튼 — 동작 이름("다시 시도" · "홈으로" · "거래 추가"). [loading] 은 누른 일이 끝날 때까지(다시 시도 하는 동안).
class PResultAction {
  const PResultAction({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;

  /// 앞 아이콘 — 새로 만드는 동작("프리셋 추가" + plus)에만.
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
}

/// 크기마다의 값(result-section.yaml 크기).
class _SizeSpec {
  const _SizeSpec({
    required this.title,
    required this.description,
    required this.descriptionGap,
    required this.actionsGap,
  });

  final TextStyle title;
  final TextStyle description;
  final double descriptionGap;
  final double actionsGap;
}

const Map<PResultSize, _SizeSpec> _sizes = {
  PResultSize.large: _SizeSpec(
    title: PTypography.t8,
    description: PTypography.t5,
    descriptionGap: PSpacing.x3,
    actionsGap: PSpacing.x7,
  ),
  PResultSize.medium: _SizeSpec(
    title: PTypography.t5,
    description: PTypography.t4,
    descriptionGap: PSpacing.x2,
    actionsGap: PSpacing.x6,
  ),
};

const double _paddingY = PSpacing.x4;
const double _assetSize = 40;
const double _assetGap = PSpacing.x4;

/// 첫 버튼과 둘째 버튼 사이 — 둘째 버튼이 위아래로 8 블리드해 상자 사이는 12(SEED 와 같다).
const double _actionsGap = PSpacing.x5;
const double _secondaryBleed = PSpacing.x2;

/// WCAG 2.5.8 AA 최소 누르는 영역 — 부모 밖으로 넓힐 수 없는 자리의 하한.
const double kMinTargetAA = 24;

/// 색 — 아이콘은 결과마다, 제목 · 설명은 늘 같다. 위젯과 테스트가 같은 표를 본다.
@visibleForTesting
({Color asset, Color title, Color description}) resolvePResultColors(
  PColors c,
  PResultKind kind,
) => (
  asset: switch (kind) {
    PResultKind.empty => c.fgNeutralSubtle,
    PResultKind.failure => c.fgCritical,
    PResultKind.done => c.fgPositive,
  },
  title: c.fgNeutral,
  description: c.fgNeutralMuted,
);

@visibleForTesting
double resultSectionPaddingX(PResultPlacement placement) => switch (placement) {
  PResultPlacement.screen => PSpacing.x12,
  PResultPlacement.card => 0,
  PResultPlacement.listCard => PSpacing.x6,
};

/// Result Section — 화면이나 그 영역 가운데에 놓는 결과(비어 있음 · 불러오기 실패 · 완료 · 찾을 수 없는 페이지 · 화면
/// 오류)를 한 틀로 그린다. 불러오기 실패를 "내역이 없어요" 처럼 비어 있음으로 보이지 않는다 — failure 로, 무엇을
/// 불러오지 못했는지와 "다시 시도" 를 둔다. 이미 불러온 내용이 있으면 지우지 않고 다시 불러오기 실패는 Snackbar 로
/// 가볍게 알린다. 구조는 SEED Result Section(2026-10-02), 수치 원본은 groo-design
/// `specs/components/result-section.yaml`(값은 `test/fixtures/design_spec/result-section.json`). 웹(desk-front
/// `src/shared/ds/result-section`)과 같은 값이다.
///
///   [kind]            empty(기본 — 무엇이 비었는지 말하는 [icon] 을 꼭 준다) · failure · done
///   [size]            large(기본) · medium
///   [icon]            아이콘 40 · 아래 16 — lucide 300 굵기(선 1.5)를 쓴다(`LucideIcons.receiptText300`).
///                     failure · done 은 주지 않으면 circle-alert · circle-check
///   [title]           무슨 상태인지 한 줄(큰 글씨라 마침표 없이)
///   [description]     왜 · 무엇을 하면 되는지, 해요체 + 마침표, 최대 두 줄을 권한다(서버가 보낸 글 · 예외 · 영어는 쓰지 않는다)
///   [primaryAction]   첫 버튼 — 해결 · 다음 동작. PButton neutralWeak medium(40)
///   [secondaryAction] 둘째 버튼 — 보조 동작. PTextButton(글 버튼 D2 — t4 · 700 · fg-neutral-muted · 36), 위아래로 8 블리드 — 글 자리만 차지한다
///   [headingLevel]    제목 단계(웹 `as` — 기본 2). 화면 전체 결과면 그 화면의 제목 단계로
///
/// 묶음 — 좌우 48(놓인 자리가 카드면 [placement]) · 위아래 16, 놓인 자리의 가운데에 서고(부모가 높이를 주면 남는 높이를
/// 채운다) 글은 가운데 정렬이다. 결과로 바뀌면 150ms 로 투명도가 올라온다(모션 줄이기면 바로). 묶음은 라이브 영역이라
/// 불러오는 중에서 결과로 바뀌면 보조 기술이 읽는다. 아이콘은 읽지 않는다 — 상태는 제목이 말한다.
///
/// 실패가 연결 없음 꼴(기기 오프라인일 때 자리 잡은 실패)이면 제목은 그대로 두고 [description] 만 "인터넷 연결을 확인하고
/// 다시 시도해주세요." 로 쓰고([moreDescriptions] 는 두지 않는다), 망이 돌아오는 순간 글을 [description] 으로 돌리며
/// [primaryAction] 을 저절로 한 번 부른다 — 다시 받는 중([PResultAction.loading])이면 부르지 않는다. 망이 있을 때 난 실패는
/// [description] 그대로, [다시 시도] 로만. 글과 동작은 같은 꼴 하나를 본다([RetryOnReconnect]).
///
/// 둘째 버튼의 아래 블리드 8 은 누르는 자리가 부모 상자 밖으로 못 나가는 Flutter 의 제약으로 레이아웃에서만 줄이고
/// (그리는 것은 36 그대로), 그 아래 8 은 누르지 못한다(웹은 블리드 안도 누른다).
class PResultSection extends StatelessWidget {
  const PResultSection({
    super.key,
    required this.title,
    this.kind = PResultKind.empty,
    this.size = PResultSize.large,
    this.icon,
    this.description,
    this.moreDescriptions = const [],
    this.primaryAction,
    this.secondaryAction,
    this.headingLevel = 2,
    this.placement = PResultPlacement.screen,
  }) : assert(
         kind != PResultKind.empty || icon != null,
         'empty 는 무엇이 비었는지 말하는 아이콘(icon)을 꼭 준다',
       ),
       assert(headingLevel >= 1 && headingLevel <= 6);

  final PResultKind kind;
  final PResultSize size;
  final IconData? icon;
  final String title;
  final String? description;

  /// [description] 뒤에 이어지는 문단들 — 문단 사이는 8(웹 `mt-x2`). `\n\n` 으로 이으면 줄 높이 한 줄(22)이 된다.
  final List<String> moreDescriptions;
  final PResultAction? primaryAction;
  final PResultAction? secondaryAction;
  final int headingLevel;
  final PResultPlacement placement;

  IconData get _icon =>
      icon ??
      switch (kind) {
        PResultKind.failure => LucideIcons.circleAlert300,
        PResultKind.done => LucideIcons.circleCheck300,
        PResultKind.empty => LucideIcons.info300,
      };

  @override
  Widget build(BuildContext context) {
    final primary = primaryAction;
    // 실패는 연결 없음 꼴이면 설명을 연결 글로 바꾸고, 망이 돌아올 때 첫 버튼([다시 시도])을 저절로 한 번 부른다
    // (result-section.md "연결 없음" 줄 · "연결이 없어 실패했으면 설명만 바꿉니다") — 글과 동작이 같은 꼴을 본다
    if (kind != PResultKind.failure) return _section(context, offline: false);
    return _FailureShown(
      child: RetryOnReconnect(
        onRetry: primary?.onPressed,
        busy: primary?.loading ?? false,
        builder: (context, offline) => _section(context, offline: offline),
      ),
    );
  }

  /// [offline] — 연결 없음 꼴의 실패: 제목은 그대로, 설명만 연결 글([offlineFailureDescription]). 설명이 없는 실패는 그대로다.
  Widget _section(BuildContext context, {required bool offline}) {
    final c = context.colors;
    final s = _sizes[size]!;
    final colors = resolvePResultColors(c, kind);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final primary = primaryAction;
    final secondary = secondaryAction;
    final offlineDescription = offline && this.description != null;
    final description = offlineDescription
        ? offlineFailureDescription(context)
        : this.description;
    final moreDescriptions = offlineDescription
        ? const <String>[]
        : this.moreDescriptions;

    Widget content = Padding(
      key: const ValueKey('result-section-content'),
      padding: EdgeInsets.symmetric(
        horizontal: resultSectionPaddingX(placement),
        vertical: _paddingY,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 장식 — 상태는 제목이 말한다
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: _assetGap),
              child: Icon(
                _icon,
                key: const ValueKey('result-section-asset'),
                size: _assetSize,
                color: colors.asset,
              ),
            ),
          ),
          Semantics(
            header: true,
            headingLevel: headingLevel,
            child: Text(
              keepAll(title),
              key: const ValueKey('result-section-title'),
              semanticsLabel: title,
              textAlign: TextAlign.center,
              style: s.title.copyWith(
                color: colors.title,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (description != null)
            Padding(
              padding: EdgeInsets.only(top: s.descriptionGap),
              child: Text(
                keepAll(description),
                key: const ValueKey('result-section-description'),
                semanticsLabel: description,
                textAlign: TextAlign.center,
                style: s.description.copyWith(
                  color: colors.description,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          if (description != null)
            for (final more in moreDescriptions)
              Padding(
                padding: const EdgeInsets.only(top: PSpacing.x2),
                child: Text(
                  keepAll(more),
                  semanticsLabel: more,
                  textAlign: TextAlign.center,
                  style: s.description.copyWith(
                    color: colors.description,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
          if (primary != null || secondary != null)
            Padding(
              padding: EdgeInsets.only(top: s.actionsGap),
              // 다시 시도에 성공해 결과 자리째 내용으로 바뀌면 — 초점이 단추에 있었으면 영역 제목 · 화면 제목 · 표면으로(Behavior)
              child: _KeepFocusWhenGone(child: _actions(primary, secondary)),
            ),
        ],
      ),
    );

    // 결과로 바뀌면 투명도로 나타난다(150ms enter) — 모션 줄이기면 바로
    if (!reduceMotion) {
      content = TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: PDuration.d3,
        curve: PEasing.enter,
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: content,
      );
    }

    return PFocusContent(
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Center(child: content),
      ),
    );
  }

  /// 버튼 묶음 — 위아래로, 사이 20. 둘째 버튼이 위아래로 8 블리드해 상자 사이는 12 다.
  Widget _actions(PResultAction? primary, PResultAction? secondary) {
    PButton button(
      PResultAction action,
      PButtonVariant variant,
      PButtonSize size,
    ) => PButton(
      label: action.label,
      onPressed: action.onPressed,
      variant: variant,
      size: size,
      loading: action.loading,
      prefixIcon: action.icon,
    );

    // 첫 버튼 아래 사이 20 − 블리드 8 = 12 만 띄우고, 둘째 버튼은 36 그대로 그리되 레이아웃은 위아래 8 을 뺀다
    // (첫 버튼이 있으면 위 8 은 그 12 안에 이미 들어 있어 아래 8 만 뺀다)
    final secondaryButton = secondary == null
        ? null
        // 글 버튼(D2 — SEED Text Button: t4 · 700 · fg-neutral-muted · 36)
        : PTextButton(
            label: secondary.label,
            onPressed: secondary.onPressed,
            loading: secondary.loading,
          );
    const secondaryHeight = 36.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (primary != null)
          KeyedSubtree(
            key: const ValueKey('result-section-primary'),
            child: button(
              primary,
              PButtonVariant.neutralWeak,
              PButtonSize.medium,
            ),
          ),
        if (primary != null && secondaryButton != null)
          const SizedBox(height: _actionsGap - _secondaryBleed),
        if (secondaryButton != null)
          Align(
            key: const ValueKey('result-section-secondary'),
            alignment: primary != null ? Alignment.topCenter : Alignment.center,
            heightFactor: primary != null
                ? (secondaryHeight - _secondaryBleed) / secondaryHeight
                // 첫 버튼이 없으면 위아래 8 을 다 빼면 20 이라 누르는 영역이 WCAG AA 24 에 못 미친다 — 24 까지만 뺀다(앱: 부모 밖으로 못 넓힘)
                : kMinTargetAA / secondaryHeight,
            child: secondaryButton,
          ),
      ],
    );
  }
}

/// 지금 화면에 보이는 실패 Result Section 수 — 가려진 탭(TickerMode 꺼짐)은 세지 않는다. 그 화면이 이미 실패를 말하는 동안 앱
/// 한 자리의 참조 실패 알림이 쉰다(시트 보류와 같은 꼴, I-wrap-b2b 중간 검수 1).
final ValueNotifier<int> pResultFailureShown = ValueNotifier<int>(0);

class _FailureShown extends StatefulWidget {
  const _FailureShown({required this.child});
  final Widget child;

  @override
  State<_FailureShown> createState() => _FailureShownState();
}

class _FailureShownState extends State<_FailureShown> {
  bool _counted = false;

  void _count(bool on) {
    if (on == _counted) return;
    _counted = on;
    pResultFailureShown.value += on ? 1 : -1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _count(TickerMode.valuesOf(context).enabled);
  }

  @override
  void dispose() {
    _count(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 버튼 묶음이 사라질 때(다시 시도에 성공해 결과 자리째 내용으로 바뀜) 초점이 그 안에 있었으면 [PFocusReturn.keepFocusWhenGone] —
/// 초점이 문서 맨 앞(라우트 범위)으로 빠지지 않게 영역 제목 · 화면 제목 · 표면으로 옮긴다(result-section.md Behavior).
class _KeepFocusWhenGone extends StatefulWidget {
  const _KeepFocusWhenGone({required this.child});

  final Widget child;

  @override
  State<_KeepFocusWhenGone> createState() => _KeepFocusWhenGoneState();
}

class _KeepFocusWhenGoneState extends State<_KeepFocusWhenGone> {
  // 갈 곳 — 초점이 단추에 들어온 순간 잡는다(떼어지는 중에는 위로 거슬러 올라 앞 제목을 찾을 수 없다)
  PFocusLanding? _target;

  // 지금 초점이 든 안의 단추 — 초점이 밖에 있으면 null
  FocusNode? _held;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  void _onFocus() {
    if (!mounted) return;
    final element = context as Element;
    _held = PFocusReturn.focusedIn(element);
    if (_held != null) _target = PFocusReturn.landingFor(element);
  }

  // 떼어지기 직전 — 초점이 아직 안의 단추에 있다(안의 단추 노드보다 먼저 불린다)
  @override
  void deactivate() {
    PFocusReturn.keepFocusWhenGone(_held, _target);
    super.deactivate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
