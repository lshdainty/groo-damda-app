// 저장 · 삭제 실패 글은 꼴 하나다(사용자 결정 2026-12-07) — arb 전수(ko · en)로 잠근다. 웹 tests/save-failed-copy.test.ts 와 한 벌.
//
// - en 은 "Couldn't …" 꼴 — "Could not" 은 쓰지 않는다.
// - 꼬리가 붙으면 ko "잠시 뒤 다시 시도해주세요."(레포에서 더 많이 쓰는 쪽 — "잠시 뒤에" 아님) · en "Please try again in a moment."
//   ("… later." · "… shortly." 와 섞지 않는다).
// - 저장 · 삭제가 아닌 실패 글도 같다 — 레포 전체 en 에 "Try again later" · "try again shortly" · "Could not" 0건,
//   ko 꼬리 "잠시 뒤 다시 시도해주세요." 인 글은 en 꼬리 "Please try again in a moment."(사용자 결정 2026-12-07 "모두 같은 꼬리로").
// - 대상(the event · the notification settings …)을 밝히는 글은 대상을 남기고 꼴만 맞춘다.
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

final _saveDelete = RegExp('(저장|삭제)하지 못했어요');

void main() {
  final ko = _load('ko');
  final en = _load('en');
  final keys = [
    for (final e in ko.entries)
      if (_saveDelete.hasMatch(e.value)) e.key,
  ];

  test('저장 · 삭제 실패 글을 충분히 모았다(가드가 비어 통과하지 않게)', () {
    expect(keys.length, greaterThan(30));
  });

  test("저장 · 삭제 실패 en 에 'Could not' 이 없다 — 'Couldn't …' 꼴", () {
    expect([
      for (final k in keys)
        if (en[k]!.contains('Could not')) '$k: ${en[k]}',
    ], isEmpty);
  });

  test(
    "꼬리가 붙은 저장 · 삭제 실패는 ko '잠시 뒤 다시 시도해주세요.' · en 'Please try again in a moment.'",
    () {
      expect([
        for (final k in keys)
          if (ko[k]!.contains('다시 시도') &&
              (!ko[k]!.endsWith(' 잠시 뒤 다시 시도해주세요.') ||
                  !en[k]!.endsWith(' Please try again in a moment.')))
            '$k: ${ko[k]} / ${en[k]}',
      ], isEmpty);
    },
  );

  test('대상 없는 저장 실패는 표준 글 — 웹 expense:addTx.saveFailed 와 같다', () {
    for (final k in const [
      'calManageSaveFailed',
      'calCreateFailed',
      'calLabelSaveFailed',
      'presetSaveFailed',
      'memoSaveFailed',
      'mtagSaveFailed',
      'ttagSaveFailed',
      'recSaveFailed',
      'txfSaveFailed',
    ]) {
      expect(ko[k], '저장하지 못했어요. 잠시 뒤 다시 시도해주세요.', reason: k);
      expect(en[k], "Couldn't save. Please try again in a moment.", reason: k);
    }
  });

  test('웹과 같은 화면 · 같은 뜻이면 같은 글', () {
    const pairs = {
      // 알림 설정 저장 실패 — 웹 notification:settingsSaveFailed
      'notiPrefsSaveFailed': (
        '알림 설정을 저장하지 못했어요. 잠시 뒤 다시 시도해주세요.',
        "Couldn't save the notification settings. Please try again in a moment.",
      ),
      // 일정 저장 실패 — 웹 calendar:form.saveFailed
      'calFormSaveFailed': (
        '일정을 저장하지 못했어요. 잠시 뒤 다시 시도해주세요.',
        "Couldn't save the event. Please try again in a moment.",
      ),
      // 알림 삭제 실패 — 웹 notification:deleteFailed
      'notiDeleteFailed': (
        '알림을 삭제하지 못했어요.',
        "Couldn't delete the notification.",
      ),
      // 태그 삭제 실패([다시 시도] 띠) — 웹 memo · todo:tags.deleteFailed
      'mtagDeleteFailed': ('태그를 삭제하지 못했어요.', "Couldn't delete the tag."),
      'ttagDeleteFailed': ('태그를 삭제하지 못했어요.', "Couldn't delete the tag."),
      // 메모 닫힌 폼 저장 실패 · 메모 삭제 실패([다시 시도] 띠) — 웹 memo:saveFailedSnack · memo:deleteFailed
      'memoSaveFailedToast': ('메모를 저장하지 못했어요.', "Couldn't save the memo."),
      'memoDeleteFailed': ('메모를 삭제하지 못했어요.', "Couldn't delete the memo."),
      // 프리셋 삭제 실패 — 웹 expense:preset.deleteFailed
      'presetDeleteFailed': ('프리셋을 삭제하지 못했어요.', "Couldn't delete the preset."),
    };
    for (final MapEntry(key: k, value: w) in pairs.entries) {
      expect(ko[k], w.$1, reason: k);
      expect(en[k], w.$2, reason: k);
    }
  });

  test("불러오기 실패 en 은 'Couldn't load …' 꼴 — 'Could not' 없음(QA 2026-12-07)", () {
    final loads = [
      for (final e in ko.entries)
        if (e.value.contains('불러오지 못했어요')) e.key,
    ];
    expect(loads.length, greaterThan(50));
    expect([
      for (final k in loads)
        if (en[k]!.contains('Could not')) '$k: ${en[k]}',
    ], isEmpty);
    // 더치페이 실패 제목 — 웹 dutchPay:loadFailed 와 같다
    expect(en['dutchLoadFailedTitle'], "Couldn't load Dutch Pay");
  });

  test(
    '망 오류 글 두 갈래(공용 networkErr*) — 웹 assistant:error.offline · error.network 와 같다',
    () {
      // 할 일을 붙인다 — "연결을 확인하고 다시 시도"(디자인시스템 요청 2026-12-07)
      expect(ko['networkErrOffline'], '인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.');
      expect(
        en['networkErrOffline'],
        "You're offline. Check your connection and try again.",
      );
      expect(ko['networkErrServer'], '서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.');
      expect(
        en['networkErrServer'],
        "Couldn't connect to the server. Please try again in a moment.",
      );
    },
  );

  group('실패 글 꼬리 — 레포 전체 하나(사용자 결정 2026-12-07 "모두 같은 꼬리로")', () {
    test("en 에 'Try again later' · 'try again shortly' · 'Could not' 이 없다", () {
      final bad = RegExp(
        'try again later|try again shortly|could not',
        caseSensitive: false,
      );
      expect([
        for (final e in en.entries)
          if (bad.hasMatch(e.value)) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test(
      "ko 꼬리 '잠시 뒤 다시 시도해주세요.' 인 글은 en 꼬리 'Please try again in a moment.'",
      () {
        final tails = [
          for (final e in ko.entries)
            if (e.value.endsWith('잠시 뒤 다시 시도해주세요.')) e.key,
        ];
        expect(tails.length, greaterThan(50));
        expect([
          for (final k in tails)
            if (!en[k]!.endsWith('Please try again in a moment.'))
              '$k: ${en[k]}',
        ], isEmpty);
      },
    );

    test("ko 에 '잠시 뒤에 다시' · '잠시 후 다시 시도' · '나중에 다시 시도' 가 없다", () {
      final bad = RegExp('잠시 뒤에 다시|잠시 후 다시 시도|나중에 다시 시도');
      expect([
        for (final e in ko.entries)
          if (bad.hasMatch(e.value)) '${e.key}: ${e.value}',
      ], isEmpty);
    });
  });
}
