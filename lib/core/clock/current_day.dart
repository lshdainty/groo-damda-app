import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/clock/clock.dart';

/// [at] 이 든 날의 0시(기기 시간대).
DateTime dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// 오늘(0시) — 날이 바뀔 때만 값이 바뀐다. "오늘" 을 기준으로 받는 값(오늘의 별자리 · 밤하늘 · 도감)이 이것을 지켜보면
/// 앱을 켜 둔 채 자정을 넘기거나, 백그라운드에서 다음 날 돌아와도 새 날 것을 다시 받는다(QA 12-25 안드 A4).
///
/// 자정 바로 뒤(1초)에 맞춘 타이머 하나로 넘어가고, 백그라운드에서는 엔진이 타이머를 세우므로 앞으로 돌아올 때 한 번 더
/// 맞춘다(`nowTickProvider` 와 같은 자리). 시계는 [clockProvider] 라 시험이 오늘을 고정 · 이동할 수 있다.
class CurrentDay extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    final clock = ref.watch(clockProvider);
    final lifecycle = AppLifecycleListener(onResume: () => _sync(clock));
    ref.onDispose(() {
      _timer?.cancel();
      lifecycle.dispose();
    });
    final today = dayOf(clock());
    _schedule(clock, today);
    return today;
  }

  void _sync(DateTime Function() clock) {
    final today = dayOf(clock());
    if (today != state) state = today;
    _schedule(clock, today);
  }

  void _schedule(DateTime Function() clock, DateTime today) {
    _timer?.cancel();
    final next = DateTime(today.year, today.month, today.day + 1);
    final wait = next.difference(clock()) + const Duration(seconds: 1);
    _timer = Timer(wait.isNegative ? Duration.zero : wait, () => _sync(clock));
  }
}

final currentDayProvider = NotifierProvider<CurrentDay, DateTime>(
  CurrentDay.new,
);
