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
///
/// 날짜 구간 낱말([joinDateRange] — 앞 · 뒤 날짜 안 띄어쓰기를 U+00A0 로 묶은 "11월 29일~12월 2일")은 구간 기호 뒤가 늘 끊는
/// 자리다(너비 0 공백) — 웹 `DateRangeText` 의 두 상자 사이 끊을 자리와 같다.
String keepAll(String text) {
  final opens = _dateRangeMarks(text);
  final out = StringBuffer();
  String? before;
  String? prev;
  var at = 0; // 지금 글자(g)의 자리
  var prevAt = -1;
  for (final g in text.characters) {
    if (prev != null &&
        !_breakable(prev) &&
        !_breakable(g) &&
        !_joiner(prev) &&
        !_joiner(g)) {
      // 하이픈 뒤 · 날짜 구간 기호 뒤는 끊는 자리(너비 0 공백) — 웹 UAX #14 와 같다([_hyphenBreak])
      out.writeCharCode(
        _hyphenBreak(before, prev, g) || opens.contains(prevAt)
            ? 0x200B
            : 0x2060,
      );
    }
    out.write(g);
    before = prev;
    prev = g;
    prevAt = at;
    at += g.length;
  }
  return out.toString();
}

/// 날짜 구간 낱말 — 앞 · 뒤 날짜를 한 덩어리씩 묶는다: 날짜 안 띄어쓰기를 U+00A0 으로 바꿔 잇는다(웹 `DateRangeText` 의 두 원자 상자,
/// DESIGN.md 날짜 구간 · groo-design #319 · #320). 줄은 구간 기호 뒤에서 먼저 바뀐다 — 앞 날짜는 기호까지 한 덩어리라 기호가 줄
/// 첫머리에 오거나 혼자 한 줄이 되지 않고, 뒤 날짜는 통째로 다음 줄로 간다("11월 29일~" / "12월 2일" — "11월 29일~12월" / "2일"
/// 이 아니다). 한 덩어리가 칸보다 넓을 때만 그 날짜 안의 띄어쓰기에서 바뀐다([keepAllFit] — 새 줄 맨 앞에서 시작하고 뒤 말도 새
/// 줄에서 시작한다). 기호 뒤 끊는 자리는 [keepAll] 이 넣는다. **보이는 글에만** 쓴다 — 읽는 이름은 원래 글(보통 띄어쓰기)로 넘긴다.
String joinDateRange(String start, String separator, String end) =>
    '${start.replaceAll(' ', _nbsp)}$separator${end.replaceAll(' ', _nbsp)}';

const String _nbsp = '\u00a0';

/// 날짜 구간 낱말의 앞 덩어리 — 기호까지. 기호 앞에 U+00A0(뒤가 메타 구분 "·" 가 아닌 것)이 있고 기호 뒤에 글이 이어진다.
/// 낱말 안에서는 첫 기호 하나만 본다. 이음 문자를 걷은 글에 건다.
final RegExp _dateRangeHead = RegExp(
  '^(?=[^~–]*\u00a0(?!·))[^~– \n\t\u3000\u200b]+[~–](?=[^ \n\t\u3000\u200b])',
);

/// [text] 안 날짜 구간 낱말의 구간 기호 자리(글 안 위치) — [keepAll] 이 그 뒤를 끊는 자리로 둔다.
Set<int> _dateRangeMarks(String text) {
  if (!text.contains(_nbsp) || !text.contains(_rangeMark)) return const {};
  final marks = <int>{};
  var i = 0;
  while (i < text.length) {
    // 낱말 하나 — 끊는 자리(띄어쓰기 · 줄바꿈 · 너비 0 공백) 사이, 이음 문자는 걷고 본다
    final plain = StringBuffer();
    final at = <int>[];
    var j = i;
    while (j < text.length && !_breakableUnit(text.codeUnitAt(j))) {
      if (text.codeUnitAt(j) != 0x2060) {
        at.add(j);
        plain.writeCharCode(text.codeUnitAt(j));
      }
      j++;
    }
    final m = _dateRangeHead.firstMatch(plain.toString());
    if (m != null) marks.add(at[m.end - 1]);
    i = j + 1;
  }
  return marks;
}

