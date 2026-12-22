import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/l10n/ds_l10n.dart';

/// 연결 없음 실패의 꼴 하나 — 글과 저절로 다시 시도가 같은 판정을 본다. result-section.md "연결 없음" 줄의 다시 확인
/// "[다시 시도] · 망이 돌아오면 저절로" 와 "연결이 없어 실패했으면 설명만 바꿉니다". 실패를 그리는 ds 부품(`PResultSection`
/// failure · `PInfiniteListEnd` error)이 함께 쓴다 — 화면마다 따로 가르거나 듣지 않는다.
///
/// - **꼴은 실패가 자리 잡은 때 가른다**(처음 그릴 때 · 다시 받기가 실패로 끝났을 때) — 기기 연결([DeviceConnectivity.isOffline]),
///   망 오류 글 두 갈래(`networkErrorText`)와 같은 갈래다. 꼴은 [builder] 의 `offline` 으로 내려간다 — 부품은 이 값으로 설명을
///   [offlineFailureDescription] 으로 바꾼다. 망이 있는데 난 실패(서버 오류 · 권한 · 응답 형식)는 그 뒤 망이 끊겼다 돌아와도
///   연결 글을 쓰지 않고 저절로 부르지 않는다 — 사용자가 [다시 시도] 한다.
/// - **망이 돌아오면 연결 없음 꼴이 풀린다** — 글은 망이 있을 때의 글로 돌아가고, [onRetry] 를 한 번 부른다. 이미 다시 받는
///   중이면([busy]) 부르지 않는다. 꼴이 풀렸으니 그 뒤 신호로 거듭 부르지 않는다 — 다시 받기가 오프라인에서 실패로 끝나면
///   그때 다시 연결 없음 꼴이 된다.
/// - **화면에 붙어 있는 동안만** 듣는다 — 떼어지면(dispose) 구독을 푼다.
/// - [onRetry] 가 없으면 부르지 않는다(글만 바뀐다). 부르는 일은 [다시 시도] 단추와 같은 것이라 결과도 같다(틀만 → 스켈레톤 →
///   결과, 실패면 다시 실패). 실패 [다시 시도] 는 읽기다 — 쓰기 실패는 Result Section 이 아니라 Callout · Snackbar 가 알린다.
///
/// 앱 연결 감시는 main.dart 가 켠다([DeviceConnectivity.start]) — 이 부품은 듣기만 한다.
class RetryOnReconnect extends StatefulWidget {
  const RetryOnReconnect({
    super.key,
    required this.onRetry,
    required this.builder,
    this.busy = false,
  });

  /// [다시 시도] 와 같은 일 — 없으면 부르지 않는다.
  final VoidCallback? onRetry;

  /// 다시 받는 중([다시 시도] 의 loading).
  final bool busy;

  /// 실패를 그린다 — [offline] 이면 연결 없음 꼴(설명을 [offlineFailureDescription] 으로).
  final Widget Function(BuildContext context, bool offline) builder;

  @override
  State<RetryOnReconnect> createState() => _RetryOnReconnectState();
}

class _RetryOnReconnectState extends State<RetryOnReconnect> {
  StreamSubscription<bool>? _restored;

  /// 이 실패가 연결 없음 꼴인가 — 자리 잡은 때의 기기 연결. 망이 돌아오면 풀린다.
  late bool _offlineForm;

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
    if (!mounted || !_offlineForm) return;
    setState(() => _offlineForm = false);
    final retry = widget.onRetry;
    if (retry == null || widget.busy) return;
    retry();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _offlineForm);
}

/// 연결 없음 실패의 설명 — "인터넷 연결을 확인하고 다시 시도해주세요."(result-section.md "연결이 없어 실패했으면 설명만
/// 바꿉니다", groo-design #340). 제목은 그 자리 제목 그대로다. 스플래시 연결 없음 설명과 같은 글(ko · en)이라 그 키를 같이 쓴다.
String offlineFailureDescription(BuildContext context) =>
    dsL(context)?.splashCheckFailedDesc ?? '인터넷 연결을 확인하고 다시 시도해주세요.';
