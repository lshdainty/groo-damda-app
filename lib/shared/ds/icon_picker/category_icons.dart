import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/l10n/ds_l10n.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/category_icons.g.dart';
import 'package:groo_damda_app/shared/icons/lucide_icon_map.dart';

/// 카테고리 아이콘 한 줄(category-icons.yaml 의 entries). 화면에 내는 이름 · 묶음 · 찾는 말은 번역 문구다(icon-picker.md
/// "이름 · 찾는 말은 번역 문구에 둡니다") — [PCategoryIconLabels] 가 지금 로케일의 글을 준다. 표의 한국어([name] · [group] ·
/// [aliases])는 키 · 로케일이 없는 호스트의 기본값이다. 영어 lucide 이름([id])은 저장 값일 뿐 화면에 내지 않는다.
@immutable
class PCategoryIcon {
  const PCategoryIcon({
    required this.id,
    required this.group,
    required this.name,
    required this.aliases,
    this.lucideAliases = const [],
  });

  /// 스펙 JSON 의 한 줄(`data.entries[i]`)에서 읽는다.
  factory PCategoryIcon.fromJson(Map<String, dynamic> json) => PCategoryIcon(
    id: json['id'] as String,
    group: json['group'] as String,
    name: json['name'] as String,
    aliases: ((json['aliases'] as List?) ?? const []).cast<String>(),
    lucideAliases: ((json['lucideAliases'] as List?) ?? const [])
        .cast<String>(),
  );

  /// lucide 이름(kebab) — 저장 값.
  final String id;

  /// 묶음 — 표의 묶음 이름("식비" · "카페" …). 화면에는 [PCategoryIconLabels.group] 으로 낸다.
  final String group;

  /// 표의 한국어 이름 — 세트 안에서 겹치지 않는다. 화면에는 [PCategoryIconLabels.name] 으로 낸다.
  final String name;

  /// 표의 한국어 찾는 말("월세" → 집) — 찾기는 지금 로케일의 찾는 말([PCategoryIconLabels.aliases])로 한다.
  final List<String> aliases;

  /// 같은 아이콘의 다른 lucide 이름(옛 이름) — 저장 값이 이 이름이어도 이 아이콘을 고른 것으로 본다(서버 시드의 home).
  final List<String> lucideAliases;
}

/// 묶음 하나 — 묶음 차례 · 표 차례 그대로.
@immutable
class PCategoryIconSection {
  const PCategoryIconSection(this.group, this.icons);

  final String group;
  final List<PCategoryIcon> icons;
}

final Map<String, dynamic> _data =
    kCategoryIconsSpec['data'] as Map<String, dynamic>;

/// 기본 아이콘(태그) — 아이콘이 없는 항목 · 새 카테고리의 처음 값.
final String kDefaultCategoryIcon = _data['default'] as String;

/// 묶음 차례.
final List<String> kCategoryIconGroups = (_data['groups'] as List)
    .cast<String>();

/// 세트 — 표 차례 그대로(148개).
final List<PCategoryIcon> kCategoryIcons = [
  for (final e in (_data['entries'] as List))
    PCategoryIcon.fromJson(e as Map<String, dynamic>),
];

/// 묶음마다 아이콘 — 아이콘이 없는 묶음은 두지 않는다.
final List<PCategoryIconSection> kCategoryIconSections = [
  for (final group in kCategoryIconGroups)
    if (kCategoryIcons.any((i) => i.group == group))
      PCategoryIconSection(group, [
        for (final i in kCategoryIcons)
          if (i.group == group) i,
      ]),
];

// 찾는 말 · 표의 글 — 소문자로 바꾸고 공백을 모두 뺀다(웹 · 앱이 같은 규칙으로)
String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'\s+'), '');

// 저장 값 → 세트의 한 줄(id 와 lucideAliases 모두)
final Map<String, PCategoryIcon> _byId = {
  for (final icon in kCategoryIcons) ...{
    icon.id: icon,
    for (final alias in icon.lucideAliases) alias: icon,
  },
};

/// 묶음의 문구 키 — arb `dsCategoryIconGroup` 의 select 케이스. 표의 묶음 이름에는 한국어 문구를 거꾸로 읽어 잇는다(차례와 상관없다).
const List<String> kCategoryIconGroupKeys = [
  'food',
  'cafe',
  'transport',
  'housing',
  'living',
  'shopping',
  'health',
  'finance',
  'leisure',
  'travel',
  'education',
  'occasions',
  'misc',
];

