import 'package:flutter/widgets.dart'
    show
        StringCharacters,
        TextDirection,
        TextPainter,
        TextScaler,
        TextSpan,
        TextStyle;

/// 낱말 단위 줄바꿈(DESIGN.md v114 — 웹의 word-break: keep-all) — 낱말 안의 글자 사이에 이음 문자(U+2060 WORD
/// JOINER)를 넣어 띄어쓰기에서만 줄이 바뀌게 한다. 하이픈 뒤(글자 · 숫자 + `-` + 글자)는 웹처럼 줄바꿈 자리로 두어 너비 0
/// 공백(U+200B)을 넣는다(`already-` / `recorded` — groo-design #307 규칙 ①, [_hyphenBreak]). 한 줄보다 긴 낱말은 Flutter 가 칸 끝에서 끊는다(웹의
/// overflow-wrap: break-word 와 같다). 보조 기술은 이음 문자를 읽지 않는다.
///
/// 이음 문자는 **문자 묶음(grapheme) 사이에만** 넣는다 — 코드포인트마다 넣으면 이모지(VS16 · ZWJ · 국기 · 피부색), 결합 문자,
/// 풀어 쓴(NFD) 한글 자모의 묶음이 갈라진다. 사용자가 쓴 이름이 이 함수를 지나도 안전하다.
///
/// **멱등이다** — 이미 이음 문자가 있는 자리 옆에는 또 넣지 않고, 너비 0 공백(U+200B — [keepAllAmount] 의 쉼표 뒤 줄바꿈
/// 자리)은 끊을 자리로 둔다. 그래서 `keepAll(keepAll(t)) == keepAll(t)` 이고, 포매터가 부호 뒤에 이음 문자를 둔 금액
/// (`joinSign` — `−$12.50`)이 든 글에 다시 걸어도 낱말 단위로 묶인다. 이미 걸린 글인지 따로 가려낼 필요가 없다.
String keepAll(String text) {
  final out = StringBuffer();
  String? before;
  String? prev;
  for (final g in text.characters) {
    if (prev != null &&
        !_breakable(prev) &&
        !_breakable(g) &&
        !_joiner(prev) &&
        !_joiner(g)) {
      // 하이픈 뒤는 끊는 자리(너비 0 공백) — 웹 UAX #14 와 같다([_hyphenBreak])
      out.writeCharCode(_hyphenBreak(before, prev, g) ? 0x200B : 0x2060);
    }
    out.write(g);
    before = prev;
    prev = g;
  }
  return out.toString();
}

/// [hyphen] 뒤가 줄바꿈 자리인가 — 하이픈(U+002D) 앞이 글자 · 숫자이고 뒤가 글자일 때만(웹 UAX #14 — "already-" / "recorded",
/// groo-design #307 규칙 ①). 맨 앞 하이픈(음수 "-1,000" · 기호), 숫자 앞 하이픈("10-20"), 잇기 글자(U+2060 · U+00A0)가 붙은
/// 하이픈은 자리가 아니다. U+2011(끊기지 않는 하이픈)은 하이픈이 아니라 그대로 묶인다.
bool _hyphenBreak(String? before, String hyphen, String next) =>
    hyphen == '-' &&
    before != null &&
    _letterOrDigit.hasMatch(before) &&
    _letter.hasMatch(next);

// 공백 · 줄바꿈 · 너비 0 공백 자리에서는 끊을 수 있게 둔다(문자 묶음의 첫 코드포인트로 본다. CRLF 도 줄바꿈이다)
bool _breakable(String g) {
  if (g == '\r\n') return true;
  final r = g.runes.first;
  return r == 0x20 || r == 0x0A || r == 0x09 || r == 0x3000 || r == 0x200B;
}

// 이미 이음 문자(U+2060)인 자리 — 그 앞뒤는 이어져 있어 또 넣지 않는다
bool _joiner(String g) => g.runes.first == 0x2060;

/// 보이는 글에서 이음 문자(U+2060)와 너비 0 공백(U+200B)을 걷은 읽는 글 — [keepAll] · [keepAllAmount] · [keepAllFit] 을 이미
/// 거친 글만 받는 자리(원래 글이 없는 ds 부품 안)에서 읽는 이름을 만들 때 쓴다. 원래 글이 있으면 그것을 `semanticsLabel` 로
/// 넘긴다 — 보이는 글을 그대로 읽는 이름에 두면 낭독 라벨에 글자마다 이음 문자가 든다(QA 3225 #8).
String withoutJoiners(String shown) => shown.replaceAll(_joinerChars, '');

