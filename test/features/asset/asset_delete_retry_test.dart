// 자산 삭제가 실패한 띠의 [다시 시도] — 확인창에 없던 반복까지 묻지 않고 멈추지 않는다.
//
// 자산을 지우면 그 자산을 쓰는 켜 둔 반복도 함께 멈춘다. 띠가 떠 있는 사이 새 반복이 생겼으면 바로 지우지 않고 확인창을 새
// 내용으로 다시 연다. 화면을 떠났으면 지우지 않고 지우지 못했다고만 알린다. 웹 asset-delete-retry.test.tsx 와 같은 규칙.
//
// 저장소 · 확인창 · 스낵바는 진짜고 서버만 가짜다. 지운 표시가 남으므로 시험마다 새 번호를 쓴다.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_actions.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';

int _id = 100;

class _Server implements HttpClientAdapter {
  /// 이 자산을 쓰는 켜 둔 반복 — 번호 → 이름
  Map<int, String> active = {};
  bool failDelete = true;
  bool failRead = false;
  Completer<void>? holdPost;
  int deletes = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    var ok = true;
    Object data = <String, Object>{};
    if (options.method == 'DELETE') {
      deletes++;
      ok = !failDelete;
      if (ok) active = {};
    } else if (options.method == 'POST') {
      await holdPost?.future;
      active = {...active, 9: '새 구독'};
    } else if (path.contains('recurring')) {
      ok = !failRead;
      data = {
        'recurringTransactions': [
          for (final e in active.entries)
            {
              'rowId': e.key,
              'merchant': e.value,
              'expenseType': 'EXPENSE',
              'frequency': 'MONTHLY',
              'assetRowId': _id,
              'isActive': 'Y',
            },
        ],
      };
    }
    return ResponseBody.fromString(
      jsonEncode({'success': ok, 'code': 'X', 'data': data}),
      ok ? 200 : 500,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final _retry = find.byKey(const ValueKey('snackbar-action'));
final _dialog = find.byType(PAlertDialogView);
Finder _inDialog(String text) =>
    find.descendant(of: _dialog, matching: findText(text));

late _Server _server;
late ProviderContainer _c;
late GlobalKey<NavigatorState> _nav;
late int _retried;

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.tap(what);
  await tester.pumpAndSettle();
}

/// 자산 삭제를 눌러 실패 띠까지 — 그 뒤 삭제는 성공한다
Future<void> _fail(
  WidgetTester tester, {
  Map<int, String> active = const {},
  bool unreadable = false,
}) async {
  _server = _Server()
    ..active = active
    ..failRead = unreadable;
  _nav = GlobalKey();
  _retried = 0;
  final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid'))
    ..httpClientAdapter = _server;
  _c = ProviderContainer(
    overrides: [
      dioProvider.overrideWith((ref) async => dio),
      assetsProvider.overrideWith((ref) async => const []),
    ],
    retry: (_, _) => null,
  );
  addTearDown(_c.dispose);
  final asset = Asset(rowId: _id, assetName: '통장', assetType: 'BANK_ACCOUNT');
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: _c,
      child: MaterialApp(
        navigatorKey: _nav,
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (_, child) => PSnackbarHost(closeLabel: '닫기', child: child!),
        home: const Text('첫 화면'),
      ),
    ),
  );
  unawaited(
    _nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => assetActions.confirmAndDelete(
                context,
                asset,
                onRetried: () => _retried++,
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, findText('열기'));
  await _tap(
    tester,
    _inDialog(active.isEmpty || unreadable ? '삭제' : '삭제하고 일시정지'),
  );
  expect(_server.deletes, 1);
  expect(_retry, findsOneWidget);
  _server
    ..failDelete = false
    ..failRead = false;
}

