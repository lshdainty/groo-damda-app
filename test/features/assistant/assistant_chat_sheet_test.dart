// 담다 챗봇 시트(13-④-b) — 빈 대화 · 답이 온 대화 · 진행 중 · 오류 · 닫힌 대화 · 목록 · 지우기 확인 · 켜기/키 안내 · 닫으면 취소.
// 진짜 요청 없음(가짜 저장소 — 모델을 부르지 않는다).
//
// 그림: `ASSIST_SHOT_OUT` 환경 변수 폴더에 상태별 PNG 를 쓴다(없으면 건너뜀). 실제 글꼴(Pretendard)로 그린다.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_sheet.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_history_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

AssistantStatus _status({
  bool available = true,
  bool enabled = true,
  bool consentRequired = false,
  bool key = true,
}) => AssistantStatus(
  available: available,
  enabled: enabled,
  consentAt: enabled ? '2026-11-30T05:02:00' : null,
  consentRequired: consentRequired,
  dailyCostLimit: '0.30',
  dailyCostCustom: false,
  dailyCostMax: '1.00',
  keyRegistered: key,
  keyRegisteredAt: key ? '2026-11-30T05:03:00' : null,
);

class _SettingsRepo extends AssistantSettingsRepository {
  _SettingsRepo(this.status) : super(Dio());
  AssistantStatus status;
  final settings = <Map<String, Object?>>[];

  @override
  Future<AssistantStatus> getStatus() async => status;

  @override
  Future<AssistantStatus> updateSettings({
    bool? enabled,
    bool? consent,
    String? dailyCostLimit,
    bool resetDailyCostLimit = false,
  }) async {
    settings.add({'enabled': ?enabled, 'consent': ?consent});
    status = _status();
    return status;
  }
}

typedef _Ask = ({String question, String? conversation, CancelToken token});

class _ChatRepo extends AssistantChatRepository {
  _ChatRepo() : super(Dio());

  final asks = <_Ask>[];
  StreamController<AssistantStreamEvent>? flow;
  List<AssistantConversationSummary> items = [];
  var lists = 0;
  final deleted = <String>[];
  var deletedAll = 0;
  AssistantConversation? conversation;

  @override
  Stream<AssistantStreamEvent> ask({
    required String question,
    String? conversation,
    required CancelToken cancelToken,
  }) {
    asks.add((
      question: question,
      conversation: conversation,
      token: cancelToken,
    ));
    flow = StreamController<AssistantStreamEvent>();
    return flow!.stream;
  }

  @override
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    lists++;
    return AssistantConversationPage(items: items, page: 0, totalPages: 1);
  }

  @override
  Future<AssistantConversation> getConversation(String id) async =>
      conversation!;

  @override
  Future<void> deleteConversation(String id) async {
    deleted.add(id);
    items = items.where((i) => i.id != id).toList();
  }

  @override
  Future<void> deleteAllConversations() async {
    deletedAll++;
    items = [];
  }

  void answer(
    String text, {
    String outcome = 'answered',
    String conv = 'C1',
    List<AssistantSource> sources = const [],
  }) {
    flow!
      ..add(
        AssistantAnswerEvent(
          AssistantAnswer(
            answer: text,
            outcome: outcome,
            conversation: conv,
            sources: sources,
          ),
        ),
      )
      ..add(const AssistantDoneEvent());
    unawaited(flow!.close());
  }

  void fail(String code) {
    flow!.addError(ApiException(code: code, message: ''));
    unawaited(flow!.close());
  }
}

final _shotKey = GlobalKey();

class _H {
  _H(this.chat, this.settings, this.container);
  final _ChatRepo chat;
  final _SettingsRepo settings;
  final ProviderContainer container;
}

Future<_H> _open(
  WidgetTester tester, {
  AssistantStatus? status,
  bool masked = false,
  Brightness brightness = Brightness.light,
  _ChatRepo? chat,
}) async {
  final repo = chat ?? _ChatRepo();
  final settings = _SettingsRepo(status ?? _status());
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      assistantSettingsRepositoryProvider.overrideWith((ref) async => settings),
      assistantChatRepositoryProvider.overrideWith((ref) async => repo),
      anyHiddenProvider.overrideWithValue(masked),
    ],
  );
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(375 * 2, 812 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? GrooTheme.dark()
            : GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) =>
            RepaintBoundary(key: _shotKey, child: child),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () => showAssistantChatSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
  return _H(repo, settings, container);
}

/// 진행 원이 도는 동안은 pumpAndSettle 이 끝나지 않는다 — 시간을 정해 민다.
Future<void> _pumpFor(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey('assistant-input')),
      matching: find.byType(EditableText),
    ),
    text,
  );
  await tester.pump();
}

Future<void> _send(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('assistant-send')));
  await _pumpFor(tester);
}

