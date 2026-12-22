import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';

/// 모서리 — 화면 폭 사진 0 · 그림 자리 4 · 6 · 8(Image Frame — 폭으로) · 글 8 · 타일 12 · 카드 면 16 · 원 full.
enum PSkeletonRadius {
  /// 화면 끝에 붙는 사진(상세 위 사진)
  r0,

  /// 폭 24 이하의 그림 자리 — Image Frame 모서리
  r4,

  /// 폭 25 ~ 48 의 그림 자리 — 목록 앞 썸네일 40 · 48
  r6,

  /// 글 · 숫자 · 작은 조각 · 폭 49 이상의 그림 자리 — 기본
  r8,

  /// 목록 앞 타일 — List 타일 · Logo Tile 40
  r12,

  /// 카드 면 — Card 모양 자리 전체만
  r16,

  /// 아바타 · 원 아이콘 · 칩
  full,
}

/// 기다리는 영역의 시간표(skeleton.yaml 의 region) — 요청 설정에도 쓴다.
abstract final class PLoadingTiming {
  /// 처음 1초는 틀만 — 1초 안에 오면 아무것도 깜빡이지 않는다
  static const Duration showAfter = Duration(milliseconds: 1000);

  /// 오래 걸림 글을 더한다
  static const Duration slowAfter = Duration(milliseconds: 5000);

  /// 요청 제한 — 처음 요청부터 다시 시도까지 합쳐. 넘으면 끊고 실패
  static const Duration timeout = Duration(milliseconds: 10000);

  /// 저절로 다시 시도 — 읽기만 2번, 1초 · 2초 뒤(4xx 와 쓰기는 다시 보내지 않는다)
  static const List<Duration> retryDelays = [
    Duration(milliseconds: 1000),
    Duration(milliseconds: 2000),
  ];

  /// 연결이 없다고 확실히 알 때의 읽기 실패 — 다시 시도 간격([retryDelays])을 다 더한 끝(1초 + 2초). 오래 걸림 글
  /// ([slowAfter]) 없이 실패로 바꾼다. 앱은 연결 오류를 [retryDelays] 대로 다시 보낸 끝에 실패하므로 이 값과 그 합이 같아야
  /// 한다(read_retry_interceptor_test 가 고정한다). 그 사이 망이 돌아오면 다음 다시 시도 때 보낸다
  static const Duration offlineTimeout = Duration(milliseconds: 3000);
}

/// Skeleton — 불러오는 동안 곧 나타날 내용 하나의 자리를 그리는 회색 면 + 그 위를 지나는 흰 띠. 구조는 SEED
/// Skeleton(2026-10-03), 수치 원본은 groo-design `specs/components/skeleton.yaml`(값은
/// `test/fixtures/design_spec/skeleton.json`). 웹(desk-front `src/shared/ds/skeleton`)과 같은 모양 · 박자다.
///
/// 면 — bg-neutral-weak. 흰 면(bg-layer-default · bg-layer-floating) 위에만 둔다 — 페이지 바탕과 같은 색이라
///   바탕 위에서는 사라진다. 글 자리는 [PSkeleton.text] — 높이가 그 글자의 줄 높이다(글로 바뀌어도 줄이 밀리지 않는다).
///   줄 높이는 올 글을 따른다(skeleton.md "크기 — 글은 글줄 높이", groo-design #262 · #263): 글자 크기 설정을 따라 커지는 글의
///   자리는 같이 커지고, 디자인 틀 안 글(달력 칸 · 7일 띠 · 차트 그림 — 앱 TextScaler.noScaling)의 자리는
///   [PSkeleton.staticText] 로 그대로 둔다. 글이 아닌 모양(아바타 · 그림 · 아이콘 · 막대)은 [PSkeleton] 의 px 크기다.
/// 반짝임 — 면과 같은 폭의 흰 띠(gradient-shimmer-neutral, 다크는 흰 10%)가 자기 폭만큼 왼쪽 밖에서 오른쪽 밖으로
///   loop(1.5초) · easing 으로 쉬지 않고 지난다. 같은 화면의 띠는 한 박자로 지난다 — 띠의 위치를 프레임 시계에서
///   구해 늦게 붙은 띠도 먼저 붙은 띠와 같은 자리를 지난다. 모션 줄이기면 띠를 지운다 — 면만 남는다.
/// 늘 보조 기술에 숨긴다 — 기다리는 상태는 [PLoadingRegion] 이 알린다.
class PSkeleton extends StatelessWidget {
  const PSkeleton({
    super.key,
    this.width,
    this.height,
    this.radius = PSkeletonRadius.r8,
  }) : _text = null,
       _scaled = false;

