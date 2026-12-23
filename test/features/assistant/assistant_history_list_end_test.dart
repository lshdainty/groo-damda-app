// 비서 대화 기록의 다음 쪽 — 시트 안 긴 목록의 끝(PInfiniteListEnd, pagination.md "끝없이 불러오기" · groo-design#343 · #346). [더 보기] 버튼은
// 두지 않는다. 목록 끝이 300 안으로 오면 다음 쪽, 받는 중 원, 못 불러오면 목록 끝 글 + 다시 시도(스낵바 없음), 연결 없음이면
// (ㄹ) 글, 다시 받는 동안 단추에 로딩, 망이 돌아오면 그 쪽만 저절로 다시 받는다.
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_history_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/infinite_list/p_infinite_list.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';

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

List<AssistantConversationSummary> _rows(int from) => [
  for (var i = from; i < from + 20; i++)
    AssistantConversationSummary(
      id: 'C$i',
      title: '지어낸 대화 $i',
      turnCount: 2,
      closed: false,
    ),
];

/// 쪽마다 [next] 가 정한다 — null 이면 바로 돌려주고, Completer 면 그것을 기다린다.
class _Repo extends AssistantChatRepository {
  _Repo() : super(Dio());

  final asked = <int>[];
  Completer<void>? next;

  @override
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    asked.add(page);
    if (page > 0 && next != null) await next!.future;
    return AssistantConversationPage(
      items: _rows(page * 20),
      page: page,
      totalPages: 3,
    );
  }
}

Future<_Repo> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('ko'),
}) async {
  final repo = _Repo();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        assistantChatRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AssistantHistoryView(onOpen: (_) {}),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return repo;
}

Future<void> _toEnd(WidgetTester tester) async {
  await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -6000));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Finder get _end => find.byKey(const ValueKey('infinite-list-end'));
Finder get _retry => find.byKey(const ValueKey('infinite-list-retry'));

String _message(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('infinite-list-message')))
    .semanticsLabel!;

/// 다음 쪽을 한 번 실패시킨다(이미 받은 줄은 그대로).
Future<void> _failNext(WidgetTester tester, _Repo repo) async {
  repo.next = Completer<void>();
  await _toEnd(tester);
  repo.next!.completeError(Exception('boom'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  tearDown(DeviceConnectivity.debugReset);

  testWidgets('[더 보기] 버튼 없이 목록 끝 — 300 안으로 오면 다음 쪽을 받고, 받는 중 원', (
    tester,
  ) async {
    final repo = await _pump(tester);
    expect(find.byKey(const ValueKey('assistant-history-more')), findsNothing);
    expect(_end, findsOneWidget);
    expect(
      tester.widget<PInfiniteListEnd>(find.byType(PInfiniteListEnd)).status,
      PInfiniteListStatus.loading,
    );
    expect(repo.asked, [0]);
    repo.next = Completer<void>();
    await _toEnd(tester);
    expect(repo.asked, [0, 1]);
    // 받는 동안 — 1초가 지나면 원
    await tester.pump(const Duration(milliseconds: 1100));
    expect(
      find.byKey(const ValueKey('infinite-list-progress')),
      findsOneWidget,
    );
    repo.next!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(findPlain('지어낸 대화 39'), findsOneWidget);
    // 보관 안내는 목록 끝 아래에 그대로
    final l = AppLocalizations.of(tester.element(_end.first));
    expect(
      tester.getRect(findPlain(l.assistantHistoryRetention)).top,
      greaterThan(tester.getRect(_end.first).bottom - 0.5),
    );
  });

  testWidgets('다음 쪽 실패 — 스낵바 없이 목록 끝이 실패 꼴(글 + 다시 시도), 받은 줄은 그대로', (
    tester,
  ) async {
    final repo = await _pump(tester);
    await _failNext(tester, repo);
    expect(find.byType(PSnackbar), findsNothing);
    expect(_message(tester), '더 불러오지 못했어요.');
    expect(_retry, findsOneWidget);
    expect(findPlain('지어낸 대화 19'), findsOneWidget);
  });

  for (final (locale, want) in [
    (const Locale('ko'), '더 불러오지 못했어요. 인터넷 연결을 확인해주세요.'),
    (const Locale('en'), "Couldn't load more. Check your internet connection."),
  ]) {
    testWidgets('연결 없음으로 실패 — (ㄹ) 글 ${locale.languageCode}', (tester) async {
      DeviceConnectivity.debugOffline = true;
      final repo = await _pump(tester, locale: locale);
      await _failNext(tester, repo);
      expect(_message(tester), want);
    });
  }

  testWidgets('다시 시도 — 글 · 단추 그대로 단추에 로딩, 받으면 줄이 붙는다', (tester) async {
    final repo = await _pump(tester);
    await _failNext(tester, repo);
    repo.next = Completer<void>();
    await tester.tap(_retry);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(repo.asked, [0, 1, 1]);
    expect(_message(tester), '더 불러오지 못했어요.');
    expect(tester.widget<PButton>(_retry).loading, isTrue);
    repo.next!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_retry, findsNothing);
    await _toEnd(tester);
    expect(findPlain('지어낸 대화 39'), findsOneWidget);
  });

  testWidgets('망이 돌아오면 — 못 받은 그 쪽만 저절로 다시 받는다', (tester) async {
    final fake = _FakeConnectivity(ConnectivityResult.none);
    DeviceConnectivity.start(fake);
    await tester.pump();
    final repo = await _pump(tester);
    await _failNext(tester, repo);
    expect(repo.asked, [0, 1]);
    repo.next = null;
    fake.emit(ConnectivityResult.wifi);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(repo.asked, [0, 1, 1], reason: '첫 쪽은 다시 받지 않는다');
    expect(_retry, findsNothing);
  });
}
