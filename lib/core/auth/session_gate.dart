import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 이 컨테이너가 서버에 요청을 보내도 되는가 — 컨테이너마다 하나.
///
/// 쿠키 저장소는 기기에 하나라, 새 사람이 로그인하는 동안(인가코드 교환 → 세션 확인)에는 **쿠키가 이미 새 사람 것인데 화면과
/// 하던 일은 앞사람 것**인 틈이 있다. 그때 앞사람이 하던 일(여러 건 이어 보내기의 나머지 · 이어지는 재시도 · 띠의 [다시 시도])이
/// 나가면 새 사람 계정에 남는다. 그래서 로그인이 끝나면 문을 닫고, 같은 사람으로 확인됐을 때만 다시 연다. 다른 사람이면 닫힌 채
/// 컨테이너가 버려진다(`SessionScope`).
///
/// 닫힌 동안에도 로그인 자체의 요청(교환 · 확인 · 로그아웃)은 나간다 — 보내고 막는 일은 `SessionInterceptor` 가 한다.
///
/// 연결 실패 · 앱 가려짐 · 복귀는 로그인이 끝난 것이 아니다 — 닫지 않는다.
class SessionGate {
  int? _owner;
  bool _open = true;
  int _serial = 0;

  /// 요청을 보내도 되는가.
  bool get isOpen => _open;

  /// 몇 번째 세션인가 — 닫힐 때마다 오른다. 앞 세션에 보낸 요청의 늦은 답을 가려낸다(그 답의 쿠키를 저장하지 않는다).
  int get serial => _serial;

  /// 로그인이 끝났다(로그아웃 · 만료) — 앱 셸이 요청을 보내는 띠를 버린다.
  void Function()? onEnded;

  /// 닫힌 동안 쓰기 하나를 막았다 — 그 실패를 띠로 알리지 않게 앱 셸이 전한다.
  void Function()? onWriteBlocked;

  /// 로그인이 끝났다 — 닫고 알린다.
  void end() {
    _close();
    onEnded?.call();
  }

  /// 로그인 교환을 **보내기 전에** 부른다 — 이 뒤로는 언제든 쿠키가 새 사람 것이 될 수 있다. 교환이 거절돼 쿠키가 그대로면
  /// 돌려주는 함수로 되돌린다.
  void Function() suspend() {
    final wasOpen = _open;
    _close();
    final mine = _serial;
    return () {
      // 그사이 로그아웃이 끼어들었으면 닫힌 채 둔다
      if (_serial == mine) _open = wasOpen;
    };
  }

  /// 지금 쿠키가 누구 것인지 확인했다 — 이 컨테이너의 첫 사람이거나 같은 사람이면 연다.
  void confirm(int userRowId) {
    _owner ??= userRowId;
    if (_owner == userRowId) {
      _open = true;
    } else {
      _close();
    }
  }

  /// 로그인이 없다고 확인됐다(세션 확인이 401) — 로그인해 있던 컨테이너면 끝난 것이다.
  void confirmNone() {
    if (_owner != null) end();
  }

  void _close() {
    _open = false;
    _serial++;
  }
}

final sessionGateProvider = Provider<SessionGate>((ref) => SessionGate());

/// 세션이 끝나 보내지 않은 요청 — `ApiException` 의 `SESSION_ENDED` 가 된다.
class SessionEndedException implements Exception {
  const SessionEndedException();

  @override
  String toString() => 'SessionEndedException';
}
