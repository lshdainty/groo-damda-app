// 연결 없음 실패의 꼴 — result-section.md "연결 없음" 줄 "[다시 시도] · 망이 돌아오면 저절로" 와 "연결이 없어 실패했으면 설명만
// 바꿉니다"(groo-design #340). 실패를 그리는 ds 부품(Result Section failure · Infinite List error)이 망이 돌아오는 순간
// [다시 시도] 를 한 번 부르는지, 망이 있을 때 난 실패 · 떼어진 뒤 · 다시 받는 중에는 부르지 않는지, Result Section 은 연결 없음
// 꼴에서 제목은 그대로 두고 설명만 연결 글로 쓰는지 잰다. 복구 신호는 가짜 Connectivity 로 넣는다(DeviceConnectivity.start 주입).
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/infinite_list/p_infinite_list.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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

const _title = '예산을 불러오지 못했어요';
const _serverDesc = '잠시 뒤 다시 시도해주세요.';
const _offlineDesc = '인터넷 연결을 확인하고 다시 시도해주세요.';

/// 보이는 글 — 그릴 때는 낱말 사이에 끊지 않는 표시(keepAll)가 끼므로 읽는 글(semanticsLabel)로 잰다.
String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).semanticsLabel!;

Widget _host(Widget child, {Locale locale = const Locale('ko')}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  home: Scaffold(body: child),
);

/// 실패 Result Section 하나 — [다시 시도] 를 누르면(저절로든 손으로든) [calls] 가 늘고, [loadingOnRetry] 면 다시 받는 중이 된다.
class _Failure extends StatefulWidget {
  const _Failure({
    required this.calls,
    this.loading = false,
    this.loadingOnRetry = false,
    this.withRetry = true,
    this.description = _serverDesc,
  });

  final List<int> calls;
  final bool loading;
  final bool loadingOnRetry;
  final bool withRetry;
  final String? description;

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
    title: _title,
    description: widget.description,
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