final RegExp _joinerChars = RegExp(
  '[${String.fromCharCode(0x2060)}${String.fromCharCode(0x200B)}]',
);

/// 금액 — [keepAll] 처럼 낱말 단위로 묶되 **쉼표 뒤에서만** 줄을 바꿀 수 있게 한다(03-D 결정 2 B, Typography v114 의
/// 예외). 지표 · 순자산 · 목록 금액이 칸보다 길 때 숫자 한가운데(`−123,4` / `56,789,`)가 아니라 `−123,` / `456,` /
/// `789원` 처럼 쉼표 자리에서 끊긴다. 웹은 `<wbr>`, 앱은 쉼표 바로 뒤의 이음 문자(U+2060) 한 자리를 너비 0 공백
/// (U+200B)으로 바꾼다.
///
/// **보이는 글에만** 쓴다. 읽는 이름은 원래 글이어야 해서 `Text(..., semanticsLabel: 원래 글)` 로 함께 넘긴다 —
/// 복사 · 낭독 · 비교에는 이 글이 들어가지 않는다. ds 의 금액 글(지표 · 순자산 · 목록 `PListValue.amount`)은 이 함수 하나로 만든다 — 옛 화면 위젯(`krwMasked` · `MaskedAmount` 등)은 아직 쓰지 않는다(화면 이관 때).
String keepAllAmount(String amount) =>
    keepAll(amount).replaceAll(_commaJoined, _commaBreak);

// 포매터가 \u 이스케이프를 보이지 않는 글자 그대로 풀어 버려, 코드 값으로 만든다
final String _commaJoined = ',${String.fromCharCode(0x2060)}';
final String _commaBreak = ',${String.fromCharCode(0x200B)}';

/// 키-값 줄의 값 — [keepAllAmount] 에 더해 **구간 기호(`~` · `–`) 뒤에서도** 줄을 바꿀 수 있게 한다. "10월 1일~10월 31일" 은 공백이
/// 없어 한 낱말로 묶이는데, 글자 200% 에서 그 낱말이 한 줄보다 길면 Flutter 가 칸 끝에서 끊어 "10 / 월" 처럼 낱말 가운데서
/// 갈라졌다(DA-31). 날짜 한 덩어리(`10월` · `31일`)는 그대로 묶어 두고 구간 기호 뒤에서만 끊는다.
String keepAllRange(String text) => keepAllAmount(text)
    .replaceAll(
      '~${String.fromCharCode(0x2060)}',
      '~${String.fromCharCode(0x200B)}',
    )
    .replaceAll(
      '–${String.fromCharCode(0x2060)}',
      '–${String.fromCharCode(0x200B)}',
    );

