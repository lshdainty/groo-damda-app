// 요청이 끝나 화면을 닫을 때 그 사이 위에 뜬 창(더치페이 물음)을 닫지 않는다 — 화면은 그 창에 답한 뒤에 닫힌다.
// 맨 위를 닫는 pop 은 물음을 답 없이 없애 거래와 더치페이 총액이 어긋난 채 남았다(#861 과 같은 결함, 시트가 아닌 화면).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/hide_cards_repository.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/data/recurring_repository.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/settings/presentation/hide_amounts_screen.dart';
import 'package:groo_damda_app/features/stats/presentation/fixed_bulk_page.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/features/subscription/presentation/broker_connect_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../support/plain_text.dart';

final _gate = _Gate();

class _Gate {
  Completer<void> c = Completer<void>();
}

class _HideRepo implements HideCardsRepository {
  @override
  Future<List<String>?> fetch() async => <String>[];

  @override
  Future<void> put(Set<String> cards, {bool silent = true}) => _gate.c.future;
}

class _BrokerRepo extends SubscriptionRepository {
  _BrokerRepo() : super(Dio());

  @override
  Future<void> disconnectBrokerCredential(
    String broker, {
    bool silent = false,
  }) => _gate.c.future;
}

class _ExpenseRepo extends ExpenseRepository {
  _ExpenseRepo() : super(Dio());

  @override
  Future<int> bulkMarkFixed(
    List<int> expenseIds, {
    required bool isFixed,
    bool silent = false,
  }) async {
    await _gate.c.future;
    return expenseIds.length;
  }
}

class _AssetRepo extends AssetRepository {
  _AssetRepo() : super(Dio());

  @override
  Future<void> delete(
    int id, {
    required bool stopRecurrings,
    bool silent = false,
  }) => _gate.c.future;
}

class _RecurringRepo extends RecurringRepository {
  _RecurringRepo() : super(Dio());

  @override
  Future<List<RecurringTransaction>> listActiveUsingAsset(
    int assetId, {
    bool silent = false,
  }) async => const [];
}

const _namu = BrokerConnection(
  broker: 'NAMU',
  displayName: '나무증권',
  issueUrl: '',
  keyLabel: 'App Key',
  secretLabel: 'App Secret',
  connected: true,
  verified: true,
  primary: false,
  verifiedAt: '2026-11-06T03:00:00Z',
);

Future<void> _pass(WidgetTester t, [int ms = 1000]) async {
  await t.pump();
  for (var i = 0; i < ms; i += 50) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(
  WidgetTester t,
  Widget screen,
  List<Override> overrides,
) async {
  _gate.c = Completer<void>();
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(400 * 2, 1400 * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final router = GoRouter(
    initialLocation: '/first',
    routes: [
      for (final (path, label) in [('/first', '첫 화면'), ('/before', '앞 화면')])
        GoRoute(
          path: path,
          builder: (_, _) => Scaffold(body: Text(label)),
        ),
      GoRoute(path: '/screen', builder: (_, _) => screen),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: MaterialApp.router(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (c, child) => PSnackbarHost(closeLabel: '닫기', child: child!),
        routerConfig: router,
      ),
    ),
  );
  await _pass(t);
  router.push('/before');
  await _pass(t);
  router.push('/screen');
  await _pass(t);
  expect(find.byWidget(screen), findsOneWidget);
}

/// 요청이 도는 사이 물음이 뜨고 → 요청이 끝나고 → 물음에 답한다
Future<void> _askWhileRunning(WidgetTester t, Widget screen) async {
  bool? answer;
  unawaited(
    PAlertDialog.show(
      t.element(find.byWidget(screen)),
      title: '더치페이도 바꿀까요?',
      description: '더치페이 총액이 30,000원이에요.',
      cancelLabel: '그대로 두기',
      actionLabel: '바꾸기',
    ).then((v) => answer = v),
  );
  await _pass(t);
  expect(findText('더치페이도 바꿀까요?'), findsOneWidget);

  _gate.c.complete();
  await _pass(t);
  expect(findText('더치페이도 바꿀까요?'), findsOneWidget, reason: '물음은 남는다');
  expect(answer, isNull);

  await t.tap(findText('바꾸기'));
  await _pass(t);
  expect(answer, isTrue);
  expect(find.byWidget(screen), findsNothing, reason: '답한 뒤 화면이 닫힌다');
  expect(findText('앞 화면'), findsOneWidget, reason: '한 화면만 닫힌다');
  await _pass(t, 7000);
}

void main() {
  testWidgets('금액 가리기 저장', (t) async {
    const screen = HideAmountsScreen();
    await _open(t, screen, [
      hideCardsRepositoryProvider.overrideWith((ref) async => _HideRepo()),
    ]);
    await t.tap(find.byType(PListCheckItem).first);
    await _pass(t, 200);
    await t.tap(findText('저장'));
    await _pass(t, 300);
    await _askWhileRunning(t, screen);
  });

  testWidgets('증권사 연결 해제', (t) async {
    const screen = BrokerConnectScreen(broker: 'NAMU');
    await _open(t, screen, [
      brokerConnectionsProvider.overrideWith((ref) async => const [_namu]),
      subscriptionRepositoryProvider.overrideWith((ref) async => _BrokerRepo()),
    ]);
    await t.tap(findText('연결 해제'));
    await _pass(t);
    await t.tap(findText('연결 해제').last);
    await _pass(t, 300);
    await _askWhileRunning(t, screen);
  });

  testWidgets('자산 삭제', (t) async {
    const screen = AssetDetailScreen(assetId: 8);
    await _open(t, screen, [
      assetsProvider.overrideWith(
        (ref) async => const [
          Asset(
            rowId: 8,
            assetName: '주거래 통장',
            assetType: 'BANK_ACCOUNT',
            institution: '국민은행',
          ),
        ],
      ),
      assetRepositoryProvider.overrideWith((ref) async => _AssetRepo()),
      recurringRepositoryProvider.overrideWith((ref) async => _RecurringRepo()),
    ]);
    await t.tap(find.byIcon(LucideIcons.ellipsis));
    await _pass(t);
    await t.tap(findText('삭제').last);
    await _pass(t);
    await t.tap(findText('삭제').last);
    await _pass(t, 300);
    await _askWhileRunning(t, screen);
  });

  testWidgets('고정 지출 한꺼번에 바꾸기', (t) async {
    const range = (startDate: '2026-10-01', endDate: '2026-10-31');
    const screen = FixedBulkPage(range: range);
    await _open(t, screen, [
      expenseRepositoryProvider.overrideWith((ref) async => _ExpenseRepo()),
      rangeExpensesProvider.overrideWith(
        (ref, k) async => const [
          Expense(
            rowId: 9,
            expenseType: 'EXPENSE',
            amount: 12000,
            merchant: '구독',
            expenseDate: '2026-10-05T00:00:00',
          ),
        ],
      ),
    ]);
    await t.tap(find.byType(PListCheckItem).first);
    await _pass(t, 200);
    await t.tap(findText('1건 적용'));
    await _pass(t, 300);
    await _askWhileRunning(t, screen);
  });
}
