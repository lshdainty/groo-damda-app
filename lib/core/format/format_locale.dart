import 'package:flutter/widgets.dart' show BuildContext, Locale, Localizations;
import 'package:intl/intl.dart';

import 'package:groo_damda_app/core/settings/user_locale.dart';

/// 숫자·통화·날짜 포맷터가 참조하는 "현재 유효 로케일이 영어인지" 판정.
///
/// 앱이 설정 로케일을 [Intl.defaultLocale] 에 배선(`SettingsNotifier`)하므로 그걸
/// 1순위로 읽고, 아직 배선 전이면 [UserLocale.current](사용자 명시 선택)로 폴백한다.
/// 시스템 로케일을 따를 때도 화면이 실제로 고른 로케일을 [syncIntlLocale] 이 배선한다 — 시스템이 영어인데 글만 영어이고
/// 돈 · 날짜는 한국어("Annual fee 1,234,567원")로 나오던 것을 막는다(DESIGN.md 숫자 · 돈: 영어 = ₩1,234,567).
bool localeIsEn() =>
    (Intl.defaultLocale ?? UserLocale.current?.languageCode) == 'en';

/// 영어 12시간 시각의 시각과 AM/PM 사이 — U+00A0(끊기지 않는 띄어쓰기). "10:07" / "PM" 으로 두 줄에 갈리지 않게 한 덩어리로
/// 묶는다(디자인시스템 판정 2026-12-16 — 숫자와 낱말 단위 "20 shares" 를 묶는 것과 같은 갈래). 한국어 "오후 10:07" 은 낱말이 수
/// 앞에 와 이 규칙 밖이다(그대로 U+0020). 웹 `shared/ds/i18n.ts` 의 `joinDayPeriod` 와 같은 글자다.
/// (포매터가 \u 이스케이프를 보이지 않는 글자 그대로 풀어 버려 코드 값으로 만든다 — krw.dart [kSignJoiner] 와 같은 까닭)
final String kDayPeriodSpace = String.fromCharCode(0x00A0);

/// 이 위젯이 빌드되는 로케일이 영어인가 — 위젯 트리의 [Localizations] 를 읽는다. 전역 [Intl.defaultLocale] 은
/// 앱 위쪽 builder 가 맞춰 줄 때만 맞는 값이라, 화면 로케일과 어긋나면(로케일만 바꾼 위젯 트리 · 전역을 아직
/// 맞추기 전) 영어 화면에 "2026년 12월" 이 나왔다. 여기서 읽으면 로케일 의존이 걸려 언어를 바꾸는 즉시 다시 그린다.
/// 기간 · 달 이름표(통계 기간 버튼 · 가계부 · 할 일 · 예산 달 버튼 등)는 이것을 날짜 함수의 `en:` 에 넘긴다.
/// [Localizations] 가 없는 트리(카탈로그 조각 등)에서는 전역 로케일로 폴백한다.
bool localeIsEnOf(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  return locale == null ? localeIsEn() : locale.languageCode == 'en';
}

/// 화면이 쓰는 로케일(`Localizations.localeOf`)을 숫자·날짜 포맷터의 전역 로케일에 맞춘다. 앱 위쪽(`MaterialApp.builder`)에서
/// 부른다. 사용자가 고른 로케일이든 시스템을 따르든, 글이 영어면 돈 · 날짜도 영어다. 지원하지 않는 언어는 ko.
void syncIntlLocale(Locale effective) {
  Intl.defaultLocale = effective.languageCode == 'en' ? 'en' : 'ko';
}

/// 영어 문장 안에 끼워 넣는 닫힌 이름(자산 유형 · 하위 종류 · 거래 유형 · 결제수단 · 입력 칸 이름 …)의 첫 글자만 내린다 —
/// "Add checking" · "Edit installment savings"(groo-design Writing #299 규칙 A). 문장 첫머리 자리 · 화면 이름 · 사용자가 적은 이름에는
/// 쓰지 않는다. 약어 · 고유명사는 그대로 — 첫 두 글자가 대문자면("CMA" · "USD cash" · "ISA") 내리지 않는다(영어 일반명사의 문장 꼴은
/// 첫 글자 하나만 대문자라 두 글자째가 대문자면 약어다). ko 는 대소문자가 없어 그대로. 웹 `src/shared/ds/i18n.ts` 의 `lowerFirst` 와
/// 같다.
String lowerFirst(String s) =>
    RegExp(r'^\p{Lu}\p{Lu}', unicode: true).hasMatch(s) || s.isEmpty
    ? s
    : s[0].toLowerCase() + s.substring(1);
