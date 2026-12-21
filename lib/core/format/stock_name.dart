import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 종목 이름 고르기 — 보유 · 거래 기록 · 관심 종목 · 종목 검색이 모두 이 함수 하나로 이름을 정한다(2026-12-03 사용자 결정).
///
/// 사용자가 붙인 별칭([alias])이 있으면 언제나 그것이 먼저다. 그다음은 앱 언어(설정 · 시스템을 따른 결과 — [localeIsEn])에
/// 따라 순서가 다르다.
/// - 한국어: `alias` → `nameKr` → `nameEn` → `holdingName` → `symbol`
/// - 영어: `alias` → `nameEn` → `nameKr` → `holdingName` → `symbol`
///
/// 빈 글 · 공백만 있는 값은 없는 것으로 보고 다음으로 넘어간다(별칭 해제 `""` 도 그렇다). 아무것도 없으면 빈 글이다.
/// [en] 은 시험이 언어를 정해 넣을 때만 쓴다 — 화면은 비워 둔다.
String pickStockName({
  String? alias,
  String? nameKr,
  String? nameEn,
  String? holdingName,
  String? symbol,
  bool? en,
}) {
  final isEn = en ?? localeIsEn();
  final order = isEn
      ? [alias, nameEn, nameKr, holdingName, symbol]
      : [alias, nameKr, nameEn, holdingName, symbol];
  for (final v in order) {
    final t = v?.trim();
    if (t != null && t.isNotEmpty) return t;
  }
  return '';
}

/// 보조 줄에 둘 종목 코드 — 이름이 코드와 다를 때만 코드, 같거나(이름이 없어 코드로 보일 때) 코드가 없으면 null.
String? stockCodeSub(String name, String? symbol) {
  final s = symbol?.trim();
  if (s == null || s.isEmpty || s == name.trim()) return null;
  return s;
}

/// 보조 줄 글 — 코드가 있으면 앞에 "코드 · " 를 붙인다(관심 종목 줄 "005930 · 코스피" 와 같은 꼴).
String withStockCode(String? code, String rest) =>
    code == null ? rest : (rest.isEmpty ? code : '$code$metaSeparator$rest');