  /// 글 자리 — 높이를 그 글자의 줄 높이로(t4 14 → 19, 글자 크기 설정을 따라 커진다 — 안드로이드 비선형 배율도 그려지는 글과
  /// 같은 셈). 폭은 그 자리에 올 글 길이와 비슷하게.
  ///
  /// [scaled] 를 false 로 두는 자리는 글 안(WidgetSpan — 목록 머리 제목 뒤 수 자리 등)이다 — Flutter 가 자리째 글자 배율로
  /// 키우므로 여기서 또 키우지 않는다.
  PSkeleton.text(
    TextStyle style, {
    super.key,
    this.width,
    this.radius = PSkeletonRadius.r8,
    bool scaled = true,
  }) : height = style.fontSize! * (style.height ?? 1),
       _text = style,
       _scaled = scaled;

  /// 틀 안 글 자리 — 달력 칸 · 7일 띠 · 차트 그림처럼 글자 크기 설정을 따르지 않는 글(웹 `-static` · 앱 noScaling)의 줄 높이.
  PSkeleton.staticText(
    TextStyle style, {
    super.key,
    this.width,
    this.radius = PSkeletonRadius.r8,
  }) : height = style.fontSize! * (style.height ?? 1),
       _text = style,
       _scaled = false;

  final double? width;

  /// 높이 — 글 자리는 글자 100% 의 줄 높이(그릴 때는 [heightOf] 가 글자 배율을 건다).
  final double? height;
  final PSkeletonRadius radius;
  final TextStyle? _text;
  final bool _scaled;

  /// 그릴 높이 — 글 자리는 줄 높이(글자 배율을 따르면 배율을 건 글자 크기 × 줄 비율), 모양은 준 값.
  double? heightOf(BuildContext context) {
    final t = _text;
    if (t == null || !_scaled) return height;
    return MediaQuery.textScalerOf(context).scale(t.fontSize!) *
        (t.height ?? 1);
  }

  /// 모서리(px).
  static double radiusOf(PSkeletonRadius radius) => switch (radius) {
    PSkeletonRadius.r0 => 0,
    PSkeletonRadius.r4 => PRounded.r1,
    PSkeletonRadius.r6 => PRounded.r1_5,
    PSkeletonRadius.r8 => PRounded.r2,
    PSkeletonRadius.r12 => PRounded.r3,
    PSkeletonRadius.r16 => PRounded.r4,
    PSkeletonRadius.full => PRounded.full,
  };

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: heightOf(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radiusOf(radius)),
          child: DecoratedBox(
            decoration: BoxDecoration(color: context.colors.bgNeutralWeak),
            child: reduceMotion
                ? const SizedBox.expand()
                : _Shimmer(band: context.gradients.shimmerNeutral),
          ),
        ),
      ),
    );
  }
}

/// 반짝임 띠 — 프레임 시계에서 위치를 구한다(같은 화면의 띠가 한 박자로 지난다).
class _Shimmer extends StatefulWidget {
  const _Shimmer({required this.band});

  final LinearGradient band;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _phase = ValueNotifier(_now());

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _phase.value = _now())..start();
  }

  /// 0 ~ 1 — 지금 프레임 시각 ÷ loop 의 나머지. 모든 띠가 같은 값이다
  static double _now() {
    final stamp = SchedulerBinding.instance.currentFrameTimeStamp;
    final loop = PDuration.loop.inMicroseconds;
    return (stamp.inMicroseconds % loop) / loop;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(
        painter: PSkeletonShimmerPainter(band: widget.band, phase: _phase),
      ),
    );
  }
}

