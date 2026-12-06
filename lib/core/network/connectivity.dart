import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 기기의 연결 상태가 바뀔 때마다 "연결이 있는가" 를 흘린다(`connectivity_plus`).
///
/// 망(와이파이 · 셀룰러 · 유선 …)이 하나라도 있으면 true, 없으면(`none`) false. 바뀔 때만 오고, 처음 들을 때 지금 상태가 한 번
/// 올 수 있다. 와이파이에 붙었어도 인터넷이 막힌 경우(공유기 · 로그인 페이지)는 true 다 — 정말 닿는지는 요청이 말한다.
///
/// 플러그인이 없는 자리(위젯 테스트)에서 나는 오류는 삼킨다 — 연결 감시는 덤이고, 사용자는 [다시 시도] 로 늘 다시 할 수 있다.
/// 테스트는 이 provider 를 가짜 흐름으로 바꿔 끼운다.
final connectivityOnlineProvider = Provider<Stream<bool>>(
  (ref) => Connectivity().onConnectivityChanged
      .map((results) => results.any((r) => r != ConnectivityResult.none))
      .handleError((Object _) {}),
);

/// 연결이 없다가 생긴 순간에 [onRestored] 를 부른다 — 처음 받은 상태가 "있음" 이면 부르지 않는다(이미 있던 연결로는 결과가
/// 같다 — 돌면 실패만 되풀이한다).
StreamSubscription<bool> listenConnectionRestored(
  Stream<bool> online,
  void Function() onRestored,
) {
  bool? last;
  return online.listen((now) {
    final was = last;
    last = now;
    if (was == false && now) onRestored();
  });
}
