// 영어 화면 이름과 화면 글 대소문자 — groo-design Writing(#297, 사용자 결정).
// (a) 한 화면은 어디서나 같은 이름 — 전체(More) 화면 · 설정 목록 · 화면 제목 · 금액 가리기 카드 · 들어가는 줄이
//     같은 영어 값을 쓴다. 영어 이름은 동사(Manage …)가 아니라 그 화면이 다루는 것의 명사다.
// (b) 영어 화면 글은 문장 꼴(Sentence case) — 첫 낱말과 고유명사만 대문자, 낱말마다 대문자(Title Case) 금지.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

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
  'Ledger': ['navExpense', 'hideAmountsPageLedger'],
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
  'NYSE American',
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
/// 문장 안 화면 이름은 메뉴에 보이는 그대로(첫 글자 대문자, 사용자 결정 A) — 가는 곳 · 여는 곳 · 설정 경로
/// ("Go to Accounts & cards" · "Couldn't open Stocks" · "in Settings")의 화면 이름은 덩어리로 지운 뒤 검사한다.
final _screenRef = RegExp(
  "\\b(Go to|Open|Couldn't open|in|under)\\s+(?:"
  '${(_screens.keys.toList()..sort((a, b) => b.length - a.length)).map(RegExp.escape).join('|')}'
  ')(?![A-Za-z])',
);

