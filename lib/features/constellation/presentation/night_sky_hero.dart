import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';

import 'package:groo_damda_app/features/constellation/presentation/sky_colors.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

/// 밤하늘 히어로 — 오늘의 목표 별자리가 별빛만큼 점등.
/// 하늘은 역할 색 그라디언트(01-033 C — 라이트는 짙은 하늘, 다크는 밝은 하늘), 글 · 아이콘은 `fg-neutral-inverted` 하나(웹 NightSkyHero 와 같다).
/// 글은 흐르는 차례로 쌓아 겹치지 않고, 장식(달빛 · 잔별 · 별자리 그림)만 투명도를 남긴다.
class NightSkyHero extends StatelessWidget {
  const NightSkyHero({
    super.key,
    required this.today,
    required this.doneToday,
    this.onOpen,
  });

  final ConstellationToday today;

  /// 오늘 끝낸 할 일 수. `null` 은 할 일 목록을 아직 못 받았다(받는 중 · 실패) — 그때는 "오늘 0건 완료" 로 채우지 않고 그 조각을
  /// 뺀다(content-placeholder.md "숫자 자리를 0 으로 채우지 않는다").
  final int? doneToday;

  /// 카드 전체 · 썸네일을 누르면 — 오늘의 목표 별자리 상세 시트(P2, 10-29 사용자 결정).
  final VoidCallback? onOpen;

  /// 오른쪽 위 별자리 썸네일 한 변.
  static const double thumbSize = 88;

  static const _dimStars = <(double, double)>[
    (5, 18),
    (11, 72),
    (17, 30),
    (22, 84),
    (28, 12),
    (33, 52),
    (38, 88),
    (45, 8),
    (55, 90),
    (62, 10),
    (68, 86),
    (75, 20),
    (83, 78),
    (90, 14),
    (95, 52),
    (8, 48),
    (92, 82),
    (60, 30),
    (20, 58),
    (86, 44),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final lit = today.points < today.goal ? today.points : today.goal;
    final done = today.collected;
    final name = constellationName(today.constellation);

    final doneN = doneToday;
    // 수를 모르면(받는 중 · 실패) 서버가 준 할 일 별빛으로 진행 중인지만 본다
    final progressing = doneN == null
        ? today.todoPoints > 0 || today.memoPoints > 0
        : doneN > 0 || today.memoPoints > 0;
    final caption = done
        ? l.constHeroCaptionDone
        : progressing
        ? [
            if (doneN != null) l.constHeroCaptionProgress(doneN),
            if (today.memoPoints > 0) l.constHeroCaptionMemo(today.memoPoints),
            l.constHeroCaptionRemain(today.goal - lit),
          ].join(metaSeparator)
        : l.constHeroCaptionEmpty;

    // 글 · 아이콘 색은 하나다 — 불투명도로 흐리지 않는다(I-11 8). 장식(달빛 · 잔별 · 별자리 그림)만 투명도를 남긴다.
    final ink = c.fgNeutralInverted;
    final nameStyle = PTypography.t8.copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
    );
    final countStyle = PTypography.t4.copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final smallStyle = PTypography.t3.copyWith(color: ink);

