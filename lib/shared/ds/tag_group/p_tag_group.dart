import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 크기 — t2 12/16(기본) · t3 13/18 · t4 14/19.
enum PTagGroupSize { t2, t3, t4 }

/// 톤 — neutralSubtle(흐린 글자, 기본) · neutral(본문 글자 — 앞세울 항목) · brand(아껴 쓴다).
/// `disabled` — 끝낸 줄 안의 설명(`fg-disabled`). 막힌 줄 안의 Tag Group 규칙(tag-group.md "비활성")을 줄이 막히지 않은 끝낸 할 일에도 쓴다.
enum PTagTone { neutralSubtle, neutral, brand, disabled }

/// 굵기 — regular 400(기본) · bold 700(앞세울 항목 하나).
enum PTagWeight { regular, bold }

/// 넘칠 때 — wrap(낱말 단위로 줄을 바꾼다, 기본) · truncate(한 줄 — 항목마다 말줄임).
enum PTagGroupOverflow { wrap, truncate }

/// 항목 하나 — 글 + 아이콘 하나(앞 또는 뒤). 톤 · 굵기를 주지 않으면 묶음의 값.
class PTag {
  const PTag(
    this.label, {
    this.icon,
    this.iconAfter = false,
    this.tone,
    this.weight,
    this.shrink = 1,
    this.srLabel,
  });

  final String label;
  final IconData? icon;

  /// 아이콘을 글 뒤에(suffix).
  final bool iconAfter;
  final PTagTone? tone;
  final PTagWeight? weight;

  /// truncate 에서 줄어드는 정도 — 0 은 줄지 않는다(금액처럼 꼭 보일 항목), 1 이상은 넘친 폭을 '글 폭 × shrink'
  /// 비율로 나눠 함께 준다(CSS flex-shrink 와 같다).
  final int shrink;

  /// 읽을 글 — 뜻이 있는 아이콘(갈래 = 분할 · 눈 = 조회)의 뜻("분할 2건"). 없으면 [label].
  final String? srLabel;
}

/// 크기마다의 글자 · 아이콘 크기(tag-group.yaml).
@visibleForTesting
({TextStyle style, double icon}) tagGroupMetrics(PTagGroupSize size) =>
    switch (size) {
      PTagGroupSize.t2 => (style: PTypography.t2, icon: 12),
      PTagGroupSize.t3 => (style: PTypography.t3, icon: 13),
      PTagGroupSize.t4 => (style: PTypography.t4, icon: 14),
    };

/// 구분 — 줄이 안 바뀌는 공백(U+00A0) · 가운뎃점(U+00B7) · 공백. 앞 항목에 붙어 줄 끝에 남는다.
const String tagGroupSeparator = metaSeparator;

/// Tag Group — 시간 · 개수 · 길이 같은 메타 정보를 " · " 로 잇는 묶음. 구조는 SEED Tag Group(2026-10-03), 수치 원본은
/// groo-design `specs/components/tag-group.yaml`(값은 `test/fixtures/design_spec/tag-group.json`). 웹(desk-front
/// `src/shared/ds/tag-group`)과 같은 값이다.
///
/// 누르지 않는다. 구분은 fg-disabled · 400 으로 글보다 한 단계 흐리다(장식). 기본은 낱말 단위 줄바꿈(이음 문자로 낱말
/// 안에서 끊지 않는다), truncate 는 한 줄 — 넘치면 항목 글이 각자 말줄임하고 구분은 줄지 않는다.
/// 묶음 하나의 의미 노드에 항목을 ", " 로 이어 읽는다("식비, 신한카드, 오후 2:10") — 구분 · 아이콘은 읽지 않는다.
class PTagGroup extends StatelessWidget {
  const PTagGroup({
    super.key,
    required this.items,
    this.size = PTagGroupSize.t2,
    this.tone = PTagTone.neutralSubtle,
    this.weight = PTagWeight.regular,
    this.overflow = PTagGroupOverflow.wrap,
  });

  final List<PTag> items;
  final PTagGroupSize size;
  final PTagTone tone;
  final PTagWeight weight;
  final PTagGroupOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = tagGroupMetrics(size);
    Color colorOf(PTagTone t) => switch (t) {
      PTagTone.neutralSubtle => c.fgNeutralSubtle,
      PTagTone.neutral => c.fgNeutral,
      PTagTone.brand => c.fgBrand,
      PTagTone.disabled => c.fgDisabled,
    };
    TextStyle itemStyle(PTag item) => m.style.copyWith(
      color: colorOf(item.tone ?? tone),
      fontWeight: (item.weight ?? weight) == PTagWeight.bold
          ? FontWeight.w700
          : FontWeight.w400,
    );
    final separatorStyle = m.style.copyWith(
      color: c.fgDisabled,
      fontWeight: FontWeight.w400,
    );
    Widget icon(PTag item) =>
        Icon(item.icon, size: m.icon, color: itemStyle(item).color);

