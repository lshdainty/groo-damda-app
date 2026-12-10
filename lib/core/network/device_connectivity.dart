import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// 기기의 연결 상태 — 앱에 하나뿐인 연결 감시(`connectivity_plus`). 웹 `navigator.onLine` 과 `online` 이벤트 자리.
///
/// - [isOffline]: 망 오류(Dio connectionError 등, 코드 `NETWORK`)를 두 갈래로 가를 때 쓴다 — 기기가 오프라인이면
///   "인터넷에 연결돼 있지 않아요. 연결을 …", 온라인인데 서버에 닿지 못했으면 "서버에 연결하지 못했어요. …". 오류 글은 그리는
///   순간 골라야 해서 기다릴 수 없다 — 마지막으로 들은 연결 상태를 쥐고 동기로 답한다.
/// - [listenRestored]: 연결이 없다가 생긴 순간을 알린다(스플래시 세션 확인 실패의 저절로 다시 확인).
///
/// 모르면(듣기 전 · 플러그인이 없는 시험) 온라인으로 본다. 와이파이에 붙었어도 인터넷이 막힌 경우(공유기 · 로그인 페이지)는
/// 온라인이다 — 정말 닿는지는 요청이 말한다.
///
/// 플러그인 흐름은 여러 곳이 따로 듣지 않는다 — 공유 흐름이라 처음 들을 때 오는 지금 상태를 먼저 들은 쪽만 받는다. 나중에
/// 붙은 쪽은 첫 "연결 없음" 을 못 받아 "없다가 생김" 을 놓쳤다(QA 1c — 오프라인으로 켠 뒤 망이 돌아와도 다시 확인하지 않음).
/// 그래서 여기 한 곳이 듣고, 듣는 쪽은 지금 상태를 먼저 채운 뒤 바뀜만 받는다.
abstract final class DeviceConnectivity {
  static bool _offline = false;
  static StreamSubscription<List<ConnectivityResult>>? _sub;
  static StreamController<bool> _online = StreamController<bool>.broadcast();

  /// 마지막으로 들은 연결 상태가 "연결 없음" 뿐인가.
  static bool get isOffline => _offline;

  /// 앱을 띄울 때 한 번 — 지금 상태를 받고 바뀔 때마다 따라간다. 실패해도 던지지 않는다(온라인으로 본다).
  static void start([Connectivity? connectivity]) {
    if (_sub != null) return;
    final c = connectivity ?? Connectivity();
    try {
      _sub = c.onConnectivityChanged.listen(
        (r) => _set(isOfflineResult(r)),
        onError: (Object _) {},
      );
      unawaited(
        c
            .checkConnectivity()
            .then((r) => _set(isOfflineResult(r)))
            .catchError((Object _) {}),
      );
    } on Object {
      _offline = false;
    }
  }

  static void _set(bool offline) {
    _offline = offline;
    _online.add(!offline);
  }

  /// 연결이 없다가 생긴 순간에 [onRestored] 를 부른다. 들을 때 지금 상태([isOffline])를 먼저 채운다 — 이미 오프라인이면 다음
  /// "연결 있음" 이 곧 "없다가 생김" 이다. 지금 온라인이면 이미 있던 연결로는 결과가 같다(돌면 실패만 되풀이한다).
  static StreamSubscription<bool> listenRestored(void Function() onRestored) {
    var last = !_offline;
    return _online.stream.listen((now) {
      final was = last;
      last = now;
      if (!was && now) onRestored();
    });
  }

  /// 시험이 상태를 정한다.
  @visibleForTesting
  static set debugOffline(bool value) => _offline = value;

  /// 시험 사이에 감시를 걷는다 — 다음 시험이 [start] 로 새 흐름을 듣게.
  @visibleForTesting
  static Future<void> debugReset() async {
    await _sub?.cancel();
    _sub = null;
    _offline = false;
    await _online.close();
    _online = StreamController<bool>.broadcast();
  }
}

/// 연결 결과가 "연결 없음" 뿐인가 — 빈 목록은 모름이라 온라인으로 본다.
bool isOfflineResult(List<ConnectivityResult> results) =>
    results.isNotEmpty && results.every((r) => r == ConnectivityResult.none);
