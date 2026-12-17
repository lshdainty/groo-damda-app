// 영어 문장 안에 끼워 넣는 enum 이름의 대소문자 — groo-design Writing(#299 규칙 A, 사용자 결정).
// "{동사} {이름}" 꼴의 제목 · 문장에 이름이 들어가면 그 이름이 무엇인지로 대소문자를 정한다.
//   - 일반명사(자산 유형 · 하위 종류 · 거래 유형 · 결제수단 · 입력 칸 이름 같은 닫힌 이름)는 문장 안이라 소문자로 시작한다 —
//     끼워 넣을 때 `lowerFirst`(lib/core/format/format_locale.dart)로 첫 글자만 내린다("Add checking" · "Edit installment savings").
//   - 약어 · 고유명사("CMA" · "USD cash")는 lowerFirst 가 그대로 둔다(첫 두 글자가 대문자).
//   - 화면 이름("Go to Accounts & cards")은 메뉴 표기 그대로, 사용자가 적은 이름은 적은 그대로 — 번역 글이 아니라 이 시험 밖이다.
//   - 문장 첫머리 자리는 대문자 그대로. ko 는 대소문자가 없어 바뀌지 않는다.
// 웹 tests/en-enum-inline.test.ts 와 같은 방식(키 · 호출부 분석)이다 — 한쪽을 바꾸면 다른 쪽도 같이 바꾼다.
//
// 어떻게 재나 — 번역 글은 늘 닫힌 이름이다(사용자가 적은 글은 번역을 거치지 않는다). 그래서
//   (1) `l.키(값 …)` 호출에서 en 글의 `{자리}` 가 낱말 바로 뒤(문장 가운데)에 오고,
//   (2) 그 값이 번역 글(`l.getter` · `l.method(…)`, 또는 같은 파일 · 다른 파일의 변수 · 함수를 거친 번역 글)인데 en 글이 대문자로 시작하면
// lowerFirst 로 싸지 않은 자리를 실패로 낸다. 변수 · 함수는 두 단계까지 따라간다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_kind.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

Map<String, dynamic> _arbRaw(String lang) =>
    jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
        as Map<String, dynamic>;

final _koRaw = _arbRaw('ko');
final _en = {
  for (final e in _arbRaw('en').entries)
    if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
};

/// 키 → 자리 이름들(arb 메타의 placeholders — ICU 고르기의 경우 이름 `{Food}` 은 자리가 아니다)
Set<String> _placeholders(String key) {
  final meta = _koRaw['@$key'];
  if (meta is! Map) return {};
  final ph = meta['placeholders'];
  return ph is Map ? ph.keys.cast<String>().toSet() : {};
}

/// en 글에서 문장 가운데(낱말 · 다른 자리 바로 뒤)에 오는 자리 이름
Set<String> _inlineVars(String key) {
  final en = _en[key];
  if (en == null) return {};
  final names = _placeholders(key);
  return {
    for (final m in RegExp(r'\{(\w+)\}').allMatches(en))
      if (names.contains(m[1]) &&
          RegExp(
            r'([A-Za-z]|\})$',
          ).hasMatch(en.substring(0, m.start).trimRight()))
        m[1]!,
  };
}

/// 번역 글이지만 대문자 그대로 끼워 넣는 이름 — 키 → 까닭(웹 KEEP 과 같은 갈래).
/// - 화면 이름: 메뉴 표기 그대로(규칙 A) — 메뉴 · 탭 · 전체 화면 이름 키
/// - 요일: 영어 고유명사("Every week on Mon")
/// - 이름 대신 목록에 보이는 이름: 사용자가 이름을 안 적었거나 알 수 없을 때 그 자리에 보이는 글 — 사용자가 적은 이름과 같은 자리라
///   목록에 보이는 그대로 부른다("More for Untitled" · "Log out of Unknown device?" · "Edit Category #12 budget")
/// - 단추 이름: 화면에 보이는 단추 글 그대로 가리킨다("Create your first tag with Add tag.")
final _keep = <RegExp, String>{
  RegExp(r'^(nav|tab|menu)[A-Z]'): '화면 이름',
  RegExp(r'(^dow|Dow|^weekday)[A-Z0-9]'): '요일 — 고유명사',
  RegExp(r'[Uu]ntitled'): '이름 대신 목록에 보이는 이름',
  RegExp(r'^devicesUnknown'): '이름 대신 목록에 보이는 이름',
  RegExp(r'CategoryFallback'): '이름 대신 목록에 보이는 이름',
  RegExp(r'^recDefaultTitle$'): '이름 대신 목록에 보이는 이름',
  RegExp(r'^cardFee[A-Z]'):
      '이름표 뒤 값("Annual fee Free" · "Annual fee Domestic only …")',
  RegExp(r'^ttag(New|Add)$'): '단추 이름',
  RegExp(r'^subNextBillingDate$'): '값 대신 보이는 글(결제일을 모를 때)',
};

