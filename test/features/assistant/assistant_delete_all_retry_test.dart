// [전체 지우기] 가 실패한 띠의 [다시 시도] — 전체 지우기를 다시 부르지 않는다. 누를 때 보이던 대화까지만 하나씩 지우고, 그 뒤에
// 시작했거나 이어 말한 대화는 남긴다(되살릴 수 없는 삭제다). 웹 `HistoryView.delete-all.test.tsx` 와 같은 규칙.
// 진짜 요청 없음 — 서버를 흉내 낸 가짜 저장소.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_history_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';

AssistantConversationSummary _c(String id, String? at, {int turns = 1}) =>
    AssistantConversationSummary(
      id: id,
      title: id,
      turnCount: turns,
      lastTurnAt: at,
      closed: false,
    );

ApiException _error(String code, [int? status]) =>
    ApiException(code: code, message: '', statusCode: status);

/// 서버처럼 최근 순으로 쪽을 나눠 준다.
class _Repo extends AssistantChatRepository {
  _Repo(this.items, {this.pageSize = 20}) : super(Dio());

  List<AssistantConversationSummary> items;
  final int pageSize;
  final calls = <String>[];
  ApiException? allError = _error('COMMON_500', 500);
  final errors = <String, ApiException>{};
  final listErrors = <int, ApiException>{};
  Future<void> Function()? onDelete;
  StreamController<AssistantStreamEvent>? flow;

  List<String> get ids => [for (final i in items) i.id];

  @override
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    calls.add('GET $page');
    if (listErrors[page] case final e?) throw e;
    return AssistantConversationPage(
      items: items.skip(page * pageSize).take(pageSize).toList(),
      page: page,
      totalPages: (items.length / pageSize).ceil(),
    );
  }

  @override
  Future<void> deleteConversation(String id) async {
    calls.add('DELETE $id');
    await onDelete?.call();
    if (errors[id] case final e?) {
      if (e.statusCode == 404) {
        items = [...items]..removeWhere((i) => i.id == id);
      }
      throw e;
    }
    items = [...items]..removeWhere((i) => i.id == id);
  }

  @override
  Future<void> deleteAllConversations() async {
    calls.add('DELETE all');
    if (allError case final e?) throw e;
    items = [];
  }

  @override
  Stream<AssistantStreamEvent> ask({
    required String question,
    String? conversation,
    required CancelToken cancelToken,
  }) {
    flow = StreamController<AssistantStreamEvent>();
    return flow!.stream;
  }
}

late AppLocalizations l;
late ProviderContainer container;

Future<void> _open(WidgetTester tester, _Repo repo) async {
  container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      assistantChatRepositoryProvider.overrideWith((ref) async => repo),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) =>
            PSnackbarHost(closeLabel: '닫기', child: child!),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Consumer(
              builder: (context, ref, _) {
                ref.watch(assistantChatProvider);
                return Column(
                  children: [
                    TextButton(
                      key: const ValueKey('all'),
                      onPressed: () => confirmDeleteAllConversations(context),
                      child: const Text('all'),
                    ),
                    AssistantHistoryView(onOpen: (_) {}),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
  await _pump(tester);
}

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// [전체 지우기] → 확인. 요청은 [_Repo.allError] 대로 끝난다.
Future<void> _deleteAll(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('all')));
  await _pump(tester);
  await tester.tap(findText(l.assistantHistoryDeleteAll).last);
  await _pump(tester);
}

Future<void> _retry(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('snackbar-action')));
  await _pump(tester);
}

