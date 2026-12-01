/// `text/event-stream` 바이트 → 담다 챗봇 이벤트(백엔드 `docs/assistant-api.md` §4).
///
/// - 글자는 흐름째 UTF-8 로 푼다 — 한 글자가 두 청크에 걸쳐 잘려 와도 이어 붙인다.
/// - 줄은 `\n` · `\r\n` · `\r` 로 가른다(청크 경계에서 갈라져도). 빈 줄이 이벤트 하나의 끝이다.
/// - `:` 로 시작하는 줄은 주석(`: keep-alive`)이다 — 이벤트가 아니고 멈춤 시계만 되감는다.
/// - 모르는 이벤트는 버린다. 끝에 빈 줄 없이 남은 반쪽 이벤트도 버린다(SSE 규칙).
/// - [stall] 동안 아무 바이트도 오지 않으면 [AssistantStreamStalled] 로 끝난다.
library;

import 'dart:async';
import 'dart:convert';

import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';

/// 멈춤 시계가 다 됐다 — 답을 받지 못한 끊김으로 다룬다.
class AssistantStreamStalled implements Exception {
  const AssistantStreamStalled();
}

Stream<AssistantStreamEvent> parseAssistantSse(
  Stream<List<int>> bytes, {
  Duration stall = kAssistantStallTimeout,
}) async* {
  // Dio 는 Stream<Uint8List> 를 준다 — 변환기가 받는 꼴(List<int>)로 맞춘다
  final lines = bytes
      .cast<List<int>>()
      .timeout(stall)
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  String? name;
  final data = StringBuffer();
  var hasData = false;
  try {
    await for (final line in lines) {
      if (line.isEmpty) {
        final event = _dispatch(name, hasData ? data.toString() : null);
        name = null;
        data.clear();
        hasData = false;
        if (event != null) yield event;
        continue;
      }
      if (line.startsWith(':')) continue;
      final colon = line.indexOf(':');
      final field = colon < 0 ? line : line.substring(0, colon);
      var value = colon < 0 ? '' : line.substring(colon + 1);
      if (value.startsWith(' ')) value = value.substring(1);
      switch (field) {
        case 'event':
          name = value;
        case 'data':
          if (hasData) data.write('\n');
          data.write(value);
          hasData = true;
      }
    }
  } on TimeoutException {
    throw const AssistantStreamStalled();
  }
}

AssistantStreamEvent? _dispatch(String? name, String? data) {
  switch (name) {
    case 'progress':
      final j = _json(data);
      return AssistantProgressEvent(AssistantStep.fromWire(j?['step']));
    case 'answer':
      final j = _json(data);
      // 답 칸이 없는 answer 는 답을 받지 못한 것이다
      if (j == null || j['answer'] is! String) {
        throw const FormatException('answer 이벤트를 읽지 못했다');
      }
      return AssistantAnswerEvent(AssistantAnswer.fromJson(j));
    case 'done':
      return const AssistantDoneEvent();
    case 'error':
      final code = _json(data)?['error'];
      return AssistantErrorEvent(code is String ? code : 'server_error');
  }
  return null;
}

Map<String, dynamic>? _json(String? data) {
  if (data == null || data.isEmpty) return null;
  try {
    final v = jsonDecode(data);
    return v is Map<String, dynamic> ? v : null;
  } on FormatException {
    return null;
  }
}
