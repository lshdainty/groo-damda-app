// 카테고리 아이콘 세트의 번역 문구 — 이름 · 묶음 · 찾는 말이 ko · en 둘 다 있다(icon-picker.md "이름 · 찾는 말은 번역 문구에
// 둡니다"). 한국어 문구는 표(category-icons.yaml → category_icons.g.dart)와 같은 글이어야 한다 — 표에 아이콘을 더하고 arb 를
// 빠뜨리면 여기서 멈춘다. 웹(desk-front i18n/translations.csv 의 ds categoryIcons.*)과 같은 글이다.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/category_icons.dart';

final _hangul = RegExp(r'[ㄱ-ㆎ가-힣]');

/// 표(category-icons.yaml)의 한국어 이름은 " · " 를 보통 띄어쓰기로 잇고, 화면 문구(arb)는 구분 " · " 를 모두 앞 낱말에 붙인
/// U+00A0 꼴로 둔다(groo-design #326 · 사용자 결정 2026-12-21, 웹 icon-picker.i18n.test 와 같다). 표의 이름을 화면 꼴로 옮겨 맞춘다.
String _asShown(String name) => name.split(' · ').join('\u00a0· ');

void main() {
  final ko = PCategoryIconLabels(lookupAppLocalizations(const Locale('ko')));
  final en = PCategoryIconLabels(lookupAppLocalizations(const Locale('en')));
  final enL = lookupAppLocalizations(const Locale('en'));
  final koL = lookupAppLocalizations(const Locale('ko'));

  test('한국어 문구는 표와 같은 글이다 — 이름 · 찾는 말 · 묶음', () {
    for (final icon in kCategoryIcons) {
      expect(
        koL.dsCategoryIconName(categoryIconCase(icon.id)),
        _asShown(icon.name),
        reason: icon.id,
      );
      expect(ko.aliases(icon), icon.aliases, reason: icon.id);
    }
    for (final group in kCategoryIconGroups) {
      expect(categoryIconGroupKey(group), isNotNull, reason: group);
      expect(ko.group(group), group);
    }
    expect(kCategoryIconGroupKeys, hasLength(kCategoryIconGroups.length));
  });

  test('영어 문구가 모두 있고 한글이 없다 — 이름은 세트 안에서 겹치지 않는다', () {
    for (final icon in kCategoryIcons) {
      final name = enL.dsCategoryIconName(categoryIconCase(icon.id));
      final aliases = enL.dsCategoryIconAliases(categoryIconCase(icon.id));
      expect(name, isNotEmpty, reason: icon.id);
      expect(aliases, isNotEmpty, reason: icon.id);
      expect(name, isNot(matches(_hangul)), reason: icon.id);
      expect(aliases, isNot(matches(_hangul)), reason: icon.id);
    }
    for (final key in kCategoryIconGroupKeys) {
      final group = enL.dsCategoryIconGroup(key);
      expect(group, isNotEmpty, reason: key);
      expect(group, isNot(matches(_hangul)), reason: key);
    }
    final names = {for (final i in kCategoryIcons) en.name(i).toLowerCase()};
    expect(names, hasLength(kCategoryIcons.length));
  });

  test('찾기는 지금 로케일의 말로 — en "coffee" · ko "커피"', () {
    expect(
      [for (final i in searchCategoryIcons('coffee', en)) i.id],
      ['coffee', 'bean'],
    );
    expect(searchCategoryIcons('커피', en), isEmpty);
    expect(
      [for (final i in searchCategoryIcons('커피', ko)) i.id],
      ['coffee', 'bean'],
    );
    // 로케일 문구가 없는 호스트는 표의 한국어로 찾는다
    expect([for (final i in searchCategoryIcons('월세')) i.id], ['house']);
  });

  test('로케일 문구가 없으면 표의 한국어', () {
    const none = PCategoryIconLabels();
    final coffee = findCategoryIcon('coffee')!;
    expect(none.name(coffee), '커피');
    expect(none.group(coffee.group), '카페');
    expect(en.name(coffee), 'Coffee');
    expect(en.group(coffee.group), 'Cafe');
  });
}