/// 칸 폭에 맞춰 줄바꿈 자리를 고른다 — 띄어쓰기에서 먼저 꺾고, **쉼표(구간 기호) 뒤 줄바꿈은 그 낱말 하나만으로 한 줄이 넘칠 때만**
/// 쓴다(금액의 마지막 수단). `한도 1,000,000원` 이 `한도 1,` / `000,000원` 으로 갈라지지 않고 `한도` / `1,000,000원` 이 된다
/// (DA-31). 글자 크기 · 폭이 줄바꿈을 정하므로 [style] · [scaler] · [maxWidth](칸 폭)가 필요하다. 보이는 글에만 쓴다 —
/// 읽는 이름은 원래 글로 넘긴다.
///
/// 한 줄보다 긴 **금액 낱말**(숫자,숫자)은 새 줄 맨 앞에서 시작하고, 뒤 말도 새 줄에서 시작한다(Typography v114 · 웹
/// `withCommaBreaks` 의 금액 상자 — 상자 폭이 칸 폭이라 앞뒤 말과 한 줄에 서지 않는다). 쉼표 뒤 자리를 그냥 열어 두면 Flutter 가
/// 줄을 탐욕적으로 채워 `이체 123,456,` / `789원` 이 되므로, 그 낱말 앞뒤 띄어쓰기를 줄바꿈으로 바꿔 `이체` / `123,456,` /
/// `789원` 으로 둔다.
///
/// 한 줄보다 긴 **보통 낱말**(끊을 자리가 없는 낱말 — 영어 낱말 · 한국어 어절 · 긴 이름)도 새 줄 맨 앞에서 시작하고 칸 끝에서
/// 끊긴다(웹 `overflow-wrap: break-word` 와 같은 모양, 디자인시스템 판정 2026-12-18 A). Flutter 는 앞 줄 남은 자리부터 채워
/// `Your ch` / `anges` 가 되므로 그 낱말 앞 띄어쓰기만 줄바꿈으로 바꿔 `Your` / `change` / `s` 로 둔다 — 뒤 말은 끊긴 끝
/// 조각과 같은 줄을 이어 쓴다(웹과 같다). 구간 기호(`~` · `–`)가 든 그 밖의 낱말(날짜 구간)은 그 뒤가 먼저 꺾는 자리라 띄어쓰기를 그대로 둔다.
///
/// 한 줄보다 긴 낱말에 **하이픈(U+002D)** 이 있으면 하이픈 뒤가 먼저 꺾는 자리다(웹 UAX #14, groo-design #307 규칙 ① —
/// `All already-` / `recorded`). 하이픈 조각 사이에 너비 0 공백을 두어 앞 줄에 이어 채우고, 그래도 한 줄보다 긴 조각만 새 줄 맨
/// 앞에서 시작한다. 맨 앞 하이픈 · 숫자 앞 하이픈 · 잇기 글자가 붙은 하이픈은 자리가 아니다([_hyphenSegments]). 칸에 드는
/// 하이픈 낱말은 [keepAll] 그대로다(keepAll 도 하이픈 뒤를 끊는 자리로 둔다).
///
/// 한 줄보다 긴 **숫자 구간**(숫자~숫자 · 숫자–숫자 — "6,172,701–6,172,800")은 구간 앞뒤 띄어쓰기 → 구간 기호(`~` · `–`) 뒤 →
/// 쉼표 뒤(숫자 하나가 칸보다 길 때만) → 칸 끝 차례로 꺾는다(groo-design #319 — DESIGN.md "구간은 구간 기호 뒤에서 먼저 넘깁니다").
/// 금액 상자처럼 새 줄 맨 앞에서 시작하고 뒤 말도 새 줄에서 시작한다. 구간 기호는 앞 숫자 끝에 남고 뒤 숫자는 새 줄 맨 앞에서
/// 시작한다 — `6,172,701–` / `6,172,800`(`6,172,701–6,` / `172,800` 이 아니다). 칸에 드는 숫자는 쉼표에서 끊지 않고([keepAll]),
/// 칸보다 긴 숫자만 쉼표 뒤에서 꺾는다([keepAllRange]). 하이픈 조각([_hyphenSegments])과 같은 꼴이다([_rangeSegments]).
/// 칸에 드는 구간("11~20" · "1,231–1,240")은 [keepAll] 그대로 한 덩이다. 날짜 구간처럼 기호 앞이 글자인 낱말은 아래 그대로다.
///
/// 칸에 드는 낱말 · 한국어 어절은 [keepAll] 과 같다. 낱말 폭은 TextPainter 하나로 재고, 글 전체가 한 줄에 들면 낱말을 재지
/// 않는다. 같은 글 · 글자 · 폭은 최근 결과를 다시 쓴다(레이아웃마다 다시 재지 않게).
///
/// [continued] — 한 문단의 앞 글 조각(띄어쓰기로 끝난다) 뒤에 이어지는 조각이다(콜아웃 · 페이지 배너의 "제목  본문"). 첫 낱말이
/// 한 줄보다 길면 그 앞에도 줄바꿈을 둔다.
String keepAllFit(
  String text, {
  required TextStyle style,
  required TextScaler scaler,
  required double maxWidth,
  bool continued = false,
}) {
  final key = (text, style, scaler, maxWidth, continued);
  final hit = _fitCache.remove(key);
  if (hit != null) return _fitCache[key] = hit;
  final out = _keepAllFit(text, style, scaler, maxWidth, continued);
  _fitCache[key] = out;
  if (_fitCache.length > _fitCacheSize) _fitCache.remove(_fitCache.keys.first);
  return out;
}

const int _fitCacheSize = 256;
final Map<(String, TextStyle, TextScaler, double, bool), String> _fitCache = {};