bool _breakableUnit(int c) =>
    c == 0x20 ||
    c == 0x0A ||
    c == 0x0D ||
    c == 0x09 ||
    c == 0x3000 ||
    c == 0x200B;

/// 날짜 구간 낱말([joinDateRange])을 앞 덩어리(기호까지) · 뒤 덩어리로 나눈 자리 — 아니면 -1. 이음 문자 없는 글에 건다.
int _dateRangeCut(String word) => _dateRangeHead.firstMatch(word)?.end ?? -1;

/// 칸보다 넓은 날짜 덩어리의 안 띄어쓰기를 다시 연다 — 메타 구분 앞 U+00A0("\u00a0·")은 그대로 둔다.
String _unglueDate(String box) => box.replaceAll(_boxGlue, ' ');

/// 상자를 묶은 U+00A0 — 메타 구분 머리("\u00a0·")와 숫자 ↔ 단위 잇기("3\u00a0to-dos" · "3:00\u00a0PM" — 숫자 뒤 글자)는 빼고.
/// 숫자와 단위 사이는 상자가 칸보다 넓어도 끊는 자리가 아니다.
final RegExp _boxGlue = RegExp(
  r'\u00a0(?!·)(?<!\d\u00a0(?=\p{L}))',
  unicode: true,
);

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
///
/// [tail] — 뒤 글 조각 머리에 U+00A0 으로 붙어 이 글의 끝 낱말과 한 덩이로 다니는 글(Tag Group · 메타 줄의 구분 "\u00a0·").
/// 끝 낱말 폭을 그 글까지 넣어 잰다 — 웹이 구분 머리를 끝 상자 안에 두는 것과 같다(groo-design #326, 웹 #798). 낱말 + 구분이 칸에
/// 들지 않으면 낱말이 새 줄 맨 앞에서 시작하고 안에서 꺾여, 구분이 줄 첫머리에 오거나 칸 밖으로 넘치지 않는다. 돌려주는 글에는
/// 넣지 않는다.
///
/// [tailStyle] — [tail] 의 글자 모양이 이 글과 다를 때(굵은 "10:30" + 보통 "예요."). 끝 낱말 폭을 두 모양 그대로 잰다.
///
/// U+00A0 으로 이은 낱말(날짜 구간 덩어리 · [joinBox])은 웹의 원자 상자다 — 칸에 들면 통째로 다니고, 칸보다 넓으면 새 줄 맨
/// 앞에서 시작해 안의 띄어쓰기 → 쉼표 뒤 차례로 꺾이고 뒤 말도 새 줄에서 시작한다. 구분 앞 U+00A0("\u00a0·")은 그대로 묶는다.
String keepAllFit(
  String text, {
  required TextStyle style,
  required TextScaler scaler,
  required double maxWidth,
  bool continued = false,
  String tail = '',
  TextStyle? tailStyle,
}) {
  // 끝이 끊는 자리(띄어쓰기 등)면 뒤 글이 붙지 않는다
  final glued =
      tail.isEmpty ||
          text.isEmpty ||
          _breakableUnit(text.codeUnitAt(text.length - 1))
      ? ''
      : tail;
  final edge = glued.isEmpty ? null : tailStyle;
  final key = (text, style, scaler, maxWidth, continued, glued, edge);
  final hit = _fitCache.remove(key);
  if (hit != null) return _fitCache[key] = hit;
  final out = glued.isEmpty
      ? _keepAllFit(text, style, scaler, maxWidth, continued)
      : edge != null
      ? _beforeEdge(
          _keepAllFit(
            '$text$_edgeMark$glued',
            style,
            scaler,
            maxWidth,
            continued,
            tailStyle: edge,
          ),
        )
      : _withoutTail(
          _keepAllFit('$text$glued', style, scaler, maxWidth, continued),
          glued,
        );
  _fitCache[key] = out;
  if (_fitCache.length > _fitCacheSize) _fitCache.remove(_fitCache.keys.first);
  return out;
}

const int _fitCacheSize = 256;
final Map<
  (String, TextStyle, TextScaler, double, bool, String, TextStyle?),
  String
>
_fitCache = {};

