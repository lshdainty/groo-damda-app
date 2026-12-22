// 아이콘 찾기 — "·" 가 든 이름("국 · 찌개")은 띄어쓰기 · U+00A0 · 붙인 꼴 어느 것으로도 걸린다(웹 #796 icon-picker.test 의 앱 짝).
// 화면 문구는 구분을 앞 낱말에 붙인 U+00A0 꼴("국\u00a0· 찌개" — groo-design #326)이라, 이름을 그대로 옮겨 붙여 찾을 수 있다.
// 찾기의 공백 빼기(\s)는 U+00A0 도 뺀다. "·" 는 공백이 아니라 빼지 않는다 — "국 찌개" 는 걸리지 않는다(icon-picker.md "공백을 뺀
// 뒤 부분 일치", 디자인시스템 판정).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/icon_picker/category_icons.dart';

void main() {
  final ko = PCategoryIconLabels(lookupAppLocalizations(const Locale('ko')));

  test('"·" 가 든 이름은 세 꼴 모두로 찾는다 — 로케일 문구 · 표 둘 다', () {
    for (final q in ['국·찌개', '국 · 찌개', '국\u00a0· 찌개']) {
      expect(
        [for (final i in searchCategoryIcons(q, ko)) i.id],
        contains('soup'),
        reason: q,
      );
      expect(
        [for (final i in searchCategoryIcons(q)) i.id],
        contains('soup'),
        reason: '표 · $q',
      );
    }
    expect([
      for (final i in searchCategoryIcons('국 찌개', ko)) i.id,
    ], isNot(contains('soup')));
  });
}