    final Widget body;
    if (overflow == PTagGroupOverflow.wrap) {
      // 칸 폭을 보고 꺾는다(KeepAllFit) — 금액 · 구간 항목이 칸보다 길면 새 줄 맨 앞에서 시작해 쉼표 · 구간 기호 뒤에서 꺾이고, 항목 끝
      // 낱말은 뒤 구분 머리("\u00a0·")까지 한 덩이로 재 "·" 가 줄 첫머리에 오거나 칸 밖으로 넘치지 않는다(groo-design #325 · #326,
      // 웹 #795 · #798)
      body = KeepAllFit(
        child: Text.rich(
          TextSpan(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (items[i].icon != null && !items[i].iconAfter)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: PSpacing.x0_5),
                      child: icon(items[i]),
                    ),
                  ),
                TextSpan(
                  text: keepAll(items[i].label),
                  semanticsLabel: items[i].label,
                  style: itemStyle(items[i]),
                ),
                if (items[i].icon != null && items[i].iconAfter)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: PSpacing.x0_5),
                      child: icon(items[i]),
                    ),
                  ),
                if (i < items.length - 1)
                  TextSpan(text: tagGroupSeparator, style: separatorStyle),
              ],
            ],
          ),
          style: m.style,
        ),
      );
    } else {
      body = _TruncateRow(
        items: items,
        style: m.style,
        iconSize: m.icon,
        separatorStyle: separatorStyle,
        itemStyle: itemStyle,
        iconColor: (item) => itemStyle(item).color!,
      );
    }

    return Semantics(
      container: true,
      label: items.map((i) => i.srLabel ?? i.label).join(', '),
      child: ExcludeSemantics(child: body),
    );
  }
}

/// 줄어드는 항목의 글 칸 최소 폭 배율 — 첫 글자 + "…" 가 남는 2.1em(글자 크기 · 글자 설정을 따른다).
@visibleForTesting
const double kTagGroupLabelMinEm = 2.1;

/// 글자(자소 군집) 수 — 두 글자 이하 항목은 최소 폭을 두지 않는다(글 폭 그대로).
int _graphemeCount(String text) => text.trim().characters.length;

/// truncate 의 줄 나눔 — 항목 범위 (처음, 끝 빼고) 들. 줄 나눔 칸은 이어진 이름 항목(shrink ≥ 1) 묶음 하나, 줄지 않는 항목
/// (shrink 0) 하나씩이다 — 웹 레시피의 RUN · FIXED(flex-wrap). 칸 사이에서만 줄을 바꾸고, 이름 묶음은 최소 폭([min] — 첫 글자 +
/// "…")으로 재므로 긴 이름은 통째로 넘어가기 전에 먼저 줄어든다. 한 줄에 들어가는 데까지 칸을 담고(뒤에 항목이 남는 줄은 끝에
/// 구분 하나를 더 잰다 — 구분은 앞 항목에 붙어 줄 끝에 남는다), 칸 하나로도 넘치면 그 칸만 한 줄에 둔다(그 줄은 잘린다 — 이름
/// 묶음일 때만 생긴다). 다 들어가면 한 줄이다(넘기지 않던 때와 같다).
@visibleForTesting
List<(int, int)> tagGroupTruncateLines({
  required List<int> shrinks,
  required List<double> min,
  required double separator,
  required double maxWidth,
}) {
  final n = shrinks.length;
  if (n == 0) return const [(0, 0)];
  final lines = <(int, int)>[];
  var start = 0;
  while (start < n) {
    bool fits(int end) {
      var used = separator * (end - start - 1 + (end < n ? 1 : 0));
      for (var i = start; i < end; i++) {
        used += min[i];
      }
      return used <= maxWidth + 0.001;
    }

    int? best;
    int? first;
    for (var end = start + 1; end <= n; end++) {
      // 칸 경계 — 끝 · 줄지 않는 항목 앞 · 이름 묶음이 시작하는 자리(줄지 않는 항목 뒤)
      if (end < n && shrinks[end] > 0 && shrinks[end - 1] > 0) continue;
      first ??= end;
      if (fits(end)) best = end;
    }
    final end = best ?? first!;
    lines.add((start, end));
    start = end;
  }
  return lines;
}

/// truncate — 한 줄. 넘친 폭을 줄어드는 항목에 '글 폭 × shrink' 비율로 나눠 함께 줄인다(차례대로가 아니다). 줄어드는 항목도
/// 첫 글자 + "…" 까지만 준다(최소 폭 = 2.1em + 아이콘 + 사이 2, 두 글자 이하는 글 폭 그대로). 구분은 줄지 않는다. 폭이 모자라지
/// 않으면 글만큼이다.
///
/// 줄어드는 항목이 모두 최소 폭이어도 넘치면 들어가지 못한 항목을 **항목째 다음 줄로 넘긴다**(tag-group.md · groo-design#344).
/// 줄 나눔 칸은 이어진 이름 항목 묶음 하나 · 줄지 않는 항목(shrink 0 — 금액 · 시각 · 분류 값) 하나씩이고([tagGroupTruncateLines]),
/// 줄어든 폭으로 재 한 줄에 들어가는 데까지 담는다. 구분은 앞 항목에 붙어 줄 끝에 남는다. 넘긴 뒤 줄마다 남은 폭으로 다시 나눠
/// 줄이므로 첫 줄 이름은 다시 넓어진다. 이름 묶음만으로 최소 폭에서도 넘치면 그 줄 끝(이름)이 말줄임 없이 잘린다 — 줄지 않는
/// 항목은 잘리지 않는다.
class _TruncateRow extends StatelessWidget {
  const _TruncateRow({
    required this.items,
    required this.style,
    required this.iconSize,
    required this.separatorStyle,
    required this.itemStyle,
    required this.iconColor,
  });

