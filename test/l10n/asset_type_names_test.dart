// 자산 유형 이름 — 규칙 ①(같은 것은 한 이름, 사용자 결정 2026-12-16).
// 웹 · 앱이 같은 표(유형 → ko/en)를 쓴다. 웹 tests/asset-type-names.test.ts 의 TYPE_NAMES · SUB_KIND_NAMES 와 같은 표다 —
// 한쪽을 바꾸면 다른 쪽도 같이 바꾼다.
// 자산 화면 · 추가/수정 폼 · 필터 · 내보내기 미리보기 · 낭독이 모두 이 이름을 쓴다(내려받는 파일은 서버 몫이라 밖이다).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_type_meta.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_kind.dart';
import 'package:groo_damda_app/features/export/presentation/export_cell.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// 유형 → (ko, en). 마이너스 통장은 따로 된 유형이 아니라 잔액이 음수인 BANK_ACCOUNT 다.
const _typeNames = <String, (String, String)>{
  'BANK_ACCOUNT': ('입출금', 'Checking'),
  'SAVINGS': ('예적금', 'Savings'),
  'CASH': ('현금', 'Cash'),
  'CREDIT_CARD': ('신용카드', 'Credit card'),
  'CHECK_CARD': ('체크카드', 'Check card'),
  'INVESTMENT': ('투자', 'Investment'),
  'LOAN': ('대출', 'Loan'),
  'OVERDRAFT': ('마이너스 통장', 'Overdraft account'),
};

/// 계좌 하위 종류 — 예금 · 적금은 둘 다 SAVINGS 다. 적금 en 은 "Installment savings"(사용자 결정 2026-12-16) —
/// 상위 유형 "Savings" 와 같은 말을 쓰지 않는다.
const _subKindNames = <AssetKind, (String, String)>{
  AssetKind.deposit: ('예금', 'Deposit'),
  AssetKind.installment: ('적금', 'Installment savings'),
};

/// 폼 종류 중 유형과 같은 이름을 쓰는 것.
const _kindType = <AssetKind, String>{
  AssetKind.checking: 'BANK_ACCOUNT',
  AssetKind.overdraft: 'OVERDRAFT',
  AssetKind.cash: 'CASH',
  AssetKind.loan: 'LOAN',
  AssetKind.credit: 'CREDIT_CARD',
  AssetKind.check: 'CHECK_CARD',
  AssetKind.investment: 'INVESTMENT',
};

Map<String, String> _arb(String lang) {
  final raw =
      jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

void main() {
  for (final lang in ['ko', 'en']) {
    final l = lookupAppLocalizations(Locale(lang));
    String pick((String, String) names) => lang == 'ko' ? names.$1 : names.$2;
    final types = _typeNames.keys.where((t) => t != 'OVERDRAFT');

    test('$lang: 자산 화면 · 필터의 유형 이름(assetTypeLabel)이 표와 같다', () {
      expect(
        {for (final t in types) t: assetTypeLabel(l, t)},
        {for (final t in types) t: pick(_typeNames[t]!)},
      );
      expect(
        assetTypeLabelOf(
          l,
          const Asset(
            rowId: 1,
            assetName: 'x',
            assetType: 'BANK_ACCOUNT',
            balance: -1,
          ),
        ),
        pick(_typeNames['OVERDRAFT']!),
      );
    });

    test('$lang: 내보내기 미리보기 셀의 유형 이름이 표와 같다', () {
      expect(
        {for (final t in types) t: exportCellText(l, 'assetType', t)},
        {for (final t in types) t: pick(_typeNames[t]!)},
      );
    });

    test('$lang: 추가 · 수정 폼의 하위 종류(예금 · 적금) 이름이 표와 같다', () {
      expect(
        {for (final k in _subKindNames.keys) k: k.label(l)},
        {for (final e in _subKindNames.entries) e.key: pick(e.value)},
      );
    });

    test('$lang: 추가 · 수정 폼의 종류 이름 중 유형과 같은 것은 표와 같다', () {
      expect(
        {for (final k in _kindType.keys) k: k.label(l)},
        {for (final e in _kindType.entries) e.key: pick(_typeNames[e.value]!)},
      );
    });
  }

  group('자산 유형 옛 이름이 0 이다', () {
    test('en 문구에 "Bank account" 가 없다', () {
      expect(
        _arb('en').entries
            .where((e) => e.value.toLowerCase().contains('bank account'))
            .map((e) => e.key),
        isEmpty,
      );
    });

    test('유형 이름 키(assetType*)에 단독 "적금" 이 없다', () {
      expect(
        _arb('ko').entries
            .where((e) => e.key.startsWith('assetType') && e.value == '적금')
            .map((e) => e.key),
        isEmpty,
      );
    });

    test(
      '지운 키(assetSubtypeInstallment)가 arb 에 없다 — 뜻이 드러나는 assetSubtypeInstallmentSavings 하나',
      () {
        for (final lang in ['ko', 'en']) {
          expect(_arb(lang).containsKey('assetSubtypeInstallment'), isFalse);
          expect(
            _arb(lang).containsKey('assetSubtypeInstallmentSavings'),
            isTrue,
          );
        }
      },
    );
  });
}
