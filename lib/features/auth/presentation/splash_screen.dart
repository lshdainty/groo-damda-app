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

  @override
  void initState() {
    super.initState();
    // 앱이 켤 때 이미 감시를 켰다(main.dart) — 켜져 있지 않은 자리(시험)에서도 듣게 한 번 더 부른다(두 번째부터는 아무것도
    // 하지 않는다)
    DeviceConnectivity.start();
    _online = DeviceConnectivity.listenRestored(() {
      if (mounted) _retry();
    });
  }

  @override
  void dispose() {
    _online?.cancel();
    super.dispose();
  }

  void _retry() {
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
                            : l.splashCheckFailedDesc,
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
