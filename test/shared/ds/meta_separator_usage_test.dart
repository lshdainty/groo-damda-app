// 메타 줄 구분 사용처 고정 — 소스와 번역 문구를 훑어 손으로 " · " 를 잇는 자리를 찾는다(웹 #793 · #794 의 앱 짝).
//
// 메타 줄 구분은 앞 낱말 + U+00A0 + "·" + 띄어쓰기(`metaSeparator`) 하나로 잇는다 — "·" 가 새 줄 맨 앞에 오지 않는다
// (groo-design #325 · #326, 사용자 결정 2026-12-21). 항목은 `joinMeta([...])` · `.join(metaSeparator)` 로, 틀 글 안에서는
// `$metaSeparator` 로 잇는다. Tag Group 구분 글자도 같은 상수다. 코드에서 " · " 를 손으로 이으면(보통 띄어쓰기로 이은 "·") 줄 끝에서
// "·" 가 다음 줄 맨 앞으로 넘어간다 — 이 시험이 실패한다.
//
// 잡는 꼴(주석 · 견본(_demo) · 생성 파일은 뺀다):
//   - 낱개 글 ' · ' · " · "(`.join(' · ')` · `TextSpan(text: ' · ')` 포함)
//   - 틀 글 안에서 끼운 값에 붙은 " · " — '${a} · ${b}' · '$a · $b' · '${a} · ' · ' · ${b}'
//   - 손으로 쓴 NBSP 구분 — '\u00a0·' · '·\u00a0'(이스케이프든 글자 그대로든)
// 문장 안 나열(글 안의 " · ")은 대상이 아니다 — 끼운 값 경계에 붙은 것만 본다.
//
// 번역 문구(lib/l10n/app_*.arb)의 " · " 는 메타 줄 · 나열 가르지 않고 모두 U+00A0 꼴이다(사용자 결정 2026-12-21) — 보통 띄어쓰기
// 뒤에 "·" 가 오는 값이 0 이어야 한다. 설명(@키)은 화면에 나가지 않아 보지 않는다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 손으로 쓴 구분을 둘 수 있는 자리 — 늘리려면 디자인시스템에 먼저 묻는다.
///   - meta_separator.dart: 상수 정의 그 자체
const _allowed = ['lib/shared/ds/text/meta_separator.dart'];

final _handJoin = [
  RegExp(r'''(?<=[\s(\[{?:,=])(['"]) · \1(?=[\s)}\],:;.])'''), // 낱개 글 ' · '
  RegExp(r'''\} · (?:\$|['"])'''), // ${a} · ${b} · ${a} · '
  RegExp(r'''\$\w+ · (?:\$|['"])'''), // $a · $b · $a · '
  RegExp(r'''['"] · \$'''), // ' · ${b}'
  RegExp(r'''\} · [^'"]'''), // ${a} · 글
  RegExp(r'''\$\w+ · '''), // $a · 글
  RegExp(r''' · \$\{?\w'''), // 글 · ${b}
  RegExp(r'\\u00a0·|·\\u00a0', caseSensitive: false), // 이스케이프 NBSP 구분
  RegExp('\u00a0·|·\u00a0'), // 글자 그대로 쓴 NBSP 구분
];

bool _caught(String line) => _handJoin.any((re) => re.hasMatch(line));

/// lib 아래 제품 소스(생성 · 견본 제외)
Iterable<File> _sources() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where(
      (f) =>
          f.path.endsWith('.dart') &&
          !f.path.contains('l10n/generated') &&
          !f.path.endsWith('_demo.dart') &&
          !f.path.endsWith('.g.dart') &&
          !f.path.endsWith('.freezed.dart'),
    );

/// 손으로 이은 자리 — "파일:줄"(주석 줄은 뺀다)
List<String> _handJoins() => [
  for (final f in _sources())
    if (!_allowed.contains(f.path))
      for (final (i, line) in f.readAsLinesSync().indexed)
        if (!RegExp(r'^\s*(//|\*|/\*)').hasMatch(line) &&
            _caught(line.replaceFirst(RegExp(r'\s//.*$'), '')))
          '${f.path}:${i + 1}',
];

void main() {
  test('메타 구분 상수 — 앞 낱말 + U+00A0 + · + 띄어쓰기, Tag Group 도 같은 상수', () {
    expect(metaSeparator, '\u00a0· ');
    expect(tagGroupSeparator, same(metaSeparator));
    expect(
      joinMeta(['우리 가족', null, '', '12', '중요']),
      '우리 가족\u00a0· 12\u00a0· 중요',
    );
    expect(joinMeta(const []), '');
  });

  test('허용한 자리 밖에서 손으로 " · " 를 잇지 않는다', () {
    expect(_handJoins(), isEmpty);
  });

  test('손으로 짠 구분 꼴을 잡는다', () {
    expect(_caught(r"].join(' · ');"), isTrue);
    expect(_caught(r"const TextSpan(text: ' · '),"), isTrue);
    expect(_caught(r"'${a.institution} · ${a.assetName}'"), isTrue);
    expect(_caught(r"'$base · ${l.dateToday}'"), isTrue);
    expect(_caught(r"'${copy.title} · '"), isTrue);
    expect(_caught(r"' · ${l.assetAnnualFee}'"), isTrue);
    expect(_caught(r"'${monthDayDow(date)}\u00A0·\u00A0$rel'"), isTrue);
    expect(_caught("'a\u00a0· b'"), isTrue);
    expect(_caught(r"].join(metaSeparator);"), isFalse);
    expect(_caught(r"'${a.institution}$metaSeparator${a.assetName}'"), isFalse);
    expect(_caught("'카테고리 · 계좌 같은 참조 데이터'"), isFalse);
  });

  test('번역 문구의 " · " 는 모두 U+00A0 꼴이다(ko · en)', () {
    for (final locale in ['ko', 'en']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
              as Map<String, dynamic>;
      final loose = [
        for (final MapEntry(:key, :value) in arb.entries)
          if (!key.startsWith('@') && value is String && value.contains(' ·'))
            key,
      ];
      expect(loose, isEmpty, reason: 'app_$locale.arb');
    }
  });
}
