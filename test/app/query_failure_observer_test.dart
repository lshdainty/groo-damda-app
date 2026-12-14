// 조회 실패 공용 알림(I-wrap-b2b 2-1 · 2-2) — 값이 있는 채 다시 받기 실패는 "새로 고치지 못했어요." 하나, 참조 조회가 값 없이
// 실패하면 "일부 정보를 불러오지 못했어요." + [다시 시도]. 폴링 · 401 · 처음 받기 실패는 빼고, 403 · 404 는 빼지 않는다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/query_failure/query_failure_marks.dart';
import 'package:groo_damda_app/app/query_failure/query_failure_observer.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/auth_repository.dart';
import 'package:groo_damda_app/core/auth/oauth_flow_store.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/lifecycle/screen_visibility.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/stocks/application/securities_retry.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/pull_to_refresh/p_pull_to_refresh.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../support/memory_secure_storage.dart';
import '../support/offline_shot.dart';
import '../support/plain_text.dart';

const _refresh = '새로 고치지 못했어요.';
const _reference = '일부 정보를 불러오지 못했어요.';

/// 시험 조회 — [fail] 이 있으면 그 오류로 실패한다.
class _Q {
  _Q(this.name, {Duration? Function(int, Object)? retry}) {
    provider = FutureProvider<int>((ref) async {
      builds++;
      final f = fail;
      if (f != null) throw f;
      return 1;
    }, retry: retry);
  }
  final String name;
  late final FutureProvider<int> provider;
  Object? fail;
  int builds = 0;
}

ApiException _api(int status, [String code = 'X']) =>
    ApiException(code: code, message: '서버 원문 $status', statusCode: status);

/// 로그인 전 서버 — 세션 검사는 401(로그아웃 상태), 인가코드 교환은 [exchangeError] 로 거절한다.
class _SignedOutRepo extends AuthRepository {
  _SignedOutRepo(this.exchangeError) : super(Dio());
  final Object exchangeError;

  @override
  Future<User> check() async => throw _api(401, 'AUTH_001');

