// 연결 없음 실패의 저절로 다시 시도 — result-section.md "연결 없음" 줄 "[다시 시도] · 망이 돌아오면 저절로". 실패를 그리는 ds
// 부품(Result Section failure · Infinite List error)이 망이 돌아오는 순간 [다시 시도] 를 한 번 부르는지, 망이 있을 때 난 실패 ·
// 떼어진 뒤 · 다시 받는 중에는 부르지 않는지 잰다. 복구 신호는 가짜 Connectivity 로 넣는다(DeviceConnectivity.start 주입).
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/infinite_list/p_infinite_list.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';

/// 플러그인 대신 — [emit] 으로 연결 상태를 흘린다.
class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.initial);

  final ConnectivityResult initial;
  final _changes = StreamController<List<ConnectivityResult>>.broadcast();

  void emit(ConnectivityResult r) => _changes.add([r]);

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [initial];
}

const _none = ConnectivityResult.none;
const _wifi = ConnectivityResult.wifi;

Widget _host(Widget child) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(body: child),
);

/// 실패 Result Section 하나 — [다시 시도] 를 누르면(저절로든 손으로든) [calls] 가 늘고, [loadingOnRetry] 면 다시 받는 중이 된다.
class _Failure extends StatefulWidget {
  const _Failure({
    required this.calls,
    this.loading = false,
    this.loadingOnRetry = false,
    this.withRetry = true,
  });

  final List<int> calls;
  final bool loading;
  final bool loadingOnRetry;
  final bool withRetry;

  @override
  State<_Failure> createState() => _FailureState();
}

class _FailureState extends State<_Failure> {
  late bool _loading = widget.loading;

  /// 다시 받기가 끝났다(실패로) — 받는 중을 내린다.
  void settle() => setState(() => _loading = false);

  @override
  Widget build(BuildContext context) => PResultSection(
    kind: PResultKind.failure,
    title: '거래를 불러오지 못했어요',
    description: '잠시 뒤 다시 시도해주세요.',
    primaryAction: widget.withRetry
        ? PResultAction(
            label: '다시 시도',
            loading: _loading,
            onPressed: () {
              widget.calls.add(1);
              if (widget.loadingOnRetry) setState(() => _loading = true);
            },
          )
        : null,
  );
}

/// 감시를 켜고 지금 상태를 받을 때까지 돈다.
Future<_FakeConnectivity> _watch(
  WidgetTester tester,
  ConnectivityResult initial,
) async {
  final fake = _FakeConnectivity(initial);
  DeviceConnectivity.start(fake);
  await tester.pump();
  expect(DeviceConnectivity.isOffline, initial == _none);
  return fake;
}

void main() {
  tearDown(DeviceConnectivity.debugReset);

  group('Result Section 실패', () {
    testWidgets('연결 없음 실패 → 망이 돌아오면 [다시 시도] 를 한 번 부른다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(_host(_Failure(calls: calls)));

      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));
    });

    testWidgets('망이 있을 때 난 실패(서버 오류 꼴) → 끊겼다 돌아와도 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _wifi);
      final calls = <int>[];
      await tester.pumpWidget(_host(_Failure(calls: calls)));

      fake.emit(_none);
      await tester.pump();
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('떼어진 뒤 → 망이 돌아와도 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(_host(_Failure(calls: calls)));
      await tester.pumpWidget(_host(const SizedBox.shrink()));

      fake.emit(_wifi);
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('다시 받는 중 → 망이 돌아와도 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(_host(_Failure(calls: calls, loading: true)));

      fake.emit(_wifi);
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('복구 신호 두 번 연달아(그림 사이 없이) → 한 번만 부른다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(
        _host(_Failure(calls: calls, loadingOnRetry: true)),
      );

      fake
        ..emit(_wifi)
        ..emit(_none)
        ..emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));
    });

    testWidgets('복구 신호 두 번(사이에 그림) — 불러오는 중이면 한 번만 부른다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(
        _host(_Failure(calls: calls, loadingOnRetry: true)),
      );

      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));
      fake.emit(_none);
      await tester.pump();
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));
    });

    testWidgets('다시 받기가 오프라인에서 실패로 끝나면 — 다음 복구에 또 부른다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(
        _host(_Failure(calls: calls, loadingOnRetry: true)),
      );
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));

      // 다시 끊겼고, 그 다시 받기도 실패로 끝났다 — 여전히 연결 없음 꼴
      fake.emit(_none);
      await tester.pump();
      tester.state<_FailureState>(find.byType(_Failure)).settle();
      await tester.pump();
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(2));
    });

    testWidgets('다시 받기가 망이 있는데 실패로 끝나면 — 서버 오류 꼴이라 더 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(
        _host(_Failure(calls: calls, loadingOnRetry: true)),
      );
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));

      // 망이 있는 채 실패로 끝났다 → 그 뒤 끊겼다 돌아와도 사용자 몫
      tester.state<_FailureState>(find.byType(_Failure)).settle();
      await tester.pump();
      fake.emit(_none);
      await tester.pump();
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, hasLength(1));
    });

    testWidgets('[다시 시도] 가 없는 실패 → 그대로 둔다', (tester) async {
      final fake = await _watch(tester, _none);
      final calls = <int>[];
      await tester.pumpWidget(_host(_Failure(calls: calls, withRetry: false)));

      fake.emit(_wifi);
      await tester.pump();
      expect(calls, isEmpty);
    });
  });

  group('Infinite List 끝 자리 — 못 불러옴', () {
    testWidgets('연결 없음 → 망이 돌아오면 [다시 시도] 를 한 번 부른다', (tester) async {
      final fake = await _watch(tester, _none);
      var calls = 0;
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(
            status: PInfiniteListStatus.error,
            onRetry: () => calls++,
          ),
        ),
      );

      fake
        ..emit(_wifi)
        ..emit(_none)
        ..emit(_wifi);
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('망이 있을 때 못 불러옴 → 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _wifi);
      var calls = 0;
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(
            status: PInfiniteListStatus.error,
            onRetry: () => calls++,
          ),
        ),
      );

      fake.emit(_none);
      await tester.pump();
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, 0);
    });

    testWidgets('받는 중 · 끝 → 듣지 않는다', (tester) async {
      final fake = await _watch(tester, _none);
      var calls = 0;
      for (final status in [
        PInfiniteListStatus.loading,
        PInfiniteListStatus.end,
      ]) {
        await tester.pumpWidget(
          _host(PInfiniteListEnd(status: status, onRetry: () => calls++)),
        );
        fake.emit(_wifi);
        await tester.pump();
        fake.emit(_none);
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 2));
      expect(calls, 0);
    });
  });
}
