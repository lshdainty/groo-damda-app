/// 메타 줄 구분 — 앞 낱말 + U+00A0(끊기지 않는 띄어쓰기) + "·" + 보통 띄어쓰기. 줄이 바뀔 때 "·" 가 새 줄 맨 앞에 오지 않고 앞
/// 항목의 마지막 낱말에 붙어 줄 끝에 남는다 — "우리 가족" / "12 · 중요" 이고 "우리 가족 12" / "· 중요" 가 아니다(groo-design #325 ·
/// #326 — DESIGN 줄바꿈 절 "구분 " · " 은 앞 낱말에 붙어 줄 끝에 남습니다", 사용자 결정 2026-12-21). 웹 `META_SEPARATOR` 와 같은 글.
///
/// Tag Group 의 구분 글자도 이 상수 하나다(두 벌로 두지 않는다). 번역 문구(arb)의 " · " 도 모두 이 꼴이다. 읽는 이름 · 복사할 글은
/// 원래 글 그대로다(U+00A0 은 띄어쓰기로 읽힌다). 코드에서 손으로 " · " 를 잇지 않는다 — `meta_separator_usage_test.dart` 가 막는다.
const String metaSeparator = '\u00a0· ';

/// 메타 줄 항목을 [metaSeparator] 로 잇는다 — 빈 항목(null · "")은 뺀다.
String joinMeta(Iterable<String?> parts) => [
  for (final p in parts)
    if (p != null && p.isNotEmpty) p,
].join(metaSeparator);