  final List<PTag> items;
  final TextStyle style;
  final double iconSize;
  final TextStyle separatorStyle;
  final TextStyle Function(PTag) itemStyle;
  final Color Function(PTag) iconColor;

  double _textWidth(BuildContext context, String text, TextStyle s) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: s),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    // 소수 폭에 걸려 "…" 가 붙지 않게 올림한다
    return w.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        final separator = _textWidth(
          context,
          tagGroupSeparator,
          separatorStyle,
        );
        final base = <double>[];
        final min = <double>[];
        for (final item in items) {
          final text = _textWidth(context, item.label, itemStyle(item));
          final icon = item.icon != null ? iconSize + PSpacing.x0_5 : 0.0;
          final natural = text + icon;
          base.add(natural);
          final shrinkable = item.shrink > 0 && _graphemeCount(item.label) > 2;
          final floor =
              scaler.scale(style.fontSize!) * kTagGroupLabelMinEm + icon;
          min.add(shrinkable ? math.min(natural, floor) : natural);
        }
        final lines = tagGroupTruncateLines(
          shrinks: [for (final item in items) item.shrink],
          min: min,
          separator: separator,
          maxWidth: box.maxWidth,
        );
        Widget line((int, int) range) => _line(
          range.$1,
          range.$2,
          base: base,
          min: min,
          separator: separator,
          maxWidth: box.maxWidth,
        );
        if (lines.length == 1) return line(lines.single);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final range in lines) line(range)],
        );
      },
    );
  }

  /// 한 줄 — 항목 [from] ~ [to](끝 빼고). 뒤에 항목이 더 있으면 구분을 줄 끝에 붙인다.
  Widget _line(
    int from,
    int to, {
    required List<double> base,
    required List<double> min,
    required double separator,
    required double maxWidth,
  }) {
    final trailing = to < items.length;
    final count = to - from;
    final separators = separator * (count - 1 + (trailing ? 1 : 0));
    final lineBase = base.sublist(from, to);
    final natural = lineBase.fold<double>(0, (a, b) => a + b) + separators;
    var widths = [...lineBase];
    var clipped = false;
    if (maxWidth.isFinite && natural > maxWidth + 0.001) {
      widths = _shrink(
        [for (var i = from; i < to; i++) items[i].shrink],
        lineBase,
        min.sublist(from, to),
        maxWidth - separators,
      );
      final total = widths.fold<double>(0, (a, b) => a + b) + separators;
      clipped = total > maxWidth + 0.001;
    }
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          _item(items[from + i], widths[i]),
          if (i < count - 1 || trailing)
            Text(tagGroupSeparator, softWrap: false, style: separatorStyle),
        ],
      ],
    );
    if (!clipped) return row;
    return ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minWidth: 0,
        maxWidth: widths.fold<double>(0, (a, b) => a + b) + separators,
        fit: OverflowBoxFit.deferToChild,
        child: row,
      ),
    );
  }

  /// CSS flex-shrink — 넘친 폭을 줄어드는 항목에 (글 폭 × shrink) 비율로 나눈다. 최소 폭에 닿은 항목은 거기서 멈추고 나머지가
  /// 다시 나눈다.
  List<double> _shrink(
    List<int> shrinks,
    List<double> base,
    List<double> min,
    double available,
  ) {
    final result = [...base];
    final frozen = List<bool>.generate(
      base.length,
      (i) => shrinks[i] <= 0 || min[i] >= base[i],
    );
    while (true) {
      final used = result.fold<double>(0, (a, b) => a + b);
      final over = used - available;
      if (over <= 0.001) break;
      var weight = 0.0;
      for (var i = 0; i < base.length; i++) {
        if (!frozen[i]) weight += shrinks[i] * base[i];
      }
      if (weight == 0) break;
      var hit = false;
      for (var i = 0; i < base.length; i++) {
        if (frozen[i]) continue;
        final target = result[i] - over * shrinks[i] * base[i] / weight;
        if (target < min[i]) {
          result[i] = min[i];
          frozen[i] = true;
          hit = true;
        } else {
          result[i] = target;
        }
      }
      if (!hit) break;
    }
    return result;
  }

  Widget _item(PTag item, double width) {
    final text = Text(
      item.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: itemStyle(item),
    );
    Widget icon() => Icon(item.icon, size: iconSize, color: iconColor(item));
    return SizedBox(
      width: width,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: PSpacing.x0_5,
        children: [
          if (item.icon != null && !item.iconAfter) icon(),
          Flexible(child: text),
          if (item.icon != null && item.iconAfter) icon(),
        ],
      ),
    );
  }
}