    // 읽는 이름은 단추 하나 — 이름(목표 · 별자리 · 별빛) + 설명(캡션 · 연속 · 보호). 그림 안 글은 한 번 더 읽히지 않게 가린다
    // (keepAll 의 U+2060 도 읽는 글에 안 들어간다). 웹 aria-label + aria-describedby 와 같다.
    return Semantics(
      container: true,
      button: onOpen != null,
      onTap: onOpen,
      label: l.constHeroLabel(name, lit, today.goal),
      hint: [
        caption,
        l.constHeroStreak(today.streak),
        l.constHeroGuardInfo(today.guardCount),
      ].join(', '),
      child: ExcludeSemantics(
        child: _HeroPress(
          onTap: onOpen,
          child: Container(
            key: const ValueKey('night-sky-hero'),
            clipBehavior: Clip.antiAlias,
            constraints: const BoxConstraints(minHeight: 168),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PRounded.r4),
              gradient: skyGradient(c, three: true),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: LayoutBuilder(
                      builder: (context, box) => _Decor(size: box.biggest),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, box) {
                    // 큰 글자 — 왼쪽 글 칸(그림 84 + 사이 12 를 뺀 폭)에 가장 긴 낱말이 들지 않으면 그림을 글 아래 줄 오른쪽 끝으로
                    // 내리고 글이 카드 안 폭을 다 쓴다(판정 18-가 · card.md 머리의 큰 글자 규칙과 같은 판정). 보통 글자는 그대로.
                    final inner = box.maxWidth - 2 * PSpacing.x5;
                    final beside =
                        inner - (thumbSize - PSpacing.x1) - PSpacing.x3;
                    final scaler = MediaQuery.textScalerOf(context);
                    final direction = Directionality.of(context);
                    double widthOf(String text, TextStyle style) {
                      final painter = TextPainter(
                        text: TextSpan(text: text, style: style),
                        textDirection: direction,
                        textScaler: scaler,
                        maxLines: 1,
                      )..layout();
                      final w = painter.width;
                      painter.dispose();
                      return w;
                    }

                    double widestWord(String text, TextStyle style) => text
                        .split(RegExp(r'\s+'))
                        .where((w) => w.isNotEmpty)
                        .fold(0.0, (m, w) => math.max(m, widthOf(w, style)));
                    final title = done ? l.constHeroCollectedBang(name) : name;
                    final titleWords = title.split(RegExp(r'\s+'));
                    // 이름 마지막 낱말은 뒤 ›(사이 2 + 20)와 한 묶음이다
                    const chevronWidth = _kNameChevron + PSpacing.x0_5;
                    final lastWithChevron =
                        widthOf(titleWords.last, nameStyle) + chevronWidth;
                    final count = l.constHeroStarlightCount(lit, today.goal);
                    final longest = [
                      widestWord(l.constHeroTodayTarget, smallStyle),
                      widestWord(title, nameStyle),
                      lastWithChevron,
                      widestWord(count, countStyle),
                    ].reduce(math.max);
                    final stacked = longest > beside;
                    final textWidth = stacked ? inner : beside;
                    // 이름(또는 별빛) 뒤 › — 크기는 글자 배율과 상관없이 20(WidgetSpan 이 자식을 배율만큼 한 번 더
                    // 키우므로 나눠 둔다). 카드가 눌린다는 표시(그림 P2).
                    const chevronBox = PlaceholderDimensions(
                      size: Size(chevronWidth, _kNameChevron),
                      alignment: PlaceholderAlignment.middle,
                    );
                    final chevronSpan = WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: _NameChevron(color: ink),
                    );
                    // 글 칸보다 긴 낱말은 새 줄 맨 앞에서 시작해 칸 끝에서 끊는다("Coma" / "Berenic" / "es ›").
                    String fit(String text) => keepAllFit(
                      text,
                      style: nameStyle,
                      scaler: scaler,
                      maxWidth: textWidth,
                    );
                    // 이음 문자(U+2060)는 › (위젯 조각)를 붙들지 못해, 그냥 두면 › 만 다음 줄 맨 앞에 설 수 있다.
                    final namePainter =
                        TextPainter(
                            text: TextSpan(
                              style: nameStyle,
                              children: [
                                TextSpan(text: fit(title)),
                                chevronSpan,
                              ],
                            ),
                            textDirection: direction,
                            textScaler: scaler,
                          )
                          ..setPlaceholderDimensions(const [chevronBox])
                          ..layout(maxWidth: textWidth);
                    final chevronAlone =
                        namePainter.inlinePlaceholderBoxes!.single.left < 0.5;
                    namePainter.dispose();
                    // › 의 자리(웹과 같은 순서) — ① 이름 마지막 줄에 자리가 남으면 그 줄 끝(낱말이 끊긴 이름도 같다),
                    // ② 안 남으면 마지막 낱말을 › 와 함께 다음 줄로, 둘이 한 줄에 들 때만("Triangulum" / "Australe ›"),
                    // ③ 그것도 안 되면 별빛 줄 끝("오리온자리" / "3/5 별빛 ›").
                    final wordDrops =
                        chevronAlone &&
                        titleWords.length > 1 &&
                        lastWithChevron <= textWidth;
                    final chevronAfterCount = chevronAlone && !wordDrops;
                    final nameSpan = TextSpan(
                      text: wordDrops
                          ? '${fit(titleWords.take(titleWords.length - 1).join(' '))}\n${keepAll(titleWords.last)}'
                          : fit(title),
                      semanticsLabel: title,
                    );
                    // 별빛 개수 덩어리는 한 줄에 들 때만 묶는다
                    final bundleFits =
                        widthOf(count, countStyle) +
                            (chevronAfterCount ? chevronWidth : 0) <=
                        textWidth;
                    // › 까지 안 들면 띄어쓰기에서 줄을 바꿔 › 를 마지막 낱말 옆에 둔다 — 저절로 넘기면 › 만 떨어진다.
                    final countText = keepAll(
                      bundleFits
                          ? count.replaceAll(' ', '\u00A0')
                          : chevronAfterCount
                          ? count.replaceAll(' ', '\n')
                          : count,
                    );
                    // 별빛 개수 자리(웹과 같은 조건, 글자 크기와 상관없다) — 이름 전체 + › + 별빛이 한 줄에 들면 이름 옆,
                    // 안 들면 아랫줄. 이름이 두 줄이 되면 끝줄 옆에 자리가 남아도 아랫줄이다.
                    final linePainter =
                        TextPainter(
                            text: TextSpan(
                              style: nameStyle,
                              children: [
                                nameSpan,
                                chevronSpan,
                                TextSpan(
                                  text: ' $countText',
                                  style: countStyle,
                                ),
                              ],
                            ),
                            textDirection: direction,
                            textScaler: scaler,
                          )
                          ..setPlaceholderDimensions(const [chevronBox])
                          ..layout(maxWidth: textWidth);
                    final oneLine =
                        linePainter.computeLineMetrics().length == 1;
                    linePainter.dispose();
                    final textColumn = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          keepAll(l.constHeroTodayTarget),
                          semanticsLabel: l.constHeroTodayTarget,
                          style: smallStyle,
                        ),
                        const SizedBox(height: PSpacing.x0_5),
                        Text.rich(
                          TextSpan(
                            children: [
                              nameSpan,
                              if (!chevronAfterCount) chevronSpan,
                              TextSpan(
                                // 개수 · 낱말은 한 덩어리 — 한 줄에 안 들 때만 띄어쓰기에서 넘긴다("3/5" / "starlight" — 판정 18-가)
                                text: '${oneLine ? ' ' : '\n'}$countText',
                                semanticsLabel: ' $count',
                                style: countStyle,
                              ),
                              // 별빛 글의 줄 가운데에 선다(이름 글자 크기로 맞추면 위로 뜬다)
                              if (chevronAfterCount)
                                TextSpan(
                                  style: countStyle,
                                  children: [chevronSpan],
                                ),
                            ],
                          ),
                          style: nameStyle,
                        ),
                      ],
                    );
                    // 별자리 썸네일 88 — 켠 별 밝게 · 남은 별 고리, 오른쪽 위(안 여백에서 −4). 자리는 84 만 잡고
                    // 위 · 오른쪽 4 는 자리 밖으로 나간다(웹 -mr-x1 -mt-x1 과 같게 — 글과 12, 카드 208).
                    // 보조 기술에는 숨긴다(카드 이름이 읽는다).
                    final thumbBox = ExcludeSemantics(
                      child: SizedBox(
                        width: thumbSize - PSpacing.x1,
                        height: thumbSize - PSpacing.x1,
                        child: OverflowBox(
                          alignment: Alignment.bottomLeft,
                          minWidth: thumbSize,
                          maxWidth: thumbSize,
                          minHeight: thumbSize,
                          maxHeight: thumbSize,
                          child: SizedBox(
                            key: const ValueKey('night-sky-thumb'),
                            width: thumbSize,
                            height: thumbSize,
                            child: CustomPaint(
                              painter: _HeroFigurePainter(
                                colors: c,
                                map: today.constellation.starMap,
                                lit: lit,
                                done: done,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                    return Padding(
                      padding: const EdgeInsets.all(PSpacing.x5),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 168 - 2 * PSpacing.x5,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (stacked) ...[
                                textColumn,
                                const SizedBox(height: PSpacing.x3),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: thumbBox,
                                ),
                              ] else
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: textColumn),
                                    const SizedBox(width: PSpacing.x3),
                                    thumbBox,
                                  ],
                                ),
                              const Spacer(),
                              const SizedBox(height: PSpacing.x4),
                              Text(
                                keepAll(caption),
                                semanticsLabel: caption,
                                style: smallStyle,
                              ),
                              const SizedBox(height: PSpacing.x2),
                              Wrap(
                                spacing: PSpacing.x3,
                                runSpacing: PSpacing.x1_5,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _Meta(
                                    icon: LucideIcons.sparkles,
                                    text: l.constHeroStreak(today.streak),
                                    style: smallStyle.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  _Meta(
                                    icon: LucideIcons.cloud,
                                    text: l.constHeroGuardInfo(
                                      today.guardCount,
                                    ),
                                    style: smallStyle,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 아이콘 14 + 사이 4 + 글 — 연속 관측 · 보호 한 조각.
class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, required this.style});
  final IconData icon;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    // 글이 두 줄이 되어도 아이콘은 첫 줄 가운데 — 글자 배율을 곱한 첫 줄 높이에서 아이콘 14 를 뺀 절반(보통 글자는 2).
    final firstLine =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final iconTop = math.max(0.0, (firstLine - PSpacing.x3_5) / 2);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: iconTop),
          child: Icon(icon, size: PSpacing.x3_5, color: style.color),
        ),
        const SizedBox(width: PSpacing.x1),
        Flexible(
          child: Text(keepAll(text), semanticsLabel: text, style: style),
        ),
      ],
    );
  }
}

