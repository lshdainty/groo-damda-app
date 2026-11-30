/// 담다 챗봇 설정 상태 — `GET /users/me/assistant` 의 `data`(백엔드 `docs/assistant-api.md` §2).
///
/// **키의 어떤 부분도 담지 않는다** — 서버도 주지 않고(등록 여부 · 시각만), 이 모델에도 그 칸이 없다. 화면이 보낸 키는
/// 상태 · 캐시 어디에도 남지 않는다(보낸 뒤 입력 칸을 비운다 — 키 넣기 시트).
///
/// 금액(달러)은 **글자**로 들고 다닌다("0.30"). double 로 바꾸지 않는다 — 범위 검사 · 표시는 [AssistantCents] 가 정수 센트로 한다.
library;

import 'package:groo_damda_app/core/format/decimal_string.dart';

class AssistantStatus {
  const AssistantStatus({
    required this.available,
    required this.enabled,
    required this.consentRequired,
    required this.dailyCostLimit,
    required this.dailyCostCustom,
    required this.dailyCostMax,
    required this.keyRegistered,
    this.consentAt,
    this.keyRegisteredAt,
  });

  /// 거짓이면 메뉴 · 구획을 숨긴다(기능 꺼짐 · 이 계정에 안 열림).
  final bool available;
  final bool enabled;

  /// `[UTC]` 시각 글자 — 화면이 `parseServerUtc` 로 읽는다.
  final String? consentAt;

  /// 참이면 켜기 · 묻기 전에 동의 알림 한 장(동의가 없거나 낮은 판).
  final bool consentRequired;

  /// 하루 요금 상한 — 소수 둘째 자리 글자("0.30").
  final String dailyCostLimit;

  /// 기본값(0.30)이 아닌 값을 정했는가 — [기본으로] 를 보일지.
  final bool dailyCostCustom;

  /// 상한의 위 끝("1.00").
  final String dailyCostMax;
  final bool keyRegistered;
  final String? keyRegisteredAt;

  factory AssistantStatus.fromJson(Map<String, dynamic> j) => AssistantStatus(
    available: (j['available'] as bool?) ?? false,
    enabled: (j['enabled'] as bool?) ?? false,
    consentAt: j['consentAt'] as String?,
    consentRequired: (j['consentRequired'] as bool?) ?? true,
    dailyCostLimit: _money(j['dailyCostLimit']) ?? kAssistantDefaultLimit,
    dailyCostCustom: (j['dailyCostCustom'] as bool?) ?? false,
    dailyCostMax: _money(j['dailyCostMax']) ?? '1.00',
    keyRegistered: (j['keyRegistered'] as bool?) ?? false,
    keyRegisteredAt: j['keyRegisteredAt'] as String?,
  );

  /// 쓸 수 없음 — 불러오기 전 · 숨길 때의 값으로 쓰지 않는다(숨김은 [available] 로만 판단).
  static const unavailable = AssistantStatus(
    available: false,
    enabled: false,
    consentRequired: true,
    dailyCostLimit: kAssistantDefaultLimit,
    dailyCostCustom: false,
    dailyCostMax: '1.00',
    keyRegistered: false,
  );
}

/// 서버 기본 상한(문서 §2 — `resetDailyCostLimit` 의 값). 서버가 따로 주지 않는다.
const String kAssistantDefaultLimit = '0.30';

/// 상한의 아래 끝.
const String kAssistantMinLimit = '0.01';

/// 금액 글자 → "0.30" 꼴. 숫자로 와도 받는다(문서 §0 — "숫자도 받는다"). 못 읽으면 null.
String? _money(Object? raw) {
  final s = decimalStringFromJson(raw);
  if (s == null) return null;
  final cents = AssistantCents.parse(s);
  return cents == null ? s : AssistantCents.format(cents);
}

/// 달러 글자 ↔ 정수 센트. double 을 거치지 않는다(레포 십진수 규칙 — `holdingQtyText` 와 같은 결).
abstract final class AssistantCents {
  static final _shape = RegExp(r'^(\d{1,6})(?:\.(\d{0,2}))?$');

  /// "0.3" · "0.30" · "1" · "1." · ".5" → 센트. 소수 셋째 자리 · 숫자 아닌 글자 · 빈 값은 null.
  static int? parse(String raw) {
    var s = raw.trim().replaceAll(',', '');
    if (s.startsWith('.')) s = '0$s';
    final m = _shape.firstMatch(s);
    if (m == null) return null;
    final whole = int.parse(m.group(1)!);
    final frac = (m.group(2) ?? '').padRight(2, '0');
    return whole * 100 + int.parse(frac);
  }

  /// 센트 → "0.30".
  static String format(int cents) =>
      '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
}

/// 키를 보내기 전에 화면이 먼저 보는 결과 — 백엔드 `ModelKey.SHAPE`(`sk-ant-[A-Za-z0-9_-]{9,249}`, 앞뒤 공백 strip)와 같다.
enum AssistantKeyShape { ok, badFormat, badLength }

const String _keyPrefix = 'sk-ant-';
final _keyTail = RegExp(r'^[A-Za-z0-9_-]*$');

AssistantKeyShape checkAssistantKey(String raw) {
  final s = raw.trim();
  if (!s.startsWith(_keyPrefix)) return AssistantKeyShape.badFormat;
  final tail = s.substring(_keyPrefix.length);
  if (!_keyTail.hasMatch(tail)) return AssistantKeyShape.badFormat;
  // 앞머리 7 + 9 ~ 249 = 16 ~ 256(챗봇 머리말 MODEL_KEY 와 같은 폭)
  if (tail.length < 9 || tail.length > 249) return AssistantKeyShape.badLength;
  return AssistantKeyShape.ok;
}
