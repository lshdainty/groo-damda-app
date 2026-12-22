import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/brand/groo_wordmark.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';

/// 망 복귀 뒤 연결 갈래로 실패했을 때 저절로 다시 확인하기까지의 기다림 — 2 · 4 · 8초, 그 뒤로는 마지막 값(15초)마다.
const List<Duration> kSplashAutoRetryDelays = [
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
  Duration(seconds: 15),
];

/// 나무 아래 원까지의 간격 — 화면 값(I-05 85), 스펙으로 만들지 않는다.
const double kSplashCircleGap = PSpacing.x8;

/// 첫 부팅 시 세션 검증(`/auth/check`) 동안 보여주는 splash.
///
/// 나무 96 + 16 + "그루 담다" 한 묶음을 화면 정중앙에 두고, 원 40 은 그 아래 32 에 둔다.
/// 원이 묶음을 위로 밀지 않는다 — 묶음의 위치는 원과 상관없이 정중앙이다(로고 결정 4A).
///
/// 세션 검증이 실패하면([authCheckFailed] — 연결 오류 · 서버 오류, 401 은 아니다) 같은 자리에 실패 화면을 보인다
/// ([_CheckFailed]). 글은 갈래([AuthCheckFailure])마다 다르다 — 연결이면 "연결할 수 없어요", 서버 쪽 실패면 "서버에 연결할 수
/// 없어요". 연결이 없거나 서버가 실패로 답하면 검증은 읽기 다시 시도(1초 · 2초 뒤)를 마친 약 3초에, 응답이 아예 없으면 10초에
/// 실패한다 — 그때까지는 이 스플래시 그대로다(사용자 결정 2026-12-07 3, QA D4 · groo-design #295).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final failure = authCheckFailure(auth);
    if (failure != null) {
      return _CheckFailed(failure: failure, retrying: auth.isLoading);
    }
    return Scaffold(
      // 셸 밖 화면은 흰 면 하나(Q11 11B) — OS 시작 화면 바탕과 같다
      backgroundColor: context.colors.bgLayerDefault,
      body: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const GrooWordmark.vertical(),
            // 묶음 바로 아래 32 — 묶음 크기에 넣지 않아 묶음이 정중앙에 남는다
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 0,
              child: OverflowBox(
                alignment: Alignment.bottomCenter,
                minWidth: 0,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Transform.translate(
                  offset: const Offset(0, kSplashCircleGap + 40),
                  child: const SizedBox(
                    width: 40,
                    child: PProgressCircle(tone: PProgressCircleTone.brand),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 세션 확인 실패 — 셸 밖 Result Section(large · failure)이 화면 가운데에, [다시 시도] 는 화면 바닥 Bottom CTA(large, 좌우
/// 24 · 안전 영역 위)다. 앱 잠금 · 해지 완료 화면과 같은 꼴, 폭 420 까지.
///
/// - [다시 시도] 는 세션을 다시 확인한다(`authProvider` 를 비운다). 다시 확인하는 동안은 실패를 그대로 두고 버튼에 진행 원
///   (skeleton.md — Result Section 실패의 [다시 시도]).
/// - 망이 없다가 생기면 저절로 다시 확인한다([DeviceConnectivity.listenRestored] — 앱을 켤 때부터 오프라인이었어도).
///   막 붙은 직후(약 10초)는 이름 풀이가 불안정해 그 한 번이 연결 갈래로 실패하기 쉽다 — 그때 기기가 여전히 온라인이면
///   [kSplashAutoRetryDelays] 대로(2 · 4 · 8초 뒤, 그 뒤로 15초마다) 저절로 몇 번 더 확인한다. 성공하거나 사용자가 [다시 시도]
///   를 누르거나 앱이 백그라운드로 가면 멈춘다. 서버 갈래(5xx) 실패는 저절로 다시 확인하지 않는다(사용자가 [다시 시도]).
///   연결 감시는 실패 뒤에도 켜 둔다 — 다시 끊겼다 붙으면 또 확인한다(QA 1c 간헐 — 복귀 직후 한 번이 10초 한도로 끝나면
///   5분 넘게 실패 화면에 머물렀다).
/// - 로그인 화면으로 나가는 길은 두지 않는다 — 로그인이 풀린 게 아니고, 로그인도 망이 있어야 된다. 401 이면 라우터가 로그인
///   화면으로 보낸다.
class _CheckFailed extends ConsumerStatefulWidget {
  const _CheckFailed({required this.failure, required this.retrying});

  /// 실패 갈래 — 글만 다르다(틀 · [다시 시도] 는 같다).
  final AuthCheckFailure failure;

  /// 다시 확인하는 중(받는 중 + 앞 오류).
  final bool retrying;

  @override
  ConsumerState<_CheckFailed> createState() => _CheckFailedState();
}

class _CheckFailedState extends ConsumerState<_CheckFailed> {
  StreamSubscription<bool>? _online;
  AppLifecycleListener? _lifecycle;

  /// 망 복귀 뒤 저절로 다시 확인하는 중인가 — 복귀가 켜고, 성공(화면이 사라짐) · [다시 시도] · 백그라운드 · 서버 갈래 실패가 끈다.
  bool _auto = false;

  /// 복귀 뒤 저절로 다시 확인한 횟수 — 다음 기다림([kSplashAutoRetryDelays])을 고른다.
  int _autoTries = 0;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    // 앱이 켤 때 이미 감시를 켰다(main.dart) — 켜져 있지 않은 자리(시험)에서도 듣게 한 번 더 부른다(두 번째부터는 아무것도
    // 하지 않는다)
    DeviceConnectivity.start();
    _online = DeviceConnectivity.listenRestored(() {
      if (!mounted) return;
      // 붙었다 — 지금 한 번 확인하고, 연결 갈래로 실패하면 몇 번 더(처음 기다림부터 다시)
      _autoTimer?.cancel();
      _auto = true;
      _autoTries = 0;
      _check();
    });
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        // 백그라운드로 가면 저절로 확인하기를 멈춘다(연결 감시는 남는다 — 다시 붙으면 또 확인한다)
        if (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) {
          _stopAuto();
        }
      },
    );
  }

  @override
  void didUpdateWidget(covariant _CheckFailed old) {
    super.didUpdateWidget(old);
    // 다시 확인이 실패로 끝났다(받는 중 → 실패). 복귀 뒤 저절로 확인하는 중이면 다음 확인을 건다
    if (old.retrying && !widget.retrying) _scheduleAuto();
  }

  @override
  void dispose() {
    _online?.cancel();
    _lifecycle?.dispose();
    _autoTimer?.cancel();
    super.dispose();
  }

  void _stopAuto() {
    _auto = false;
    _autoTimer?.cancel();
    _autoTimer = null;
  }

  /// 연결 갈래로 실패했고 기기가 아직 온라인이면 다음 저절로 확인을 건다. 서버 갈래는 사용자 몫이라 멈춘다. 오프라인이면
  /// 걸지 않는다 — 다시 붙으면 연결 감시가 확인한다.
  void _scheduleAuto() {
    if (!_auto) return;
    if (widget.failure == AuthCheckFailure.server) {
      _stopAuto();
      return;
    }
    if (DeviceConnectivity.isOffline) return;
    final i = _autoTries < kSplashAutoRetryDelays.length
        ? _autoTries
        : kSplashAutoRetryDelays.length - 1;
    _autoTries++;
    _autoTimer?.cancel();
    _autoTimer = Timer(kSplashAutoRetryDelays[i], () {
      if (mounted && _auto) _check();
    });
  }

  /// [다시 시도] — 사용자가 맡았으니 저절로 확인하기를 멈추고 지금 확인한다.
  void _retry() {
    _stopAuto();
    _check();
  }

  void _check() {
    // 이미 다시 확인하는 중이면 또 비우지 않는다 — 비우면 돌던 확인을 버리고 처음부터 다시 한다
    if (ref.read(authProvider).isLoading) return;
    ref.invalidate(authProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final server = widget.failure == AuthCheckFailure.server;
    return Scaffold(
      key: const ValueKey('splash-check-failed'),
      // 셸 밖 화면은 흰 면 하나(Q11 11B)
      backgroundColor: context.colors.bgLayerDefault,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: PResultSection(
                        kind: PResultKind.failure,
                        // 화면 제목이라 머리말 1단계
                        headingLevel: 1,
                        title: server
                            ? l.splashServerFailedTitle
                            : l.splashCheckFailedTitle,
                        description: server
                            ? l.splashServerFailedDesc
                            : l.dsResultSectionOfflineDescription,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    PSpacing.x6,
                    0, // 결과 ↔ 버튼은 결과의 아래 안쪽 16 만(해지 완료 화면과 같다)
                    PSpacing.x6,
                    PSpacing.x6,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: PButton(
                      key: const ValueKey('splash-check-retry'),
                      label: l.actionRetry,
                      size: PButtonSize.large,
                      loading: widget.retrying,
                      onPressed: _retry,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