/// 띠를 그린다 — 테스트가 띠의 위치 · 그라디언트를 밖에서 읽는다.
@visibleForTesting
class PSkeletonShimmerPainter extends CustomPainter {
  PSkeletonShimmerPainter({required this.band, required this.phase})
    : super(repaint: phase);

  final LinearGradient band;
  final ValueListenable<double> phase;

  /// 띠의 왼쪽 끝 — 면 폭에 대한 비율. −1(왼쪽 밖) → 1(오른쪽 밖), easing 으로
  double get offset => -1 + 2 * PEasing.easing.transform(phase.value);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(offset * size.width, 0, size.width, size.height);
    canvas.drawRect(rect, Paint()..shader = band.createShader(rect));
  }

  @override
  bool shouldRepaint(PSkeletonShimmerPainter old) =>
      old.band != band || old.phase != phase;
}

/// 기다린 시간 — 0 ~ 1초 quiet · 1초 ~ waiting · 5초 ~ slow.
enum PWaitPhase { quiet, waiting, slow }

/// 화면의 상태 글 — 앱 맨 위에 한 번 둔다. [PLoadingRegion] 들이 여기에 알리고, 한 번의 기다림(기다리는 영역이
/// 하나라도 있는 동안)에 같은 글은 한 번만 읽힌다 — 1초 "불러오는 중…", 5초 "평소보다 오래 걸리고 있어요.".
/// 다 오면 비우고 처음부터 센다. 실패 · 비어 있음은 Result Section 이 알린다.
class PLoadingAnnouncer extends StatefulWidget {
  const PLoadingAnnouncer({required this.child, super.key});

  final Widget child;

  static _PLoadingAnnouncerState? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AnnouncerScope>()?.announcer;

  @override
  State<PLoadingAnnouncer> createState() => _PLoadingAnnouncerState();
}

class _PLoadingAnnouncerState extends State<PLoadingAnnouncer> {
  final Map<Object, PWaitPhase> _phases = {};

  /// 이번 기다림에 이미 읽은 단계 — 글이 아니라 단계로 센다. 글로 세면 언어를 바꿨다가 되돌릴 때(ko → en → ko) 앞 언어의
  /// 글이 "이미 읽음" 으로 남아 라이브 영역이 바뀐 언어의 글에 멈춘다.
  final Set<PWaitPhase> _said = {};

  /// 화면에 5초 글을 두지 않는 영역 — 부속 영역([PLoadingRegion.showSlowText] 꺼짐) · 값 조각([PLoadingRegion.inline]).
  /// 알림에는 들지만 화면에 보이는 5초 글의 주인은 못 된다 — 부속 영역이 먼저 알려도 화면의 첫 영역이 주인 자리를 지킨다.
  final Set<Object> _textless = {};

  /// 알림을 받지 않는 플랫폼(MediaQuery.supportsAnnounce 가 false — 안드로이드 등)에서 읽힐 단계. 화면 밖 라이브
  /// 영역에 두면 글이 바뀔 때 읽힌다(Field 의 오류와 같은 길). 글은 [build] 에서 지금 로케일로 고른다 — 알린 때의 글을
  /// 들고 있으면 앱 언어를 바꿔도 옛 언어 글이 숨은 노드에 남는다.
  PWaitPhase? _live;

  /// 라이브 영역이 따라갈 단계 — [report] · [leave] 가 곧바로 바꾸고, 프레임이 끝나면 [_live] 가 이 값을 따른다.
  /// 그려 둔 [_live] 로만 견주면 한 프레임 안에 기다림이 시작되고 끝날 때(1초 알림 바로 뒤 내용이 옴 · 실패 · 영역이 빠짐)
  /// 아직 그리지 않은 "불러오는 중…" 을 비울 것이 없다고 보고 건너뛰어, 받는 것이 없는데 글이 숨은 노드에 남는다.
  PWaitPhase? _liveTarget;
  bool _liveScheduled = false;