  @override
  Future<void> exchangeCode({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async => throw exchangeError;
}

class _Harness {
  late ProviderContainer container;
  late QueryFailureObserver observer;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  required List<ProviderListenable<Object?>> watch,
  List<Override> overrides = const [],
  ValueNotifier<int>? openSheets,
  ValueNotifier<int>? shownFailures,
}) async {
  final host = GlobalKey<PSnackbarHostState>();
  final h = _Harness();
  final observer = QueryFailureObserver(
    refresh: RefreshFailureNotice(host: host),
    reference: ReferenceFailureNotice(
      host: host,
      openSheets: openSheets ?? ValueNotifier(0),
      shownFailures: shownFailures ?? ValueNotifier(0),
    ),
  );
  addTearDown(observer.dispose);
  h.observer = observer;
  await tester.pumpWidget(
    ProviderScope(
      // 앱과 같다 — riverpod 기본 재시도를 끈다(app/session_scope.dart appProviderRetry)
      retry: (_, _) => null,
      observers: [observer],
      overrides: overrides,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) =>
            PSnackbarHost(key: host, closeLabel: '닫기', child: child!),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              h.container = ProviderScope.containerOf(context);
              for (final p in watch) {
                ref.watch(p);
              }
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

/// 다시 받게 하고 모으는 시간이 지나 띠가 다 뜰 때까지.
Future<void> _refetch(WidgetTester tester, _Harness h, List<_Q> qs) async {
  for (final q in qs) {
    h.container.invalidate(q.provider);
  }
  await tester.pump();
  await tester.pump(kQueryFailureGather);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadOfflineShotFonts);
  _screenBasis();
  _pullEveryTime();

  group('새로 고치지 못했어요(값이 있는 채 다시 받기 실패)', () {
    testWidgets('두 질의가 함께 실패해도 스낵바는 하나 — 한 문장 · [다시 시도] 없음', (tester) async {
      final a = _Q('a');
      final b = _Q('b');
      final h = await _pump(tester, watch: [a.provider, b.provider]);
      a.fail = _api(500);
      b.fail = _api(500);
      await _refetch(tester, h, [a, b]);
      expect(findText(_refresh), findsOneWidget);
      expect(findText('다시 시도'), findsNothing);
      expect(findTextContaining('서버 원문'), findsNothing);
      // 떠 있는 동안 또 실패해도 다시 띄우지 않는다
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('당겨서 새로 고침이 도는 동안의 실패는 그 자리가 알린다 — 공용 글은 띄우지 않는다', (
      tester,
    ) async {
      final a = _Q('a');
      final h = await _pump(tester, watch: [a.provider]);
      a.fail = _api(500);
      pPullToRefreshInFlight.value += 1;
      addTearDown(() => pPullToRefreshInFlight.value = 0);
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsNothing);
    });

    testWidgets('같은 조회가 연달아 실패하면 첫 실패만 — 성공하면 다시 센다, 다른 조회는 따로(판단 가)', (
      tester,
    ) async {
      final a = _Q('a');
      final b = _Q('b');
      final h = await _pump(tester, watch: [a.provider, b.provider]);
      a.fail = _api(500);
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(findText(_refresh), findsNothing);
      // 같은 a 가 또 실패 — 띄우지 않는다
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsNothing);
      // 다른 b 의 첫 실패 — 띄운다
      b.fail = _api(500);
      await _refetch(tester, h, [b]);
      expect(findText(_refresh), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      // a 가 한 번 성공한 뒤 다시 실패 — 다시 센다
      a.fail = null;
      await _refetch(tester, h, [a]);
      a.fail = _api(500);
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('컨테이너를 갈면(reset) 모으던 알림을 끊는다(검수 L5)', (tester) async {
      final a = _Q('a');
      final h = await _pump(tester, watch: [a.provider]);
      a.fail = _api(500);
      h.container.invalidate(a.provider);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      h.observer.reset();
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_refresh), findsNothing);
    });

    testWidgets('값이 없는 처음 받기 실패는 띄우지 않는다(그 자리 Result Section)', (tester) async {
      final a = _Q('a')..fail = _api(500);
      await _pump(tester, watch: [a.provider]);
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_refresh), findsNothing);
    });

    testWidgets('401 은 빼고(로그인 흐름) 403 · 404 는 띄운다', (tester) async {
      final a = _Q('a');
      final h = await _pump(tester, watch: [a.provider]);
      a.fail = _api(401, 'AUTH_001');
      await _refetch(tester, h, [a]);
      expect(findText(_refresh), findsNothing);
      for (final status in [403, 404]) {
        a.fail = null;
        await _refetch(tester, h, [a]);
        a.fail = _api(status);
        await _refetch(tester, h, [a]);
        expect(findText(_refresh), findsOneWidget, reason: '$status');
        await tester.pumpAndSettle(const Duration(seconds: 5));
      }
    });

    testWidgets('폴링(securitiesNoRetry) 과 그 값으로 만든 조회의 실패는 띄우지 않는다', (
      tester,
    ) async {
      final poll = _Q('poll', retry: securitiesNoRetry);
      final derived = FutureProvider<int>(
        (ref) async => (await ref.watch(poll.provider.future)) + 1,
      );
      final h = await _pump(tester, watch: [poll.provider, derived]);
      poll.fail = _api(500);
      await _refetch(tester, h, [poll]);
      expect(h.container.read(derived).hasError, isTrue, reason: '전제');
      expect(findText(_refresh), findsNothing);
    });

    testWidgets('지켜보는 화면이 없는 조회는 비워도 다시 받지 않는다 — 그래서 실패도 알림도 없다', (
      tester,
    ) async {
      final watched = _Q('watched');
      final idle = _Q('idle');
      final h = await _pump(tester, watch: [watched.provider]);
      // 한 번 읽어 값을 들게 한 뒤 아무도 지켜보지 않는다
      await h.container.read(idle.provider.future);
      final before = idle.builds;
      idle.fail = _api(500);
      await _refetch(tester, h, [idle]);
      expect(idle.builds, before, reason: 'riverpod 3 은 구독자 없는 조회를 다시 만들지 않는다');
      expect(findText(_refresh), findsNothing);
    });
  });

  // QA(Android, PR #592 뒤) — 담다를 쓸 수 없는 계정으로 로그인하면 교환이 403 AUTH_003 으로 거절되고 로그인 화면이 거절 글을
  // 보인다. 그 아래 "새로 고치지 못했어요." 가 함께 떴다. 로그아웃 상태의 authProvider 는 값(null)을 들고 있고, riverpod 3 은
  // `state = AsyncError(..)` 에 앞 값을 이어 붙여 "값이 있는 채 다시 받기 실패" 로 보였다. 인증 상태의 실패는 로그인 흐름
  // (로그인 화면 Callout · 해지 완료 화면)이 말한다 — 공용 새로 고침 스낵바는 보지 않는다.
  group('로그인 흐름의 실패(authProvider)', () {
    for (final (name, error) in [
      ('담다를 쓸 수 없는 계정(403 AUTH_003)', _api(403, 'AUTH_003')),
      ('해지한 계정(403 USER_021)', _api(403, 'USER_021')),
      ('서버 장애(500)', _api(500)),
    ]) {
      testWidgets('로그아웃 상태에서 교환이 거절돼도 새로 고침 스낵바는 뜨지 않는다 — $name', (
        tester,
      ) async {
        final h = await _pump(
          tester,
          watch: [authProvider],
          overrides: [
            authRepositoryProvider.overrideWith(
              (ref) async => _SignedOutRepo(error),
            ),
            oauthFlowStoreProvider.overrideWithValue(
              OAuthFlowStore(MemorySecureStorage()),
            ),
          ],
        );
        expect(h.container.read(authProvider).value, isNull, reason: '전제');
        await expectLater(
          h.container
              .read(authProvider.notifier)
              .exchangeAndLoginWithCode(
                code: 'c',
                codeVerifier: 'v',
                redirectUri: 'porestdesk://oauth/callback',
              ),
          throwsA(isA<ApiException>()),
        );
        await tester.pump();
        final auth = h.container.read(authProvider);
        expect(auth.hasError, isTrue, reason: '전제 — 로그인 화면이 이 오류로 글을 그린다');
        expect(
          auth.hasValue,
          isTrue,
          reason: '전제 — riverpod 3 이 앞 값(null)을 이어 붙인다',
        );
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(findText(_refresh), findsNothing);
        await tester.pumpAndSettle(const Duration(seconds: 5));
      });
    }
  });

  group('일부 정보를 불러오지 못했어요(참조 조회)', () {
    late List<ExpenseCategory>? cats;
    late Object? catsFail;
    late int catsBuilds;
    late List<Override> overrides;
    setUp(() {
      cats = const [];
      catsFail = null;
      catsBuilds = 0;
      overrides = [
        categoriesProvider.overrideWith((ref) async {
          catsBuilds++;
          if (catsFail != null) throw catsFail!;
          return cats!;
        }),
      ];
    });

    test('표식 — 참조 · 폴링 이름', () {
      expect(isReferenceProvider(categoriesProvider), isTrue);
      expect(isReferenceProvider(assetsProvider), isTrue);
      expect(
        isReferenceProvider(monthExpensesProvider((year: 1, month: 1))),
        isFalse,
      );
      expect(
        isPollingProvider(
          securitiesPricesProvider((
            broker: SecuritiesBroker.toss,
            symbols: 'A,B',
          )),
        ),
        isTrue,
      );
      expect(
        isPollingProvider(securitiesHoldingsProvider(SecuritiesBroker.toss)),
        isTrue,
      );
      expect(isPollingProvider(investmentValuationMapProvider), isTrue);
      expect(isPollingProvider(categoriesProvider), isFalse);
    });

    testWidgets('값 없이 실패하면 한 줄 + [다시 시도] — 누르면 다시 받는다, 공용 새로 고침 글은 뜨지 않는다', (
      tester,
    ) async {
      catsFail = _api(500);
      await _pump(tester, watch: [categoriesProvider], overrides: overrides);
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsOneWidget);
      expect(findText(_refresh), findsNothing);
      expect(findTextContaining('서버 원문'), findsNothing);
      final before = catsBuilds;
      catsFail = null;
      await tester.tap(findText('다시 시도'));
      await tester.pumpAndSettle();
      expect(catsBuilds, before + 1);
      await tester.pumpAndSettle(const Duration(seconds: 7));
    });

    // QA 2026-12-06 D3 — 보던 내용의 다시 받기 실패는 참조든 아니든 "새로 고치지 못했어요." 하나다(skeleton.md 175 · 176행).
    // 예전엔 참조의 다시 받기 실패를 알리지 않았다
    testWidgets(
      '받아 둔 값이 있는 채 다시 받기에 실패하면 값을 두고 "새로 고치지 못했어요." — 연달아 실패하면 다시 안 뜬다',
      (tester) async {
        final a = _Q('a');
        final h = await _pump(
          tester,
          watch: [categoriesProvider, a.provider],
          overrides: overrides,
        );
        catsFail = _api(500);
        a.fail = _api(500);
        h.container.invalidate(categoriesProvider);
        h.container.invalidate(a.provider);
        await tester.pump();
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(h.container.read(categoriesProvider).hasValue, isTrue);
        expect(findText(_refresh), findsOneWidget);
        expect(findText(_reference), findsNothing);
        await tester.pumpAndSettle(const Duration(seconds: 5));
        // 참조만 또 실패 — 첫 실패만
        h.container.invalidate(categoriesProvider);
        await tester.pump();
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(findText(_refresh), findsNothing);
        expect(findText(_reference), findsNothing);
        // 한 번 성공하면 다시 센다
        catsFail = null;
        h.container.invalidate(categoriesProvider);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        catsFail = _api(500);
        h.container.invalidate(categoriesProvider);
        await tester.pump();
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(findText(_refresh), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 5));
      },
    );

    testWidgets('시트가 열린 동안은 쉬고, 모두 닫히면 한 번 다시 판단해 띄운다', (tester) async {
      final open = ValueNotifier<int>(1);
      catsFail = _api(500);
      await _pump(
        tester,
        watch: [categoriesProvider],
        overrides: overrides,
        openSheets: open,
      );
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsNothing);
      open.value = 0;
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 7));
    });

    testWidgets('화면에 실패 Result Section 이 보이는 동안은 쉬고, 사라지면 띄운다(중간 검수 1)', (
      tester,
    ) async {
      final shown = ValueNotifier<int>(1);
      catsFail = _api(500);
      await _pump(
        tester,
        watch: [categoriesProvider],
        overrides: overrides,
        shownFailures: shown,
      );
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsNothing);
      shown.value = 0;
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 7));
    });

    testWidgets(
      '보이는 실패 Result Section 수 — failure 만, 가려진 탭(TickerMode 꺼짐)은 세지 않는다',
      (tester) async {
        Widget section(PResultKind kind) =>
            PResultSection(kind: kind, icon: Icons.info, title: '제목');
        Future<void> show(Widget w) => tester.pumpWidget(
          MaterialApp(
            theme: GrooTheme.light(),
            home: Scaffold(body: w),
          ),
        );
        expect(pResultFailureShown.value, 0);
        await show(section(PResultKind.empty));
        expect(pResultFailureShown.value, 0);
        await show(section(PResultKind.failure));
        expect(pResultFailureShown.value, 1);
        await show(
          TickerMode(enabled: false, child: section(PResultKind.failure)),
        );
        expect(pResultFailureShown.value, 0);
        await show(const SizedBox());
        expect(pResultFailureShown.value, 0);
      },
    );

    testWidgets('앞서 알린 실패로는 시트를 닫을 때 다시 뜨지 않는다(검수 M1)', (tester) async {
      final open = ValueNotifier<int>(0);
      catsFail = _api(500);
      await _pump(
        tester,
        watch: [categoriesProvider],
        overrides: overrides,
        openSheets: open,
      );
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 7));
      expect(findText(_reference), findsNothing);
      // 다른 화면에서 시트를 열고 닫는다 — 새 실패가 없으니 띄우지 않는다
      open.value = 1;
      await tester.pump();
      open.value = 0;
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsNothing);
    });

    testWidgets('캘린더에서 실패(시트 보류 중) → 탭을 옮기고 시트를 닫으면 뜨지 않는다(검수 M1)', (
      tester,
    ) async {
      final open = ValueNotifier<int>(1);
      catsFail = _api(500);
      final h = await _pump(
        tester,
        watch: [categoriesProvider, activeShellRouteProvider],
        overrides: overrides,
        openSheets: open,
      );
      await tester.pump(kQueryFailureGather);
      // 탭 이동(가계부로)
      h.container.read(activeShellRouteProvider.notifier).setPath('/expense');
      await tester.pump();
      open.value = 0;
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsNothing);
    });

    testWidgets(
      '장애 한 번에 스낵바 하나 — 참조 알림이 뜬 4초 창 안의 새로 고침 실패는 띄우지 않는다(웹 검수 L9)',
      (tester) async {
        final a = _Q('a');
        // 같은 장애 — 참조는 처음부터 못 받고(값 없음), 보던 목록은 곧이어 다시 받기에 실패한다
        catsFail = _api(500);
        final h = await _pump(
          tester,
          watch: [categoriesProvider, a.provider],
          overrides: overrides,
        );
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(findText(_reference), findsOneWidget);
        a.fail = _api(500);
        await _refetch(tester, h, [a]);
        expect(findText(_refresh), findsNothing);
        await tester.pump(const Duration(seconds: 7));
        await tester.pumpAndSettle();
        expect(findText(_refresh), findsNothing, reason: '창이 지나도 뒤늦게 뜨지 않는다');
      },
    );

    testWidgets('401 은 참조 알림도 거른다(로그인 흐름, 검수 L1)', (tester) async {
      catsFail = _api(401, 'AUTH_001');
      await _pump(tester, watch: [categoriesProvider], overrides: overrides);
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsNothing);
    });

    testWidgets('시트 수는 PBottomSheet 가 센다(열면 1 · 닫으면 0)', (tester) async {
      expect(pBottomSheetOpenCount.value, 0);
      await tester.pumpWidget(
        MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => PBottomSheetContent(
                  title: '제목',
                  closeLabel: '닫기',
                  body: const SizedBox(height: 40),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await tester.tap(findText('열기'));
      await tester.pumpAndSettle();
      expect(pBottomSheetOpenCount.value, 1);
      await tester.tap(find.byKey(const ValueKey('p-bottom-sheet-close')));
      await tester.pumpAndSettle();
      expect(pBottomSheetOpenCount.value, 0);
    });
  });

  // QA 2026-12-06 D3 — 홈을 받고 60초 뒤 오프라인으로 달력에 들렀다 홈으로 돌아오면, 홈 조회 7개가 약 3초에 실패하는데
  // "새로 고치지 못했어요." 가 아니라 "일부 정보를 불러오지 못했어요." + [다시 시도] 가 떴다. 달력이 처음 받던 참조(내 캘린더 등)가
  // 홈으로 돌아온 뒤 실패해 참조 알림이 되고, 그 4초 창이 홈의 새로 고침 알림을 가렸다. 돌아올 때마다 또 떴다 — 탭을 옮길 때
  // 실패 기록을 지워 같은 실패를 새 실패로 셌다.
  group('탭을 오가는 동안(D3)', () {
    late int calBuilds;
    late Object? calFail;
    late List<Override> overrides;
    setUp(() {
      calBuilds = 0;
      calFail = _api(500);
      overrides = [
        // 오프라인 — 1초 · 2초 뒤 다시 시도한 끝(약 3초)에 실패한다
        userCalendarListProvider.overrideWith((ref) async {
          calBuilds++;
          await Future<void>.delayed(const Duration(seconds: 3));
          final f = calFail;
          if (f != null) throw f;
          return const <UserCalendar>[];
        }),
      ];
    });

    Future<void> go(_Harness h, WidgetTester tester, String path) async {
      h.container.read(activeShellRouteProvider.notifier).setPath(path);
      await tester.pump();
    }

    testWidgets(
      '떠난 화면이 받던 참조가 떠난 뒤 실패해도 참조 알림은 없다 — 지금 화면의 다시 받기 실패는 "새로 고치지 못했어요." 하나',
      (tester) async {
        final home = _Q('home');
        final h = await _pump(
          tester,
          watch: [home.provider, activeShellRouteProvider],
          overrides: overrides,
        );
        await go(h, tester, '/home');
        // 달력 — 처음 받는 참조가 받는 중인 채 1초 만에 홈으로 돌아온다
        await go(h, tester, '/calendar');
        final sub = h.container.listen(userCalendarListProvider, (_, _) {});
        addTearDown(sub.close);
        await tester.pump(const Duration(seconds: 1));
        await go(h, tester, '/home');
        home.fail = _api(500);
        h.container.invalidate(home.provider);
        await tester.pump();
        // 약 3초 — 둘 다 실패했다
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(h.container.read(userCalendarListProvider).hasError, isTrue);
        expect(findText(_reference), findsNothing);
        expect(findText(_refresh), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 7));
      },
    );

    testWidgets(
      '달력에 다시 들렀다 돌아온 뒤 같은 참조가 또 실패해도 다시 안 뜬다 — 첫 실패만 셈은 탭을 옮겨도 이어진다',
      (tester) async {
        final h = await _pump(
          tester,
          watch: [activeShellRouteProvider],
          overrides: overrides,
        );
        await go(h, tester, '/home');
        await go(h, tester, '/calendar');
        final sub = h.container.listen(userCalendarListProvider, (_, _) {});
        addTearDown(sub.close);
        // 달력에서 처음 받기 실패 — 참조 알림(첫 실패)
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(findText(_reference), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 7));
        expect(findText(_reference), findsNothing);
        // 홈에 갔다가 달력으로 — 같은 참조를 다시 받다가 1초 만에 홈으로 돌아오고, 그 뒤 또 실패한다
        await go(h, tester, '/home');
        await go(h, tester, '/calendar');
        h.container.invalidate(userCalendarListProvider);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await go(h, tester, '/home');
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(kQueryFailureGather);
        await tester.pump(const Duration(milliseconds: 400));
        expect(calBuilds, 2);
        expect(findText(_reference), findsNothing);
        await tester.pumpAndSettle(const Duration(seconds: 7));
      },
    );

    testWidgets('앱을 켤 때(셸이 처음 화면을 적을 때) 받는 중이던 참조의 첫 실패는 그대로 알린다', (
      tester,
    ) async {
      final h = await _pump(
        tester,
        watch: [activeShellRouteProvider, userCalendarListProvider],
        overrides: overrides,
      );
      // 첫 화면을 적는다(null → /home) — 떠난 화면이 없다
      await go(h, tester, '/home');
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_reference), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 7));
    });
  });
}

