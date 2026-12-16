// 반복이 지운 계좌를 가리킬 때 — 알리기(상세 "삭제됨" 배지 · 수정 폼 "다시 골라주세요").
//
// 계좌를 지워도 반복은 그 계좌를 가리킨 채 남았다(dev r12 반복 57 ~ 60). 상세는 지운 이름을 그대로 보여 멀쩡해 보였고,
// 수정 폼은 그 칸을 말없이 비워 "선택" 으로만 보였다 — 왜 비었는지 알 수 없었다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/data/recurring_repository.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_detail_sheet.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_form.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_format.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_schedule.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';

import 'recurring_test_support.dart';

const _bank = Asset(
  rowId: 7,
  assetName: '생활비',
  assetType: 'BANK_ACCOUNT',
  institution: '신한',
);
const _savings = Asset(
  rowId: 8,
  assetName: '청약',
  assetType: 'SAVINGS',
  institution: '신한',
);

const _deletedNotice = '삭제된 계좌예요. 다시 골라주세요.';

/// 지운 계좌(163)로 보내는 지출 반복 — 이름은 그대로 실려 온다.
final _expenseOnDeleted = rec(
  57,
  '통신비',
  55000,
).copyWith(assetRowId: 163, assetName: '옛 통장', assetDeleted: true);

/// 받는 계좌(165)를 지운 이체 반복.
final _transferToDeleted = rec(58, '적금 넣기', 100000, type: 'TRANSFER').copyWith(
  assetRowId: 7,
  assetName: '생활비',
  toAssetRowId: 165,
  toAssetName: '옛 적금',
  toAssetDeleted: true,
);

class _Repo extends RecurringRepository {
  _Repo(this.items) : super(Dio());
  final List<RecurringTransaction> items;

  @override
  Future<List<RecurringTransaction>> list({
    bool? upcoming,
    int? limit,
    bool silent = false,
  }) async => items;
}

Finder _badgeIn(String rowKey) => find.descendant(
  of: find.byKey(ValueKey('recurring-detail-$rowKey')),
  matching: find.byWidgetPredicate(
    (w) =>
        w is PBadge &&
        w.label == '삭제됨' &&
        w.tone == PBadgeTone.warning &&
        w.variant == PBadgeVariant.weak &&
        w.size == PBadgeSize.medium,
  ),
);