// 표의 묶음 이름 → 문구 키 — 코드에 묶음 이름을 다시 적지 않는다
final Map<String, String> _groupKeyOf = () {
  final ko = lookupAppLocalizations(const Locale('ko'));
  return {
    for (final key in kCategoryIconGroupKeys) ko.dsCategoryIconGroup(key): key,
  };
}();

/// 표의 묶음 이름 → 문구 키(식비 → food). 문구가 없는 묶음이면 null.
String? categoryIconGroupKey(String group) => _groupKeyOf[group];

/// 아이콘 이름 · 찾는 말의 select 케이스 — lucide 이름의 `-` 를 `_` 로(gen-l10n 케이스에는 `-` 가 없다).
String categoryIconCase(String id) => id.replaceAll('-', '_');

// 로케일마다 찾는 글(이름 · 찾는 말 · id) — 표 차례 그대로. 로케일이 없는 호스트는 '' 로 표의 한국어
final Map<String, List<({PCategoryIcon icon, List<String> keys})>> _haystacks =
    {};

/// 지금 로케일의 아이콘 이름 · 묶음 머리 · 찾는 말. 로케일 문구가 없는 호스트(위젯 테스트 · 카탈로그 일부)에서는 표의 한국어다.
/// 문구가 빠진 아이콘(표에 새로 더했는데 arb 를 빠뜨린)도 표의 한국어로 떨어진다 — 빈 글을 내지 않는다.
@immutable
class PCategoryIconLabels {
  const PCategoryIconLabels([this._l]);

  /// 이 자리의 로케일 문구로.
  factory PCategoryIconLabels.of(BuildContext context) =>
      PCategoryIconLabels(dsL(context));

  final AppLocalizations? _l;

  /// 이름 — 칸의 이름(보조 기술 · 툴팁) · 트리거의 값 글("커피" · "Coffee").
  String name(PCategoryIcon icon) {
    final text = _l?.dsCategoryIconName(categoryIconCase(icon.id)) ?? '';
    return text.isEmpty ? icon.name : text;
  }

  /// 묶음 머리("식비" · "Food").
  String group(String group) {
    final key = categoryIconGroupKey(group);
    final text = key == null ? '' : _l?.dsCategoryIconGroup(key) ?? '';
    return text.isEmpty ? group : text;
  }

  /// 찾는 말 — 문구는 쉼표로 나눈다.
  List<String> aliases(PCategoryIcon icon) {
    final text = _l?.dsCategoryIconAliases(categoryIconCase(icon.id)) ?? '';
    if (text.isEmpty) return icon.aliases;
    return [
      for (final alias in text.split(','))
        if (alias.trim().isNotEmpty) alias.trim(),
    ];
  }

  List<({PCategoryIcon icon, List<String> keys})> get _haystack =>
      _haystacks.putIfAbsent(
        _l?.localeName ?? '',
        () => [
          for (final icon in kCategoryIcons)
            (
              icon: icon,
              keys: [
                name(icon),
                ...aliases(icon),
                icon.id,
              ].map(_normalize).toList(),
            ),
        ],
      );
}

/// 저장 값(lucide 이름) → 세트의 한 줄. id 또는 lucideAliases 로 찾고, 세트 밖 · 빈 값이면 null.
PCategoryIcon? findCategoryIcon(String? id) {
  final key = id?.trim() ?? '';
  if (key.isEmpty) return null;
  return _byId[key];
}

/// 찾는 말 → 걸린 아이콘(세트 차례). 지금 로케일([labels])의 이름 · 찾는 말과 id 의 부분 일치 — 소문자로 바꾸고 공백을 뺀 뒤.
/// 다른 로케일의 찾는 말로는 찾지 않는다(걸린 칸 이름에 찾는 말이 보이지 않게 된다). 빈 찾는 말이면 세트 전체.
List<PCategoryIcon> searchCategoryIcons(
  String query, [
  PCategoryIconLabels labels = const PCategoryIconLabels(),
]) {
  final q = _normalize(query);
  if (q.isEmpty) return kCategoryIcons;
  return [
    for (final h in labels._haystack)
      if (h.keys.any((k) => k.contains(q))) h.icon,
  ];
}

/// 세트 안 아이콘의 그림(선 2 · 고른 칸은 선 2.5). 세트 밖 저장 값은 lucide 전체에서 찾고 없으면 태그.
IconData categoryGlyph(String id, {bool bold = false}) {
  final table = bold ? kCategoryIconGlyphsBold : kCategoryIconGlyphs;
  final known = table[id] ?? table[findCategoryIcon(id)?.id];
  if (known != null) return known;
  return lucideByName(id, fallback: table[kDefaultCategoryIcon]!);
}