void main() {
  setUp(() => _id++);

  for (final (name, now) in [
    ('그대로면', {1: '구독', 2: '보험'}),
    ('줄었으면', {2: '보험'}),
    ('없어졌으면', <int, String>{}),
  ]) {
    testWidgets('보인 반복이 $name 묻지 않고 바로 지운다', (tester) async {
      await _fail(tester, active: {1: '구독', 2: '보험'});
      _server.active = now;
      await _tap(tester, _retry);
      expect(_server.deletes, 2);
      expect(_dialog, findsNothing);
      expect(_retried, 1);
    });
  }

  testWidgets('새 반복이 생겼으면 지우지 않고 확인창을 새 내용으로 다시 연다', (tester) async {
    await _fail(tester, active: {1: '구독'});
    _server.active = {1: '구독', 2: '새 구독'};
    await _tap(tester, _retry);
    expect(_server.deletes, 1);
    expect(_server.active, hasLength(2));
    expect(_retried, 0, reason: '아직 지우지 않았다');
    expect(findPlainContaining('반복 거래 2개("구독", "새 구독")'), findsOneWidget);
    expect(_retry, findsNothing);
    // 새 내용을 보고 누르면 지운다 — 화면 뒷정리도 한 번
    await _tap(tester, _inDialog('삭제하고 일시정지'));
    expect(_server.deletes, 2);
    expect(_dialog, findsNothing);
    expect(_retried, 1);
  });

  testWidgets('다시 연 확인창에서 취소하면 지우지 않는다', (tester) async {
    await _fail(tester);
    _server.active = {2: '새 구독'};
    await _tap(tester, _retry);
    await _tap(tester, _inDialog('취소'));
    expect(_server.deletes, 1);
    expect(_retried, 0);
  });

  testWidgets('다시 연 확인창에서 또 실패하면 그 내용을 기준으로 다시 한다', (tester) async {
    await _fail(tester);
    _server
      ..active = {2: '새 구독'}
      ..failDelete = true;
    await _tap(tester, _retry);
    await _tap(tester, _inDialog('삭제하고 일시정지'));
    expect(_server.deletes, 2);
    _server.failDelete = false;
    await _tap(tester, _retry);
    expect(_server.deletes, 3);
    expect(_dialog, findsNothing);
    expect(_retried, 1);
  });

  testWidgets('확인창이 반복을 못 보였으면 켜 둔 반복이 있을 때 다시 묻는다', (tester) async {
    await _fail(tester, active: {1: '구독'}, unreadable: true);
    await _tap(tester, _retry);
    expect(_server.deletes, 1);
    expect(findPlainContaining('반복 거래 1개("구독")'), findsOneWidget);
  });

  testWidgets('지금 반복을 못 받으면 지우지 않고 실패 띠를 다시 띄운다', (tester) async {
    await _fail(tester);
    _server.failRead = true;
    await _tap(tester, _retry);
    expect(_server.deletes, 1);
    expect(findPlain('자산을 삭제하지 못했어요.'), findsOneWidget);
    expect(_retry, findsOneWidget);
  });

  testWidgets('반복을 만드는 중이면 끝난 뒤에 본다', (tester) async {
    await _fail(tester);
    _server.holdPost = Completer();
    unawaited(
      _c
          .read(recurringRepositoryProvider.future)
          .then(
            (r) => r.create(
              expenseType: 'EXPENSE',
              amount: 1,
              frequency: 'MONTHLY',
              startDate: '2026-12-31',
              assetRowId: _id,
            ),
          ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, _retry);
    expect(_server.deletes, 1);
    _server.holdPost!.complete();
    await tester.pumpAndSettle();
    expect(_server.deletes, 1);
    expect(findPlainContaining('반복 거래 1개("새 구독")'), findsOneWidget);
  });

  for (final (name, leave) in [
    ('뒤로 나갔고', () => _nav.currentState!.pop()),
    (
      '다른 화면을 열었고',
      () => unawaited(
        _nav.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const Text('다른 화면')),
        ),
      ),
    ),
  ]) {
    testWidgets('$name 새 반복이 생겼으면 지우지 못했다고만 알린다', (tester) async {
      await _fail(tester);
      leave();
      await tester.pumpAndSettle();
      _server.active = {2: '새 구독'};
      await _tap(tester, _retry);
      expect(_server.deletes, 1);
      expect(_dialog, findsNothing);
      expect(findPlain('자산을 삭제하지 못했어요. 잠시 뒤 다시 시도해주세요.'), findsOneWidget);
      expect(_retry, findsNothing);
      expect(_retried, 0);
    });
  }

  testWidgets('화면을 떠났어도 달라진 것이 없으면 지운다', (tester) async {
    await _fail(tester, active: {1: '구독'});
    _nav.currentState!.pop();
    await tester.pumpAndSettle();
    await _tap(tester, _retry);
    expect(_server.deletes, 2);
  });

  testWidgets('그 사이 지운 자산이면 아무것도 하지 않는다', (tester) async {
    await _fail(tester);
    unawaited(
      _c
          .read(assetRepositoryProvider.future)
          .then((r) => r.delete(_id, stopRecurrings: true)),
    );
    await tester.pumpAndSettle();
    await _tap(tester, _retry);
    expect(_server.deletes, 2, reason: '실패한 것 + 다시 지운 것');
    expect(findPlainContaining('못했어요'), findsNothing);
  });
}
