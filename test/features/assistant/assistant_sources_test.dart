// 근거 목록(sources, 백엔드 docs/assistant-api.md §3 · §4 · §5) — 앱이 받은 값을 다시 본다 · 흘려보내기 · 이력 턴 · 흐린 글 기준.
// 진짜 요청 없음.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/assistant/data/assistant_sse.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

Map<String, Object?> _src(
  Object? n,
  Object? title, [
  Object? from = '담다 사용 안내',
]) => {'n': n, 'title': title, 'from': from};

void main() {
  group('parseAssistantSources', () {
    test('정상 — 세 줄(dev 응답 모양)', () {
      final got = parseAssistantSources([
        _src(1, '예산 설정'),
        _src(2, '예산 설정 > 총 예산 생성 · 수정'),
        _src(3, '예산'),
      ]);
      expect(got, const [
        AssistantSource(n: 1, title: '예산 설정', from: '담다 사용 안내'),
        AssistantSource(n: 2, title: '예산 설정 > 총 예산 생성 · 수정', from: '담다 사용 안내'),
        AssistantSource(n: 3, title: '예산', from: '담다 사용 안내'),
      ]);
    });

    test('빈 목록 · 칸 없음(옛 서버) · 배열 아님 → 빈 목록', () {
      expect(parseAssistantSources(const []), isEmpty);
      expect(parseAssistantSources(null), isEmpty);
      expect(parseAssistantSources('[1] 예산'), isEmpty);
      expect(parseAssistantSources({'n': 1, 'title': 't'}), isEmpty);
      expect(parseAssistantSources(7), isEmpty);
    });

    test(
      '모양이 틀린 줄은 버린다 — n 0 · 100 · 글자 · 소수, title 빈 글 · 없음, from 글 아님, 줄이 맵 아님',
      () {
        final got = parseAssistantSources([
          _src(0, 'a'),
          _src(100, 'b'),
          _src('1', 'c'),
          _src(1.5, 'd'),
          _src(4, ''),
          _src(5, '   '),
          _src(6, null),
          _src(7, 'e', 3),
          'string row',
          [8, 'f'],
          _src(99, '끝 번호'),
          _src(1, '첫 번호'),
        ]);
        expect(got.map((s) => s.n).toList(), [99, 1]);
      },
    );

    test('from 이 비거나 없으면 빈 글 · 낯선 칸은 버린다', () {
      final got = parseAssistantSources([
        {'n': 1, 'title': '예산', 'from': '', 'url': 'https://evil.example'},
        {'n': 2, 'title': '카드'},
      ]);
      expect(got, const [
        AssistantSource(n: 1, title: '예산'),
        AssistantSource(n: 2, title: '카드'),
      ]);
    });

    test('11줄 → 10줄까지', () {
      final got = parseAssistantSources([
        for (var i = 1; i <= 11; i++) _src(i, 't$i'),
      ]);
      expect(got, hasLength(10));
      expect(got.last.n, 10);
    });
  });

  test('흘려보내기 answer 이벤트의 sources · 칸이 없는 answer', () async {
    final withSources = jsonEncode({
      'answer': '… 들어갑니다 [1]. … 고르면 됩니다 [2].',
      'outcome': 'answered',
      'conversation': 'ABCDEFGHIJKLMNOPQRSTUVWX',
      'sources': [_src(1, '예산 설정'), _src(2, '예산', '')],
    });
    final old = jsonEncode({
      'answer': '옛 답',
      'outcome': 'answered',
      'conversation': 'c',
    });
    final events = await parseAssistantSse(
      Stream.value(
        utf8.encode(
          'event: answer\ndata: $withSources\n\nevent: answer\ndata: $old\n\n',
        ),
      ),
    ).toList();
    final a = (events[0] as AssistantAnswerEvent).answer;
    expect(a.sources, const [
      AssistantSource(n: 1, title: '예산 설정', from: '담다 사용 안내'),
      AssistantSource(n: 2, title: '예산'),
    ]);
    expect((events[1] as AssistantAnswerEvent).answer.sources, isEmpty);
  });

  test('이력에서 읽은 턴 — sources 있음 · 빈 배열 · 칸 없음', () {
    final c = AssistantConversation.fromJson({
      'id': 'c1',
      'title': 't',
      'closed': false,
      'canContinue': true,
      'turns': [
        {
          'question': 'q1',
          'answer': 'a [1]',
          'outcome': 'answered',
          'sources': [_src(1, '예산 정하기')],
        },
        {'question': 'q2', 'answer': 'a', 'outcome': 'answered', 'sources': []},
        {'question': 'q3', 'answer': 'a', 'outcome': 'answered'},
      ],
    });
    expect(c.turns[0].sources.single.title, '예산 정하기');
    expect(c.turns[1].sources, isEmpty);
    expect(c.turns[2].sources, isEmpty);
  });

  test('흐린 글 기준 — 일곱 outcome 가운데 blocked · refused 만', () {
    const muted = {'blocked', 'refused'};
    for (final o in [
      'answered',
      'blocked',
      'refused',
      'empty',
      'limit',
      'error',
      'cancelled',
    ]) {
      final t = AssistantTurn(question: 'q', answer: 'a', outcome: o);
      expect(t.blocked, muted.contains(o), reason: o);
    }
  });
}