Future<void> _openDetail(WidgetTester tester, RecurringTransaction r) async {
  await pumpApp(
    tester,
    Scaffold(
      body: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showRecurringDetailSheet(ctx, rowId: r.rowId),
          child: const Text('open'),
        ),
      ),
    ),
    [
      recurringRepositoryProvider.overrideWith((ref) async => _Repo([r])),
      categoriesProvider.overrideWith((ref) async => const []),
    ],
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _openEdit(WidgetTester tester, RecurringTransaction r) async {
  await pumpApp(
    tester,
    Scaffold(
      body: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => showRecurringFormSheet(ctx, recurring: r),
          child: const Text('open'),
        ),
      ),
    ),
    [
      recurringRepositoryProvider.overrideWith((ref) async => _Repo([r])),
      recurringListProvider.overrideWith((ref) async => [r]),
      categoriesProvider.overrideWith((ref) async => const []),
      // 지운 계좌는 목록에 없다
      assetsProvider.overrideWith((ref) async => [_bank, _savings]),
    ],
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('응답', () {
    test('지움 여부가 없으면(옛 서버) false 로 읽는다', () {
      final r = RecurringTransaction.fromJson({
        'rowId': 1,
        'expenseType': 'EXPENSE',
        'frequency': 'MONTHLY',
      });
      expect(r.assetDeleted, isFalse);
      expect(r.toAssetDeleted, isFalse);
    });

    test('계좌별 지움 여부를 읽는다', () {
      final r = RecurringTransaction.fromJson({
        'rowId': 1,
        'expenseType': 'TRANSFER',
        'frequency': 'MONTHLY',
        'assetDeleted': false,
        'toAssetDeleted': true,
      });
      expect(r.assetDeleted, isFalse);
      expect(r.toAssetDeleted, isTrue);
    });
  });

  group('상세 — 지운 계좌 이름 옆에 "삭제됨"', () {
    testWidgets('지출의 계좌 줄', (tester) async {
      await _openDetail(tester, _expenseOnDeleted);
      expect(plain('옛 통장'), findsOneWidget);
      expect(_badgeIn('asset'), findsOneWidget);
    });

    testWidgets('이체는 지운 쪽(받는 계좌)에만', (tester) async {
      await _openDetail(tester, _transferToDeleted);
      expect(_badgeIn('to'), findsOneWidget);
      expect(_badgeIn('from'), findsNothing);
    });

    testWidgets('지운 계좌가 없으면 배지도 없다', (tester) async {
      await _openDetail(tester, rec(59, '관리비', 1000));
      expect(
        find.byWidgetPredicate((w) => w is PBadge && w.label == '삭제됨'),
        findsNothing,
      );
    });
  });

  group('수정 폼 — 열자마자 칸 자리에 "다시 골라주세요"', () {
    testWidgets('이체 받는 계좌 — 다른 계좌를 고르면 걷힌다', (tester) async {
      await _openEdit(tester, _transferToDeleted);
      // 저장을 누르기 전부터 보인다 — 왜 비었는지 알려야 한다
      expect(plain(_deletedNotice), findsOneWidget);
      // 보내는 계좌는 멀쩡하다 — 그대로 채워져 있다
      expect(plain('생활비'), findsWidgets);

      await tester.tap(plain('받는 계좌').last);
      await tester.pumpAndSettle();
      await tester.tap(plain('청약').last);
      await tester.pumpAndSettle();
      expect(plain(_deletedNotice), findsNothing);
    });

    testWidgets('지출 계좌 — 다시 고르면 걷힌다', (tester) async {
      await _openEdit(tester, _expenseOnDeleted);
      expect(plain(_deletedNotice), findsOneWidget);
      // 지운 이름을 칸에 남기지 않는다
      expect(plain('옛 통장'), findsNothing);

      await tester.tap(plain('계좌 · 카드').last);
      await tester.pumpAndSettle();
      await tester.tap(plain('생활비').last);
      await tester.pumpAndSettle();
      expect(plain(_deletedNotice), findsNothing);
    });

    testWidgets('지운 계좌가 없으면 안내도 없다', (tester) async {
      await _openEdit(tester, rec(59, '관리비', 1000).copyWith(assetRowId: 7));
      expect(plain(_deletedNotice), findsNothing);
    });
  });

  // QA254 — 켜 둔 반복이 지운 계좌를 가리키면 서버가 실행하지 않아 다음 날짜가 지난 날로 멈춰 있다. 그 날짜를 "다음 실행" 으로
  // 보이지 않는다 — 상세 문장은 주기 · 끝까지만, "다음 예정일" 묶음은 없고, 목록 줄 설명은 "다음 {날짜}" 없이 주기부터.
  group('지운 계좌에 막힌 반복 — 지난 날짜를 다음 실행으로 보이지 않는다', () {
    String sentenceOf(WidgetTester tester) => find
        .byType(RichText)
        .evaluate()
        .map((e) => plainOf((e.widget as RichText).text.toPlainText()))
        .firstWhere((t) => t.startsWith('매월 '), orElse: () => '');

    for (final (what, r) in [
      ('보내는 계좌', _expenseOnDeleted),
      ('받는 계좌', _transferToDeleted),
    ]) {
      testWidgets('상세 · $what 지움 — "다음은" · 다음 예정일이 없다', (tester) async {
        await _openDetail(tester, r.copyWith(nextExecutionDate: '2026-10-25'));
        final sentence = sentenceOf(tester);
        expect(sentence, startsWith('매월 25일'));
        expect(sentence, isNot(contains('다음은')));
        expect(plain('다음 예정일'), findsNothing);
      });

      test('목록 줄 · $what 지움 — "다음 {날짜}" 조각이 없다', () {
        final l = lookupAppLocalizations(const Locale('ko'));
        final parts = recRowDetailParts(l, r);
        expect(parts.any((p) => p.startsWith('다음')), isFalse);
        expect(parts.first, startsWith('매월'));
      });
    }

    testWidgets('지우지 않은 계좌 · 켜 둠 — 그대로 "다음은" · 다음 예정일', (tester) async {
      await _openDetail(tester, rec(59, '관리비', 1000));
      expect(sentenceOf(tester), contains('다음은'));
      expect(plain('다음 예정일'), findsOneWidget);
    });

    test('쉬는 중 · 끝남은 막힘이 아니다', () {
      expect(isBlockedByDeletedAsset(_expenseOnDeleted), isTrue);
      expect(
        isBlockedByDeletedAsset(_expenseOnDeleted.copyWith(isActive: 'N')),
        isFalse,
      );
      expect(
        isBlockedByDeletedAsset(
          _expenseOnDeleted.copyWith(maxOccurrences: 9, executedCount: 9),
        ),
        isFalse,
      );
      expect(isBlockedByDeletedAsset(rec(59, '관리비', 1000)), isFalse);
    });
  });
}