// 사용자 결정 2026-12-07 2 · groo-design #293 — "새로 고치지 못했어요." 는 지금 보는 화면이 그리는 내용(그 화면이 그리는 참조
// 포함)이 실패했을 때만. 떠난 화면에서 시작한 다시 받기가 떠난 뒤 실패하면 조용하다. QA: 성공한 뒤 오프라인 → 달력 → 홈. 달력
// 참조의 다시 받기 실패가 홈 실패보다 1초 먼저 알림을 띄웠다.
void _screenBasis() {
  group('지금 보는 화면 기준', () {
    late Object? calFail;
    late List<Override> overrides;
    setUp(() {
      calFail = null;
      overrides = [
        // 받는 데 3초(오프라인이면 1초 · 2초 뒤 다시 시도한 끝)
        userCalendarListProvider.overrideWith((ref) async {
          await Future<void>.delayed(const Duration(seconds: 3));
          final f = calFail;
          if (f != null) throw f;
          return const <UserCalendar>[];
        }),
      ];
    });

    Future<void> go(_Harness h, WidgetTester tester, String path) async {
      h.container.read(activeShellRouteProvider.notifier).setPath(path);
      await tester.pump();
    }

    /// 달력에서 참조(내 캘린더)를 받아 둔다 — 달력이 그리는 참조.
    Future<_Harness> calendarWithValue(
      WidgetTester tester, {
      List<ProviderListenable<Object?>> watch = const [],
    }) async {
      final h = await _pump(
        tester,
        watch: [activeShellRouteProvider, ...watch],
        overrides: overrides,
      );
      await go(h, tester, '/home');
      await go(h, tester, '/calendar');
      final sub = h.container.listen(userCalendarListProvider, (_, _) {});
      addTearDown(sub.close);
      await tester.pump(const Duration(seconds: 3));
      expect(h.container.read(userCalendarListProvider).hasValue, isTrue);
      return h;
    }

    testWidgets('지금 화면이 그리는 참조의 다시 받기 실패는 알린다', (tester) async {
      final h = await calendarWithValue(tester);
      calFail = _api(500);
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_refresh), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('떠난 화면에서 시작한 다시 받기가 떠난 뒤 실패하면 조용하다', (tester) async {
      final h = await calendarWithValue(tester);
      calFail = _api(500);
      // 달력에 들어와 다시 받기 시작 → 1초 만에 홈으로(홈은 다시 받지 않는다)
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await go(h, tester, '/home');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(h.container.read(userCalendarListProvider).hasError, isTrue);
      expect(findText(_refresh), findsNothing);
      expect(findText(_reference), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('QA — 달력 참조가 1초 먼저 실패해도 알림은 홈 실패 때 하나', (tester) async {
      Object? homeFail;
      final slowHome = FutureProvider<int>((ref) async {
        await Future<void>.delayed(const Duration(seconds: 3));
        final f = homeFail;
        if (f != null) throw f;
        return 1;
      });
      final h = await calendarWithValue(tester, watch: [slowHome]);
      calFail = _api(500);
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // 홈으로 — 홈에 들어올 때의 60초 규칙이 홈을 다시 받는다
      await go(h, tester, '/home');
      homeFail = _api(500);
      h.container.invalidate(slowHome);
      await tester.pump();
      // 달력 참조가 실패한 때(+2초) + 모으는 0.3초 — 아직 없다
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 200));
      expect(h.container.read(userCalendarListProvider).hasError, isTrue);
      expect(findText(_refresh), findsNothing, reason: '떠난 달력의 실패로 뜨면 안 된다');
      // 홈이 실패한 때(+3초) — 뜬다
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 200));
      expect(findText(_refresh), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('떠났다가 그 화면으로 되돌아온 뒤 실패하면 지금 화면 몫이라 알린다', (tester) async {
      final h = await calendarWithValue(tester);
      calFail = _api(500);
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await go(h, tester, '/home');
      await tester.pump(const Duration(milliseconds: 500));
      await go(h, tester, '/calendar');
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_refresh), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('떠난 화면의 조용한 실패는 셈에 넣지 않는다 — 그 화면에서 또 실패하면 처음으로 알린다', (
      tester,
    ) async {
      final h = await calendarWithValue(tester);
      calFail = _api(500);
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await go(h, tester, '/home');
      await tester.pump(const Duration(seconds: 3));
      expect(findText(_refresh), findsNothing);
      await go(h, tester, '/calendar');
      h.container.invalidate(userCalendarListProvider);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(kQueryFailureGather);
      await tester.pump(const Duration(milliseconds: 400));
      expect(findText(_refresh), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });
}

// 사용자 결정 2026-12-07 1 · groo-design #293 — 직접 당긴 새로 고침은 당길 때마다 알린다(띠가 떠 있는 동안 또 당겨 실패하면 다시
// 띄우지 않는다). 저절로 받는 조회는 연달아 실패하면 첫 실패만. 두 셈은 따로 — 직접 당긴 실패는 저절로 셈에 넣지도 빼지도 않고,
// 어느 쪽이든 한 번 성공하면 처음부터 다시 센다.
void _pullEveryTime() {
  group('직접 당겨서 새로 고침', () {
    late _Q a;
    late _Harness h;

    Future<void> pumpPull(WidgetTester tester) async {
      a = _Q('a');
      final host = GlobalKey<PSnackbarHostState>();
      h = _Harness();
      final observer = QueryFailureObserver(
        refresh: RefreshFailureNotice(host: host),
        reference: ReferenceFailureNotice(
          host: host,
          openSheets: ValueNotifier(0),
          shownFailures: ValueNotifier(0),
        ),
      );
      addTearDown(observer.dispose);
      h.observer = observer;
      await tester.pumpWidget(
        RepaintBoundary(
          key: offlineShotKey,
          child: ProviderScope(
            retry: (_, _) => null,
            observers: [observer],
            child: MaterialApp(
              theme: GrooTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('ko'),
              builder: (context, child) =>
                  PSnackbarHost(key: host, closeLabel: '닫기', child: child!),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    h.container = ProviderScope.containerOf(context);
                    ref.watch(a.provider);
                    return PPullToRefresh(
                      onRefresh: () async {
                        ref.invalidate(a.provider);
                        await ref.read(a.provider.future);
                      },
                      child: ListView(
                        children: [
                          for (var i = 0; i < 20; i++)
                            SizedBox(height: 56, child: Text('줄 $i')),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// 문턱을 넘겨 당겼다 놓는다 — 새로 고침이 끝나 원이 제자리로 갈 때까지.
    Future<void> pull(WidgetTester tester) async {
      final g = await tester.startGesture(const Offset(200, 200));
      await g.moveBy(const Offset(0, 24));
      await tester.pump();
      await g.moveBy(const Offset(0, 140));
      await tester.pump();
      await g.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    }

    /// 저절로 받기(돌아오기 · 60초) — 비우고 모으는 시간이 지날 때까지.
    Future<void> auto(WidgetTester tester) => _refetch(tester, h, [a]);

    Future<void> gone(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(findText(_refresh), findsNothing);
    }

    testWidgets('연달아 실패해도 당길 때마다 뜬다', (tester) async {
      await pumpPull(tester);
      a.fail = _api(500);
      await pull(tester);
      expect(findText(_refresh), findsOneWidget, reason: '첫 당김');
      await offlineShot(tester, 'pull_fail_1st');
      await gone(tester);
      await pull(tester);
      expect(findText(_refresh), findsOneWidget, reason: '둘째 당김 — 연달아 실패해도');
      await offlineShot(tester, 'pull_fail_2nd');
      await gone(tester);
      await pull(tester);
      expect(findText(_refresh), findsOneWidget, reason: '셋째 당김');
      await gone(tester);
    });

    testWidgets('띠가 떠 있는 동안 또 당겨 실패하면 새로 띄우지 않는다', (tester) async {
      await pumpPull(tester);
      a.fail = _api(500);
      await pull(tester); // 0.8초 — 첫 띠가 떠 있다
      expect(findText(_refresh), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      await pull(tester); // 2.3초 — 떠 있는 동안 또 실패
      expect(findText(_refresh), findsOneWidget);
      // 첫 띠의 4초가 끝나면(+ 나가는 움직임) 사라진다 — 새 띠가 이어 뜨지 않는다
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(findText(_refresh), findsNothing);
    });

    testWidgets('직접 당긴 실패는 저절로 셈에 넣지 않는다 — 뒤이은 저절로 받기의 첫 실패는 알린다', (
      tester,
    ) async {
      await pumpPull(tester);
      a.fail = _api(500);
      await pull(tester);
      expect(findText(_refresh), findsOneWidget);
      await gone(tester);
      await auto(tester);
      expect(findText(_refresh), findsOneWidget, reason: '저절로 받기의 첫 실패');
      await gone(tester);
      await auto(tester);
      expect(findText(_refresh), findsNothing, reason: '저절로 받기가 연달아 실패');
    });

    testWidgets('직접 당긴 실패는 저절로 셈에서 빼지도 않는다 — 당긴 뒤에도 저절로 받기는 연달아 실패로 조용', (
      tester,
    ) async {
      await pumpPull(tester);
      a.fail = _api(500);
      await auto(tester);
      expect(findText(_refresh), findsOneWidget, reason: '저절로 받기의 첫 실패');
      await gone(tester);
      await pull(tester);
      expect(findText(_refresh), findsOneWidget, reason: '당기면 당길 때마다');
      await gone(tester);
      await auto(tester);
      expect(findText(_refresh), findsNothing, reason: '저절로 받기는 여전히 연달아 실패');
    });

    testWidgets('당겨서 한 번 성공하면 저절로 셈도 처음부터 다시 센다', (tester) async {
      await pumpPull(tester);
      a.fail = _api(500);
      await auto(tester);
      expect(findText(_refresh), findsOneWidget);
      await gone(tester);
      a.fail = null;
      await pull(tester);
      expect(findText(_refresh), findsNothing, reason: '당겨서 성공');
      a.fail = _api(500);
      await auto(tester);
      expect(findText(_refresh), findsOneWidget, reason: '성공 뒤 첫 실패 — 다시 센다');
      await gone(tester);
    });
  });
}
