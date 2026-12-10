// 실패면 스켈레톤을 걷는다(groo-design skeleton.md "기다리는 동안" · content-placeholder.md 113 · result-section.md 33).
//
// 스켈레톤은 "곧 온다" 는 뜻이라 기다리는 동안에만 쓴다. 실패로 넘어가면(10초 · 연결이 없으면 약 3초) 걷고, 숫자 자리는
// 라벨만 두고 값 · 아래 글을 비운다("—" · "0원" 을 두지 않는다). 받는 중에는 0 ~ 1초 빈 자리 · 1초부터 스켈레톤이다.
//
// - 더치페이 요약 띠(받을 돈 · 보낼 돈) — 목록을 받지 못하면 스켈레톤이 계속 반짝이던 것
// - 주문 가능 금액 줄 — 실패에 "—", 실패 뒤 다시 받는 동안 스켈레톤으로 돌아가던 것
// - 증권사 연동 목록 — 실패 화면의 [다시 시도] 를 누르면 실패 화면이 스켈레톤으로 바뀌던 것
// - 자산 상세 최근 거래 — 실패 띠의 [다시 시도] 를 누르면 띠가 스켈레톤으로 바뀌던 것
//
// 시간은 가짜 시계(`tester.pump(Duration)`)로 흘린다.
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after>` 로 돌리면 더치페이 세 장면(실패 · 받는 중 · 진짜 0)을 남긴다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_pay_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/stocks/presentation/stocks_broker_parts.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/features/subscription/presentation/securities_link_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';

Widget _host(Widget home, List<Override> overrides) => ProviderScope(
  retry: (_, _) => null,
  overrides: overrides,
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: RepaintBoundary(key: offlineShotKey, child: home),
  ),
);

/// 화면을 띄우고 [elapsed] 만큼 가짜 시계를 흘린다 — 스켈레톤이 반짝여 settle 이 끝나지 않는다.
Future<void> _pump(
  WidgetTester tester,
  Widget home,
  List<Override> overrides, {
  Duration elapsed = const Duration(milliseconds: 1200),
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(home, overrides));
  await _elapse(tester, elapsed);
}

Future<void> _elapse(WidgetTester tester, Duration d) async {
  final steps = d.inMilliseconds ~/ 100;
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// [of] 안의 스켈레톤.
Finder _skeletonsIn(Finder of) =>
    find.descendant(of: of, matching: find.byType(PSkeleton));

/// 스켈레톤이 지금 보이는가 — 0 ~ 1초는 [Visibility] 로 자리만 지키고 보이지 않는다.
bool _visible(WidgetTester tester, Finder skeleton) {
  final hidden = find.ancestor(
    of: skeleton,
    matching: find.byWidgetPredicate((w) => w is Visibility && !w.visible),
  );
  return hidden.evaluate().isEmpty;
}

/// [of] 안의 글(줄바꿈 보호 글자를 벗긴 것)을 모두 이은 것.
String _textIn(WidgetTester tester, Finder of) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: of, matching: find.byType(Text)),
  ))
    plainOf(t.data ?? t.textSpan?.toPlainText() ?? ''),
].join(' | ');

// ─── 더치페이 요약 띠 ─────────────────────────────────────

enum _Dutch { loading, failed, zero }

List<Override> _dutch(_Dutch s) => [
  hideCardProvider.overrideWith((ref, card) => false),
  dutchPayListProvider.overrideWith(
    (ref) => switch (s) {
      _Dutch.loading => Completer<List<DutchPay>>().future,
      _Dutch.failed => Future<List<DutchPay>>.error(Exception('x')),
      _Dutch.zero => Future.value(const <DutchPay>[]),
    },
  ),
];

const _receive = ValueKey('dutch-receive');
const _send = ValueKey('dutch-send');

void main() {
  setUpAll(loadOfflineShotFonts);

  group('더치페이 요약 띠 — 실패면 스켈레톤을 걷고 이름만', () {
    testWidgets('실패 — 받을 돈 · 보낼 돈 이름만, 스켈레톤 · 숫자 · "—" 없음', (tester) async {
      await _pump(tester, const DutchPayScreen(), _dutch(_Dutch.failed));
      // 10초가 지나도(실패 뒤) 반짝이지 않는다
      await _elapse(tester, const Duration(seconds: 10));
      await offlineShot(tester, 'dutch_failed');

      for (final key in [_receive, _send]) {
        expect(_skeletonsIn(find.byKey(key)), findsNothing, reason: '$key');
        final text = _textIn(tester, find.byKey(key));
        expect(text, isNot(matches(RegExp(r'[0-9]'))), reason: text);
        expect(text, isNot(contains('—')), reason: text);
      }
      expect(_textIn(tester, find.byKey(_receive)), '받을 돈');
      expect(_textIn(tester, find.byKey(_send)), '보낼 돈');
      // 실패는 아래 목록의 Result Section 이 말한다
      expect(find.byType(PResultSection), findsOneWidget);
    });

    testWidgets('받는 중 — 0 ~ 1초는 빈 자리, 1초부터 스켈레톤', (tester) async {
      await _pump(
        tester,
        const DutchPayScreen(),
        _dutch(_Dutch.loading),
        elapsed: const Duration(milliseconds: 500),
      );
      await offlineShot(tester, 'dutch_loading_0_5s');
      final early = _skeletonsIn(find.byKey(_receive));
      expect(early, findsNWidgets(2));
      for (final e in early.evaluate()) {
        expect(
          _visible(tester, find.byWidget(e.widget)),
          isFalse,
          reason: '1초 전에 요약 스켈레톤이 보였다',
        );
      }

      await _elapse(tester, const Duration(milliseconds: 700));
      await offlineShot(tester, 'dutch_loading_1_2s');
      final late = _skeletonsIn(find.byKey(_receive));
      expect(late, findsNWidgets(2));
      for (final e in late.evaluate()) {
        expect(_visible(tester, find.byWidget(e.widget)), isTrue);
      }
      expect(_textIn(tester, find.byKey(_receive)), '받을 돈');
    });

    testWidgets('진짜 0 — "0원" 을 보인다', (tester) async {
      await _pump(tester, const DutchPayScreen(), _dutch(_Dutch.zero));
      await offlineShot(tester, 'dutch_real_zero');
      expect(_skeletonsIn(find.byKey(_receive)), findsNothing);
      expect(_textIn(tester, find.byKey(_receive)), contains('0원'));
      expect(_textIn(tester, find.byKey(_send)), contains('0원'));
    });
  });

  // ─── 주문 가능 금액 줄 ─────────────────────────────────────

  group('주문 가능 금액 줄 — 실패면 이름만', () {
    Future<void> row(WidgetTester tester, AsyncValue3 state) => _pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => PList(
            children: [
              stocksBuyingPowerRow(
                context,
                title: '주문 가능 원화',
                state: state,
                masked: false,
                format: (v) => '${v.round()}원',
              ),
            ],
          ),
        ),
      ),
      const [],
    );

    testWidgets('실패 — "—" 없이 이름만', (tester) async {
      await row(tester, const AsyncValue3(failed: true));
      expect(findText('주문 가능 원화'), findsOneWidget);
      expect(findTextContaining('—'), findsNothing);
      expect(find.byType(PSkeleton), findsNothing);
    });

    testWidgets('실패 뒤 다시 받는 중 — 스켈레톤으로 돌아가지 않는다', (tester) async {
      await row(tester, const AsyncValue3(loading: true, failed: true));
      expect(find.byType(PSkeleton), findsNothing);
      expect(findTextContaining('—'), findsNothing);
    });

    testWidgets('받는 중 — 1초부터 스켈레톤', (tester) async {
      await row(tester, const AsyncValue3(loading: true));
      expect(find.byType(PSkeleton), findsOneWidget);
      expect(_visible(tester, find.byType(PSkeleton)), isTrue);
    });
  });

  // ─── 증권사 연동 목록 ─────────────────────────────────────

  testWidgets('증권사 연동 — [다시 시도] 를 눌러도 실패 화면은 그대로, 단추에 진행 원', (tester) async {
    var calls = 0;
    await _pump(tester, const SecuritiesLinkScreen(), [
      brokerConnectionsProvider.overrideWith((ref) {
        calls++;
        if (calls == 1) {
          return Future<List<BrokerConnection>>.error(Exception('x'));
        }
        return Completer<List<BrokerConnection>>().future;
      }),
    ]);
    expect(find.byType(PResultSection), findsOneWidget);

    await tester.tap(findText('다시 시도'));
    await _elapse(tester, const Duration(milliseconds: 1500));
    await offlineShot(tester, 'securities_retrying');
    expect(calls, 2);
    expect(find.byType(PResultSection), findsOneWidget);
    expect(find.byType(PSkeleton), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PResultSection),
        matching: find.byType(PProgressCircle),
      ),
      findsOneWidget,
    );
  });

  // ─── 자산 상세 최근 거래 ───────────────────────────────────

  testWidgets('자산 상세 최근 거래 — [다시 시도] 를 눌러도 실패 띠는 그대로', (tester) async {
    const account = Asset(
      rowId: 3,
      assetName: '숲빛은행 입출금',
      assetType: 'BANK_ACCOUNT',
      balance: 1250000,
    );
    var calls = 0;
    await _pump(
      tester,
      const Scaffold(body: AssetDetailScreen(assetId: 3)),
      [
        assetsProvider.overrideWith((ref) async => [account]),
        hideCardProvider.overrideWith((ref, c) => false),
        assetBalanceTrendProvider.overrideWith((ref, key) async => const []),
        assetTransfersProvider.overrideWith((ref, key) async => const []),
        expensesByAssetProvider.overrideWith((ref, key) {
          calls++;
          if (calls == 1) return Future<List<Expense>>.error(Exception('x'));
          return Completer<List<Expense>>().future;
        }),
      ],
      size: const Size(390, 1600),
    );
    final retry = findText('다시 시도');
    expect(retry, findsOneWidget);
    final failures = find.byType(PResultSection).evaluate().length;
    final skeletonsBefore = find.byType(PSkeleton).evaluate().length;

    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await _elapse(tester, const Duration(milliseconds: 1500));
    await offlineShot(tester, 'asset_recent_retrying');
    expect(calls, 2);
    expect(
      find.byType(PResultSection).evaluate().length,
      failures,
      reason: '실패 띠가 스켈레톤으로 바뀌었다',
    );
    expect(find.byType(PSkeleton).evaluate().length, skeletonsBefore);
  });
}