/// 글자 모양이 다른 뒤 글이 시작하는 자리 — 재는 동안만 두고 [_beforeEdge] 가 걷는다(그리는 글에는 없다).
final String _edgeMark = String.fromCharCode(0x2064);

/// 맞춘 글에서 [_edgeMark] 앞만 — 경계의 이음 문자도 걷는다.
String _beforeEdge(String fitted) {
  var end = fitted.indexOf(_edgeMark);
  while (end > 0 && fitted.codeUnitAt(end - 1) == 0x2060) {
    end--;
  }
  return fitted.substring(0, end);
}

/// 맞춘 글 끝에서 [tail] 글자들을(사이 이음 문자 · 너비 0 공백과 함께) 걷는다 — 끝 낱말 뒤 이음 문자도 걷는다(다음 조각과는
/// U+00A0 이 붙인다).
String _withoutTail(String fitted, String tail) {
  var end = fitted.length;
  bool joinerAt(int i) {
    final c = fitted.codeUnitAt(i);
    return c == 0x2060 || c == 0x200B;
  }

  for (var k = tail.length - 1; k >= 0; k--) {
    while (end > 0 && joinerAt(end - 1)) {
      end--;
    }
    assert(end > 0 && fitted.codeUnitAt(end - 1) == tail.codeUnitAt(k));
    end--;
  }
  while (end > 0 && joinerAt(end - 1)) {
    end--;
  }
  return fitted.substring(0, end);
}

/// 낱말 상자 — 안 띄어쓰기를 U+00A0 으로 바꿔 한 덩이로 묶는다(웹 `inline-block` 원자 상자). 칸에 들면 통째로 다음 줄로 가고,
/// 칸보다 넓으면 [keepAllFit] 이 새 줄 맨 앞에서 시작해 안의 띄어쓰기 → 쉼표 뒤 차례로 연다("실적 300,000원" — 카드 줄 실적 항목).
/// **보이는 글에만** 쓴다 — 읽는 이름은 원래 글로 넘긴다.
String joinBox(String text) => text.replaceAll(' ', _nbsp);

