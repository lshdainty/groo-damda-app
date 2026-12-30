import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show ProviderBase, ProviderException, ProviderOrFamily;

import 'package:groo_damda_app/app/query_failure/query_failure_marks.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/expense_split/application/expense_split_providers.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';

/// 실패를 그 자리에서 말하지 않고 "…" · 빈 목록으로 읽는 조회 — 참조([referenceProviders])와, 제 화면에서는 실패를 그리지만
/// 다른 시트가 값만 읽는 목록.
final Set<ProviderOrFamily> _silentLists = {
  ...referenceProviders,
  presetListProvider,
  recurringListProvider,
  dutchPayListProvider,
  expenseSplitsProvider,
  savingGoalListProvider,
  watchGroupsProvider,
};

/// 값 없이 실패한 목록을 다시 받는다(`ProviderScope.observers`, `app/session_scope.dart`).
///
/// 이 목록들은 앱 세션 내내 쥐고 있는 조회라 **실패도 쥐고 있다** — 탭을 옮기거나 앱을 접었다 펴기 전에는 아무도 다시 받지
/// 않아, 거래 수정 폼의 카테고리가 인터넷이 돌아온 뒤에도 "…" 로 남았다(QA). 웹은 react-query 가 두 때에 다시 받는다 —
/// 새로 붙는 화면(`retryOnMount`)과 망이 돌아온 때(`refetchOnReconnect`). 그 둘의 앱 판이다.
///
/// - **시트를 열 때** — 까닭을 가리지 않고 다시 받는다. 와이파이에 붙은 채 인터넷만 끊겼다 돌아오면 연결 신호가 없어 이 길뿐이다.
/// - **망이 돌아왔을 때**([DeviceConnectivity.listenRestored]) — 서버에 닿지 못한 실패만. 서버가 답한 실패(4xx · 5xx)는 망과
///   상관없다(웹 `isOfflineFailure` 와 같은 갈래).
///
/// 한 때에 목록마다 한 번이다 — 받는 중인 것 · 받은 것은 건드리지 않고, 다시 실패해도 다음 때까지 기다린다. 지켜보는 화면이 없는
/// 목록은 비워 두기만 하고 다음에 읽을 때 받는다.
final class FailedListRefetch extends ProviderObserver {
  FailedListRefetch({ValueListenable<int>? openSheets})
    : _openSheets = openSheets ?? pBottomSheetOpenCount {
    _open = _openSheets.value;
    _openSheets.addListener(_onSheets);
    _restored = DeviceConnectivity.listenRestored(
      () => _refetch(onlyUnreached: true),
    );
  }

  final ValueListenable<int> _openSheets;
  late int _open;
  late final StreamSubscription<bool> _restored;

  /// 값 없이 실패해 있는 목록(family 는 인자마다) → 그 컨테이너와 까닭.
  final Map<ProviderBase<Object?>, (ProviderContainer, Object)> _failed = {};

  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) {
    if (newValue is! AsyncValue<Object?>) return;
    final provider = context.provider;
    if (!_silentLists.contains(provider) &&
        !_silentLists.contains(provider.from)) {
      return;
    }
    final error = newValue.error;
    if (error == null || newValue.isLoading || newValue.hasValue) {
      _failed.remove(provider);
    } else {
      _failed[provider] = (context.container, error);
    }
  }

  void _onSheets() {
    final opened = _openSheets.value > _open;
    _open = _openSheets.value;
    // 시트가 만들어지는 중(빌드 안)에 불린다 — 그 구간이 끝난 직후에 비운다
    if (opened) scheduleMicrotask(_refetch);
  }

  void _refetch({bool onlyUnreached = false}) {
    final targets = [
      for (final MapEntry(key: provider, value: (container, error))
          in _failed.entries)
        if (!onlyUnreached || _unreached(error)) (container, provider),
    ];
    for (final (container, provider) in targets) {
      _failed.remove(provider);
      container.invalidate(provider);
    }
  }

  static bool _unreached(Object error) {
    var e = error;
    while (e is ProviderException) {
      e = e.exception;
    }
    return e is ApiException && e.statusCode == null;
  }

  /// 컨테이너를 갈 때(계정 전환 · 세션 재생성) — 앞 컨테이너의 실패를 버린다.
  void reset() => _failed.clear();

  void dispose() {
    _openSheets.removeListener(_onSheets);
    unawaited(_restored.cancel());
    _failed.clear();
  }
}