  /// 라이브 영역 단계를 바꾼다 — 영역의 빌드 · 정리 중에 불리므로 그 프레임이 끝난 뒤에, 그때의 마지막 값으로 바꾼다.
  void _setLive(PWaitPhase? phase) {
    _liveTarget = phase;
    if (_liveScheduled || _live == phase) return;
    _liveScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _liveScheduled = false;
        if (mounted && _live != _liveTarget) {
          setState(() => _live = _liveTarget);
        }
      })
      // 프레임 밖(타이머)에서 불려도 곧 그 프레임이 오게
      ..ensureVisualUpdate();
  }

  /// 단계의 상태 글 — 알림 · 라이브 영역이 같이 쓴다. 늘 부르는 자리의 로케일로 고른다.
  static String _textOf(AppLocalizations l10n, PWaitPhase phase) =>
      switch (phase) {
        PWaitPhase.slow => l10n.dsLoadingSlow,
        _ => l10n.dsLoadingWaiting,
      };

  /// 영역 하나가 기다리기를 멈췄다(다 왔다 · 실패 · 떠남). 모두 끝나면 다음 기다림은 처음부터 센다.
  /// 떠날 때는 새 글을 넣지 않는다 — 남은 영역의 글은 이미 읽혔다.
  void leave(Object region) {
    _phases.remove(region);
    _textless.remove(region);
    if (_phases.isEmpty) {
      _said.clear();
      _setLive(null);
    }
  }

  /// 5초 글을 화면에 보이는 영역인가 — 화면의 첫 영역([PLoadingRegion.showSlowText]) 가운데 한 번의 기다림에서 맨 처음 알린
  /// 영역만(시트가 화면 위에 열려 둘이 함께 기다려도 한 번). 나머지는 알림만 받는다.
  bool ownsSlowText(Object region) {
    for (final key in _phases.keys) {
      if (!_textless.contains(key)) return key == region;
    }
    return true;
  }

  /// 영역 하나의 기다림 — [context] 는 그 영역의 것(글 · 방향을 읽는다).
  void report(
    Object region,
    PWaitPhase phase,
    BuildContext context, {
    bool showsText = false,
  }) {
    _phases[region] = phase;
    if (showsText) {
      _textless.remove(region);
    } else {
      _textless.add(region);
    }
    final all = _phases.values;
    final next = all.contains(PWaitPhase.slow)
        ? PWaitPhase.slow
        : all.contains(PWaitPhase.waiting)
        ? PWaitPhase.waiting
        : null;
    // 같은 단계는 한 번만
    if (next != null && _said.add(next)) {
      if (MediaQuery.supportsAnnounceOf(context)) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            _textOf(AppLocalizations.of(context), next),
            Directionality.of(context),
          ),
        );
      } else {
        _setLive(next);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _AnnouncerScope(
    announcer: this,
    // 앱 맨 위에 두므로 자리를 바꾸지 않는다 — 받은 제약을 그대로 넘기고(passthrough), 방향 없이 놓는다
    child: Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [
        widget.child,
        // 보이지 않는 상태 글 — 알림을 받지 않는 플랫폼에서만 쓴다
        if (_live != null)
          Positioned(
            left: 0,
            top: 0,
            width: 1,
            height: 1,
            child: Semantics(
              container: true,
              liveRegion: true,
              label: _textOf(AppLocalizations.of(context), _live!),
              child: const SizedBox.shrink(),
            ),
          ),
      ],
    ),
  );
}

class _AnnouncerScope extends InheritedWidget {
  const _AnnouncerScope({required this.announcer, required super.child});

  final _PLoadingAnnouncerState announcer;

  @override
  bool updateShouldNotify(_AnnouncerScope old) => old.announcer != announcer;
}

