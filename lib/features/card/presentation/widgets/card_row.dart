import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/presentation/card_format.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/image_frame/p_card_art.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 카드 그림 — 서버 그림이 있으면 그림, 없으면 카드사 색 면(기관 색 표) · 모르는 카드사는 대체 그림(I-20 E 32).
/// 그림 주소 → 이미지 공급자는 한 자리에서만 만든다(렌더 하네스가 이 자리로 합성 그림을 넣는다).
ImageProvider? cardImageProvider(String? url) =>
    url != null && url.isNotEmpty ? NetworkImage(url) : null;

/// 카드 줄(I-20 E 32) — ds List 누르는 줄 + 앞 카드 그림 56, 위 맞춤. 제목은 카드 이름(줄바꿈, 말줄임 없음), 설명 두 줄은
/// Tag Group t3: "{카드사} · {신용|체크} · {혜택 유형}"(한 줄 말줄임 — 카드사만 줄고 분류 값은 그대로) / "{연회비} · {실적}"
/// (줄바꿈 — [_AmountLine]).
/// 단종은 흐리지 않고 뒤 Badge `weak` `neutral` "단종". 화살표 없음 — 줄은 시트를 연다.
class CardRow extends StatelessWidget {
  const CardRow({super.key, required this.card, required this.onTap});

  final CardCatalogSummary card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hasIssuer = decodeHtml(card.company?.name).trim().isNotEmpty;
    return PListButtonItem(
      align: PListAlign.top,
      onTap: onTap,
      prefix: PCardArt(
        width: 56,
        issuer: decodeHtml(card.company?.name),
        name: decodeHtml(card.cardName),
        image: cardImageProvider(card.imgUrl),
      ),
      title: decodeHtml(card.cardName),
      detailChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PTagGroup(
            size: PTagGroupSize.t3,
            overflow: PTagGroupOverflow.truncate,
            items: [
              // 카드사 이름만 줄인다 — 카드 종류(신용 · 체크) · 혜택 유형(마일리지 · 할인 · 적립)은 짧은 분류 값이라
              // 줄지 않는다(tag-group.md "말줄임으로 줄이는 것은 이름 항목뿐"). 카드사가 없으면 앞이 분류 값이다
              for (final (i, x) in cardMetaParts(l, card).indexed)
                PTag(x, shrink: i == 0 && hasIssuer ? 1 : 0),
            ],
          ),
          _AmountLine(
            fee: annualFeeRowText(l, card.annualFee),
            performance: performanceRowText(l, card.performance),
          ),
        ],
      ),
      suffix: card.isDiscontinued == 'Y'
          ? PBadge(label: l.assetDiscontinued)
          : null,
    );
  }
}

/// 금액 줄(연회비 · 실적) — ds Tag Group(줄바꿈). 구분 " · " 는 Tag Group 의 것이다 — 앞 항목 끝 낱말에 붙어 줄 끝에 남고
/// (groo-design #325 · #326), 흐린 fg-disabled · 읽는 글 ", " 를 지닌다(tag-group.md). 금액이 든 항목은 항목째 다음 줄로 넘긴다
/// (DESIGN 03-D). 연회비는 줄 첫머리에서 시작해 넘길 일이 없으니 글 그대로 두고, 실적은 끝 항목이라 상자([joinBox] — 웹
/// `inline-block`)로 묶어 통째로 넘긴다. 항목 하나가 줄보다 길 때만 그 안에서 띄어쓰기 → 쉼표 뒤 차례로 꺾는다(웹 #796).
class _AmountLine extends StatelessWidget {
  const _AmountLine({required this.fee, required this.performance});

  final String fee;
  final String performance;

  @override
  Widget build(BuildContext context) => PTagGroup(
    size: PTagGroupSize.t3,
    items: [
      PTag(fee),
      PTag(joinBox(performance), srLabel: performance),
    ],
  );
}