String _keepAllFit(
  String text,
  TextStyle style,
  TextScaler scaler,
  double maxWidth,
  bool continued,
) {
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  );
  double width(String t) {
    painter
      ..text = TextSpan(text: t, style: style)
      ..layout();
    return painter.width;
  }

  try {
    // 줄바꿈 문자가 없고 글 전체가 한 줄에 들면 긴 낱말이 있을 수 없다
    if (!text.contains('\n') && width(text) <= maxWidth) return keepAll(text);
    final words = text.split(' ');
    final out = StringBuffer();
    var breakAfter = false;
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      // 낱말 안의 줄바꿈 — 앞 조각은 앞 낱말과 이어지는 자리, 뒤 조각은 새 줄 맨 앞이다
      final parts = w.split('\n');
      final over = [for (final p in parts) p.isNotEmpty && width(p) > maxWidth];
      final long = over.contains(true);
      final firstLong = over.first;
      // 숫자 구간 — 구간 기호 뒤가 먼저 꺾는 자리, 금액처럼 새 줄 맨 앞에서 시작한다([_rangeSegments])
      final range = long && _numberRange.hasMatch(w);
      final box = long && (range || _amountWord.hasMatch(w));
      // 하이픈 뒤 줄바꿈 — 금액 상자 · 구간 기호 낱말이 아닌 긴 낱말만(그 낱말들은 제 규칙이 먼저다)
      final hyphen = long && !box && !_rangeMark.hasMatch(w);
      final plainLong =
          firstLong &&
          !box &&
          !_rangeMark.hasMatch(parts.first) &&
          (!hyphen || width(_hyphenSegments(parts.first).first) > maxWidth);
      if (i > 0) {
        out.write(box || breakAfter || plainLong ? '\n' : ' ');
      } else if (continued && (box || plainLong)) {
        // 앞 글 조각 뒤에 이어지는 글 — 첫 낱말이 길면 그 앞에서 새 줄(앞 조각이 띄어쓰기로 끝날 때만 부른다)
        out.write('\n');
      }
      if (range) {
        for (var k = 0; k < parts.length; k++) {
          if (k > 0) out.write('\n');
          if (!over[k] || !_numberRange.hasMatch(parts[k])) {
            out.write(keepAllRange(parts[k]));
            continue;
          }
          // 구간 기호 뒤는 끊을 자리(너비 0 공백). 칸보다 긴 숫자는 쉼표 뒤에서 꺾고(keepAllRange), 그 앞뒤 숫자는 새 줄 맨 앞에서 시작한다
          final segments = _rangeSegments(parts[k]);
          var prevLong = false;
          for (var j = 0; j < segments.length; j++) {
            final segLong = width(segments[j]) > maxWidth;
            if (j > 0) {
              out.write(
                prevLong || segLong ? '\n' : String.fromCharCode(0x200B),
              );
            }
            out.write(
              segLong ? keepAllRange(segments[j]) : keepAll(segments[j]),
            );
            prevLong = segLong;
          }
        }
      } else if (!hyphen) {
        out.write(long ? keepAllRange(w) : keepAll(w));
      } else {
        for (var k = 0; k < parts.length; k++) {
          if (k > 0) out.write('\n');
          if (!over[k]) {
            out.write(keepAll(parts[k]));
            continue;
          }
          // 하이픈 조각 사이는 끊을 자리(너비 0 공백) — 그래도 한 줄보다 긴 조각만 새 줄 맨 앞에서 시작한다
          final segments = _hyphenSegments(parts[k]);
          for (var j = 0; j < segments.length; j++) {
            if (j > 0) {
              out.write(
                width(segments[j]) > maxWidth
                    ? '\n'
                    : String.fromCharCode(0x200B),
              );
            }
            out.write(keepAll(segments[j]));
          }
        }
      }
      breakAfter = box;
    }
    return out.toString();
  } finally {
    painter.dispose();
  }
}

final RegExp _rangeMark = RegExp('[~–]');

/// 숫자 구간 — 숫자 + 구간 기호(`~` · `–` U+2013) + 숫자(groo-design #319).
final RegExp _numberRange = RegExp(r'\d[~–]\d');

/// 낱말을 숫자 구간 기호 뒤에서 나눈 조각 — 기호는 앞 조각 끝에 남는다(`6,172,701–` / `6,172,800`).
List<String> _rangeSegments(String word) => word.split(_rangeBreak);

final RegExp _rangeBreak = RegExp(r'(?<=\d[~–])(?=\d)');

/// 낱말을 하이픈(U+002D) 뒤에서 나눈 조각 — 하이픈은 앞 조각 끝에 남는다(웹 UAX #14 의 하이픈 뒤 줄바꿈 자리, `already-` /
/// `recorded`). 자리는 [keepAll] 과 같다([_hyphenBreak]).
List<String> _hyphenSegments(String word) {
  final gs = word.characters.toList();
  final out = <String>[];
  final cur = StringBuffer();
  for (var i = 0; i < gs.length; i++) {
    cur.write(gs[i]);
    if (i > 0 &&
        i + 1 < gs.length &&
        _hyphenBreak(gs[i - 1], gs[i], gs[i + 1])) {
      out.add(cur.toString());
      cur.clear();
    }
  }
  out.add(cur.toString());
  return out;
}

final RegExp _letter = RegExp(r'^\p{L}', unicode: true);
final RegExp _letterOrDigit = RegExp(r'^[\p{L}\p{N}]', unicode: true);
final RegExp _amountWord = RegExp(r'\d,\d');
