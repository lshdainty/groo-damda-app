/// 답 글을 그릴 조각으로 나눈다 — 문단 · 글머리 · 굵게뿐이다(디자인 "답 — 문단 · 글머리 · 굵게 · [1] 뿐").
///
/// 글은 판정 뒤의 글 그대로다 — 낱말을 바꾸거나 빼지 않는다. **주소를 링크로 만들지 않는다**(누를 수 있는 것이 없다).
/// `[1]` 같은 근거 번호도 글 그대로 둔다. 이력의 옛 답도 같은 해석기로 그린다(§5).
library;

/// 굵기만 다른 글 조각.
class AnswerSpan {
  const AnswerSpan(this.text, {this.bold = false});
  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) =>
      other is AnswerSpan && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

sealed class AnswerBlock {
  const AnswerBlock();
}

/// 문단 — 안의 줄바꿈은 그대로 둔다.
final class AnswerParagraph extends AnswerBlock {
  const AnswerParagraph(this.spans);
  final List<AnswerSpan> spans;
}

/// 이어진 글머리 줄 묶음.
final class AnswerBullets extends AnswerBlock {
  const AnswerBullets(this.items);
  final List<List<AnswerSpan>> items;
}

final _bullet = RegExp(r'^\s*(?:[-*•])\s+');

List<AnswerBlock> parseAnswerBlocks(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final blocks = <AnswerBlock>[];
  final para = <String>[];
  final items = <String>[];

  void flushPara() {
    if (para.isEmpty) return;
    blocks.add(AnswerParagraph(parseAnswerSpans(para.join('\n'))));
    para.clear();
  }

  void flushItems() {
    if (items.isEmpty) return;
    blocks.add(AnswerBullets([for (final i in items) parseAnswerSpans(i)]));
    items.clear();
  }

  for (final line in lines) {
    if (line.trim().isEmpty) {
      flushPara();
      flushItems();
      continue;
    }
    final m = _bullet.firstMatch(line);
    if (m != null) {
      flushPara();
      items.add(line.substring(m.end).trimRight());
    } else {
      flushItems();
      para.add(line.trimRight());
    }
  }
  flushPara();
  flushItems();
  return blocks;
}

/// `**굵게**` 만 읽는다. 짝이 없는 `**` 는 글 그대로 둔다.
List<AnswerSpan> parseAnswerSpans(String text) {
  final out = <AnswerSpan>[];
  var rest = text;
  while (rest.isNotEmpty) {
    final open = rest.indexOf('**');
    if (open < 0) break;
    final close = rest.indexOf('**', open + 2);
    if (close < 0 || close == open + 2) break;
    if (open > 0) out.add(AnswerSpan(rest.substring(0, open)));
    out.add(AnswerSpan(rest.substring(open + 2, close), bold: true));
    rest = rest.substring(close + 2);
  }
  if (rest.isNotEmpty) out.add(AnswerSpan(rest));
  return out;
}