List<String> titleCaseWords(String value) {
  var v = value
      .replaceAll(RegExp(r'\{[^{}]*\}'), 'x')
      .replaceAll(
        RegExp(
          r"'[^']*'|"
          '"[^"]*"',
        ),
        'x',
      )
      .replaceAllMapped(_screenRef, (m) => '${m[1]} x');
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

/// 가운뎃점(·) 목록 — 첫 낱말만 대문자, 가운뎃점 뒤는 소문자("Goals · progress", groo-design Writing · 사용자 결정 B).
/// 가운뎃점 바로 뒤 낱말이 대문자로 시작해도 되는 것: 약어(CSV · KRW · US …, 모두 대문자) · 고유명사(위 _properWords ·
/// _properPhrases 낱말 단위). {자리}는 보지 않는다.
///
/// 메타 줄 — B 는 한 덩어리로 쓴 설명 · 안내 줄에만 적용한다. 다른 자리에서도 따로 쓰이는 이름표 · 값을 가운뎃점으로
/// 이어 붙인 줄은 칸마다 제 표기라(groo-design 스펙 #300 "이어 붙인 메타 줄은 칸마다 제 표기" — 규칙 ① 같은 이름은
/// 어디서나 같은 꼴 · ② 문장 꼴) 가운뎃점 뒤 각 칸의 첫 글자가 대문자다. 그 줄은 아래 키 목록으로 거꾸로 지킨다 —
/// 가운뎃점 뒤 칸이 소문자로 시작하면 실패한다. 주석은 그 칸이 따로 쓰이는 이름표 · 까닭.
/// 대문자 경계 줄(이름표 + 값 칸 — "Split total {sum}" · "Save {pct}%")도 여기 둔다. 반대로 한 덩어리 목록인
/// "Order book · trades" · "Category · trends · compare" 는 B(소문자)다(웹 tests/en-screen-names.test.ts META_LINE_KEYS 와 한 벌).
const _metaLineKeys = <String>{
  'expInterestSplit', // Principal {principal} · Interest {interest} — 이름표 + 값 칸(expInterest "Interest")
  'expRefundDateToday', // {date} · Today — 날짜 칸 + 오늘 칸(dateToday "Today")
  'expSplitItemHelp', // Other items {rest} · Total {total} — 이름표 + 값 칸 둘(expTotal)
  'txfSplitMismatchBody', // New total {total} · Split total {sum} — {diffText} — 이름표 + 값 칸 둘(경계 줄)
  'expSplitReconcileShort', // Split total {sum} · New total {total} — … short. — 위와 같은 두 칸(경계 줄)
  'expSplitReconcileOver', // Split total {sum} · New total {total} — … over. — 위와 같은 두 칸(경계 줄)
  'subBrokerStatusConnectedAt', // Connected · Checked {date} — 상태 칸 + 확인 날짜 칸(웹 subscription:broker.verifiedOn)
  'subYearlyPerMonth', // ≈ {amount}/mo · Save {pct}% — 월 환산 칸 + 절약 칸(경계 줄, 웹 subscription:pricePerMonthNote)
  'constHeroGuardInfo', // Guard {count} · High +3 · Medium +2 · Low +1 — 칸마다 우선순위 이름표(todoPriorityImportant · Medium · Relaxed)
  'tradeHeldSummary', // Holding {qtyUnit} · Avg. {avg} — 보유 수량 칸 + 평단가 칸(종목 코드 칸 뒤에 이어 붙는 보조 줄, 웹 asset:trade.heldSummary)
  'assetHoldingLinkedDetail', // {qty} shares · Current price {price} linked — 수량 칸 + 현재가 칸(ko 짜임 "현재가 … 연동", 판정 2026-12-16, 웹 asset:holdings.linkedSub)
  'assetHoldingLinkedDetailQty', // {qty} · Current price {price} linked — 위와 같은 두 칸(코인)
  'assetHoldingLinkedDetailGold', // {qty} · Current price {price}/g linked — 위와 같은 두 칸(연동 금, 웹 asset:holdings.linkedGoldSub)
  'txfInstallmentValue', // {months} months · About {amount} a month(가운데 U+00A0 · a 와 month 사이 U+00A0) — 개월 칸(expInstallmentMonths) + 한 달 몫 칸(웹 addTx.installmentMonths · installmentHint 를 이어 붙인 줄)
};

/// 메타 줄에서 가운뎃점 뒤 칸이 대문자로 시작하지 않는 낱말 — {자리}로 시작하는 칸은 보지 않는다
List<String> metaLineLower(String value) => [
  for (final m in RegExp(r'·\s*(\S+)').allMatches(value))
    if (!m[1]!.startsWith('{') && !RegExp('^[A-Z]').hasMatch(m[1]!)) m[1]!,
];

List<String> afterDotCaps(String value) {
  var v = value.replaceAll(RegExp(r'\{[^{}]*\}'), 'x');
  for (final p in _properPhrases) {
    v = v.replaceAll(p, 'x');
  }
  final bad = <String>[];
  for (final m in RegExp(r'·\s*(\S+)').allMatches(v)) {
    final w = m[1]!
        .replaceFirst(RegExp('^[^A-Za-z]+'), '')
        .split(RegExp('[-/]'))
        .first;
    if (!RegExp('^[A-Z]').hasMatch(w)) continue;
    final letters = w.replaceAll(RegExp('[^A-Za-z0-9&]'), '');
    if (RegExp(r'^[A-Z0-9&]+s?$').hasMatch(letters)) continue;
    if (_properWords.contains(letters)) continue;
    bad.add(w);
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

    test('가계부 화면 이름은 Ledger — 아래 탭 · 가계부 묶음 머리 · 전체 화면(Expense 는 지출 뜻으로만)', () {
      expect(en['navExpense'], 'Ledger');
      expect(en['hideAmountsPageLedger'], 'Ledger');
      expect(en['importGoExpense'], 'Go to Ledger');
    });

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
      expect(titleCaseWords('Principal {p} · Interest {i}'), isEmpty);
      expect(titleCaseWords('Go to Accounts & cards'), isEmpty);
      expect(titleCaseWords("Couldn't open Stocks"), isEmpty);
      expect(titleCaseWords('Go to Accounts & Cards'), ['Accounts', 'Cards']);
    });
  });

  group('가운뎃점 목록은 첫 낱말만 대문자', () {
    test('영어 값의 가운뎃점 뒤에 대문자로 시작하는 낱말이 없다(약어 · 고유명사만 — 메타 줄 키는 아래에서 따로)', () {
      expect([
        for (final e in en.entries)
          if (!_metaLineKeys.contains(e.key) &&
              afterDotCaps(e.value).isNotEmpty)
            '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('메타 줄은 가운뎃점 뒤 각 칸의 첫 글자가 대문자다(스펙 #300 — 칸마다 제 표기)', () {
      expect([
        for (final k in _metaLineKeys)
          if (metaLineLower(en[k] ?? '').isNotEmpty) '$k: ${en[k]}',
      ], isEmpty);
    });

    test('메타 줄 키는 모두 있는 키이고 가운뎃점이 든 값이다(지운 키가 남지 않는다)', () {
      expect([
        for (final k in _metaLineKeys)
          if (!(en[k] ?? '').contains('·')) k,
      ], isEmpty);
    });

    test('메타 줄 대표 값 — 대문자로 되돌린 그대로', () {
      expect(en['expRefundDateToday'], '{date} · Today');
      expect(
        en['constHeroGuardInfo'],
        'Guard {count} · High +3 · Medium +2 · Low +1',
      );
      expect(en['subYearlyPerMonth'], '≈ {amount}/mo · Save {pct}%');
    });

    test('한 덩어리 목록 줄은 B(소문자) 그대로', () {
      expect(en['stocksOrderbookTrades'], 'Order book · trades');
      expect(en['moreDescStats'], 'Category · trends · compare');
    });

    test('검사기가 가운뎃점 뒤 대문자를 잡고 약어 · 고유명사는 넘긴다', () {
      expect(afterDotCaps('Due · Priority · Tags'), ['Priority', 'Tags']);
      expect(afterDotCaps('{date} · Today'), ['Today']);
      expect(afterDotCaps('Due · priority · tags'), isEmpty);
      expect(afterDotCaps('CSV · Excel · JSON'), isEmpty);
      expect(afterDotCaps('Excel · Google Sheets'), isEmpty);
      expect(afterDotCaps('Stock name or code (KR + US · CN · VN)'), isEmpty);
      expect(afterDotCaps('EasyBudget · Money Manager'), isEmpty);
      expect(metaLineLower('{date} · today'), ['today']);
      expect(metaLineLower('Guard {count} · High +3 · medium +2'), ['medium']);
      expect(metaLineLower('Connected · Checked {date}'), isEmpty);
    });

    test('원화 이름은 South Korean won', () {
      expect(en['appearanceCurrencyKrw'], 'South Korean won');
    });
  });

  _nameRefGroup(en);
  _oneNameGroup(en);
  _abbrevGroup(en);
  _unusedAbbrevGroup(en);
  _qtyUnitAbbrevGroup(en);
  _weekdayInsightGroup(en);
  _categoryDeltaHeadGroup(en);
  _netWorthGroup(en);
  _vsLastMonthGroup(en);
  _tradeHeldSummaryGroup(en);
  _dutchRatioLabelGroup(en);
  _numberUnitGroup(en);
  _periodRateGroup(en);
  _readCountGroup(en);
}

// 화면 · 탭을 이름으로 부르는 자리 — "the {이름} screen" · "the {이름} tab" · "the {이름} page" · 값 전체가 이름표인
// "{이름} tab"(금액 가리기 카드)의 {이름}은 메뉴 · 화면 이름(위 _screens) 또는 실제 탭 이름표(탭 라벨 키 값)와 글자
// 그대로 같다(사용자 결정 A — "the memo screen" 이 아니라 "the Memos screen").
// 이름이 아니라 보통 낱말로 쓴 값은 키 단위로 _notNameRef 에 둔다(지금은 없음).
const _notNameRef = <String>{};

/// 통계 탭 → 그 탭 이름표 키(stats_screen.dart 의 PTab label). 카테고리 탭은 expCategory 를 쓴다.
const _statsTabLabelKeys = {
  'Category': 'expCategory',
  'Trend': 'statsTabTrend',
  'Compare': 'statsTabCompare',
  'Fixed': 'statsTabFixed',
};

const _nameWord = "[A-Za-z][\\w&'-]*";
final _inSentence = RegExp(
  '\\bthe ($_nameWord(?: (?:&|$_nameWord)){0,3}) (?:screen|tab|page)\\b',
);
final _labelForm = RegExp(r'^(.+) tab$');

/// 값 안에서 화면 · 탭 이름으로 부른 자리의 {이름}들
List<String> nameRefs(String value) {
  final label = _labelForm.firstMatch(value);
  if (label != null && !value.toLowerCase().startsWith('the ')) {
    return [label[1]!];
  }
  return [for (final m in _inSentence.allMatches(value)) m[1]!];
}

void _nameRefGroup(Map<String, String> en) {
  // 탭 이름표 키 — 이름에 Tab 이 든 탭 라벨 키(dsTabPosition 은 읽어 주는 글이라 뺀다) + 통계 카테고리 탭
  final tabLabels = {
    for (final e in en.entries)
      if (RegExp('Tab[A-Z]').hasMatch(e.key) && e.key != 'dsTabPosition')
        e.value,
    for (final k in _statsTabLabelKeys.values) en[k]!,
  };
  final known = {..._screens.keys, ...tabLabels};

  group('문장 · 이름표 안 화면 · 탭 이름은 메뉴 · 탭 이름표 그대로', () {
    test('the {이름} screen · {이름} tab 의 {이름}이 메뉴 · 화면 · 탭 이름표에 있다', () {
      expect([
        for (final e in en.entries)
          if (!_notNameRef.contains(e.key))
            for (final n in nameRefs(e.value))
              if (!known.contains(n)) '${e.key}: $n ← ${e.value}',
      ], isEmpty);
    });

    test('금액 가리기 통계 카드는 통계 탭 이름표 + tab', () {
      for (final t in _statsTabLabelKeys.entries) {
        expect(en['hideCardStats${t.key}'], '${en[t.value]} tab');
      }
    });

    test('검사기가 화면 · 탭 이름 자리를 찾는다', () {
      expect(nameRefs('They are used to filter the memo screen.'), ['memo']);
      expect(nameRefs('counts on the to-do screen. If you'), ['to-do']);
      expect(nameRefs('subscribe to Pro and the Stocks tab opens'), ['Stocks']);
      expect(nameRefs('Trends tab'), ['Trends']);
      expect(nameRefs('Fixed vs. variable tab'), ['Fixed vs. variable']);
      expect(
        nameRefs("Couldn't confirm the cancellation. Please refresh the page."),
        isEmpty,
      );
      expect(nameRefs('Next page'), isEmpty);
      expect(
        nameRefs('When on, the screen is hidden from screenshots, screen'),
        isEmpty,
      );
      expect(known.containsAll(['Memos', 'To-dos']), isTrue);
    });
  });
}

/// 통계 탭 이름표 — 한 가지는 웹 · 앱 어디서나 한 이름(groo-design 판정). 웹 탭 이름표가 기준이다.
/// 앱 시험은 웹 값을 읽을 수 없어 웹 탭 이름표를 이 목록에 글자 그대로 둔다. 웹 시험(groo-damda-front
/// tests/en-screen-names.test.ts 의 STATS_TAB_LABELS)도 같은 목록을 두고 웹 이름표를 맞춰 본다 — 양쪽이 같은
/// 목록을 본다. 한쪽을 바꾸면 다른 쪽 목록도 함께 바꾼다.
const _statsTabLabels = ['Category', 'Trends', 'Compare', 'Fixed vs. variable'];

/// 통계 화면 PTab 이 쓰는 이름표 키(stats_screen.dart) — 위 목록과 같은 차례
const _statsTabKeys = [
  'expCategory',
  'statsTabTrend',
  'statsTabCompare',
  'statsTabFixed',
];

/// 금액 가리기에서 화면을 고르는 줄(페이지 칸 · 화면 한 장을 통째로 가리는 카드)은 그 화면 이름표와 같은 글자다
/// ("Asset detail" 이 아니라 화면 제목 그대로 "Asset details"). 금액 가리기 키 → 그 화면 이름표 키.
/// 한 화면의 일부만 가리는 카드(Net worth · Holdings …)와 화면 이름이 하나로 정해지지 않은 줄(거래 상세 — 화면 제목이
/// Income/Expense/Transfer details 로 갈림, 검색 결과 — 화면 Search 의 결과 목록)은 여기 두지 않는다.
const _hideScreenRows = {
  'hideAmountsPageHome': 'navHome',
  'hideAmountsPageAsset': 'navAsset',
  'hideAmountsPageLedger': 'navExpense',
  'hideAmountsPageStats': 'navStats',
  'hideAmountsPageBudget': 'navBudget',
  'hideAmountsPageStocks': 'moreItemStocks',
  'hideAmountsPageDutchpay': 'navDutchPay',
  'hideCardAssetDetail': 'assetDetailTitle',
  'hideCardAssetManage': 'assetManageTitle',
  'hideCardBudgetManage': 'budgetSetup',
  'hideCardStocksDetail': 'stocksDetailTitle',
  'hideCardEtcRecurring': 'navRecurring',
  'hideCardEtcPreset': 'presetManageTitle',
};

void _oneNameGroup(Map<String, String> en) {
  group('한 가지는 웹 · 앱 어디서나 한 이름', () {
    test('앱 통계 탭 이름표가 웹 통계 탭 이름표(공유 목록)와 같다', () {
      expect([for (final k in _statsTabKeys) en[k]], _statsTabLabels);
    });

    // 하나를 고르는 칸이라 or 로 잇는다. 웹 expense.accountCard · addTx.account 와 같다
    test('계좌나 카드를 고르는 칸은 거래 · 프리셋 · 반복 모두 "Account or card"', () {
      for (final k in [
        'expAccountCard',
        'presetAssetCard',
        'recurringAssetCard',
      ]) {
        expect(en[k], 'Account or card', reason: k);
      }
      for (final k in ['txfNoAccountOption', 'presetNoAccount']) {
        expect(en[k], 'No account or card', reason: k);
      }
    });

    for (final r in _hideScreenRows.entries) {
      test('금액 가리기 화면 줄 ${r.key} = ${r.value}', () {
        expect(en[r.value], isNotNull);
        expect(en[r.key], en[r.value]);
      });
    }

    // 웹 expense.paymentMethodLabel · memo 와 같다. 할 일의 메모(todoContentLabel · todoMemoTag)는 웹도 "Note" 라 여기 없다
    test('결제 수단 · 메모 칸은 거래 · 이체 · 반복 · 프리셋 · 더치페이 모두 웹과 같은 이름', () {
      expect(en['expPaymentMethod'], 'Payment method');
      expect(en['expDescription'], 'Memo');
      expect(en['dutchNoteTitle'], 'Memo');
      expect(en['presetMemoNone'], 'No memo');
    });

    // 금액 가리기 카드 줄 중 "…detail(s)" 로 끝나는 줄은 다른 상세 화면 줄(Asset details · Stock details)과
    // 같은 꼴 "details" — 한 낱말은 한 꼴(groo-design 판정). 단수 "detail" 0.
    final detailRows = {
      for (final e in en.entries)
        if (e.key.startsWith('hideCard') &&
            RegExp(r'\bdetails?$', caseSensitive: false).hasMatch(e.value))
          e.key: e.value,
    };
    test('금액 가리기 상세 줄이 있다', () {
      expect(detailRows, isNotEmpty);
    });
    for (final r in detailRows.entries) {
      test('금액 가리기 상세 줄 ${r.key} 는 details 꼴', () {
        expect(r.value, matches(RegExp(r'\bdetails$', caseSensitive: false)));
      });
    }
  });
}

/// 줄임말 마침표 — groo-design Writing(사용자 결정 "찍음"). 낱말을 줄인 줄임말은 마침표를 찍는다
/// (Avg. · vs. · approx. · est. · Min. · Max. · etc. · e.g. · i.e.). 숫자 뒤 단위 기호는 마침표 없이 그대로 —
/// "3 min ago" · "5 hr ago" · "≈ {amount}/mo" · "1.2K" · "3M". min 은 숫자 · {자리} 바로 뒤면 시간 단위(분)라 넘기고,
/// 그 밖의 min 은 최소(minimum) 줄임말이라 잡는다. 고유명사 · 약어(CSV · KRW · PIN …)는 목록에 없어 보지 않는다.
/// 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 ABBREVIATIONS)도 이 목록을 글자 그대로 둔다 —
/// 웹 · 앱 같은 목록. 한쪽을 바꾸면 다른 쪽 목록도 함께 바꾼다.
const _abbreviations = [
  'avg',
  'vs',
  'approx',
  'est',
  'min',
  'max',
  'etc',
  'e.g',
  'i.e',
];

/// 숫자 바로 뒤에 오면 단위 기호로 읽는 줄임말(3 min = 3분)
const _unitAfterNumber = {'min'};

/// 화면 글이 아니라 검색에 쓰는 낱말 묶음(아이콘 찾기 별칭 — 사용자가 치는 그대로 "etc" 로 맞춘다)
const _notDisplayText = {'dsCategoryIconAliases'};

final _abbrevRe = RegExp(
  '\\b(${_abbreviations.map((a) => a.replaceAll('.', r'\.')).join('|')})\\b(?!\\.)',
  caseSensitive: false,
);

/// 값 안에서 마침표 없이 쓴 줄임말 — {자리}는 숫자(0)로 본다
List<String> missingAbbrevPeriods(String value) {
  final v = value.replaceAll(RegExp(r'\{\w+\}'), '0');
  return [
    for (final m in _abbrevRe.allMatches(v))
      if (!(_unitAfterNumber.contains(m[1]!.toLowerCase()) &&
          RegExp(r'\d\s*$').hasMatch(v.substring(0, m.start))))
        m[1]!,
  ];
}

void _abbrevGroup(Map<String, String> en) {
  group('줄임말은 마침표(단위 기호는 그대로)', () {
    test('영어 값에 마침표 없는 줄임말이 없다', () {
      expect([
        for (final e in en.entries)
          if (!_notDisplayText.contains(e.key) &&
              missingAbbrevPeriods(e.value).isNotEmpty)
            '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 마침표 없는 줄임말을 잡고 단위 기호 · 마침표 찍은 줄임말은 넘긴다', () {
      expect(missingAbbrevPeriods('Avg income'), ['Avg']);
      expect(missingAbbrevPeriods('vs limit'), ['vs']);
      expect(missingAbbrevPeriods('Spending vs limit %'), ['vs']);
      expect(missingAbbrevPeriods('Holding {qty} · avg {avg}'), ['avg']);
      expect(missingAbbrevPeriods('Min amount'), ['Min']);
      expect(missingAbbrevPeriods('Max'), ['Max']);
      expect(missingAbbrevPeriods('approx 3 days, est cost'), [
        'approx',
        'est',
      ]);
      expect(missingAbbrevPeriods('e.g Lunch'), ['e.g']);
      expect(missingAbbrevPeriods('Avg. income'), isEmpty);
      expect(missingAbbrevPeriods('vs. {prev}'), isEmpty);
      expect(missingAbbrevPeriods('Min. amount'), isEmpty);
      expect(missingAbbrevPeriods('e.g. Lunch'), isEmpty);
      // 단위 기호 — 숫자 · {자리} 뒤 min · hr · /mo · K · M 은 그대로
      expect(missingAbbrevPeriods('3 min ago'), isEmpty);
      expect(missingAbbrevPeriods('{n} min ago'), isEmpty);
      expect(missingAbbrevPeriods('5 hr ago'), isEmpty);
      expect(missingAbbrevPeriods('≈ ₩2,500/mo'), isEmpty);
      expect(missingAbbrevPeriods('≈ {amount}/mo · Save {pct}%'), isEmpty);
      expect(missingAbbrevPeriods('₩1.2K · ₩3M'), isEmpty);
      // {min} · {max} 자리는 줄임말이 아니다
      expect(missingAbbrevPeriods('Set it between {min} and {max}'), isEmpty);
    });

    test('줄임말 대표 값 — 마침표 찍은 그대로', () {
      expect(en['statsAvgIncome'], 'Avg. income');
      expect(en['budgetVsLimit'], 'vs. limit');
      expect(en['budgetComplianceSubtitle'], 'Spending vs. limit %');
      expect(en['assetVsLastMonth'], 'vs. last month');
      expect(en['holdingAvgPriceInline'], 'Avg. {avg}');
      expect(en['tradeHeldSummary'], 'Holding {qtyUnit} · Avg. {avg}');
      expect(en['dateMinutesAgo'], '{n}\u00A0min ago');
    });
  });
}

/// 쓰지 않는 줄임말 — groo-design Writing(스펙: 줄임말을 쓰지 않음). 마침표를 찍어도 안 되고 낱말을 다 쓴다
/// (qty → quantity). 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 UNUSED_ABBREVIATIONS)도 이 목록을
/// 글자 그대로 둔다 — 한쪽을 바꾸면 다른 쪽도 함께 바꾼다. 날짜 꼴(요일 Mon · Mo, 달 Jun 2026 · Sep 30)과
/// 단위(/ mo · / yr · {months}-mo)는 줄임말 검사 대상이 아니다 — 두 검사기 모두 넘긴다.
const _unusedAbbreviations = ['qty'];

final _unusedAbbrevRe = RegExp(
  '\\b(${_unusedAbbreviations.join('|')})\\b',
  caseSensitive: false,
);

/// 값 안에서 쓴, 쓰지 않는 줄임말 — {자리} 이름({qty})은 화면 글이 아니라 보지 않는다
List<String> unusedAbbrevs(String value) {
  final v = value.replaceAll(RegExp(r'\{\w+\}'), '0');
  return [for (final m in _unusedAbbrevRe.allMatches(v)) m[1]!];
}

void _unusedAbbrevGroup(Map<String, String> en) {
  group('쓰지 않는 줄임말은 낱말을 다 쓴다', () {
    test('영어 값에 qty 가 없다', () {
      expect([
        for (final e in en.entries)
          if (unusedAbbrevs(e.value).isNotEmpty) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 qty 를 잡고 자리 이름 · quantity 는 넘긴다', () {
      expect(unusedAbbrevs('Price {price} × qty'), ['qty']);
      expect(unusedAbbrevs('Price {price} × qty.'), ['qty']);
      expect(unusedAbbrevs('Qty'), ['Qty']);
      expect(unusedAbbrevs('Price {price} × quantity'), isEmpty);
      expect(unusedAbbrevs('Holding {qty} · Avg. {avg}'), isEmpty);
      expect(
        unusedAbbrevs('{count, plural, =1{{qty} share} other{{qty} shares}}'),
        isEmpty,
      );
    });

    test('날짜 꼴 · 단위는 두 검사기 모두 넘긴다', () {
      for (final v in [
        'Mon',
        'Mo',
        'Mon · Tue · Sun',
        'Jun 2026',
        'Sep 30',
        '₩9,900 / mo',
        '₩99,000 / yr',
        '{months}-mo',
      ]) {
        expect(missingAbbrevPeriods(v), isEmpty, reason: v);
        expect(unusedAbbrevs(v), isEmpty, reason: v);
      }
    });

    test('연동 종목 보조 줄 — quantity 를 다 쓴 그대로 · 현재가는 Current price', () {
      expect(en['assetHoldingLinkedSub'], 'Current price {price} × quantity');
    });
  });
}

/// 통계 비교의 요일 문장 — 웹 · 앱 같은 꼴(groo-design 규칙 ①). 웹 시험(groo-damda-front
/// tests/en-screen-names.test.ts 의 WEEKDAY_INSIGHT)이 이 값을 자리 이름만 웹 관례({{dow}} · {{amt}} · {{prev}})로 바꿔
/// 고정 목록으로 둔다 — 한쪽을 바꾸면 다른 쪽도 함께 바꾼다.
const _weekdayInsight = {
  'statsWeekdayInsightDown': '{day} spending dropped by {amount} vs. {prev}.',
  'statsWeekdayInsightUp': '{day} spending rose by {amount} vs. {prev}.',
  'statsWeekdayInsightSame': 'Similar to {prev}.',
};

void _weekdayInsightGroup(Map<String, String> en) {
  group('통계 비교 요일 문장은 웹 · 앱 같은 꼴', () {
    for (final e in _weekdayInsight.entries) {
      test('${e.key} = ${e.value}', () {
        expect(en[e.key], e.value);
      });
    }
  });
}

/// 통계 비교 카테고리 증감 머리 — 제목 · 정렬 칩 이름(groo-design 규칙 ① 같은 것은 웹 · 앱 · 자리마다 같은 이름).
/// 제목은 같은 묶음 제목 꼴 "~ by category", 정렬 칩은 다른 정렬 칩처럼 짧은 단수 꼴.
/// 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 CATEGORY_DELTA_HEAD)도 이 목록을 글자 그대로 둔다 —
/// 웹 · 앱 같은 목록. 한쪽을 바꾸면 다른 쪽 목록도 함께 바꾼다.
const _categoryDeltaHead = ['Change by category', 'Largest change'];

void _categoryDeltaHeadGroup(Map<String, String> en) {
  group('통계 비교 카테고리 증감 머리는 웹 · 앱 한 목록', () {
    test('제목 · 정렬 칩이 공유 목록과 같다', () {
      expect([
        en['statsCategoryDelta'],
        en['statsSortByChange'],
      ], _categoryDeltaHead);
    });
  });
}

/// 순자산의 영어 이름은 net worth 하나 — 이름표 · 줄 첫머리는 "Net worth", 문장 가운데는 "net worth".
/// 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 순자산 검사)도 같은 검사를 한다.
List<String> _netAssetsKeys(Map<String, String> en) => [
  for (final e in en.entries)
    if (RegExp(r'net\s+assets?\b', caseSensitive: false).hasMatch(e.value))
      e.key,
];

void _netWorthGroup(Map<String, String> en) {
  group('순자산은 net worth 한 이름', () {
    test('영어 값에 net assets 가 없다', () {
      expect(_netAssetsKeys(en), isEmpty);
    });

    test('검사기가 net assets 를 잡고 net worth · total assets 는 넘긴다', () {
      expect(
        _netAssetsKeys({
          'a': 'Net assets',
          'b': "Couldn't load net assets",
          'c': 'Net worth',
          'd': 'Counts toward net worth and total assets.',
        }),
        ['a', 'b'],
      );
    });
  });
}

/// 지난달 대비 — 홈 순자산 카드 · 자산 화면 · 웹 같은 자리(groo-design 규칙 ① 같은 것은 웹 · 앱 · 자리마다 같은 글,
/// 줄임말 마침표). more/less 없는 "than last month" 는 영어 문장이 되지 않는다.
/// 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 VS_LAST_MONTH)도 이 값을 글자 그대로 둔다 —
/// 웹 · 앱 같은 값. 한쪽을 바꾸면 다른 쪽도 함께 바꾼다.
const _vsLastMonth = 'vs. last month';

void _vsLastMonthGroup(Map<String, String> en) {
  group('지난달 대비는 웹 · 앱 같은 글', () {
    for (final k in ['dashVsLastMonth', 'assetVsLastMonth']) {
      test('$k = vs. last month', () {
        expect(en[k], _vsLastMonth);
      });
    }
  });
}

/// 매매 시트 종목 줄 — en 수량은 단위까지(holdingQtyWithUnit — "1 share" · "0.5 units" · 금 g). 웹 시험 TRADE_HELD_SUMMARY 와
/// 같은 꼴을 자리 이름만 앱 관례로 둔다. ko 는 수만("보유 {qty} · 평단가 {avg}").
const _tradeHeldSummary = 'Holding {qtyUnit} · Avg. {avg}';

void _tradeHeldSummaryGroup(Map<String, String> en) {
  group('매매 시트 보유 수량은 웹 · 앱 같은 꼴', () {
    final l = lookupAppLocalizations(const Locale('en'));
    final ko = lookupAppLocalizations(const Locale('ko'));

    test('매매 시트 보유 수량은 단위까지 — Holding 1 share', () {
      expect(en['tradeHeldSummary'], _tradeHeldSummary);
      expect(
        l.tradeHeldSummary('1', '1\u00A0share', '₩1,000'),
        'Holding 1\u00A0share · Avg. ₩1,000',
      );
      expect(ko.tradeHeldSummary('1', '1주', '1,000원'), '보유 1 · 평단가 1,000원');
    });
  });
}

/// 수량 단위 줄임말 — 주식 수량 "20sh" · "5sh" 는 줄임말이다(스펙은 줄임말을 쓰지 않고, sh 는 단위 기호 min · hr · K 에도 들지 않는다).
/// "20 shares" · "1 share" 로 다 쓴다. 단위 값은 숫자 뒤에 붙는 글이라 값 "sh" 하나만 있어도 잡는다 — 숫자 · 띄어쓰기 · 자리({n}) 뒤나
/// 값 맨 앞의 "sh" 낱말만 보고, 낱말 속 "sh"(Cash · Refresh · Fish)는 넘긴다. 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의
/// QTY_UNIT_ABBREVIATIONS)도 같은 목록 · 같은 꼴이다.
const _qtyUnitAbbreviations = ['sh'];

final _qtyUnitAbbrevRe = RegExp(
  '(?<![A-Za-z])(${_qtyUnitAbbreviations.join('|')})\\b',
  caseSensitive: false,
);

/// 값 안에서 쓴 수량 단위 줄임말 — {자리} 는 숫자 0 으로 보고 잰다("{n}sh" → "0sh")
List<String> qtyUnitAbbrevs(String value) {
  final v = value.replaceAll(RegExp(r'\{\w+\}'), '0');
  return [for (final m in _qtyUnitAbbrevRe.allMatches(v)) m[1]!];
}

void _qtyUnitAbbrevGroup(Map<String, String> en) {
  group('수량 단위는 줄이지 않는다 — 20 shares', () {
    test('영어 값에 수량 줄임말 sh 가 없다', () {
      expect([
        for (final e in en.entries)
          if (qtyUnitAbbrevs(e.value).isNotEmpty) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 숫자 뒤 · 홀로 선 sh 를 잡고 낱말 속 sh 는 넘긴다', () {
      expect(qtyUnitAbbrevs('sh'), ['sh']);
      expect(qtyUnitAbbrevs('20sh'), ['sh']);
      expect(qtyUnitAbbrevs('{n}sh'), ['sh']);
      expect(qtyUnitAbbrevs('{qty} sh · live at {price}'), ['sh']);
      for (final v in [
        'Cash',
        'Brokerage cash',
        'Refresh',
        'Fish',
        'Push notifications',
        '{count, plural, =1{{n} share} other{{n} shares}}',
        '1 share',
        'Shares',
      ]) {
        expect(qtyUnitAbbrevs(v), isEmpty, reason: v);
      }
    });

    test('주식 수량 · 단위는 낱말을 다 쓴다', () {
      expect(
        en['assetSharesCount'],
        '{count, plural, =1{{n}\u00A0share} other{{n}\u00A0shares}}',
      );
      expect(en['assetSharesUnit'], 'shares');
    });
  });
}

/// 더치페이 비율 칸 이름 — 칸에는 숫자만 두고 단위를 붙이지 않는다(사용자 결정 2026-12-16 — en "shares" 가 칸 폭 96 을 넘어 수가
/// 잘렸다). 칸이 무엇인지는 칸 이름이 알린다. 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 DUTCH_RATIO_LABEL)도
/// 이 값을 자리 이름만 웹 관례({{name}})로 바꿔 글자 그대로 둔다 — 앱 `dutchRatioLabel`, 웹 `fromTx.ratioLabel`. 한쪽을 바꾸면
/// 다른 쪽도 함께 바꾼다.
const _dutchRatioLabel = {'ko': '{name} 몫', 'en': "{name}'s share"};

void _dutchRatioLabelGroup(Map<String, String> en) {
  group('더치페이 비율 칸 이름은 웹 · 앱 같은 꼴', () {
    test("칸 이름은 하나 — {이름} 몫 · {name}'s share", () {
      expect(en['dutchRatioLabel'], _dutchRatioLabel['en']);
      expect(
        lookupAppLocalizations(const Locale('en')).dutchRatioLabel('Jiho'),
        "Jiho's share",
      );
      expect(
        lookupAppLocalizations(const Locale('ko')).dutchRatioLabel('지호'),
        '지호 몫',
      );
    });

    test('칸 뒤 단위 글(값이 소문자 share · shares 하나뿐인 dutch 키)이 없다 — 칸에는 숫자만', () {
      final unitKeys = [
        for (final e in en.entries)
          if (e.key.startsWith('dutch') &&
              RegExp(r'^shares?$').hasMatch(e.value))
            e.key,
      ];
      expect(unitKeys, isEmpty);
    });
  });
}

/// 숫자와 낱말 단위는 한 덩어리 — 영어 "20 shares" · "3 months" · "5 people" 의 띄어쓰기는 U+00A0(끊기지 않는 띄어쓰기)다
/// (디자인시스템 판정 2026-12-15). 값 하나(수 + 단위)가 "20" / "shares" 로 두 줄에 갈리지 않는다. 문장 속("deleted 90 days
/// after …")도 숫자와 단위 사이만 묶는다. 기호 단위(₩ · $ · %)는 원래 붙여 쓴다. ARB 에서 U+00A0 은 눈에 안 보이므로 이 검사가
/// 지킨다. ICU 고르기의 경우 이름(`stars{…}`)은 뒤에 `{` 가 와서 보지 않는다.
///
/// 낱말 단위 목록 · 숫자 아닌 자리 목록은 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 NUMBER_UNITS ·
/// NON_NUMERIC_SLOTS)과 글자 그대로 같은 목록이다 — 한쪽을 바꾸면 다른 쪽도 함께 바꾼다.
const _numberUnits = [
  'AM',
  'GB',
  'KB',
  'MB',
  'PM',
  'accounts?',
  'benefits?',
  'budgets?',
  'calendars?',
  'cards?',
  'category',
  'categories',
  'characters?',
  'days?',
  'digits?',
  'events?',
  'failures?',
  'files?',
  'g',
  'holdings?',
  'hours?',
  'hr',
  'items?',
  'members?',
  'memos?',
  'merchants?',
  'messages?',
  'min',
  'minutes?',
  'months?',
  'participants?',
  'people',
  'periods?',
  'person',
  'photos?',
  'presets?',
  'questions?',
  'results?',
  'rows?',
  'sec',
  'settlements?',
  'shares?',
  'stars?',
  'stocks?',
  'times?',
  'tokens?',
  'transactions?',
  'units?',
  'uses?',
  'weeks?',
  'years?',
  // 하이픈 낱말("to-do" · "to-dos")도 낱말 단위로 잡는다 — 목록에 낱말마다 적지 않아도 숫자 뒤 하이픈 낱말을 모두 본다
  '[a-z]+(?:-[a-z]+)+',
];

/// 숫자가 아닌 자리 — "{name} budget" · "{monthName} charges" 는 수와 단위가 아니다
const _nonNumericSlots = ['name', 'monthName'];

final _unitAlt = _numberUnits.join('|');

/// 값 안에서 "숫자(또는 숫자 자리) + 띄어쓰기 + 낱말 단위" 가 U+0020 으로 띄어진 자리
List<String> spacedNumberUnits(String value) => [
  for (final m in RegExp(
    '(\\{(\\w+)\\}|\\d) ($_unitAlt)(?![\\w{])',
  ).allMatches(value))
    if (!_nonNumericSlots.contains(m[2])) m[0]!,
];

/// 값 안에서 숫자(또는 숫자 자리) 바로 뒤에 띄어쓰기 없이 붙은 낱말 단위("0.5units")
List<String> gluedNumberUnits(String value) => [
  for (final m in RegExp(
    '(\\{(\\w+)\\}|\\d)($_unitAlt)(?![\\w{])',
  ).allMatches(value))
    if (!_nonNumericSlots.contains(m[2])) m[0]!,
];

void _numberUnitGroup(Map<String, String> en) {
  group('숫자와 낱말 단위는 끊기지 않는 띄어쓰기(U+00A0)로 묶는다', () {
    test('영어 값에 숫자 + U+0020 + 낱말 단위가 없다', () {
      expect([
        for (final e in en.entries)
          if (spacedNumberUnits(e.value).isNotEmpty)
            '${e.key}: ${spacedNumberUnits(e.value).join(' | ')} ← ${e.value}',
      ], isEmpty);
    });

    test('영어 값에 숫자 바로 뒤에 붙은 낱말 단위가 없다(0.5units 금지)', () {
      expect([
        for (final e in en.entries)
          if (gluedNumberUnits(e.value).isNotEmpty) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('검사기가 U+0020 · 붙은 꼴을 잡고 U+00A0 · 숫자 아닌 자리 · 낱말 속 · ICU 고르기 이름은 넘긴다', () {
      expect(spacedNumberUnits('{n} shares'), ['{n} shares']);
      expect(spacedNumberUnits('Last 3 months'), ['3 months']);
      expect(spacedNumberUnits('Every Monday at 9 AM'), ['9 AM']);
      expect(
        spacedNumberUnits('{count, plural, =1{1 time} other{{count} times}}'),
        ['1 time', '{count} times'],
      );
      for (final v in [
        '{n}\u00A0shares',
        'Last 3\u00A0months',
        '{name} budget',
        '{monthName} charges',
        '{count} more',
        'On the 1st of each month',
        '5 wrong tries',
        '{id, select, gem{Gem} stars{Stars} other{Other}}',
      ]) {
        expect(spacedNumberUnits(v), isEmpty, reason: v);
      }
      // 하이픈 낱말도 단위 — "{count} to-dos" · "1 to-do" 는 잡고 "{n}\u00A0to-dos" 는 넘긴다
      expect(spacedNumberUnits('{count} to-dos'), ['{count} to-dos']);
      expect(spacedNumberUnits('1 to-do'), ['1 to-do']);
      expect(spacedNumberUnits('{n}\u00A0to-dos'), isEmpty);
      expect(gluedNumberUnits('0.5units'), ['5units']);
      expect(gluedNumberUnits('{n}units'), ['{n}units']);
      expect(gluedNumberUnits('{n}\u00A0units'), isEmpty);
      expect(gluedNumberUnits('1st'), isEmpty);
      // g 는 한 글자라 숫자(자리) 바로 뒤 · 낱말 끝일 때만 잡는다 — "3.75g" 는 잡고 "2 gifts" · "4G" · "5 GB" · "{n}\u00A0g" 는 넘긴다
      expect(gluedNumberUnits('3.75g'), ['5g']);
      // 파일 크기 기호 KB · MB · GB 도 숫자와 띄운다 — "10MB" · "10 MB"(U+0020) 는 잡고 "10\u00A0MB" 는 넘긴다
      expect(gluedNumberUnits('Up to 10MB.'), ['0MB']);
      expect(spacedNumberUnits('5 GB'), ['5 GB']);
      expect(spacedNumberUnits('Up to 10\u00A0MB.'), isEmpty);
      expect(gluedNumberUnits('84\u00A0KB'), isEmpty);
      expect(gluedNumberUnits('{n}g · live'), ['{n}g']);
      expect(spacedNumberUnits('{n} g · live'), ['{n} g']);
      for (final v in ['{n}\u00A0g', 'Get 2 gifts', '4G', '3 groups', '1go']) {
        expect(gluedNumberUnits(v), isEmpty, reason: v);
        expect(spacedNumberUnits(v), isEmpty, reason: v);
      }
    });

    test('코인 수량은 수에 맞춰 낱말을 다 쓰고 띄운다 — 1 unit · 0.5 units', () {
      expect(
        en['assetUnitsCount'],
        '{count, plural, =1{{n}\u00A0unit} other{{n}\u00A0units}}',
      );
      expect(en['assetHoldingUnitCount'], 'units');
      // 금 · 코인 보유 줄의 수량 + 단위 칸 — "3.75 g"(가운데 U+00A0)
      expect(en['assetHoldingQtyUnit'], '{qty}\u00A0{unit}');
    });

    test('불러오기 파일 크기 한도는 10 MB — ko 는 10MB 그대로', () {
      final ko = lookupAppLocalizations(const Locale('ko'));
      expect(
        en['importUploadDesc'],
        'Upload a CSV or Excel (.xlsx, .xls) file. Up to 10\u00A0MB.',
      );
      expect(
        en['importFileTooLarge'],
        'Files up to 10\u00A0MB can be uploaded.',
      );
      expect(ko.importUploadDesc, endsWith('최대 10MB.'));
      expect(ko.importFileTooLarge, '파일은 10MB까지 올릴 수 있어요.');
    });
  });
}

/// 기간 단위 구 — "About ₩1,666 a month" · "₩3,000 a day" 의 "a month" · "a day" 는 "/mo" 와 같은 기간 단위다(디자인시스템 판정
/// 2026-12-15). 숫자 · 단위 묶기와 같은 갈래라 "a" 와 기간 낱말 사이를 U+00A0 으로 묶는다 — 꺾이면 "About ₩1,666" / "a month"
/// 처럼 금액 뒤에서 넘어가고 "About ₩1,666 a" / "month" 가 되지 않는다. 금액과 "a" 사이(U+0020)는 그대로 끊을 자리다.
/// 수(숫자 · 숫자 자리 · 그 자리를 감싼 태그 끝 `</b>`) 바로 뒤에 오는 "a · an · per + 기간 낱말" 만 본다 — "tap a day"(날 하나를
/// 누르기) · "Day 5 each month"(날짜)는 기간 단위가 아니다.
///
/// 관사 목록 · 기간 낱말 목록은 웹 시험(groo-damda-front tests/en-screen-names.test.ts 의 PERIOD_RATE_ARTICLES ·
/// PERIOD_RATE_WORDS)과 글자 그대로 같은 목록이다 — 한쪽을 바꾸면 다른 쪽도 함께 바꾼다.
const _periodRateArticles = ['a', 'an', 'per'];
const _periodRateWords = [
  'second',
  'minute',
  'hour',
  'day',
  'week',
  'month',
  'quarter',
  'year',
];

/// 값 안에서 "수 + 띄어쓰기 + a/an/per + U+0020 + 기간 낱말" — 관사와 기간 낱말 사이가 끊을 자리로 남은 곳
List<String> spacedPeriodRates(String value) => [
  for (final m in RegExp(
    '(?:\\{\\w+\\}|\\d)(?:</\\w+>)?[ \\u00A0]'
    '(?:${_periodRateArticles.join('|')}) '
    '(?:${_periodRateWords.join('|')})(?![\\w{])',
  ).allMatches(value))
    m[0]!,
];

void _periodRateGroup(Map<String, String> en) {
  group('기간 단위 구(a month · a day · per year)는 U+00A0 으로 묶는다', () {
    test('영어 값에 수 + a/an/per + U+0020 + 기간 낱말이 없다', () {
      expect([
        for (final e in en.entries)
          if (spacedPeriodRates(e.value).isNotEmpty)
            '${e.key}: ${spacedPeriodRates(e.value).join(' | ')} ← ${e.value}',
      ], isEmpty);
    });

    test('할부 값 · 하루 평균은 묶은 꼴이다', () {
      expect(
        en['txfInstallmentValue'],
        '{months}\u00A0months · About {amount} a\u00A0month',
      );
      expect(en['dashDailyAvg'], 'You spent {amount} a\u00A0day on average.');
    });

    test('검사기가 수 뒤 기간 단위 구만 잡고 묶은 꼴 · 수 아닌 자리는 넘긴다', () {
      expect(spacedPeriodRates('About {amount} a month'), ['{amount} a month']);
      expect(spacedPeriodRates('<b>{amount}</b> a day'), [
        '{amount}</b> a day',
      ]);
      expect(spacedPeriodRates('₩1,000 per year'), ['0 per year']);
      expect(spacedPeriodRates('2 an hour'), ['2 an hour']);
      for (final v in [
        'About {amount} a\u00A0month',
        'You can pick a day from the transaction day',
        'tap a day to jump to it',
        'Day {day} each month',
        '{n} a monthly',
        '3 a weekend',
      ]) {
        expect(spacedPeriodRates(v), isEmpty, reason: v);
      }
    });
  });
}

/// 낭독 전용 개수 — 화면에 숫자만 보이는 자리(달력 날짜 칸)는 읽는 이름에 낱말이 붙어야 한다. 영어 값이 자리 하나("{count}")뿐이면
/// "Tue, Dec 15, 0" 처럼 숫자만 읽힌다(QA 앱 238). 0 은 "No events" 로 읽는다 — ko 도 0 을 "일정 없음" 으로 읽고, 웹도
/// 빈 칸을 "No events" · "일정 없음" 으로 읽는다.
void _readCountGroup(Map<String, String> en) {
  group('낭독 전용 개수는 낱말이 붙는다', () {
    test('달력 날짜 칸 일정 수 — 0 · 1 · 그 밖을 고르고 숫자와 낱말은 U+00A0', () {
      expect(
        en['calEventTotalCount'],
        '{count, plural, =0{No events} =1{1\u00A0event} other{{count}\u00A0events}}',
      );
    });
  });
}
