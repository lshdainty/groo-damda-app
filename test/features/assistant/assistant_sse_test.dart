// 흘려보내기 해석(백엔드 docs/assistant-api.md §4) — 이벤트 넷 · keep-alive 주석 · 조각난 청크 · 한글이 청크 경계에서 잘린 경우 ·
// CRLF · error 이벤트 · 반쪽 이벤트 · 25초 멈춤. 진짜 요청 없음.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/assistant/data/assistant_sse.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

Future<List<AssistantStreamEvent>> _parse(List<List<int>> chunks) =>
    parseAssistantSse(Stream.fromIterable(chunks)).toList();

List<int> _b(String s) => utf8.encode(s);

const _full =
    'event: progress\ndata: {"step":"check"}\n\n'
    ': keep-alive\n\n'
    'event: progress\ndata: {"step":"my_data"}\n\n'
    'event: answer\ndata: {"answer":"11월 식비는 **342,800원**이에요.","outcome":"answered","conversation":"Q2xhdWRlQ29kZTEyMzQ1Njc4"}\n\n'
    'event: done\ndata: {}\n\n';

void main() {
  test('멈춤 시계는 25초다', () {
    expect(kAssistantStallTimeout, const Duration(seconds: 25));
  });

  test('이벤트 넷 — progress · answer · done, keep-alive 는 이벤트가 아니다', () async {
    final events = await _parse([_b(_full)]);
    expect(events, hasLength(4));
    expect((events[0] as AssistantProgressEvent).step, AssistantStep.check);
    expect((events[1] as AssistantProgressEvent).step, AssistantStep.myData);
    final a = (events[2] as AssistantAnswerEvent).answer;
    expect(a.answer, '11월 식비는 **342,800원**이에요.');
    expect(a.outcome, 'answered');
    expect(a.conversation, 'Q2xhdWRlQ29kZTEyMzQ1Njc4');
    expect(events[3], isA<AssistantDoneEvent>());
  });

  test('진행 단계 일곱을 다 읽고, 모르는 단계는 think', () async {
    final steps = [
      'check',
      'think',
      'write',
      'docs',
      'my_data',
      'tool',
      'review',
      'planning',
    ];
    final text = steps
        .map((s) => 'event: progress\ndata: {"step":"$s"}\n\n')
        .join();
    final events = await _parse([_b(text)]);
    expect(events.map((e) => (e as AssistantProgressEvent).step).toList(), [
      AssistantStep.check,
      AssistantStep.think,
      AssistantStep.write,
      AssistantStep.docs,
      AssistantStep.myData,
      AssistantStep.tool,
      AssistantStep.review,
      AssistantStep.think,
    ]);
  });

  test('바이트 하나씩 잘라 와도 같다(조각난 청크)', () async {
    final bytes = _b(_full);
    final events = await _parse([
      for (final b in bytes) [b],
    ]);
    expect(events, hasLength(4));
    expect(
      (events[2] as AssistantAnswerEvent).answer.answer,
      '11월 식비는 **342,800원**이에요.',
    );
  });

  test('한글 한 글자가 두 청크에 걸쳐 잘려도 이어 붙인다', () async {
    const text =
        'event: answer\ndata: {"answer":"식비","outcome":"answered","conversation":"c"}\n\nevent: done\ndata: {}\n\n';
    final bytes = _b(text);
    // "식"(EC 8B 9D)의 가운데에서 자른다
    final cut = bytes.indexOf(0xEC) + 1;
    final events = await _parse([
      bytes.sublist(0, cut),
      bytes.sublist(cut, cut + 1),
      bytes.sublist(cut + 1),
    ]);
    expect((events[0] as AssistantAnswerEvent).answer.answer, '식비');
  });

  test('CRLF 줄끝 · CR 이 청크 끝에 걸려도 읽는다', () async {
    final crlf = _full.replaceAll('\n', '\r\n');
    final bytes = _b(crlf);
    final cut = bytes.indexOf(13) + 1; // 첫 \r 뒤에서 자른다
    final events = await _parse([bytes.sublist(0, cut), bytes.sublist(cut)]);
    expect(events, hasLength(4));
  });

  test('여러 data 줄은 줄바꿈으로 잇는다', () async {
    const text =
        'event: answer\ndata: {"answer":"가\ndata: 나","outcome":"answered","conversation":"c"}\n\n';
    // JSON 안 줄바꿈은 유효하지 않으므로 answer 를 읽지 못한다 — 형식 오류로 끝난다
    await expectLater(_parse([_b(text)]), throwsA(isA<FormatException>()));
    const ok = 'event: progress\ndata: {"step":\ndata: "docs"}\n\n';
    final events = await _parse([_b(ok)]);
    expect((events.single as AssistantProgressEvent).step, AssistantStep.docs);
  });

  test('error 이벤트 — 코드만 읽는다(서버 message 는 버린다)', () async {
    const text =
        'event: progress\ndata: {"step":"think"}\n\n'
        'event: error\ndata: {"error":"daily_cost","message":"서버 글"}\n\n';
    final events = await _parse([_b(text)]);
    expect(events.last, isA<AssistantErrorEvent>());
    expect((events.last as AssistantErrorEvent).code, 'daily_cost');
  });

  test('모르는 이벤트 · 끝에 빈 줄 없이 남은 반쪽 이벤트는 버린다', () async {
    const text =
        'event: mystery\ndata: {}\n\n'
        'event: progress\ndata: {"step":"tool"}\n\n'
        'event: answer\ndata: {"answer":"반쪽"';
    final events = await _parse([_b(text)]);
    expect(events, hasLength(1));
    expect((events.single as AssistantProgressEvent).step, AssistantStep.tool);
  });

  test('멈춤 시계 동안 아무것도 오지 않으면 멈춤으로 끝난다 — keep-alive 는 시계를 되감는다', () async {
    // 실제 값은 25초(위 검사) — 여기서는 같은 길을 짧은 시계로 잰다
    const stall = Duration(milliseconds: 300);
    final c = StreamController<List<int>>();
    final events = <AssistantStreamEvent>[];
    final ended = Completer<Object?>();
    parseAssistantSse(c.stream, stall: stall).listen(
      events.add,
      onError: (Object e) => ended.complete(e),
      onDone: () {
        if (!ended.isCompleted) ended.complete(null);
      },
    );
    final started = DateTime.now();
    c.add(_b('event: progress\ndata: {"step":"check"}\n\n'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    c.add(_b(': keep-alive\n\n'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    c.add(_b(': keep-alive\n\n'));
    expect(ended.isCompleted, isFalse, reason: 'keep-alive 가 시계를 되감았다');
    final error = await ended.future;
    expect(error, isA<AssistantStreamStalled>());
    expect(
      DateTime.now().difference(started),
      greaterThanOrEqualTo(const Duration(milliseconds: 700)),
    );
    expect(events, hasLength(1));
    await c.close();
  });
}
