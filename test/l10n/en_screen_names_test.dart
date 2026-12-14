// 영어 화면 이름과 화면 글 대소문자 — groo-design Writing(#297, 사용자 결정).
// (a) 한 화면은 어디서나 같은 이름 — 전체(More) 화면 · 설정 목록 · 화면 제목 · 금액 가리기 카드 · 들어가는 줄이
//     같은 영어 값을 쓴다. 영어 이름은 동사(Manage …)가 아니라 그 화면이 다루는 것의 명사다.
// (b) 영어 화면 글은 문장 꼴(Sentence case) — 첫 낱말과 고유명사만 대문자, 낱말마다 대문자(Title Case) 금지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, String> _load() {
  final raw =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

/// 화면 → 그 화면을 부르는 자리의 키. ko 이름이 둘인 화면(카테고리 / 카테고리 관리 …)도 en 은 하나다.
const _screens = <String, List<String>>{
  'Home': ['navHome'],
  'Expense': ['navExpense'],
  'Assets': ['navAsset'],
  'Stats': ['navStats', 'moreItemStats'],
  'Budget': ['navBudget'],
  'Stocks': ['moreItemStocks'],
  'Portfolio breakdown': ['stocksPortfolioTitle'],
  'Stock details': ['stocksDetailTitle'],
  'Asset details': ['assetDetailTitle'],
  'Calendar': ['navCalendar'],
  'To-dos': ['navTodo', 'todoTitle'],
  'Night sky': ['nightSkyTitle'],
  'Observation report': ['forestReportTitle'],
  'Memos': ['navMemo', 'memoTitle'],
  'Dutch pay': ['navDutchPay', 'dutchTitle'],
  'Card benefits': ['moreItemCardBenefits', 'cardBenefitsTitle'],
  'More': ['navMore'],
  'Search': ['searchHeading'],
  'Notifications': ['notiTitle'],
  'Settings': ['navSettings'],
  'Categories': [
    'navCategories',
    'settingsMenuCategory',
    'categoryManageTitle',
  ],
  'Accounts & cards': [
    'moreItemAccountCard',
    'settingsMenuAccountCard',
    'assetManageTitle',
    'hideCardAssetManage',
  ],
  'Budget settings': [
    'settingsMenuBudget',
    'budgetSetup',
    'hideCardBudgetManage',
  ],
  'Saving goals': ['navSavingGoals'],
  'Recurring': ['moreItemRecurring', 'settingsMenuRecurring', 'navRecurring'],
  'Presets': ['navPresets', 'settingsMenuPreset', 'presetManageTitle'],
  'To-do tags': ['settingsMenuTodoTag', 'ttagTitle'],
  'Memo tags': ['settingsMenuMemoTag', 'mtagTitle'],
  'Calendar labels': ['settingsMenuCalendarLabel', 'calLabelsTitle'],
  'Calendars': [
    'settingsMenuCalendarShare',
    'calManageShareTitle',
    'calManageShareSettings',
  ],
  'Display settings': [
    'moreItemDisplay',
    'settingsMenuAppearance',
    'appearanceTitle',
  ],
  'Notification settings': ['notiSettings'],
  'Damda chatbot': ['assistantName', 'assistantSettingsSection'],
  'Data export': ['exportTitle'],
  'Account': ['moreItemAccount', 'accountTitle'],
  'Amount hiding': ['hideAmountsTitle'],
  'Signed-in devices': ['accountDevices', 'devicesTitle'],
  'Subscription': ['subManageTitle'],
  'Securities links': ['settingsSecuritiesLink'],
  'Privacy policy': ['settingsMenuPrivacyPolicy'],
  'User guide': ['settingsMenuGuide'],
  'Update': ['updateTitle'],
  'Payment text capture': ['moreItemSmsPaste', 'smsPasteTitle'],
  'Payment inbox': ['moreItemSmsInbox', 'smsInboxTitle'],
  'Fixed item cleanup': ['statsFixedBulkTitle', 'statsFixedManage'],
};

/// 여러 낱말 고유명사 — 지운 뒤 검사한다
const _properPhrases = [
  'Toss Securities',
  'NAMUH Securities',
  'Google Sheets',
  'Microsoft Excel',
  'Anthropic Console',
  'Samsung Auto Blocker',
  'Money Manager',
  'Hong Kong',
  'Ho Chi Minh',
];

/// 고유명사 — 서비스 · 기관 · 브랜드 · 요금제 · 나라 · 요일. 약어(KRX · CSV · US …)는 모두 대문자라 따로 통과
const _properWords = {
  'Damda',
  'Toss',
  'Namu',
  'Google',
  'Excel',
  'Anthropic',
  'Android',
  'Apple',
  'Pro',
  'Free',
  'Dutch',
  'Korean',
  'Japanese',
  'EasyBudget',
  'Monday',
};