/// 장식 층 — 달빛 · 잔별(보조 기술에 숨김, 투명도 남김). 별자리 그림은 배경이 아니라 오른쪽 위 썸네일이다.
class _Decor extends StatelessWidget {
  const _Decor({required this.size});
  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: -40,
          right: -20,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [skyInk(c, 0x29), Colors.transparent],
                stops: const [0, 0.65],
              ),
            ),
          ),
        ),
        for (var i = 0; i < NightSkyHero._dimStars.length; i++)
          Positioned(
            left: size.width * NightSkyHero._dimStars[i].$1 / 100,
            top: size.height * NightSkyHero._dimStars[i].$2 / 100,
            child: Container(
              width: i % 3 == 0 ? 2.5 : 1.5,
              height: i % 3 == 0 ? 2.5 : 1.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: skyInk(c, 0x52),
              ),
            ),
          ),
      ],
    );
  }
}

/// 히어로 썸네일 figure — 점등 별(글로우)과 점선/실선 연결, 꺼진 별은 고리. 정비율.
class _HeroFigurePainter extends CustomPainter {
  _HeroFigurePainter({
    required this.map,
    required this.lit,
    required this.done,
    required this.colors,
  });

  final PColors colors;

  final StarMapData map;
  final int lit;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    // 썸네일은 정비율 — 0~100 좌표를 짧은 변에 맞춰 가운데에 놓는다.
    final unit = size.shortestSide / 100;
    final ox = (size.width - 100 * unit) / 2;
    final oy = (size.height - 100 * unit) / 2;
    Offset at(List<double> p) => Offset(ox + p[0] * unit, oy + p[1] * unit);

