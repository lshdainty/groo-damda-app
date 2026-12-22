import 'dart:async';

import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/core/network/device_connectivity.dart';

/// 연결 없음 실패의 저절로 다시 시도 — result-section.md "연결 없음" 줄의 다시 확인 "[다시 시도] · 망이 돌아오면 저절로".
/// 실패를 그리는 ds 부품(`PResultSection` failure · `PInfiniteListEnd` error)이 함께 쓴다 — 화면마다 따로 듣지 않는다.
///
/// - **연결 없음 꼴만 듣는다.** 꼴은 실패가 자리 잡은 때(처음 그릴 때 · 다시 받기가 실패로 끝났을 때) 기기 연결
///   ([DeviceConnectivity.isOffline])로 가른다 — 망 오류 글 두 갈래(`networkErrorText`)와 같은 갈래다. 망이 있는데 난 실패
///   (서버 오류 · 권한 · 응답 형식)는 그 뒤 망이 끊겼다 돌아와도 저절로 부르지 않는다 — 사용자가 [다시 시도] 한다.
/// - **화면에 붙어 있는 동안만** 듣는다 — 떼어지면(dispose) 구독을 푼다.
/// - **복구 한 번에 [onRetry] 한 번.** 이미 다시 받는 중이면([busy]) 건너뛴다. 부른 직후 다음 그림까지도 거듭 부르지 않는다
///   — 그 사이 [busy] 가 아직 오지 않았을 수 있다.
/// - [onRetry] 가 없으면 아무것도 하지 않는다. 부르는 일은 [다시 시도] 단추와 같은 것이라 결과도 같다(틀만 → 스켈레톤 →
///   결과, 실패면 다시 실패). 실패 [다시 시도] 는 읽기다 — 쓰기 실패는 Result Section 이 아니라 Callout · Snackbar 가 알린다.
///
/// 앱 연결 감시는 main.dart 가 켠다([DeviceConnectivity.start]) — 이 부품은 듣기만 한다.
class RetryOnReconnect extends StatefulWidget {
  const RetryOnReconnect({
    super.key,
    required this.onRetry,
    required this.child,
    this.busy = false,
  });

  /// [다시 시도] 와 같은 일 — 없으면 듣지 않는다.
  final VoidCallback? onRetry;

  /// 다시 받는 중([다시 시도] 의 loading).
  final bool busy;
  final Widget child;

  @override
  State<RetryOnReconnect> createState() => _RetryOnReconnectState();
}

class _RetryOnReconnectState extends State<RetryOnReconnect> {
  StreamSubscription<bool>? _restored;

  /// 이 실패가 연결 없음 꼴인가 — 자리 잡은 때의 기기 연결.
  late bool _offlineForm;

  /// 방금 불렀다 — 다음 그림이 지날 때까지 거듭 부르지 않는다.
  bool _justRetried = false;

  @override
  void initState() {
    super.initState();
    _offlineForm = DeviceConnectivity.isOffline;
    _restored = DeviceConnectivity.listenRestored(_onRestored);
  }

  @override
  void didUpdateWidget(RetryOnReconnect old) {
    super.didUpdateWidget(old);
    // 다시 받기가 실패로 끝났다 — 꼴을 그때의 연결로 다시 가른다
    if (old.busy && !widget.busy) _offlineForm = DeviceConnectivity.isOffline;
  }

  @override
  void dispose() {
    _restored?.cancel();
    _restored = null;
    super.dispose();
  }

  void _onRestored() {
    final retry = widget.onRetry;
    if (!mounted || retry == null || !_offlineForm) return;
    if (widget.busy || _justRetried) return;
    _justRetried = true;
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) => _justRetried = false);
    binding.scheduleFrame();
    retry();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