/// 띄어쓰기로 잇는 자리 중 앞 글이 이름표인 것 — 뒤는 값이다("Annual fee Free" · "Annual fee ₩10,000")
const _labelFirst = {'assetAnnualFee'};

bool _kept(String key) => _keep.keys.any((re) => re.hasMatch(key));

// ─── 생성된 AppLocalizations 의 멤버 ─────────────────────────────

final _gen = File(
  'lib/l10n/generated/app_localizations.dart',
).readAsStringSync();

/// 메서드 → 인자 이름 차례
final Map<String, List<String>> _methods = {
  for (final m in RegExp(r'String (\w+)\(([^)]*)\);').allMatches(_gen))
    m[1]!: [
      for (final p in m[2]!.split(','))
        if (p.trim().isNotEmpty) p.trim().split(RegExp(r'\s+')).last,
    ],
};
final Set<String> _getters = {
  for (final m in RegExp(r'String get (\w+);').allMatches(_gen)) m[1]!,
};

/// 번역 접근 — `l.키` · `l10n.키` · `AppLocalizations.of(context).키` · `dsL(context)?.키`
final _l10nAccess = RegExp(
  r'(?:(?<![\w.])(?:l|l10n|sl|_l|loc)|AppLocalizations\.of\([^()]*\)|dsL\([^()]*\)\??)\s*\.\s*(\w+)',
);

// ─── 다트 글 훑기 ─────────────────────────────────────────────

/// 여는 괄호 · 따옴표 위치에서 닫는 짝 다음 위치 — 글 · 주석 안의 괄호는 세지 않는다
int _skip(String s, int start) {
  const close = {'(': ')', '{': '}', '[': ']'};
  final stack = <String>[];
  var i = start;
  while (i < s.length) {
    final c = s[i];
    if (c == "'" || c == '"') {
      final triple = s.startsWith(c * 3, i);
      final q = triple ? c * 3 : c;
      final raw = i > 0 && s[i - 1] == 'r';
      i += q.length;
      while (i < s.length && !s.startsWith(q, i)) {
        if (!raw && s[i] == r'\') {
          i += 2;
        } else if (!raw &&
            s[i] == r'$' &&
            i + 1 < s.length &&
            s[i + 1] == '{') {
          i = _skip(s, i + 1);
        } else {
          i++;
        }
      }
      i += q.length;
      if (stack.isEmpty) return i;
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        i++;
      }
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
      i = s.indexOf('*/', i + 2) + 2;
      continue;
    }
    if (close.containsKey(c)) {
      stack.add(close[c]!);
    } else if (stack.isNotEmpty && c == stack.last) {
      stack.removeLast();
      if (stack.isEmpty) return i + 1;
    }
    i++;
  }
  return i;
}

/// 깊이 0 의 쉼표로 가른다
List<String> _splitTop(String body) {
  final out = <String>[];
  var i = 0;
  var from = 0;
  while (i < body.length) {
    final c = body[i];
    if ('([{\'"'.contains(c)) {
      i = _skip(body, i);
      continue;
    }
    if (c == ',') {
      out.add(body.substring(from, i));
      from = i + 1;
    }
    i++;
  }
  out.add(body.substring(from));
  return [
    for (final s in out)
      if (s.trim().isNotEmpty) s.trim(),
  ];
}

/// 문장 끝(깊이 0 의 `;`)까지
String _untilSemicolon(String s, int from) {
  var i = from;
  while (i < s.length) {
    final c = s[i];
    if ('([{\'"'.contains(c)) {
      i = _skip(s, i);
      continue;
    }
    if (c == ';') break;
    i++;
  }
  return s.substring(from, i);
}

final _files = [
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File &&
        f.path.endsWith('.dart') &&
        !f.path.contains('l10n/generated/'))
      f,
];
final _src = {for (final f in _files) f.path: f.readAsStringSync()};

