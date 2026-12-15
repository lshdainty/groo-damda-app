// 낭독 라벨 오염 가드(QA 앱 3225 #8) — keepAll · keepAllAmount · keepAllFit · keepAllRange 가 만든 글은 보이는 글에만 쓴다. 그 글을
// `Text(…)` 의 첫 인자나 `TextSpan(text: …)` 에 주면서 읽는 이름(`semanticsLabel`)을 주지 않으면 낭독 라벨에 글자마다 U+2060 이,
// 금액 쉼표 뒤에 U+200B 가 든다. 소스를 훑어 읽는 이름 없이 그린 자리를 파일:줄로 알려 준다.
//
// 한계 — 변수에 담았다가 넘기는 글, 다른 위젯의 String 인자로 넘기는 글은 보지 않는다(그런 ds 부품은 안에서 원래 글로 읽는 이름을
// 만든다 — PDelta · messageSpans · 목록 값). 글을 재는 `TextPainter` 안의 TextSpan 은 그리지 않으므로 뺀다.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 코드만 남긴 글 — 주석과 문자열 글자는 공백으로 바꾸고(`${…}` 안은 코드라 남긴다) 자리는 그대로 둔다.
String _codeMask(String s) {
  final out = s.split('');

  void blank(int from, int to) {
    for (var k = from; k < to && k < out.length; k++) {
      if (out[k] != '\n') out[k] = ' ';
    }
  }

  late int Function(int) code;

  // [i] 의 따옴표에서 시작하는 문자열 끝 다음 자리. 글자는 지우고 `${…}` 안은 code 로 훑는다.
  int string(int i) {
    final raw = i > 0 && s[i - 1] == 'r';
    final q = s[i];
    final triple = s.startsWith(q * 3, i);
    final open = triple ? 3 : 1;
    blank(i, i + open);
    var j = i + open;
    while (j < s.length) {
      if (!raw && s[j] == r'\') {
        blank(j, j + 2);
        j += 2;
        continue;
      }
      if (triple ? s.startsWith(q * 3, j) : s[j] == q) {
        blank(j, j + open);
        return j + open;
      }
      if (!raw && s[j] == r'$' && j + 1 < s.length && s[j + 1] == '{') {
        blank(j, j + 2);
        j = code(j + 2);
        blank(j - 1, j);
        continue;
      }
      if (!raw && s[j] == r'$') {
        blank(j, j + 1);
        j++;
        continue;
      }
      blank(j, j + 1);
      j++;
    }
    return j;
  }

  // 코드 — [start] 부터, `${` 안이면 짝 `}` 다음 자리까지
  code = (int start) {
    var j = start;
    var depth = 0;
    while (j < s.length) {
      final c = s[j];
      if (s.startsWith('//', j)) {
        final e = s.indexOf('\n', j);
        final end = e < 0 ? s.length : e;
        blank(j, end);
        j = end;
        continue;
      }
      if (s.startsWith('/*', j)) {
        final e = s.indexOf('*/', j);
        final end = e < 0 ? s.length : e + 2;
        blank(j, end);
        j = end;
        continue;
      }
      if (c == "'" || c == '"') {
        j = string(j);
        continue;
      }
      if (c == '{') depth++;
      if (c == '}') {
        if (depth == 0 && start > 0) return j + 1;
        depth--;
      }
      j++;
    }
    return j;
  };
  code(0);
  return out.join();
}

/// [open] 의 여는 괄호와 짝인 닫는 괄호 자리
int _close(String m, int open) {
  var d = 0;
  for (var j = open; j < m.length; j++) {
    final c = m[j];
    if (c == '(' || c == '[' || c == '{') d++;
    if (c == ')' || c == ']' || c == '}') {
      d--;
      if (d == 0) return j;
    }
  }
  return m.length;
}

/// 맨 위 단계 인자들([from]~[to])
List<String> _args(String m, int from, int to) {
  final out = <String>[];
  var d = 0;
  var a = from;
  for (var j = from; j < to; j++) {
    final c = m[j];
    if (c == '(' || c == '[' || c == '{') d++;
    if (c == ')' || c == ']' || c == '}') d--;
    if (c == ',' && d == 0) {
      out.add(m.substring(a, j));
      a = j + 1;
    }
  }
  if (m.substring(a, to).trim().isNotEmpty) out.add(m.substring(a, to));
  return out;
}

final _keepAll = RegExp(r'\bkeepAll(Amount|Fit|Range)?\(');
final _named = RegExp(r'^\s*(\w+)\s*:');

bool _hasLabel(List<String> args) =>
    args.any((a) => _named.firstMatch(a)?.group(1) == 'semanticsLabel');

void main() {
  test('keepAll 글을 그린 Text · TextSpan 은 읽는 이름을 원래 글로 준다', () {
    final bad = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('keep_all.dart'));
    for (final f in files) {
      final src = f.readAsStringSync();
      if (!src.contains('keepAll')) continue;
      final m = _codeMask(src);
      // 읽는 이름을 준 Text.rich · 글을 재는 TextPainter 범위
      final covered = <(int, int)>[];
      for (final r in RegExp(r'\b(Text\.rich|TextPainter)\(').allMatches(m)) {
        final open = r.end - 1;
        final close = _close(m, open);
        if (r.group(1) == 'TextPainter' ||
            _hasLabel(_args(m, open + 1, close))) {
          covered.add((open, close));
        }
      }
      for (final r in RegExp(r'(?<![\w.])(Text|TextSpan)\(').allMatches(m)) {
        final open = r.end - 1;
        final close = _close(m, open);
        final args = _args(m, open + 1, close);
        final shown = r.group(1) == 'Text'
            ? args.where((a) => !_named.hasMatch(a)).firstOrNull
            : args
                  .where((a) => _named.firstMatch(a)?.group(1) == 'text')
                  .firstOrNull;
        if (shown == null || !_keepAll.hasMatch(shown)) continue;
        if (_hasLabel(args)) continue;
        if (covered.any((c) => c.$1 < open && close < c.$2)) continue;
        final line = '\n'.allMatches(src.substring(0, open)).length + 1;
        bad.add('${f.path}:$line');
      }
    }
    expect(bad, isEmpty, reason: '읽는 이름(semanticsLabel) 없이 keepAll 글을 그린 자리');
  });
}