void main() {
  setUpAll(() async {
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  testWidgets('띠가 뜬 뒤 시작한 대화는 남는다 — 전체 지우기를 다시 부르지 않는다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    expect(findText(l.assistantHistoryDeleteFailed), findsOneWidget);
    repo.items = [_c('new', '2026-12-31T03:00:00'), ...repo.items];
    repo.calls.clear();

    await _retry(tester);
    expect(repo.calls, isNot(contains('DELETE all')));
    expect(repo.ids, ['new']);
    // 남긴 대화가 있으니 "전부" 라 하지 않는다
    expect(findText(l.assistantHistoryDeleted), findsOneWidget);
    expect(findText(l.assistantHistoryDeletedAll), findsNothing);
    expect(find.byKey(const ValueKey('assistant-history-new')), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-history-a')), findsNothing);
  });

  testWidgets('그 뒤 이어 말한 대화는 남는다 — 보이던 줄의 시각 · 물음 수가 달라졌다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
      _c('z', '2026-12-28T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    // a — 시각이 뒤로 갔다 · z — 같은 시각이어도 물음이 늘었다
    repo.items = [
      _c('a', '2026-12-31T03:00:00', turns: 2),
      _c('b', '2026-12-30T03:00:00'),
      _c('z', '2026-12-28T03:00:00', turns: 2),
    ];
    await _retry(tester);
    expect(repo.ids, ['a', 'z']);
  });

  testWidgets('이어 말하는 중(답이 오기 전)인 대화도 남는다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    final chat = container.read(assistantChatProvider.notifier);
    chat.state = const AssistantChatState(conversation: 'a');
    unawaited(chat.ask('이어서'));
    await tester.pump();
    await _retry(tester);
    expect(repo.ids, ['a']);
    expect(findText(l.assistantHistoryDeleted), findsOneWidget);
    unawaited(repo.flow!.close());
    await _pump(tester);
  });

  testWidgets('여러 쪽이면 끝까지 받아 지운다 — 안 받았던 쪽은 보이던 가장 최근보다 먼저인 것만', (
    tester,
  ) async {
    final repo = _Repo([
      _c('d', '2026-12-30T03:00:00'),
      _c('c', '2026-12-29T03:00:00'),
      _c('b', '2026-12-28T03:00:00'),
      _c('a', '2026-12-27T03:00:00'),
      _c('0', '2026-12-26T03:00:00'),
    ], pageSize: 2);
    await _open(tester, repo);
    await _deleteAll(tester);
    // 보이던 가장 최근과 같은 시각의 못 보던 대화 · 시각을 모르는 대화는 남긴다
    repo.items = [
      _c('same', '2026-12-30T03:00:00'),
      ...repo.items,
      _c('unknown', null),
    ];
    await _retry(tester);
    expect(repo.ids, ['same', 'unknown']);
  });

  testWidgets('그 뒤 전체 지우기가 성공했으면 아무 요청도 하지 않는다', (tester) async {
    final repo = _Repo([_c('a', '2026-12-29T03:00:00')]);
    await _open(tester, repo);
    await _deleteAll(tester);
    repo.allError = null;
    // 떠 있는 띠는 액션이 있어 새 띠가 와도 자리를 지킨다
    await _deleteAll(tester);
    expect(repo.ids, isEmpty);
    expect(findText(l.assistantHistoryDeleteFailed), findsOneWidget);
    repo.items = [_c('new', '2026-12-31T03:00:00')];
    repo.calls.clear();
    await _retry(tester);
    expect(repo.calls, isEmpty);
    expect(repo.ids, ['new']);
  });

  testWidgets('일부만 실패 — 성공으로 알리지 않고 목록은 실제대로, 다시 누르면 나머지만', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    repo.errors['a'] = _error('COMMON_500', 500);
    await _retry(tester);
    expect(repo.ids, ['a']);
    expect(find.byKey(const ValueKey('assistant-history-b')), findsNothing);
    expect(find.byKey(const ValueKey('assistant-history-a')), findsOneWidget);
    expect(findText(l.assistantHistoryDeletedAll), findsNothing);
    expect(findText(l.assistantHistoryDeleteFailed), findsOneWidget);

    repo.errors.clear();
    repo.items = [_c('new', '2026-12-31T03:00:00'), ...repo.items];
    await _retry(tester);
    expect(repo.ids, ['new']);
    expect(repo.calls.where((c) => c == 'DELETE all'), hasLength(1));
    expect(findText(l.assistantHistoryDeleted), findsOneWidget);
  });

  testWidgets('남긴 대화가 없으면 지금대로 "전부 지웠어요"', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    await _retry(tester);
    expect(repo.ids, isEmpty);
    expect(findText(l.assistantHistoryDeletedAll), findsOneWidget);
    expect(findText(l.assistantHistoryDeleted), findsNothing);
  });

  testWidgets('이미 없는 대화(404)는 지워진 것으로 본다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    repo.errors['b'] = _error('ASSIST_404', 404);
    await _retry(tester);
    expect(repo.ids, isEmpty);
    expect(findText(l.assistantHistoryDeletedAll), findsOneWidget);
  });

  testWidgets('목록을 끝까지 못 받으면 하나도 지우지 않는다 — 실패로 알리고 다시 누를 수 있다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ], pageSize: 1);
    await _open(tester, repo);
    await _deleteAll(tester);
    repo.calls.clear();
    // 읽기의 응답을 못 받은 것은 "지워졌는지 모름" 이 아니다 — 지우기를 보낸 적이 없다
    repo.listErrors[1] = _error(kApiNoResponseCode);
    await _retry(tester);
    expect(repo.calls.where((c) => c.startsWith('DELETE')), isEmpty);
    expect(findText(l.assistantHistoryDeleteFailed), findsOneWidget);
    expect(find.byKey(const ValueKey('snackbar-action')), findsOneWidget);
  });

  testWidgets('지우는 사이 전체 지우기가 성공하면 거기서 멈춘다', (tester) async {
    final repo = _Repo([
      _c('b', '2026-12-30T03:00:00'),
      _c('a', '2026-12-29T03:00:00'),
    ]);
    await _open(tester, repo);
    await _deleteAll(tester);
    repo.allError = null;
    repo.onDelete = () {
      repo.onDelete = null;
      return container.read(assistantHistoryProvider.notifier).deleteAll();
    };
    await _retry(tester);
    expect(repo.calls, contains('DELETE b'));
    expect(repo.calls, isNot(contains('DELETE a')));
    expect(repo.ids, isEmpty);
  });
}
