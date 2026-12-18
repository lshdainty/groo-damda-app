// 삭제 확인창의 되돌릴 수 없음 en 끝 문장은 한 꼴 "This can't be undone." 이다(디자인시스템 판정 2026-12-18 규칙 ①).
// 웹 tests/irreversible-ledger-time-copy.test.ts ④ 와 한 벌.
//
// - ko 가 "되돌릴 수 없어요" 류를 말하는 값은 en 이 "This can't be undone." 으로 끝난다.
// - 앞 문장과 띄어 쓰고, 앞 문장은 마침표 · 물음표로 맺는다(복수 갈래 `}}` 안의 끝 문장도).
// - en 전체에 다른 꼴("cannot be undone" · "can't be restored" · "A deleted … cannot be restored." ·
//   "This action cannot be undone.")이 남지 않는다.
// - 해지(withdraw) 문구는 그루 계정 처리방침 · 웹과 세 레포 한 벌이라 뺀다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, String> _load(String lang) {
  final raw =
      jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

const _undone = "This can't be undone.";
const _withdraw = {
  'withdrawIntro',
  'withdrawIrreversibleTitle',
  'accountWithdrawDesc',
};
final _irreversibleKo = RegExp('(되돌릴|복구할|복원할|되살릴) 수 없');
final _otherForms = RegExp(
  r"(cannot|can not) be undone|(can't|cannot) be (restored|recovered)|This action cannot|once it's changed",
  caseSensitive: false,
);

void main() {
  final ko = _load('ko');
  final en = _load('en');
  final keys = [
    for (final e in ko.entries)
      if (!_withdraw.contains(e.key) && _irreversibleKo.hasMatch(e.value))
        e.key,
  ];

  test('되돌릴 수 없다는 ko 글을 충분히 모았다(가드가 비어 통과하지 않게)', () {
    expect(keys.length, greaterThan(20));
  });

  test("ko 가 되돌릴 수 없다고 하면 en 은 'This can't be undone.' 으로 끝난다", () {
    expect([
      for (final k in keys)
        if (!(en[k] ?? '').endsWith(_undone)) '$k: ${en[k]}',
    ], isEmpty);
  });

  test("앞 문장과 띄어 쓰고 마침표 · 물음표로 맺는다", () {
    expect([
      for (final e in en.entries)
        if (e.value.contains(_undone))
          if (e.value.indexOf(_undone) case final i when i > 0)
            if (!RegExp(r'[.?!]"?\}*\s$').hasMatch(e.value.substring(0, i)))
              '${e.key}: ${e.value}',
    ], isEmpty);
  });

  test('en 전체에 다른 꼴이 남지 않는다', () {
    expect([
      for (final e in en.entries)
        if (!_withdraw.contains(e.key) && _otherForms.hasMatch(e.value))
          '${e.key}: ${e.value}',
    ], isEmpty);
  });
}