    final lineColor = done ? skyInk(colors, 0xD9) : skyInk(colors, 0x80);
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;

    for (final e in map.edges) {
      if (e.length < 2) continue;
      final a = e[0];
      final b = e[1];
      if (a >= lit || b >= lit || a >= map.pts.length || b >= map.pts.length) {
        continue;
      }
      if (done) {
        canvas.drawLine(at(map.pts[a]), at(map.pts[b]), linePaint);
      } else {
        _drawDashedLine(canvas, at(map.pts[a]), at(map.pts[b]), linePaint);
      }
    }

    final glowPaint = Paint()
      ..color = skyInk(colors, done ? 0xCC : 0x8C)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, done ? 7 : 4.5);
    final onPaint = Paint()..color = skyInk(colors, 0xFF);
    final offPaint = Paint()
      ..color = skyInk(colors, 0x73)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // 썸네일은 점 크기가 고정이다 — 켠 별 r 2.5 · 고리 r 1.8(그림 values.md)
    const rOn = 2.5;
    const rOff = 1.8;
    for (var i = 0; i < map.pts.length; i++) {
      final c = at(map.pts[i]);
      if (i < lit) {
        canvas.drawCircle(c, rOn * 1.7, glowPaint);
        canvas.drawCircle(c, rOn, onPaint);
      } else {
        canvas.drawCircle(c, rOff, offPaint);
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 3.0;
    const gap = 4.0;
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final end = (d + dash) < total ? d + dash : total;
      canvas.drawLine(a + dir * d, a + dir * end, paint);
      d += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_HeroFigurePainter old) =>
      old.map != map ||
      old.lit != lit ||
      old.done != done ||
      old.colors != colors;
}

/// 하늘 카드 이름 뒤 › — 20 · 앞 2. 글 흐름 안 [WidgetSpan] 이라 글자 배율이 한 번 더 곱해지므로 나눠 눈에 보이는 크기를 20 으로 둔다.
/// 이름 뒤 › 크기 — 글자 배율과 상관없이 20.
const double _kNameChevron = 20;

class _NameChevron extends StatelessWidget {
  const _NameChevron({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final k = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: EdgeInsets.only(left: PSpacing.x0_5 / k),
      child: Icon(
        LucideIcons.chevronRight,
        size: _kNameChevron / k,
        color: color,
      ),
    );
  }
}

/// 하늘 카드 누름 — card.yaml hero 규칙: 그라디언트 면에는 색 짝이 없어 눌린 동안 2px 거리 축소만(모션 줄이기면 안 한다).
class _HeroPress extends StatefulWidget {
  const _HeroPress({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_HeroPress> createState() => _HeroPressState();
}

class _HeroPressState extends State<_HeroPress> {
  bool _pressed = false;
  double _basis = 24;

  void _set(bool v) {
    if (_pressed == v) return;
    if (v) {
      final size = context.size;
      if (size != null) _basis = cardPressBasis(size);
    }
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      child: AnimatedScale(
        scale: _pressed && !reduce ? (_basis - 2) / _basis : 1,
        duration: PDuration.pressedScale,
        curve: PEasing.pressedScale,
        child: widget.child,
      ),
    );
  }
}