Future<void> _shot(WidgetTester tester, String name) async {
  final out = Platform.environment['ASSIST_SHOT_OUT'];
  if (out == null) return;
  await tester.runAsync(() async {
    final r =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await r.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

/// 본문(버튼 줄 · 대화)이 넘치게 긴 턴 셋을 쌓는다.
Future<void> _fillLong(WidgetTester tester, _ChatRepo repo) async {
  for (var i = 0; i < 3; i++) {
    await _type(tester, '질문 $i');
    await _send(tester);
    repo.answer(
      List.filled(6, '이번 달 식비는 342,800원이에요. 지난달보다 적어요.').join('\n\n'),
    );
    await _pumpFor(tester);
  }
}

/// 시트 본문(대화)의 스크롤 위치.
ScrollPosition _bodyPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const ValueKey('p-bottom-sheet-body')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

bool _sendEnabled(WidgetTester tester) =>
    tester
        .widget<PButton>(find.byKey(const ValueKey('assistant-send')))
        .onPressed !=
    null;

const _sources = [
  AssistantSource(n: 1, title: '예산 설정', from: '담다 사용 안내'),
  AssistantSource(n: 2, title: '예산 설정 > 총 예산 생성 · 수정', from: '담다 사용 안내'),
  AssistantSource(n: 3, title: '예산'),
];

/// 근거 줄은 글뿐이다 — 누르는 것 · 링크 · 버튼 의미가 없다.
void _expectNotTappable(WidgetTester tester) {
  final box = find.byKey(const ValueKey('assistant-sources'));
  for (final type in [GestureDetector, InkWell, PButton, PListButtonItem]) {
    expect(
      find.descendant(of: box, matching: find.byType(type)),
      findsNothing,
      reason: '$type',
    );
  }
  final texts = tester.widgetList<RichText>(
    find.descendant(of: box, matching: find.byType(RichText)),
  );
  for (final t in texts) {
    t.text.visitChildren((span) {
      expect(span is TextSpan ? span.recognizer : null, isNull);
      return true;
    });
    final root = t.text;
    expect(root is TextSpan ? root.recognizer : null, isNull);
  }
}

/// 근거 줄의 의미 — 버튼이 아니고 누르는 동작이 없다.
void _expectNoButtonSemantics(WidgetTester tester) {
  for (final n in [1, 2, 3]) {
    final node = tester.getSemantics(
      find.byKey(ValueKey('assistant-source-$n')),
    );
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isButton, isFalse, reason: 'source $n');
    expect(
      data.hasAction(ui.SemanticsAction.tap),
      isFalse,
      reason: 'source $n',
    );
  }
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    await loadRealFonts();
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  testWidgets('빈 대화 — 제목 · 설명 · 예시 칩 셋, 칩은 칸만 채운다(보내지 않는다)', (tester) async {
    final h = await _open(tester);
    expect(find.byKey(const ValueKey('assistant-chat-empty')), findsOneWidget);
    expect(findPlain(l.assistantChatEmptyTitle), findsOneWidget);
    expect(findText(l.assistantChatExample1), findsOneWidget);
    expect(findText(l.assistantChatHistory), findsOneWidget);
    expect(findText(l.assistantChatNewChat), findsOneWidget);
    // 새 대화에는 지울 것이 없다
    expect(find.byKey(const ValueKey('assistant-delete-this')), findsNothing);
    expect(_sendEnabled(tester), isFalse);
    await _shot(tester, '01-empty-light');

    await tester.tap(findText(l.assistantChatExample1));
    await tester.pump();
    expect(h.chat.asks, isEmpty);
    expect(findText(l.assistantChatExample1), findsWidgets);
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('빈 대화 — 어두운 화면', (tester) async {
    await _open(tester, brightness: Brightness.dark);
    await _shot(tester, '01-empty-dark');
  });

  testWidgets('진행 중 → 답 — 단계 글은 번역한 글, 답은 문단 · 글머리 · 굵게, 다음 턴은 받은 표시로', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '이번 달 식비는?');
    await _send(tester);
    expect(h.chat.asks.single.conversation, isNull);
    expect(h.chat.asks.single.question, '이번 달 식비는?');
    // 기다리는 동안 보내기는 막힌다
    await _type(tester, '하나 더');
    expect(_sendEnabled(tester), isFalse);

    h.chat.flow!.add(const AssistantProgressEvent(AssistantStep.myData));
    await _pumpFor(tester);
    expect(findPlain(l.assistantProgressMyData), findsOneWidget);
    await _shot(tester, '02-progress-light');

    h.chat.answer(
      '11월 1일부터 오늘까지 식비는 **342,800원**이에요.\n\n- 외식 214,500원\n- 장보기 128,300원\n\n식비 예산은 예산 화면에서 정할 수 있어요 [1][2]. 자세히는 https://example.com 을 보세요 [3]',
      conv: 'ABCDEFGHIJKLMNOPQRSTUVWX',
      sources: _sources,
    );
    await _pumpFor(tester);
    expect(find.byKey(const ValueKey('assistant-progress')), findsNothing);
    expect(findPlainContaining('342,800원'), findsWidgets);
    expect(findPlainContaining('외식 214,500원'), findsOneWidget);
    expect(findText(l.assistantChatCopy), findsOneWidget);
    // 주소는 글 그대로 — 누를 수 있는 링크가 없다
    expect(findPlainContaining('https://example.com'), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-delete-this')), findsOneWidget);
    // 근거 줄 — 답 글 아래 · 복사 위, "[n] 제목 · 출처"(출처가 비면 "[n] 제목")
    expect(findPlain(l.assistantChatSources), findsOneWidget);
    // 디자인 .srcs — 제목 "[n] 제목" · 설명 from(비면 설명 없음)
    expect(findText('[1] 예산 설정'), findsOneWidget);
    expect(findText('[2] 예산 설정 > 총 예산 생성 · 수정'), findsOneWidget);
    expect(findText('[3] 예산'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-source-1')),
        matching: findText('담다 사용 안내'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-source-3')),
        matching: findTextContaining('담다'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-sources')),
        matching: find.byType(PListItem),
      ),
      findsNWidgets(3),
    );
    final sourcesBox = tester.getRect(
      find.byKey(const ValueKey('assistant-sources')),
    );
    expect(
      sourcesBox.top,
      greaterThan(
        tester.getRect(find.byKey(const ValueKey('assistant-answer'))).bottom,
      ),
    );
    expect(
      sourcesBox.bottom,
      lessThan(tester.getRect(findText(l.assistantChatCopy)).top),
    );
    _expectNotTappable(tester);
    _expectNoButtonSemantics(tester);
    await _shot(tester, '03-answered-light');

    expect(_sendEnabled(tester), isTrue);
    await _send(tester);
    expect(h.chat.asks[1].conversation, 'ABCDEFGHIJKLMNOPQRSTUVWX');
    expect(h.chat.asks[1].question, '하나 더');
  });

  testWidgets('답이 온 대화 — 어두운 화면 · 금액 가리기 안내', (tester) async {
    final h = await _open(tester, brightness: Brightness.dark, masked: true);
    expect(
      find.byKey(const ValueKey('assistant-chat-mask-note')),
      findsOneWidget,
    );
    await _type(tester, '이번 달 식비는?');
    await _send(tester);
    h.chat.answer(
      '식비는 **342,800원**이에요 [1].\n\n- 외식 214,500원\n- 장보기 128,300원\n\n예산은 설정에서 정해요 [2][3].',
      sources: _sources,
    );
    await _pumpFor(tester);
    expect(find.byKey(const ValueKey('assistant-sources')), findsOneWidget);
    await _shot(tester, '03-answered-dark');
  });

  testWidgets('근거가 빈 답은 근거 줄이 없다', (tester) async {
    final h = await _open(tester);
    await _type(tester, '안녕');
    await _send(tester);
    h.chat.answer('안녕하세요.');
    await _pumpFor(tester);
    expect(find.byKey(const ValueKey('assistant-sources')), findsNothing);
    expect(findPlain(l.assistantChatSources), findsNothing);
  });

  testWidgets('흐린 글 — refused 는 흐리게 + [새 대화], limit 은 보통 글 · 버튼 없음', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '거절될 질문');
    await _send(tester);
    h.chat.answer('그 질문에는 답할 수 없어요.', outcome: 'refused');
    await _pumpFor(tester);
    expect(
      find.byKey(const ValueKey('assistant-blocked-new-chat')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('assistant-new-chat')));
    await _pumpFor(tester);
    await _type(tester, '긴 질문');
    await _send(tester);
    h.chat.answer('여기까지 찾았어요.', outcome: 'limit');
    await _pumpFor(tester);
    expect(
      find.byKey(const ValueKey('assistant-blocked-new-chat')),
      findsNothing,
    );
    expect(findText(l.assistantChatCopy), findsOneWidget);
  });

  testWidgets('금액 가리기가 꺼져 있으면 안내가 없다', (tester) async {
    await _open(tester);
    expect(
      find.byKey(const ValueKey('assistant-chat-mask-note')),
      findsNothing,
    );
  });

  testWidgets('끊김 — 저절로 다시 묻지 않고, [다시 묻기] 를 누를 때만 같은 대화로 한 번 더', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '이번 주 일정 알려줘');
    await _send(tester);
    h.chat.answer('첫 답', conv: 'C1');
    await _pumpFor(tester);
    await _type(tester, '그럼 다음 주는?');
    await _send(tester);
    h.chat.fail('cut');
    await _pumpFor(tester);
    expect(findPlain(l.assistantChatErrCut), findsOneWidget);
    await _shot(tester, '04-error-cut-light');
    // 시간이 지나도 저절로 다시 보내지 않는다
    await tester.pump(const Duration(seconds: 5));
    expect(h.chat.asks, hasLength(2));

    await tester.tap(find.byKey(const ValueKey('assistant-failure-action')));
    await _pumpFor(tester);
    expect(h.chat.asks, hasLength(3));
    expect(h.chat.asks[2].question, '그럼 다음 주는?');
    expect(h.chat.asks[2].conversation, 'C1');
  });

  testWidgets('오류 — 하루 상한(경고 + 설정으로) · 키 거절(키 다시 넣기) · 잠시 뒤(버튼 없음)', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '그럼 남은 예산은?');
    await _send(tester);
    h.chat.flow!.add(const AssistantErrorEvent('daily_cost'));
    unawaited(h.chat.flow!.close());
    await _pumpFor(tester);
    expect(findPlainContaining(r'$0.30'), findsOneWidget);
    expect(findText(l.assistantChatGoSettings), findsOneWidget);
    await _shot(tester, '05-error-daily-cost-light');

    await tester.tap(find.byKey(const ValueKey('assistant-new-chat')));
    await _pumpFor(tester);
    await _type(tester, '식비');
    await _send(tester);
    h.chat.fail('key_invalid');
    await _pumpFor(tester);
    expect(findPlain(l.assistantChatErrKeyInvalid), findsOneWidget);
    expect(findText(l.assistantChatReKey), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('assistant-new-chat')));
    await _pumpFor(tester);
    await _type(tester, '식비');
    await _send(tester);
    h.chat.fail('conversation_busy');
    await _pumpFor(tester);
    expect(findPlain(l.assistantChatErrConversationBusy), findsOneWidget);
    expect(
      find.byKey(const ValueKey('assistant-failure-action')),
      findsNothing,
    );
  });

  testWidgets('닫힌 대화(ASSIST_013) — 입력 줄 자리에 [이 주제로 새 대화], 누르면 대화 표시 없이 보낸다', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '이번 달 식비는?');
    await _send(tester);
    h.chat.answer('답', conv: 'C1');
    await _pumpFor(tester);
    await _type(tester, '하나 더 물어볼게');
    await _send(tester);
    h.chat.fail('ASSIST_013');
    await _pumpFor(tester);
    expect(find.byKey(const ValueKey('assistant-composer')), findsNothing);
    expect(find.byKey(const ValueKey('assistant-closed')), findsOneWidget);
    expect(findPlain(l.assistantChatClosedOther), findsOneWidget);
    await _shot(tester, '06-closed-light');

    await tester.tap(find.byKey(const ValueKey('assistant-continue-new')));
    await _pumpFor(tester);
    expect(h.chat.asks, hasLength(3));
    expect(h.chat.asks[2].conversation, isNull);
    expect(h.chat.asks[2].question, '하나 더 물어볼게');
  });

  testWidgets(
    '목록 — 제목 · 턴 수 · 시각 · 보기만, 줄을 누르면 열리고 canContinue 가 거짓이면 닫힌 대화로',
    (tester) async {
      final repo = _ChatRepo()
        ..items = [
          AssistantConversationSummary(
            id: 'c1',
            title: '이번 달 식비 얼마 썼어?',
            turnCount: 2,
            lastTurnAt: DateTime.now().toUtc().toIso8601String().substring(
              0,
              19,
            ),
            closed: false,
          ),
          const AssistantConversationSummary(
            id: 'c2',
            title: '카드 실적 다 채웠는지 알려줘',
            turnCount: 1,
            lastTurnAt: '2026-11-28T03:00:00',
            closed: true,
          ),
        ]
        ..conversation = const AssistantConversation(
          id: 'c2',
          title: '카드 실적 다 채웠는지 알려줘',
          closed: true,
          canContinue: false,
          turns: [
            AssistantTurn(
              question: '카드 실적 다 채웠는지 알려줘',
              answer: '모아카드 11월 실적은 287,000원이에요 [1].',
              outcome: 'answered',
              sources: [
                AssistantSource(n: 1, title: '카드 실적', from: '담다 사용 안내'),
              ],
            ),
          ],
        );
      await _open(tester, chat: repo);
      await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assistant-history')), findsOneWidget);
      expect(findText('이번 달 식비 얼마 썼어?'), findsOneWidget);
      expect(
        findPlainContaining(
          '${l.assistantHistoryToday} · ${l.assistantHistoryTurns(2)}',
        ),
        findsOneWidget,
      );
      expect(
        findPlainContaining(
          '${l.assistantHistoryTurns(1)} · ${l.assistantHistoryClosed}',
        ),
        findsOneWidget,
      );
      expect(findPlain(l.assistantHistoryRetention), findsOneWidget);
      await _shot(tester, '07-history-light');

      await tester.tap(findText('카드 실적 다 채웠는지 알려줘'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assistant-closed')), findsOneWidget);
      expect(findPlainContaining('287,000원'), findsOneWidget);
    },
  );

  testWidgets('목록 — 어두운 화면', (tester) async {
    final repo = _ChatRepo()
      ..items = const [
        AssistantConversationSummary(
          id: 'c1',
          title: '예산은 어떻게 정해? 카테고리마다 따로 정할 수 있어? 식비만 따로 알림…',
          turnCount: 2,
          lastTurnAt: '2026-11-21T03:00:00',
          closed: true,
        ),
      ];
    await _open(tester, chat: repo, brightness: Brightness.dark);
    await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
    await tester.pumpAndSettle();
    await _shot(tester, '07-history-dark');
  });

  testWidgets('밀어 지우기 — 확인 창(되살릴 수 없다) 뒤에 지우고 목록을 다시 받는다', (tester) async {
    final repo = _ChatRepo()
      ..items = const [
        AssistantConversationSummary(
          id: 'c1',
          title: '지난달이랑 외식 비교해 줘',
          turnCount: 1,
          lastTurnAt: '2026-11-12T03:00:00',
          closed: true,
        ),
      ];
    await _open(tester, chat: repo);
    await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
    await tester.pumpAndSettle();
    final listsBefore = repo.lists;

    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('assistant-history-c1'))),
    );
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-20, 0));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(findText(l.assistantHistoryDelete).first);
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantHistoryDeleteTitle), findsOneWidget);
    expect(findPlain(l.assistantHistoryDeleteDesc), findsOneWidget);
    await _shot(tester, '08-delete-confirm-light');
    expect(repo.deleted, isEmpty, reason: '확인 전에는 지우지 않는다');

    // 확인 창의 [지우기] — 마지막(맨 위)에 있는 것
    await tester.tap(findText(l.assistantHistoryDelete).last);
    await tester.pumpAndSettle();
    expect(repo.deleted, ['c1']);
    expect(repo.lists, greaterThan(listsBefore));
    expect(
      find.byKey(const ValueKey('assistant-history-empty')),
      findsOneWidget,
    );
  });

  testWidgets('전부 지우기 — 확인 뒤, 취소하면 지우지 않는다', (tester) async {
    final repo = _ChatRepo()
      ..items = const [
        AssistantConversationSummary(
          id: 'c1',
          title: 'a',
          turnCount: 1,
          lastTurnAt: '2026-11-12T03:00:00',
          closed: false,
        ),
      ];
    await _open(tester, chat: repo);
    await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assistant-delete-all')));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantHistoryDeleteAllTitle), findsOneWidget);
    await tester.tap(findText(l.assistantHistoryCancel));
    await tester.pumpAndSettle();
    expect(repo.deletedAll, 0);

    await tester.tap(find.byKey(const ValueKey('assistant-delete-all')));
    await tester.pumpAndSettle();
    await tester.tap(findText(l.assistantHistoryDeleteAll).last);
    await tester.pumpAndSettle();
    expect(repo.deletedAll, 1);
    expect(
      find.byKey(const ValueKey('assistant-history-empty')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('assistant-delete-all')), findsNothing);
  });

  testWidgets('꺼짐 · 키 없음 · 쓸 수 없음 — Result Section', (tester) async {
    await _open(tester, status: _status(enabled: false));
    expect(find.byKey(const ValueKey('assistant-off')), findsOneWidget);
    expect(findText(l.assistantChatOffAction), findsOneWidget);
    await _shot(tester, '09-off-light');
  });

  testWidgets('키 없음', (tester) async {
    await _open(tester, status: _status(key: false));
    expect(find.byKey(const ValueKey('assistant-no-key')), findsOneWidget);
    expect(findText(l.assistantKeyAdd), findsOneWidget);
  });

  testWidgets('동의가 낮은 판(ASSIST_012) — 질문을 칸으로 되돌리고 동의 시트를 다시 쓴다', (
    tester,
  ) async {
    final h = await _open(tester);
    await _type(tester, '이번 달 식비는?');
    await _send(tester);
    h.chat.fail('ASSIST_012');
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantConsentTitle), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('assistant-consent-agree')));
    await tester.pumpAndSettle();
    expect(h.settings.settings, [
      {'consent': true},
    ]);
    // 저절로 다시 보내지 않는다 — 질문은 칸에 있다
    expect(h.chat.asks, hasLength(1));
    expect(findText('이번 달 식비는?'), findsWidgets);
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('묻기 전에 동의가 필요하면(consentRequired) 알림부터 — 취소하면 보내지 않는다', (
    tester,
  ) async {
    final h = await _open(tester, status: _status(consentRequired: true));
    await _type(tester, '식비');
    await tester.tap(find.byKey(const ValueKey('assistant-send')));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantConsentTitle), findsOneWidget);
    await tester.tap(findText(l.assistantConsentCancel));
    await tester.pumpAndSettle();
    expect(h.chat.asks, isEmpty);
  });

  testWidgets('키보드가 올라와도 입력 줄이 가려지지 않는다', (tester) async {
    final h = await _open(tester);
    // 본문이 넘치게 턴을 쌓는다
    for (var i = 0; i < 3; i++) {
      await _type(tester, '질문 $i');
      await _send(tester);
      h.chat.answer(
        List.filled(6, '이번 달 식비는 342,800원이에요. 지난달보다 적어요.').join('\n\n'),
      );
      await _pumpFor(tester);
    }
    await tester.tap(find.byKey(const ValueKey('assistant-input')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2);
    await _pumpFor(tester);
    final input = tester.getRect(find.byKey(const ValueKey('assistant-input')));
    expect(input.top, greaterThanOrEqualTo(0));
    expect(input.bottom, lessThanOrEqualTo(812 - 300));
    await _shot(tester, '10-keyboard-light');
  });

  // ── 입력 줄 바닥 고정(2026-12-01 사용자 결정) ─────────────────────────
  // 짧은 대화에서도 입력 줄은 시트 바닥(안전 영역 위)에 서고, 위의 대화만 스크롤된다.

  testWidgets('입력 줄 바닥 고정 — 짧은 대화에서도 입력 줄 아래 변이 시트 본문 바닥(안전 영역 위)에 붙는다', (
    tester,
  ) async {
    tester.view.viewPadding = const FakeViewPadding(bottom: 34 * 2);
    tester.view.padding = const FakeViewPadding(bottom: 34 * 2);
    final h = await _open(tester);
    final sheet = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-root')),
    );
    final footer = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-footer')),
    );
    final composer = tester.getRect(
      find.byKey(const ValueKey('assistant-composer')),
    );
    // 바닥 줄은 시트 아래 안전 영역(34) 바로 위, 입력 줄은 바닥 줄 아래 여백(16) 위
    expect(footer.bottom, moreOrLessEquals(sheet.bottom - 34));
    expect(composer.bottom, moreOrLessEquals(footer.bottom - PSpacing.x4));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('p-bottom-sheet-footer')),
        matching: find.byKey(const ValueKey('assistant-composer')),
      ),
      findsOneWidget,
    );
    // 빈 대화(칩) 바로 아래가 아니라 바닥에 — 사이가 비어 있다
    final empty = tester.getRect(
      find.byKey(const ValueKey('assistant-chat-empty')),
    );
    expect(composer.top - empty.bottom, greaterThan(100));

    // 한 턴이 와도 그대로 바닥
    await _type(tester, '이번 달 식비는?');
    await _send(tester);
    h.chat.answer('이번 달 식비는 342,800원이에요.');
    await _pumpFor(tester);
    expect(
      tester.getRect(find.byKey(const ValueKey('assistant-composer'))).bottom,
      moreOrLessEquals(composer.bottom),
    );
    await _shot(tester, '11-composer-bottom-short-light');
  });

  testWidgets('입력 줄 바닥 고정 — 긴 대화는 입력 줄이 보이는 채로 대화만 스크롤된다', (tester) async {
    final h = await _open(tester);
    await _fillLong(tester, h.chat);
    final composer = tester.getRect(
      find.byKey(const ValueKey('assistant-composer')),
    );
    expect(composer.bottom, lessThanOrEqualTo(812));
    final pos = _bodyPosition(tester);
    expect(pos.maxScrollExtent, greaterThan(0));
    final lastTurn = tester.getRect(
      find.byKey(const ValueKey('assistant-turn-2')),
    );

    await tester.drag(
      find.byKey(const ValueKey('assistant-turn-2')),
      const Offset(0, 300),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const ValueKey('assistant-turn-2'))).top,
      greaterThan(lastTurn.top),
    );
    // 입력 줄은 움직이지 않는다
    expect(
      tester.getRect(find.byKey(const ValueKey('assistant-composer'))),
      composer,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('입력 줄 바닥 고정 — 질문 · 답 · 실패가 오면 대화가 맨 아래로, 지난 대화도 맨 아래에서 시작', (
    tester,
  ) async {
    final repo = _ChatRepo();
    await _open(tester, chat: repo);
    await _fillLong(tester, repo);
    var pos = _bodyPosition(tester);
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));

    // 위로 올려 둔 채 질문을 보내면 맨 아래로
    pos.jumpTo(0);
    await tester.pump();
    await _type(tester, '그럼 다음 달은?');
    await _send(tester);
    pos = _bodyPosition(tester);
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));

    // 위로 올려 둔 채 답이 오면 맨 아래로
    pos.jumpTo(0);
    await tester.pump();
    repo.answer(List.filled(4, '다음 달 예산은 400,000원이에요.').join('\n\n'));
    await _pumpFor(tester);
    pos = _bodyPosition(tester);
    expect(pos.pixels, greaterThan(0));
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));

    // 실패도 맨 아래 — 실패 Callout 이 입력 줄 위에 보인다
    await _type(tester, '하나 더');
    await _send(tester);
    pos = _bodyPosition(tester);
    pos.jumpTo(0);
    await tester.pump();
    repo.fail('model_busy');
    await _pumpFor(tester);
    pos = _bodyPosition(tester);
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));
    expect(
      tester
          .getRect(find.byKey(const ValueKey('assistant-failure-model_busy')))
          .bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('assistant-composer'))).top,
      ),
    );

    // 지난 대화를 열면 가장 최근 턴(맨 아래)에서 시작
    repo
      ..items = [
        const AssistantConversationSummary(
          id: 'old',
          title: '지난 대화',
          turnCount: 5,
          lastTurnAt: '2026-11-28T03:00:00',
          closed: false,
        ),
      ]
      ..conversation = AssistantConversation(
        id: 'old',
        title: '지난 대화',
        closed: false,
        canContinue: true,
        turns: [
          for (var i = 0; i < 5; i++)
            AssistantTurn(
              question: '지난 질문 $i',
              answer: List.filled(5, '지난달 식비는 300,000원이에요.').join('\n\n'),
              outcome: 'answered',
            ),
        ],
      );
    // [대화 목록] 은 본문 맨 위 버튼 줄에 있다 — 올려서 누른다
    _bodyPosition(tester).jumpTo(0);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
    await tester.pumpAndSettle();
    await tester.tap(findText('지난 대화'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('assistant-turn-4')), findsOneWidget);
    pos = _bodyPosition(tester);
    expect(pos.maxScrollExtent, greaterThan(0));
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));
  });

  testWidgets(
    '[복사] 는 받은 답 원문을 복사한다 — 그린 글의 잇기 글자(U+2060) · 하이픈 뒤 끊는 자리(U+200B)가 섞이지 않는다',
    (tester) async {
      // 답은 keepAll 로 그린다(낱말 안 U+2060, #739 부터 하이픈 뒤 U+200B). 복사는 그린 글이 아니라 받은 답 그대로여야 한다 —
      // 붙여넣은 키 접두(sk-ant-) · 낱말에 보이지 않는 글자가 섞이면 안 된다.
      const answer =
          'Paste a key that starts with sk-ant-api03. Re-enter it on the to-do screen.';
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final h = await _open(tester);
      await _type(tester, 'key?');
      await _send(tester);
      h.chat.answer(answer);
      await _pumpFor(tester);
      // 전제 — 그린 답에는 하이픈 뒤 끊는 자리가 들어 있다
      final drawn = tester
          .widgetList<RichText>(
            find.descendant(
              of: find.byKey(const ValueKey('assistant-answer')),
              matching: find.byType(RichText),
            ),
          )
          .map((t) => t.text.toPlainText(includeSemanticsLabels: false))
          .join();
      expect(drawn, contains(String.fromCharCode(0x200B)));
      final copy = find.widgetWithText(PButton, l.assistantChatCopy).last;
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await _pumpFor(tester);
      expect(copied, [answer]);
    },
  );

  testWidgets('스크롤 칸 가장자리 — 끝 줄 [복사](Button small 36)의 초점 고리가 대화 칸 아래 변에 잘리지 않는다', (
    tester,
  ) async {
    // DESIGN.md › 터치 영역 › 스크롤 칸 가장자리: 보이는 36 의 초점 고리는 바깥 4 — 칸 안쪽 아래에 그 이상이 있어야 한다.
    // 시트 본문 아래 안쪽 4(bottom-sheet.yaml body.paddingBottomAboveFooter)가 그 자리이고, 대화 아래 8 · 바닥 줄 위 8 과 합쳐
    // 대화 ↔ 입력 줄 20 이다. 누르는 영역(PTouchTarget)은 레이아웃을 넓히지 않아
    // 스크롤 넘침을 만들지 않는다.
    final h = await _open(tester);
    await _fillLong(tester, h.chat);
    final pos = _bodyPosition(tester);
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pump();
    final before = pos.maxScrollExtent;

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final copy = find.widgetWithText(PButton, l.assistantChatCopy).last;
    Focus.of(
      tester.element(
        find.descendant(of: copy, matching: find.byType(GestureDetector)).first,
      ),
    ).requestFocus();
    await tester.pump();
    final ring = tester.getRect(find.byKey(const ValueKey('focus-ring')));
    final view = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-body')),
    );
    expect(ring.bottom, lessThanOrEqualTo(view.bottom));
    expect(ring.left, greaterThanOrEqualTo(view.left));
    // 초점이 와도 스크롤 범위는 그대로(넘침 없음)
    expect(pos.maxScrollExtent, before);
  });

  testWidgets('스크롤 칸 가장자리 — 맨 위 버튼 줄(Button small 36)의 초점 고리가 본문 칸 위 변에 잘리지 않는다', (
    tester,
  ) async {
    // 버튼 줄은 시트 본문(p-bottom-sheet-body, 하나뿐인 스크롤 칸) 맨 위에 있다. 부품이 머리 아래 16 을 머리 12 + 본문 위
    // 안쪽 4 로 나눠(bottom-sheet.yaml) 고리 바깥 4 가 칸 안에 든다. 머리 글 끝 → 버튼 줄 위 거리는 그대로 16
    final h = await _open(tester);
    await _fillLong(tester, h.chat);
    final pos = _bodyPosition(tester);
    pos.jumpTo(0);
    await tester.pump();

    final title = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-title')),
    );
    final row = tester.getRect(find.byKey(const ValueKey('assistant-top-row')));
    final view = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-body')),
    );
    expect(row.top - title.bottom, PSpacing.x4);
    expect(view.top - title.bottom, PSpacing.x3);

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final history = find.byKey(const ValueKey('assistant-open-history'));
    Focus.of(
      tester.element(
        find
            .descendant(of: history, matching: find.byType(GestureDetector))
            .first,
      ),
    ).requestFocus();
    await tester.pump();
    final ring = tester.getRect(find.byKey(const ValueKey('focus-ring')));
    expect(ring.top, greaterThanOrEqualTo(view.top));
    expect(ring.top - view.top, 0);
  });

  testWidgets('입력 줄 바닥 고정 — 키보드 · 큰 글자 · 여러 줄 입력에서도 넘치지 않고 키보드 바로 위에 선다', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final h = await _open(tester);
    await _fillLong(tester, h.chat);
    await tester.tap(find.byKey(const ValueKey('assistant-input')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2);
    await _pumpFor(tester);
    await _type(tester, List.filled(8, '여러 줄로 자라는 질문이에요').join('\n'));
    await _pumpFor(tester);
    expect(tester.takeException(), isNull);
    final footer = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-footer')),
    );
    final composer = tester.getRect(
      find.byKey(const ValueKey('assistant-composer')),
    );
    // 키보드(아래 300) 바로 위 — 시트 안에 있고 대화 영역만 줄었다
    expect(footer.bottom, moreOrLessEquals(812 - 300));
    expect(composer.top, greaterThan(0));
    final body = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-body')),
    );
    expect(body.bottom, lessThanOrEqualTo(footer.top + 0.5));
    expect(body.height, greaterThan(0));
    final pos = _bodyPosition(tester);
    expect(pos.pixels, moreOrLessEquals(pos.maxScrollExtent));
    await _shot(tester, '12-composer-keyboard-large-text-light');
  });

  testWidgets('하루 상한 거절 — 상태를 다시 받아 안내의 금액이 서버 값(다른 기기에서 바꾼 값)과 같다', (
    tester,
  ) async {
    final h = await _open(tester);
    // 시트가 열린 뒤 다른 기기(웹)에서 상한을 $0.01 로 바꿨다
    h.settings.status = const AssistantStatus(
      available: true,
      enabled: true,
      consentAt: '2026-11-30T05:02:00',
      consentRequired: false,
      dailyCostLimit: '0.01',
      dailyCostCustom: true,
      dailyCostMax: '1.00',
      keyRegistered: true,
      keyRegisteredAt: '2026-11-30T05:03:00',
    );
    await _type(tester, '그럼 남은 예산은?');
    await _send(tester);
    h.chat.fail('daily_cost');
    await _pumpFor(tester);
    expect(findPlainContaining(r'$0.01'), findsOneWidget);
    expect(findPlainContaining(r'$0.30'), findsNothing);
  });

  testWidgets('시트를 닫으면 흐르던 묻기를 끊는다', (tester) async {
    final h = await _open(tester);
    await _type(tester, '식비');
    await _send(tester);
    expect(h.chat.asks.single.token.isCancelled, isFalse);
    await tester.tap(find.bySemanticsLabel(l.actionClose));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(h.chat.asks.single.token.isCancelled, isTrue);
  });

  test('목록 줄 설명 — 올해 다른 날은 월 · 일, 다른 해는 전체 날짜', () async {
    final now = DateTime(2026, 12, 1, 12);
    const c = AssistantConversationSummary(
      id: 'x',
      title: 't',
      turnCount: 3,
      lastTurnAt: '2026-11-12T03:00:00',
      closed: false,
    );
    final d = assistantHistoryDetail(l, c, now: now);
    expect(d, endsWith(l.assistantHistoryTurns(3)));
    expect(d, isNot(contains(l.assistantHistoryClosed)));
  });
}