String _keepAllFit(
  String text,
  TextStyle style,
  TextScaler scaler,
  double maxWidth,
  bool continued, {
  TextStyle? tailStyle,
}) {
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  );
  double width(String t) {
    final edge = tailStyle == null ? -1 : t.indexOf(_edgeMark);
    painter
      ..text = edge < 0
          ? TextSpan(text: t, style: style)
          : TextSpan(
              children: [
                TextSpan(text: t.substring(0, edge), style: style),
                TextSpan(text: t.substring(edge + 1), style: tailStyle),
              ],
            )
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
      // 날짜 구간 낱말([joinDateRange]) — 앞 덩어리(기호까지) · 뒤 덩어리가 웹 DateRangeText 의 두 원자 상자다. 칸에 드는 덩어리는
      // 통째로 다니고(기호 뒤가 끊는 자리), 칸보다 넓은 덩어리만 새 줄 맨 앞에서 시작해 안의 띄어쓰기에서 바뀌고 뒤 말도 새 줄에서
      // 시작한다(금액 상자와 같다)
      final cut = w.contains('\n') ? -1 : _dateRangeCut(w);
      if (cut > 0) {
        final boxes = [w.substring(0, cut), w.substring(cut)];
        final longs = [for (final b in boxes) width(b) > maxWidth];
        if (i > 0) {
          out.write(breakAfter || longs[0] ? '\n' : ' ');
        } else if (continued && longs[0]) {
          out.write('\n');
        }
        for (var k = 0; k < boxes.length; k++) {
          if (k > 0) {
            out.write(
              longs[0] || longs[1] ? '\n' : String.fromCharCode(0x200B),
            );
          }
          out.write(
            longs[k]
                ? _keepAllFit(
                    _unglueDate(boxes[k]),
                    style,
                    scaler,
                    maxWidth,
                    false,
                    tailStyle: tailStyle,
                  )
                : keepAll(boxes[k]),
          );
        }
        breakAfter = longs[1];
        continue;
      }
      // U+00A0 으로 이은 상자 낱말([joinBox])이 칸보다 넓다 — 새 줄 맨 앞에서 시작해 안 띄어쓰기를 열고, 뒤 말도 새 줄에서
      if (!w.contains('\n') && _boxGlue.hasMatch(w) && width(w) > maxWidth) {
        if (i > 0 || continued) out.write('\n');
        out.write(
          _keepAllFit(
            _unglueDate(w),
            style,
            scaler,
            maxWidth,
            false,
            tailStyle: tailStyle,
          ),
        );
        breakAfter = true;
        continue;
      }
      final parts = w.split('\n');
      final over = [for (final p in parts) p.isNotEmpty && width(p) > maxWidth];
      final long = over.contains(true);
      final firstLong = over.first;
      // 숫자 구간 — 구간 기호 뒤가 먼저 꺾는 자리, 금액처럼 새 줄 맨 앞에서 시작한다([_rangeSegments])
      final range = long && _isNumberRange(w);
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
          if (!over[k] || !_isNumberRange(parts[k])) {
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

/// 숫자 구간의 끊을 자리 — 구간 기호(`~` · `–` U+2013) 바로 뒤(groo-design #319 · #320, 웹 `RANGE_POINT` 와 같은 식).
/// 숫자에 붙여 쓴 단위 · 통화 기호도 같은 구간이다 — `50~100%` · `3~6개월` · `₩10,000–₩50,000` · `10,000원~50,000원`.
/// 앞 숫자에 글자 · % 단위가 붙으면 **뒤 숫자 뒤에 같은 단위가 올 때만** 구간이다(한 양의 양 끝 — `3개월~6개월간` · `1일~30일` ·
/// `10시~12시` 는 구간, `1개~3박스` · `10%~20개` · `1일~9월` 은 아니다). 띄어 쓴 단위(`10–50 MB`)는 숫자 `10–50` 만 구간이다.
/// 보이는 글(이음 문자가 든 글)이 아니라 원래 글에 건다.
final RegExp _rangePoint = RegExp(
  r'(?<=\p{Nd}\p{Sc}?[~\u2013])(?=\p{Sc}?\p{Nd})'
  r'|(?<=\p{Nd}(?<unit>[\p{L}%‰°℃]+)[~\u2013])(?=\p{Sc}?\p{Nd}[\p{Nd},.]*\k<unit>)',
  unicode: true,
);

/// 숫자 구간이 든 낱말인가([_rangePoint]).
bool _isNumberRange(String word) => _rangePoint.hasMatch(word);

/// 낱말을 숫자 구간 기호 뒤에서 나눈 조각 — 기호는 앞 조각 끝에 남는다(`6,172,701–` / `6,172,800` · `3개월~` / `6개월간`).
List<String> _rangeSegments(String word) {
  final cuts = [for (final m in _rangePoint.allMatches(word)) m.start];
  return [
    for (var i = 0; i <= cuts.length; i++)
      word.substring(
        i == 0 ? 0 : cuts[i - 1],
        i < cuts.length ? cuts[i] : word.length,
      ),
  ];
}

/// 숫자 구간 기호 뒤([_rangePoint])를 [open] 글자로 연 글 — 이음 문자(U+2060)가 든 보이는 글도 받는다. 자리는 이음 문자를 걷은
/// 원래 글에서 찾고, 그 자리의 이음 문자는 [open] 으로 바꾼다(없으면 넣는다). 자리가 없으면 같은 글. min-content 를 잴 때 쓴다.
String openNumberRanges(String text, String open) {
  final joiner = String.fromCharCode(0x2060);
  final plain = StringBuffer();
  final at = <int>[]; // 원래 글 글자 i → 보이는 글 위치
  for (var i = 0; i < text.length; i++) {
    if (text[i] == joiner) continue;
    at.add(i);
    plain.write(text[i]);
  }
  final cuts = _rangePoint.allMatches(plain.toString()).map((m) => m.start);
  if (cuts.isEmpty) return text;
  final out = StringBuffer();
  var from = 0;
  for (final c in cuts) {
    final mark = at[c - 1]; // 구간 기호
    out
      ..write(text.substring(from, mark + 1))
      ..write(open);
    from = at[c]; // 기호와 뒤 숫자 사이 이음 문자는 걷는다
  }
  out.write(text.substring(from));
  return out.toString();
}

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