/// 함수 · 게터 정의의 몸통들 — `String 이름(…) => …;` · `String 이름(…) { … }` · `get 이름 => …`
List<String> _functionBodies(String s, String ident) {
  final out = <String>[];
  for (final m in RegExp(
    '(?:String\\??|get)\\s+${RegExp.escape(ident)}\\s*(\\(|=>|\\{)',
  ).allMatches(s)) {
    var i = m.end - m[1]!.length;
    if (s[i] == '(') i = _skip(s, i);
    while (i < s.length && s[i].trim().isEmpty) {
      i++;
    }
    if (s.startsWith('=>', i)) {
      out.add(_untilSemicolon(s, i + 2));
    } else if (i < s.length && s[i] == '{') {
      out.add(s.substring(i, _skip(s, i)));
    }
  }
  return out;
}

final _globalCache = <String, List<String>>{};

/// 이름 `ident` 의 정의 — 변수는 같은 파일에서 [pos] 앞의 가장 가까운 것, 함수 · 게터는 같은 파일 먼저 없으면(부르는 꼴일 때만)
/// lib 전체(다른 파일의 이름 함수 · 확장 메서드 — `assetTypeLabel(l, t)` · `kind.label(l)`)
List<String> _definitions(String file, String ident, int pos, bool call) {
  final s = _src[file]!;
  if (!call) {
    RegExpMatch? last;
    for (final m in RegExp(
      '(?:final|var|String\\??)\\s+${RegExp.escape(ident)}\\s*=(?!=)',
    ).allMatches(s)) {
      if (m.start < pos) last = m;
    }
    if (last != null) return [_untilSemicolon(s, last.end)];
  }
  final local = _functionBodies(s, ident);
  if (local.isNotEmpty || !call) return local;
  return _globalCache.putIfAbsent(
    ident,
    () => [for (final v in _src.values) ..._functionBodies(v, ident)],
  );
}

const _skipIdents = {
  'lowerFirst',
  'l',
  'l10n',
  'sl',
  'context',
  'switch',
  'final',
  'null',
  'true',
  'false',
  'return',
  'String',
  'if',
  'else',
  'case',
};

/// 값 글이 대문자로 시작하는 닫힌 이름(번역 글)을 낼 수 있으면 그 까닭. lowerFirst 로 쌌으면 null.
/// 변수 · 함수는 두 단계까지 따라간다([pos] 는 그 글이 있는 자리 — 변수는 그 앞의 정의를 본다).
String? _capitalizedSource(String file, String expr, int pos, [int depth = 0]) {
  final e = expr.trim();
  if (e.startsWith('lowerFirst(')) return null;
  for (final m in _l10nAccess.allMatches(e)) {
    final key = m[1]!;
    if (!_getters.contains(key) && !_methods.containsKey(key)) continue;
    if (_kept(key)) continue;
    final en = _en[key];
    if (en != null && lowerFirst(en) != en) return 'l.$key → "$en"';
  }
  if (depth >= 2) return null;
  // 식 전체가 함수 · 메서드 하나를 부르는 꼴(`kind.label(l)` · `assetTypeLabel(l, t)` · `nowInSentence(l)`)이면 그 함수가
  // 내는 글만 본다 — 인자(`assistantDollars(maxLimit)` 의 수)는 이름이 아니다. 함수가 스스로 lowerFirst 로 내리면 통과.
  final whole = RegExp(r'^(?:[\w$]+\??\.)*([A-Za-z_]\w*)\s*\(').firstMatch(e);
  if (whole != null && _skip(e, whole.end - 1) == e.length) {
    final ident = whole[1]!;
    final bodies = _definitions(file, ident, pos, true);
    if (bodies.any((b) => b.contains('lowerFirst('))) return null;
    for (final def in bodies) {
      final why = _capitalizedSource(file, def, pos, depth + 1);
      if (why != null) return '$ident() = $why';
    }
    return null;
  }
  for (final m in RegExp(
    r'(?<![\w$])(\.?)([A-Za-z_]\w*)(\s*\()?',
  ).allMatches(e)) {
    final ident = m[2]!;
    final member = m[1]!.isNotEmpty;
    final call = m[3] != null;
    if (_skipIdents.contains(ident)) continue;
    if (_getters.contains(ident) || _methods.containsKey(ident)) continue;
    // 다른 물건의 속성(`asset.assetName`)은 따라가지 않는다 — 부르는 메서드(`kind.label(l)`)만
    if (member && !call) continue;
    for (final def in _definitions(file, ident, pos, call)) {
      final why = _capitalizedSource(file, def, pos, depth + 1);
      if (why != null) return '$ident = $why';
    }
  }
  return null;
}

