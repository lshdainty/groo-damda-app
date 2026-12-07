import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// 기기가 지금 오프라인인가 — 웹 `navigator.onLine === false` 와 같은 자리.
///
/// 망 오류(Dio connectionError 등, 코드 `NETWORK`)를 두 갈래로 가를 때 쓴다 — 기기가 오프라인이면
/// "인터넷에 연결돼 있지 않아요. 연결을 …", 온라인인데 서버에 닿지 못했으면 "서버에 연결하지 못했어요. …".
/// 오류 글은 그리는 순간 골라야 해서 기다릴 수 없다 — 마지막으로 들은 연결 상태를 쥐고 동기로 답한다.
/// 모르면(듣기 전 · 플러그인이 없는 시험) 온라인으로 본다.
abstract final class DeviceConnectivity {
  static bool _offline = false;
  static StreamSubscription<List<ConnectivityResult>>? _sub;

  /// 마지막으로 들은 연결 상태가 "연결 없음" 뿐인가.
  static bool get isOffline => _offline;

  /// 앱을 띄울 때 한 번 — 지금 상태를 받고 바뀔 때마다 따라간다. 실패해도 던지지 않는다(온라인으로 본다).
  static void start([Connectivity? connectivity]) {
    if (_sub != null) return;
    final c = connectivity ?? Connectivity();
    try {
      _sub = c.onConnectivityChanged.listen(
        (r) => _offline = isOfflineResult(r),
        onError: (Object _) {},
      );
      unawaited(
        c
            .checkConnectivity()
            .then((r) => _offline = isOfflineResult(r))
            .catchError((Object _) => _offline),
      );
    } on Object {
      _offline = false;
    }
  }

  /// 시험이 상태를 정한다.
  @visibleForTesting
  static set debugOffline(bool value) => _offline = value;
}

/// 연결 결과가 "연결 없음" 뿐인가 — 빈 목록은 모름이라 온라인으로 본다.
bool isOfflineResult(List<ConnectivityResult> results) =>
    results.isNotEmpty && results.every((r) => r == ConnectivityResult.none);