  group('Result Section 실패 — 글', () {
    testWidgets('연결 없음 실패 → 제목 그대로, 설명만 연결 글', (tester) async {
      await _watch(tester, _none);
      await tester.pumpWidget(_host(_Failure(calls: [])));

      expect(_text(tester, 'result-section-title'), _title);
      expect(_text(tester, 'result-section-description'), _offlineDesc);
    });

    testWidgets('망이 있을 때 난 실패(서버 오류) → 지금 글 그대로', (tester) async {
      await _watch(tester, _wifi);
      await tester.pumpWidget(_host(_Failure(calls: [])));

      expect(_text(tester, 'result-section-title'), _title);
      expect(_text(tester, 'result-section-description'), _serverDesc);
    });

    testWidgets('망이 있을 때 난 실패 → 그 뒤 끊겨도 연결 글로 바꾸지 않는다', (tester) async {
      final fake = await _watch(tester, _wifi);
      await tester.pumpWidget(_host(_Failure(calls: [])));

      fake.emit(_none);
      await tester.pump();
      expect(_text(tester, 'result-section-description'), _serverDesc);
    });

    testWidgets('망이 돌아오면 → 다시 시도 로딩 + 지금 글로 돌아간다', (tester) async {
      final fake = await _watch(tester, _none);
      await tester.pumpWidget(_host(_Failure(calls: [], loadingOnRetry: true)));
      expect(_text(tester, 'result-section-description'), _offlineDesc);

      fake.emit(_wifi);
      await tester.pump();
      expect(_text(tester, 'result-section-title'), _title);
      expect(_text(tester, 'result-section-description'), _serverDesc);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('result-section-primary')),
          matching: find.byType(PProgressCircle),
        ),
        findsOneWidget,
      );
    });

    testWidgets('다시 받기가 오프라인에서 실패로 끝나면 → 다시 연결 글', (tester) async {
      final fake = await _watch(tester, _none);
      await tester.pumpWidget(_host(_Failure(calls: [], loadingOnRetry: true)));
      fake.emit(_wifi);
      await tester.pump();
      fake.emit(_none);
      await tester.pump();
      tester.state<_FailureState>(find.byType(_Failure)).settle();
      await tester.pump();
      expect(_text(tester, 'result-section-description'), _offlineDesc);
    });

    testWidgets('[다시 시도] 가 없는 실패도 → 연결 글, 망이 돌아오면 지금 글', (tester) async {
      final fake = await _watch(tester, _none);
      await tester.pumpWidget(_host(_Failure(calls: [], withRetry: false)));
      expect(_text(tester, 'result-section-description'), _offlineDesc);

      fake.emit(_wifi);
      await tester.pump();
      expect(_text(tester, 'result-section-description'), _serverDesc);
    });

    testWidgets('설명이 없는 실패 → 연결 없음이어도 설명을 붙이지 않는다', (tester) async {
      await _watch(tester, _none);
      await tester.pumpWidget(_host(_Failure(calls: [], description: null)));

      expect(_text(tester, 'result-section-title'), _title);
      expect(
        find.byKey(const ValueKey('result-section-description')),
        findsNothing,
      );
    });

    testWidgets('비어 있음 · 완료 → 연결 없음이어도 글을 바꾸지 않는다', (tester) async {
      await _watch(tester, _none);
      for (final kind in [PResultKind.empty, PResultKind.done]) {
        await tester.pumpWidget(
          _host(
            PResultSection(
              kind: kind,
              icon: LucideIcons.receiptText300,
              title: '거래가 없어요',
              description: '거래를 기록하면 여기에 모여요.',
            ),
          ),
        );
        expect(
          _text(tester, 'result-section-description'),
          '거래를 기록하면 여기에 모여요.',
        );
      }
    });

    testWidgets('en — 연결 글도 en(#340 확정 글)', (tester) async {
      await _watch(tester, _none);
      await tester.pumpWidget(
        _host(_Failure(calls: []), locale: const Locale('en')),
      );
      expect(
        _text(tester, 'result-section-description'),
        'Check your internet connection and try again.',
      );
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

    testWidgets('다시 받는 중(retrying) → 망이 돌아와도 거듭 부르지 않는다', (tester) async {
      final fake = await _watch(tester, _none);
      var calls = 0;
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(
            status: PInfiniteListStatus.error,
            retrying: true,
            onRetry: () => calls++,
          ),
        ),
      );
      fake.emit(_wifi);
      await tester.pump();
      expect(calls, 0);
    });

    testWidgets('연결 없음 → 같은 글에 연결 문장을 잇는다(ko)', (tester) async {
      await _watch(tester, _none);
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(status: PInfiniteListStatus.error, onRetry: () {}),
        ),
      );
      expect(
        _text(tester, 'infinite-list-message'),
        '더 불러오지 못했어요. 인터넷 연결을 확인해주세요.',
      );
    });

    testWidgets('연결 없음 → 같은 글에 연결 문장을 잇는다(en)', (tester) async {
      await _watch(tester, _none);
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(status: PInfiniteListStatus.error, onRetry: () {}),
          locale: const Locale('en'),
        ),
      );
      expect(
        _text(tester, 'infinite-list-message'),
        "Couldn't load more. Check your internet connection.",
      );
    });

    testWidgets('망이 있을 때 못 불러옴(서버 오류) → 지금 글 그대로(ko · en)', (tester) async {
      final fake = await _watch(tester, _wifi);
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(status: PInfiniteListStatus.error, onRetry: () {}),
        ),
      );
      expect(_text(tester, 'infinite-list-message'), '더 불러오지 못했어요.');
      // 그 뒤 끊겨도 연결 글로 바꾸지 않는다 — 꼴은 실패가 자리 잡은 때 가른다
      fake.emit(_none);
      await tester.pump();
      expect(_text(tester, 'infinite-list-message'), '더 불러오지 못했어요.');
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(status: PInfiniteListStatus.error, onRetry: () {}),
          locale: const Locale('en'),
        ),
      );
      expect(_text(tester, 'infinite-list-message'), "Couldn't load more.");
    });

    testWidgets('망이 돌아오면 → 지금 글로 돌아간다', (tester) async {
      final fake = await _watch(tester, _none);
      await tester.pumpWidget(
        _host(
          PInfiniteListEnd(status: PInfiniteListStatus.error, onRetry: () {}),
        ),
      );
      fake.emit(_wifi);
      await tester.pump();
      expect(_text(tester, 'infinite-list-message'), '더 불러오지 못했어요.');
    });

    testWidgets('연결 글 — 폭 320 · 글자 200% 에서 양옆 여백 안에서 가운데 맞춰 줄을 바꾸고 넘치지 않는다', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await _watch(tester, _none);
      await tester.pumpWidget(
        _host(
          ListView(
            children: [
              PInfiniteListEnd(
                status: PInfiniteListStatus.error,
                onRetry: () {},
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final message = tester.getRect(
        find.byKey(const ValueKey('infinite-list-message')),
      );
      expect(message.left, greaterThanOrEqualTo(24));
      expect(message.right, lessThanOrEqualTo(320 - 24));
      expect(message.center.dx, closeTo(160, 0.5));
      // 한 줄에 들지 않는다 — 줄을 바꿨다
      expect(message.height, greaterThan(19 * 2 * 1.5));
    });
  });
}