/// 기다리는 영역 — 데이터 자리 하나(쿼리 하나). skeleton.yaml 의 region.
///
///   pending   처음 받는 중 — 보일 내용이 아직 없다. 내용이 이미 있으면(다시 받는 중) false — 내용을 그대로 둔다
///   failed    내용 없이 실패 — [failure] 를 그린다(10초 요청 제한도 실패다)
///   fallback  기다리는 동안 — 스켈레톤(틀은 그리고 데이터 자리만). [PLoadingRegion.circle] 은 영역 가운데 원(40)
///   시간표 — 0 ~ 1초는 fallback 을 보이지 않게 그려 높이만 지키고, 1초부터 보이고, 5초부터 오래 걸림 글(t4 · 400 ·
///   fg-neutral-muted)을 스켈레톤 위(왼쪽 맞춤)나 원 아래(가운데 맞춤)에 16 띄워 더한다. 기다린 뒤 내용으로 바뀌면
///   투명도로 나타난다(d3 · enter, 모션 줄이기면 바로). 처음부터 내용이 있으면 그대로 보인다.
class PLoadingRegion extends StatefulWidget {
  const PLoadingRegion({
    super.key,
    required this.pending,
    this.failed = false,
    required Widget this.fallback,
    this.failure,
    this.showSlowText = false,
    this.bleed = false,
    required this.child,
  }) : inline = false;

  /// 기다리는 동안 영역 가운데 Progress Circle(40) — 구조를 미리 그릴 수 없는 화면 · 시트 · 카드 전체.
  const PLoadingRegion.circle({
    super.key,
    required this.pending,
    this.failed = false,
    this.failure,
    this.showSlowText = false,
    required this.child,
  }) : fallback = null,
       bleed = false,
       inline = false;

  final bool pending;
  final bool failed;

  /// null 이면 원(circle).
  final Widget? fallback;
  final Widget? failure;

  /// 화면의 첫 영역인가 — 화면(고르기 시트 · 상세 시트도 열려 있는 동안은 그 시트가 곧 화면)이 통째로 기다릴 때 그 화면을
  /// 대신해 기다리는 영역이면 켠다. 켜면 5초에 오래 걸림 글을 화면에도 더한다 — 한 화면에 한 번(skeleton.md "오래 걸림 글").
  /// 기본은 꺼짐(부속 영역 — 카드 하나 · 섹션 하나) — 함께 기다리는 부속 영역은 보이는 글을 두지 않는다. 이미 떠 있는 아래
  /// 내용을 글 한 줄만큼 밀었다가 되돌리지 않게. 꺼도 보조 기술 알림([PLoadingAnnouncer] — 1초 · 5초 한 번씩)은 그대로 읽는다.
  final bool showSlowText;

  /// 스켈레톤이 화면 끝까지 그려지는 자리(캘린더 달 격자처럼 화면 여백 없이 그리는 영역)인가 — 그러면 5초 글은 첫 스켈레톤이
  /// 아니라 화면 여백(global gutter 24)에 왼쪽을 맞춘다(skeleton.md "오래 걸림 글", groo-design #262). 위 16 은 그대로다.
  final bool bleed;
  final Widget child;

  /// 값 조각용 — 줄 끝 · 칸 안 값 자리처럼 폭이 정해지지 않은 곳. 0 ~ 1초는 보이지 않게 그려 크기만 지키고 1초부터 보인다.
  /// 5초 글은 없다. 보조 기술 알림은 다른 영역과 같이 앱 맨 위 [PLoadingAnnouncer] 에 등록한다(WCAG 4.1.3 — 값 조각만 기다려도
  /// 읽힌다, 같은 기다림의 같은 글은 한 번만). 내용으로 바뀌어도 서서히 나타나지 않는다.
  const PLoadingRegion.inline({super.key, required Widget this.fallback})
    : pending = true,
      failed = false,
      failure = null,
      showSlowText = false,
      bleed = false,
      child = const SizedBox.shrink(),
      inline = true;

  final bool inline;

  @override
  State<PLoadingRegion> createState() => _PLoadingRegionState();
}

class _PLoadingRegionState extends State<PLoadingRegion> {
  PWaitPhase _phase = PWaitPhase.quiet;
  Timer? _show;
  Timer? _slow;
  Timer? _limit;
  _PLoadingAnnouncerState? _announcer;

  /// 요청 제한 10초에 닿았다 — 요청이 아직 안 끝났어도 기다림을 끊고 실패 자리를 보인다(내용이 오면 그 내용이 이긴다).
  bool _timedOut = false;

