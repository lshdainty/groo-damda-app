import 'dart:async';

/// 번호마다 지금 도는 일 — 다른 자리가 그 일이 끝나기를 기다린다.
class RunningById {
  final _running = <int, List<Future<void>>>{};

  bool contains(int id) => _running.containsKey(id);

  /// [run] 을 한다 — 끝날 때까지(성공이든 실패든) [settled] 가 기다린다
  Future<T> run<T>(int id, Future<T> Function() run) async {
    final done = Completer<void>();
    final all = _running[id] ??= [];
    all.add(done.future);
    try {
      return await run();
    } finally {
      all.remove(done.future);
      if (all.isEmpty) _running.remove(id);
      done.complete();
    }
  }

  /// 도는 일이 모두 끝날 때까지 기다린다 — 기다리는 사이 새로 시작한 일도 기다린다
  Future<void> settled(int id) async {
    for (var all = _running[id]; all != null; all = _running[id]) {
      await all.last;
    }
  }
}