/// 문장 가운데 자리에 대문자 닫힌 이름이 그대로 들어가는 곳 — "파일:줄 키#자리 ← 까닭"
List<String> _violations() {
  final slots = <String, Set<String>>{
    for (final k in _methods.keys)
      if (_inlineVars(k).isNotEmpty) k: _inlineVars(k),
  };
  final out = <String>[];
  for (final entry in _src.entries) {
    final s = entry.value;
    for (final m in _l10nAccess.allMatches(s)) {
      final key = m[1]!;
      final vars = slots[key];
      if (vars == null) continue;
      var i = m.end;
      while (i < s.length && s[i].trim().isEmpty) {
        i++;
      }
      if (i >= s.length || s[i] != '(') continue;
      final args = _splitTop(s.substring(i + 1, _skip(s, i) - 1));
      final params = _methods[key]!;
      for (var a = 0; a < args.length && a < params.length; a++) {
        if (!vars.contains(params[a])) continue;
        final why = _capitalizedSource(entry.key, args[a], m.start);
        if (why != null) {
          final line = '\n'.allMatches(s.substring(0, m.start)).length + 1;
          out.add('${entry.key}:$line $key#${params[a]} ← $why');
        }
      }
    }
    // 띄어쓰기 하나로 잇는 자리 — '${l.preview} ${이름}'. 앞 글이 문장으로 끝나면(. ? ! :) 뒤는 문장 첫머리라 넘긴다
    for (final m in RegExp(r'\$\{([^{}]*)\} \$\{').allMatches(s)) {
      // 앞이 번역 글 하나(`l.키`)일 때만 — 이름 · 다른 값이 앞이면 문장이 아니다
      final first = _l10nAccess.firstMatch(m[1]!.trim());
      if (first == null ||
          first.start != 0 ||
          first.end != m[1]!.trim().length) {
        continue;
      }
      // 이름표 + 값("Annual fee Free")은 문장이 아니다
      if (_labelFirst.contains(first[1])) continue;
      final firstEn = _en[first[1]!];
      if (firstEn == null || RegExp(r'[.?!:]$').hasMatch(firstEn)) continue;
      final open = m.end - 1;
      final expr = s.substring(open + 1, _skip(s, open) - 1);
      final why = _capitalizedSource(entry.key, expr, m.start);
      if (why != null) {
        final line = '\n'.allMatches(s.substring(0, m.start)).length + 1;
        out.add("${entry.key}:$line '\${…} \${…}' ← $why");
      }
    }
  }
  return out;
}

void main() {
  group('en 문장 안 enum 이름 — 첫 글자만 소문자(#299 규칙 A)', () {
    test('lowerFirst — 첫 글자만 내리고, 약어 · 고유명사(첫 두 글자 대문자)와 ko 는 그대로', () {
      expect(lowerFirst('Checking'), 'checking');
      expect(lowerFirst('Installment savings'), 'installment savings');
      expect(lowerFirst('Credit card'), 'credit card');
      expect(lowerFirst('CMA'), 'CMA');
      expect(lowerFirst('USD cash'), 'USD cash');
      expect(lowerFirst('입출금'), '입출금');
      expect(lowerFirst(''), '');
    });

    test('en 렌더 결과 — 폼 제목 · 입력 칸 안내', () {
      final l = lookupAppLocalizations(const Locale('en'));
      expect(
        l.assetFormTitleAdd(lowerFirst(AssetKind.checking.label(l))),
        'Add checking',
      );
      expect(
        l.assetFormTitleEdit(lowerFirst(AssetKind.installment.label(l))),
        'Edit installment savings',
      );
      expect(
        l.assetFormTitleAdd(lowerFirst(AssetKind.credit.label(l))),
        'Add credit card',
      );
      expect(l.recSelectOf(lowerFirst(l.expCategory)), 'Select category');
      // ko 는 그대로
      final ko = lookupAppLocalizations(const Locale('ko'));
      expect(
        ko.assetFormTitleAdd(lowerFirst(AssetKind.checking.label(ko))),
        ko.assetFormTitleAdd('입출금'),
      );
    });

    test('문장 가운데 자리에 대문자 닫힌 이름(번역 글)을 lowerFirst 없이 넣는 곳이 없다', () {
      final v = _violations();
      if (v.isNotEmpty) printOnFailure(v.join('\n'));
      expect(v, isEmpty);
    });
  });
}