/// 한 값 안에서 고유명사 · 약어가 아닌데 대문자로 시작하는 둘째 낱말 이후. " · " · " — " · " → " · " / " · 괄호 뒤는
/// 새 덩어리라 첫 낱말이 다시 대문자일 수 있다. 따옴표 안(단추 이름 인용)과 {자리}는 보지 않는다.
List<String> titleCaseWords(String value) {
  var v = value
      .replaceAll(RegExp(r'\{[^{}]*\}'), 'x')
      .replaceAll(
        RegExp(
          r"'[^']*'|"
          '"[^"]*"',
        ),
        'x',
      );
  for (final p in _properPhrases) {
    v = v.replaceAll(p, 'x');
  }
  final bad = <String>[];
  for (final chunk in v.split(RegExp(r'(?:^|\s+)[·—→›/−-]\s+|[()]'))) {
    final words = chunk.trim().split(RegExp(r'\s+'));
    // "CSV/Excel" 는 낱말 둘 · "Pro-only" 는 앞 낱말만 본다
    for (final part in words.skip(1).expand((w) => w.split('/'))) {
      final w = part.replaceFirst(RegExp('^[^A-Za-z]+'), '').split('-').first;
      if (!RegExp('^[A-Z]').hasMatch(w)) continue;
      final letters = w.replaceAll(RegExp('[^A-Za-z0-9&]'), '');
      if (RegExp(r'^[A-Z0-9&]+s?$').hasMatch(letters)) continue;
      if (_properWords.contains(letters)) continue;
      bad.add(w);
    }
  }
  return bad;
}

/// 화면 글 범주 — 단추 · 탭 · 칩 · 목록 머리 · 칸 이름 · 화면 이름처럼 짧은 이름 글: 6 낱말 이하이고 문장 부호
/// (. ? ! … :)로 끝나지 않는 값. 문장(설명 · 안내 · 오류) · 예시 자리 글(`e.g. …`) · 복수형 · 고르기(ICU) 글은 뺀다.
bool isLabel(String v) =>
    v.isNotEmpty &&
    !v.contains('\n') &&
    !RegExp(r'^e\.g\.', caseSensitive: false).hasMatch(v) &&
    !RegExp(r',\s*(plural|select)\s*,').hasMatch(v) &&
    !RegExp(r'[.?!…:]$').hasMatch(v) &&
    v.split(RegExp(r'\s+')).length <= 6;

void main() {
  final en = _load();

  group('같은 화면 = 같은 이름', () {
    for (final s in _screens.entries) {
      test(s.key, () {
        expect(
          {for (final k in s.value) k: en[k]},
          {for (final k in s.value) k: s.key},
        );
      });
    }

    test('옛 이름 · 동사 꼴 이름이 어느 영어 값에도 없다', () {
      final old = RegExp(
        r'Damda Chatbot|Dutch Pay|Manage (accounts & cards|categories|recurring|presets|budgets|subscription|& share)|Account & Card Management|Category Management|Recurring Management|Preset Management|Calendar Management|Organize fixed items|Record from payment text|Logged-in devices',
      );
      expect([
        for (final e in en.entries)
          if (old.hasMatch(e.value)) '${e.key}: ${e.value}',
      ], isEmpty);
    });
  });

  // 낱말 철자는 하나 — 화면 이름이 "To-dos" 이니 단추 · 문장 안의 할 일도 to-do(문장 첫 낱말이면 To-do).
  // 하이픈 없는 todo · todos 는 영어 값 어디에도 없다. 키 이름 · 코드 식별자 · 경로(/todo)는 값이 아니라 보지 않는다.
  group('할 일은 to-do 한 철자', () {
    final noHyphen = RegExp(r'\btodos?\b', caseSensitive: false);

    test('영어 값에 하이픈 없는 todo 가 없다', () {
      expect([
        for (final e in en.entries)
          if (noHyphen.hasMatch(e.value)) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 todo · Todos 를 잡고 to-do 는 넘긴다', () {
      expect(noHyphen.hasMatch('Add todo'), isTrue);
      expect(noHyphen.hasMatch('Todos done'), isTrue);
      expect(noHyphen.hasMatch('Add to-do'), isFalse);
      expect(noHyphen.hasMatch('To-dos'), isFalse);
    });

    test('할 일을 tasks 로 부르지 않는다(화면 이름 To-dos)', () {
      // 할 일이 아니라 일반 동사 · 명사로 task 를 쓰는 en 값은 키 단위로 여기 둔다(지금은 없음)
      const notTodo = <String>{};
      final task = RegExp(r'\btasks?\b', caseSensitive: false);
      expect(task.hasMatch("Couldn't load recent tasks"), isTrue);
      expect([
        for (final e in en.entries)
          if (task.hasMatch(e.value) && !notTodo.contains(e.key))
            '${e.key}: ${e.value}',
      ], isEmpty);
    });
  });

  group('영어 화면 글은 문장 꼴(Sentence case)', () {
    test('짧은 이름 글에 낱말마다 대문자가 없다(고유명사 · 약어만)', () {
      expect([
        for (final e in en.entries)
          if (isLabel(e.value.trim()) && titleCaseWords(e.value).isNotEmpty)
            '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 Title Case 를 잡고 고유명사 · 덩어리 첫 낱말은 넘긴다', () {
      expect(titleCaseWords('Budget Settings'), ['Settings']);
      expect(titleCaseWords('Ask Damda Chatbot'), ['Chatbot']);
      expect(titleCaseWords('Ask Damda chatbot'), isEmpty);
      expect(titleCaseWords('Toss Securities'), isEmpty);
      expect(titleCaseWords('KRX index'), isEmpty);
      expect(titleCaseWords('Principal {p} · Interest {i}'), isEmpty);
    });
  });
}