  /// 기다리는 모습을 그린 적이 있다 — 내용이 오면 투명도로 나타난다. 처음부터 내용이 있었으면 그대로 보인다
  bool _waited = false;

  bool get _waiting => widget.pending && !widget.failed && !_timedOut;

  @override
  void initState() {
    super.initState();
    _waited = _waiting || widget.failed;
    if (_waiting) _startClock();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = PLoadingAnnouncer._maybeOf(context);
    if (next != _announcer) {
      _announcer?.leave(this);
      _announcer = next;
    }
    _report();
  }

  @override
  void didUpdateWidget(PLoadingRegion old) {
    super.didUpdateWidget(old);
    final wasWaiting = old.pending && !old.failed && !_timedOut;
    if (!widget.pending || widget.failed) {
      // 요청이 끝났다(내용이 왔거나 스스로 실패했다) — 10초 표시를 푼다
      _timedOut = false;
    }
    if (_waiting && !wasWaiting) {
      _startClock();
    } else if (!_waiting && wasWaiting) {
      _stopClock();
      _phase = PWaitPhase.quiet;
    }
    if (_waiting || widget.failed) _waited = true;
    _report();
  }

  void _startClock() {
    _stopClock();
    _phase = PWaitPhase.quiet;
    _timedOut = false;
    _show = Timer(PLoadingTiming.showAfter, () => _advance(PWaitPhase.waiting));
    _slow = Timer(PLoadingTiming.slowAfter, () => _advance(PWaitPhase.slow));
    // 처음 요청부터 10초가 지나면 실패로 — 실패 자리([PLoadingRegion.failure])가 없는 영역은 그대로 기다린다
    if (widget.failure != null) {
      _limit = Timer(PLoadingTiming.timeout, _giveUp);
    }
  }

  void _giveUp() {
    if (!mounted || !widget.pending || widget.failed) return;
    setState(() {
      _timedOut = true;
      _phase = PWaitPhase.quiet;
    });
    _report();
  }

  void _stopClock() {
    _show?.cancel();
    _slow?.cancel();
    _limit?.cancel();
  }

  void _advance(PWaitPhase phase) {
    if (!mounted) return;
    setState(() => _phase = phase);
    _report();
  }

  void _report() {
    // 가려진 화면 · 숨은 탭 영역(TickerMode 꺼짐)은 알리지 않는다 — 보이지 않는 곳의 기다림을 읽어 주지 않게
    if (_waiting && TickerMode.valuesOf(context).enabled) {
      _announcer?.report(this, _phase, context, showsText: widget.showSlowText);
    } else {
      _announcer?.leave(this);
    }
  }

  @override
  void dispose() {
    _stopClock();
    _announcer?.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.inline) {
      return Visibility(
        visible: _phase != PWaitPhase.quiet,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: widget.fallback!,
      );
    }
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final slow =
        _waiting &&
        _phase == PWaitPhase.slow &&
        widget.showSlowText &&
        (_announcer?.ownsSlowText(this) ?? true);
    final circle = widget.fallback == null;
    final slowText = Text(
      l10n.dsLoadingSlow,
      textAlign: circle ? TextAlign.center : TextAlign.start,
      style: PTypography.t4.copyWith(
        color: c.fgNeutralMuted,
        fontWeight: FontWeight.w400,
      ),
    );

    if (widget.failed || _timedOut) {
      return widget.failure ?? const SizedBox.shrink();
    }
    if (!_waiting) {
      if (!_waited || reduceMotion) return widget.child;
      // 기다린 뒤 — 투명도로 나타난다
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: PDuration.d3,
        curve: PEasing.enter,
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: widget.child,
      );
    }

    final Widget body = circle
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: PSpacing.x4,
              children: [const PProgressCircle(), if (slow) slowText],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: PSpacing.x4,
            children: [
              if (slow)
                widget.bleed
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PSpacing.globalGutter,
                        ),
                        child: slowText,
                      )
                    : slowText,
              widget.fallback!,
            ],
          );
    // 0 ~ 1초 — 그려 두되 보이지 않게(높이는 지킨다)
    return Visibility(
      visible: _phase != PWaitPhase.quiet,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: body,
    );
  }
}
