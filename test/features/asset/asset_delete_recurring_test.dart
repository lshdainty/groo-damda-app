// 자산을 지울 때 그 자산을 쓰는 켜 둔 반복 — 막기(확인창에서 알리고 함께 일시정지).
//
// 그냥 지우면 반복이 지운 계좌를 가리킨 채 남았다(dev r12 반복 57 ~ 60). 확인창이 개수 · 이름을 보이고, 확정하면
// 서버에 "반복도 멈춤"(stopRecurrings=true)을 싣는다. 취소하면 아무 요청도 나가지 않는다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_actions.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/data/recurring_repository.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';

const _account = Asset(
  rowId: 8,
  assetName: '주거래 통장',
  assetType: 'BANK_ACCOUNT',
  institution: '국민은행',
);

const _base = '"주거래 통장"을(를) 목록에서 삭제해요. 연결된 거래 내역은 그대로 남아요. 삭제한 자산은 되돌릴 수 없어요.';

RecurringTransaction _rec(int id, String name) => RecurringTransaction(
  rowId: id,
  expenseType: 'EXPENSE',
  frequency: 'MONTHLY',
  merchant: name,
  assetRowId: 8,
  isActive: 'Y',
);

class _RecurringRepo extends RecurringRepository {
  _RecurringRepo(this.items) : super(Dio());
  final List<RecurringTransaction>? items;
  final asked = <int>[];

  @override
  Future<List<RecurringTransaction>> list({
    bool? upcoming,
    int? limit,
    bool silent = false,
  }) async => const [];

  @override
  Future<List<RecurringTransaction>> listActiveUsingAsset(
    int assetId, {
    bool silent = false,
  }) async {
    asked.add(assetId);
    if (items == null) throw Exception('network');
    return items!;
  }
}

class _AssetRepo extends AssetRepository {
  _AssetRepo() : super(Dio());
  final deletes = <String>[];

  @override
  Future<void> delete(
    int id, {
    required bool stopRecurrings,
    bool silent = false,
  }) async {
    deletes.add('$id stop=$stopRecurrings silent=$silent');
  }
}

Future<({_AssetRepo assets, _RecurringRepo recurrings})> _open(
  WidgetTester tester,
  List<RecurringTransaction>? recurrings,
) async {
  final assets = _AssetRepo();
  final recRepo = _RecurringRepo(recurrings);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        assetRepositoryProvider.overrideWith((ref) async => assets),
        recurringRepositoryProvider.overrideWith((ref) async => recRepo),
        assetsProvider.overrideWith((ref) async => [_account]),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (c, ch) => PSnackbarHost(closeLabel: '닫기', child: ch!),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => assetActions.confirmAndDelete(ctx, _account),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return (assets: assets, recurrings: recRepo);
}

void main() {
  testWidgets('반복이 있으면 개수 · 이름을 보이고, 확정하면 함께 일시정지해 지운다', (tester) async {
    final h = await _open(tester, [_rec(1, '통신비'), _rec(2, '적금 넣기')]);

    expect(h.recurrings.asked, [8]);
    expect(
      findPlain('$_base 이 자산을 쓰는 반복 거래 2개("통신비", "적금 넣기")도 함께 일시정지돼요.'),
      findsOneWidget,
    );
    await tester.tap(findText('삭제하고 일시정지'));
    await tester.pumpAndSettle();
    expect(h.assets.deletes, ['8 stop=true silent=true']);
  });

  testWidgets('이름은 셋까지, 넘으면 "외 N개"', (tester) async {
    await _open(tester, [
      _rec(1, '통신비'),
      _rec(2, '적금 넣기'),
      _rec(3, '관리비'),
      _rec(4, '보험'),
    ]);

    expect(
      findPlainContaining('반복 거래 4개("통신비", "적금 넣기", "관리비" 외 1개)도 함께 일시정지돼요.'),
      findsOneWidget,
    );
  });

  testWidgets('취소하면 아무 요청도 나가지 않는다', (tester) async {
    final h = await _open(tester, [_rec(1, '통신비')]);

    await tester.tap(findText('취소'));
    await tester.pumpAndSettle();
    expect(h.assets.deletes, isEmpty);
  });

  testWidgets('반복이 없으면 예전 글 그대로 — 버튼은 "삭제"', (tester) async {
    final h = await _open(tester, const []);

    expect(findPlain(_base), findsOneWidget);
    await tester.tap(findText('삭제'));
    await tester.pumpAndSettle();
    expect(h.assets.deletes, ['8 stop=true silent=true']);
  });

  testWidgets('반복을 못 받으면 "있으면 함께 일시정지돼요" 로 알리고 그대로 멈춤을 실어 지운다', (tester) async {
    final h = await _open(tester, null);

    expect(findPlain('$_base 이 자산을 쓰는 반복 거래가 있으면 함께 일시정지돼요.'), findsOneWidget);
    await tester.tap(findText('삭제'));
    await tester.pumpAndSettle();
    expect(h.assets.deletes, ['8 stop=true silent=true']);
  });
}
