// 같은 폰에서 계정을 바꿔 로그인해도 앞사람 몫으로 받아 둔 값은 하나도 안 넘어간다.
//
// 앱은 로그인한 사람의 데이터만 중계한다. 증권은 각자의 증권사 키로 받아 온 값이라
// 특히 그렇다. 그런데 조회 provider 는 거의 전부 autoDispose 가 아니어서, 로그아웃해도
// 컨테이너에 그대로 남아 다음 사람 화면에 나왔다 — A 의 기능권한이 B 에게 어느 증권사
// 화면을 보여줄지를 정했고, 그 화면에는 A 의 보유 종목이 떴다.
//
// 앱은 **진짜 `GrooDamdaApp`** 을 `SessionScope` 아래에 띄운다(`main` 과 같은 모양).
// 사람이 바뀐 걸 알아채는 리스너도, 컨테이너를 새로 만드는 자리도 거기 있으므로 배선을
// 흉내 내면 정작 그게 끊겨도 테스트는 통과한다.
//
// 서버 대역은 **쿠키가 가리키는 사람**에 따라 다르게 답한다. 그래서 "다시 물었으면
// B 의 값, 안 물었으면 A 의 값" 이 갈린다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` · `ProviderBase` 는 flutter_riverpod 본체가 아니라 misc 에서 나온다.
import 'package:flutter_riverpod/misc.dart' show Override, ProviderBase;
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/app.dart';
import 'package:groo_damda_app/app/router.dart';
import 'package:groo_damda_app/app/session_scope.dart';
import 'package:groo_damda_app/core/auth/auth_events.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/oauth_flow_store.dart';
import 'package:groo_damda_app/core/auth/oauth_link_listener.dart';
import 'package:groo_damda_app/core/auth/session_gate.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/lock/app_lock.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/network/interceptors/auth_interceptor.dart';
import 'package:groo_damda_app/core/network/interceptors/session_interceptor.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/domain/expense_category.dart';
import 'package:groo_damda_app/features/stocks/application/securities_providers.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/namu_stocks_view.dart';
import 'package:groo_damda_app/features/stocks/presentation/toss_stocks_view.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/memo/application/memo_providers.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/core/update/app_update.dart';
import 'package:groo_damda_app/features/auth/presentation/login_screen.dart';
import 'package:groo_damda_app/features/update/presentation/update_gate_screen.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/shared/forms/form_error_callout.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/asset/domain/asset_transfer.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_edit_dialog.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_dialog.dart';
import 'package:groo_damda_app/features/category/presentation/category_edit_dialog.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/memo/domain/memo.dart';
import 'package:groo_damda_app/features/memo/presentation/memo_edit_dialog.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_form.dart';
import 'package:groo_damda_app/features/saving_goal/domain/saving_goal.dart';
import 'package:groo_damda_app/features/saving_goal/presentation/saving_goal_edit_dialog.dart';
import 'package:groo_damda_app/features/todo/domain/todo.dart';
import 'package:groo_damda_app/features/todo/presentation/todo_edit_dialog.dart';
import '../features/asset/asset_form_test_helpers.dart' show buttonLabeled;
import '../support/plain_text.dart';
import '../support/trade_form_sheet.dart';

const _alice = User(
  rowId: 1,
  userId: 'alice',
  userName: 'Alice',
  userEmail: 'alice@example.com',
);
const _bob = User(
  rowId: 2,
  userId: 'bob',
  userName: 'Bob',
  userEmail: 'bob@example.com',
);

/// Alice 는 나무증권에 '앨리스전자' 를 들고 있다.
const _aliceHolding = '앨리스전자';

/// Bob 도 나무증권을 쓰지만 들고 있는 종목이 다르다.
const _bobHolding = '밥화학';

/// 홈 맨 위에 뜨는 순자산 — 사람마다 다르다.
const _aliceNetWorth = '1,234,567';
const _bobNetWorth = '7,654,321';

/// 앱 잠금 화면의 안내 문구.
const _lockedNotice = '잠금을 해제하려면 본인 확인이 필요해요.';

/// 세션 쿠키 이름과, 쿠키가 붙는 주소.
const _sessionCookie = 'desk_access_token';
final _api = Uri.parse('https://desk.invalid/api/v1/');

/// 보유 종목 이름 글 — ds 가 keep-all 을 위해 글 사이에 끼운 줄바꿈 자리(U+2060)를 뺀 글로 찾는다.
Finder _holding(String name) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      (w.data ?? '').replaceAll('\u2060', '').replaceAll('\u200B', '') == name,
);

void main() {
  // ─── 사람이 바뀐다 ───────────────────────────────────────────
  testWidgets('A 가 나가고 B 가 들어오면 — B 는 자기 기능권한·보유 종목을 본다', (tester) async {
    final h = await _pumpApp(tester, signedInAs: _alice);

    // Alice 가 증권 화면을 본다 — 기능권한과 보유 종목이 컨테이너에 받아진다.
    await h.openStocks();
    expect(_holding(_aliceHolding), findsOneWidget);
    expect(h.features?.connectedBrokers, ['NAMU']);
    expect(h.holdingNames, [_aliceHolding]);
    final aliceContainer = h.container;

    await h.signOut();
    await h.signIn(_bob);

    // Bob 은 아직 증권 화면을 열지도 않았다 — 받아 둔 값이 있다면 그건 Alice 것이다.
    // "다시 받는 중(이전 값 보유)" 도 안 된다. 화면은 값이 있으면 그대로 그린다.
    expect(
      h.container.exists(securitiesHoldingsProvider(SecuritiesBroker.namu)),
      isFalse,
      reason: 'Bob 이 읽지도 않은 보유 종목이 컨테이너에 있다 — Alice 가 받아 둔 값이다',
    );
    expect(
      h.container.exists(myFeaturesProvider) ||
          h.container.exists(myFeaturesLoadProvider),
      isFalse,
      reason: 'Alice 의 기능권한이 남아 Bob 에게 어느 증권사 화면을 띄울지 정한다',
    );

    await h.openStocks();
    expect(
      _holding(_aliceHolding),
      findsNothing,
      reason: 'Bob 의 증권 화면에 Alice 의 보유 종목이 떴다',
    );
    expect(_holding(_bobHolding), findsOneWidget);
    expect(h.holdingNames, [_bobHolding]);
    expect(h.server.holdingsAskedBy, [
      'alice',
      'bob',
    ], reason: '보유 종목은 사람마다 그 사람 쿠키로 한 번씩 물어야 한다');
    expect(
      identical(h.container, aliceContainer),
      isFalse,
      reason: '값을 하나씩 비운 게 아니라 컨테이너를 새로 만들어야 한다(SessionScope)',
    );
  });

  testWidgets('문제가 됐던 구독·증권 조회는 하나도 안 넘어간다', (tester) async {
    // 넘어가던 값들이다 — 앱 수명 내내 살고, 로그인 직후의 무효화 목록에도 없던 것들.
    // 목록을 늘려 막지 않았으므로 여기 없는 provider 도 똑같이 새로 시작한다. 이 목록은
    // 버그가 보고된 자리를 못 박아 두는 것뿐이다.
    final reported = <ProviderBase<Object?>>[
      myFeaturesProvider,
      myFeaturesLoadProvider,
      brokerConnectionsProvider,
      mySubscriptionProvider,
      securitiesHoldingsProvider(SecuritiesBroker.namu),
      securitiesPricesProvider((
        broker: SecuritiesBroker.namu,
        symbols: '005930',
      )),
      securitiesHoldingsProvider(SecuritiesBroker.toss),
      securitiesExchangeRateProvider(SecuritiesBroker.toss),
      securitiesCashProvider((broker: SecuritiesBroker.toss, currency: 'KRW')),
      watchGroupsProvider,
      tossRankingsProvider('MARKET_CAP|KR|1D'),
      tossIndicatorPricesProvider,
    ];
    final h = await _pumpApp(tester, signedInAs: _alice);
    final alice = h.container;
    for (final provider in reported) {
      alice.read(provider);
    }
    await h.settle();
    for (final provider in reported) {
      expect(
        alice.exists(provider),
        isTrue,
        reason: '$provider — Alice 가 받아 둔 값',
      );
    }

    await h.signOut();
    await h.signIn(_bob);

    for (final provider in reported) {
      expect(
        h.container.exists(provider),
        isFalse,
        reason: '$provider — Alice 가 받아 둔 값이 Bob 의 컨테이너에 있다',
      );
    }
  });

  testWidgets('B 의 증권 화면은 B 의 연결 증권사로 정해진다 — A 의 기능권한이 남지 않는다', (tester) async {
    // Alice 는 나무, Carol 은 토스를 연결했다. 어느 증권사 화면을 띄울지는 기능권한이
    // 정하므로, Alice 의 값이 남아 있으면 Carol 에게 나무 화면이 뜬다.
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.openStocks();
    expect(find.byType(NamuStocksView), findsOneWidget);

    await h.signOut();
    await h.signIn(_carol);
    await h.openStocks();

    expect(h.features?.connectedBrokers, ['TOSS']);
    expect(
      find.byType(NamuStocksView),
      findsNothing,
      reason: '토스만 연결한 Carol 에게 Alice 의 나무 화면이 떴다',
    );
    expect(find.byType(TossStocksView), findsOneWidget);
    expect(_holding(_aliceHolding), findsNothing);
  });

  testWidgets('로그아웃 없이 곧바로 다른 사람으로 바뀌어도 새로 시작한다', (tester) async {
    // 로그인한 채로 다른 계정의 로그인 콜백이 들어오는 길(딥링크)이다.
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.openStocks();
    expect(_holding(_aliceHolding), findsOneWidget);

    // Alice 의 증권 화면이 **떠 있는 채로** 사람이 바뀐다. 그 뒤 그려지는 프레임마다 본다 —
    // 잠깐이라도 비치면 안 된다.
    await h.signIn(
      _bob,
      everyFrame: () => expect(
        _holding(_aliceHolding),
        findsNothing,
        reason: '보고 있던 Alice 의 증권 화면이 Bob 에게 비쳤다',
      ),
    );

    await h.openStocks();
    expect(_holding(_bobHolding), findsOneWidget);
    expect(_holding(_aliceHolding), findsNothing);
  });

  testWidgets('B 의 응답이 늦어도 — 그 사이 B 의 홈에 A 의 순자산이 비치지 않는다', (tester) async {
    // 홈은 껌뻑임을 막으려고 "값이 있으면 그대로 그린다"(다시 받는 중에도 이전 값을
    // 보여 준다). 사람이 바뀐 자리에서 값을 **다시 받게만** 하면, 그 이전 값이 Alice
    // 것이라 Bob 의 응답이 올 때까지 Alice 의 순자산이 Bob 의 홈에 뜬다. 가짜 서버가
    // 곧바로 답하면 그 틈이 안 보이므로 답을 쥐고 있게 한다.
    final h = await _pumpApp(tester, signedInAs: _alice);
    expect(findPlainContaining(_aliceNetWorth), findsWidgets);

    h.server.holdResponses();
    await h.signOut();
    await h.signIn(
      _bob,
      everyFrame: () => expect(
        findPlainContaining(_aliceNetWorth),
        findsNothing,
        reason: 'Bob 의 홈에 Alice 의 순자산이 비쳤다 — 다시 받는 동안 이전 값을 그렸다',
      ),
    );
    expect(
      findPlainContaining(_bobNetWorth),
      findsNothing,
      reason: '아직 서버가 답하지 않았다',
    );

    h.server.releaseResponses();
    await h.settle();
    expect(findPlainContaining(_bobNetWorth), findsWidgets);
  });

  testWidgets('앞사람 화면에 떠 있던 토스트도 넘어가지 않는다', (tester) async {
    // 토스트는 컨테이너가 아니라 ScaffoldMessenger 가 들고 있고, 그 키가 전역이라
    // 컨테이너를 갈아도 플러터가 새 트리로 옮겨 붙인다 — 따로 걷지 않으면 남는다.
    final h = await _pumpApp(tester, signedInAs: _alice);
    appMessengerKey.currentState!.showSnackBar(
      const SnackBar(
        content: Text('앨리스전자 3주를 담았어요'),
        duration: Duration(minutes: 1),
      ),
    );
    await h.settle();
    expect(findText('앨리스전자 3주를 담았어요'), findsOneWidget);

    // 사라지는 애니메이션 동안에도 글자는 읽힌다 — 바뀐 뒤 첫 프레임부터 없어야 한다.
    await h.signIn(
      _bob,
      everyFrame: () => expect(
        findText('앨리스전자 3주를 담았어요'),
        findsNothing,
        reason: 'Alice 화면의 토스트가 Bob 에게 비쳤다',
      ),
    );
  });

  testWidgets('바뀐 사람이 나갔다 앞사람이 돌아와도 — 서로의 값을 보지 않는다', (tester) async {
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.openStocks();

    await h.signOut();
    await h.signIn(_bob);
    await h.openStocks();
    expect(_holding(_bobHolding), findsOneWidget);

    await h.signOut();
    await h.signIn(_alice);
    await h.openStocks();

    expect(_holding(_bobHolding), findsNothing);
    expect(_holding(_aliceHolding), findsOneWidget);
    expect(h.server.holdingsAskedBy, ['alice', 'bob', 'alice']);
  });

  testWidgets('진짜 AuthNotifier 로도 같다 — 로그아웃하고 다른 사람의 인가코드를 교환한다', (
    tester,
  ) async {
    // 위 테스트들은 인증 대역이 상태만 같은 순서로 밟는다. 여기서는 **진짜
    // `AuthNotifier`** 의 `logout` · `exchangeAndLoginWithCode` 를 그대로 태우고,
    // 쿠키도 진짜 `PersistCookieJar` · `CookieManager` 로 주고받는다. 새 컨테이너는
    // 쿠키 저장소를 새로 열어 세션을 다시 확인하므로, **교환 응답의 쿠키가 기기
    // 저장소에 먼저 내려가 있어야** Bob 으로 들어온다 — 그게 대역으로는 안 보인다.
    final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
    await h.openStocks();
    expect(_holding(_aliceHolding), findsOneWidget);
    expect(h.server.sessionChecks, 1, reason: '앱을 켤 때 한 번 확인한다');
    final aliceContainer = h.container;

    await h.auth((auth) => auth.logout());
    expect(await h.storedSession(), isNull, reason: '로그아웃하면 기기에 쿠키가 남지 않는다');
    expect(
      identical(h.container, aliceContainer),
      isTrue,
      reason: '로그아웃만으로는 안 바꾼다',
    );

    await h.auth(
      (auth) => auth.exchangeAndLoginWithCode(
        code: 'code-of-bob',
        codeVerifier: 'verifier',
        redirectUri: 'porestdesk://oauth/callback',
      ),
    );

    expect(identical(h.container, aliceContainer), isFalse);
    expect(await h.storedSession(), 'bob');
    expect(
      h.container.read(authProvider).value,
      _bob,
      reason: '새 컨테이너가 기기에 저장된 쿠키로 세션을 다시 확인해 Bob 으로 들어와야 한다',
    );
    expect(
      h.server.sessionChecks,
      3,
      reason: '교환 직후 한 번, 새 컨테이너가 한 번 — 그보다 많으면 컨테이너를 되풀이해 만들고 있다',
    );

    await h.openStocks();
    expect(_holding(_bobHolding), findsOneWidget);
    expect(_holding(_aliceHolding), findsNothing);
    expect(h.server.sessionChecks, 3);
  });

  testWidgets('앱 잠금을 켜 둔 기기에서는 — 바뀐 사람에게도 잠금이 다시 걸린다', (tester) async {
    // 새 컨테이너는 앱을 새로 켠 것과 같은 길을 밟는다. 잠금 상태도 컨테이너에 있어서
    // 새 컨테이너는 "안 잠김" 에서 시작하는데, 거기서 멈추면 계정을 바꾸는 것으로
    // 잠금을 지나칠 수 있게 된다.
    final lock = _FakeLock();
    final h = await _pumpApp(tester, signedInAs: _alice, appLock: lock);
    expect(lock.prompts, 1, reason: '앱을 켤 때 본인 확인을 한 번 받는다');
    expect(findText(_lockedNotice), findsNothing, reason: '확인을 통과해 열려 있다');

    // 다음 확인은 통과하지 못한다 — 잠금 화면이 남아 있어야 한다.
    lock.result = AppLockAuthResult.failure;
    await h.signIn(_bob);

    expect(lock.prompts, 2, reason: '사람이 바뀐 뒤 본인 확인을 다시 받아야 한다');
    expect(
      findText(_lockedNotice),
      findsOneWidget,
      reason: '새 컨테이너가 잠금 없이 열렸다',
    );
  });

  testWidgets('앱이 가려진 채로 사람이 바뀌면 — 돌아올 때 옛 셸은 손대지 않는다', (tester) async {
    // 가려진 동안에는 프레임이 없어 컨테이너를 못 바꾼다. 돌아오는 신호는 그래서 **옛
    // 셸이 먼저** 받는데, 거기서 복귀 처리를 하면 곧 버려질 컨테이너로 조회가 나가고
    // 대기 중인 결제 문자를 꺼내 버린다(네이티브는 꺼내는 순간 비운다). 문자는
    // 안드로이드 채널이라 여기서 못 보므로, 같은 자리에서 도는 알림 조회를 센다.
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.signOut();
    final aliceContainer = h.container;

    await h.background();
    await h.signIn(_bob);
    expect(
      identical(h.container, aliceContainer),
      isTrue,
      reason: '전제가 바뀌었다 — 가려진 동안에도 프레임이 돈다면 이 테스트는 다시 봐야 한다',
    );
    final pollsBefore = h.server.notificationPolls;

    await h.foreground();

    expect(identical(h.container, aliceContainer), isFalse);
    expect(h.container.read(authProvider).value, _bob);
    expect(
      h.server.notificationPolls - pollsBefore,
      1,
      reason: '새 컨테이너가 한 번 물어야 한다 — 둘이면 옛 셸도 복귀 처리를 한 것이다',
    );
  });

  // ─── 사람이 그대로다 ─────────────────────────────────────────
  testWidgets('같은 사람의 무음 재인증으로는 새로 시작하지 않는다', (tester) async {
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.openStocks();
    final container = h.container;
    final asked = h.server.holdingsAskedBy.length;

    await h.reauthenticate();
    await h.reauthenticate();

    expect(
      identical(h.container, container),
      isTrue,
      reason: '같은 사람인데 컨테이너를 갈았다 — 쓰는 도중에 앱이 처음부터 다시 열린다',
    );
    expect(
      _holding(_aliceHolding),
      findsOneWidget,
      reason: '보던 화면이 그대로 있어야 한다',
    );
    expect(h.server.holdingsAskedBy, hasLength(asked), reason: '다시 물을 이유가 없다');
  });

  testWidgets('같은 사람이 나갔다 다시 들어오면 그대로 이어 쓴다', (tester) async {
    final h = await _pumpApp(tester, signedInAs: _alice);
    await h.openStocks();
    final container = h.container;

    await h.signOut();
    await h.signIn(_alice);

    expect(identical(h.container, container), isTrue);
    expect(h.holdingNames, [_aliceHolding], reason: '자기 값이다 — 버릴 이유가 없다');
  });

  // ─── 앞사람이 하던 요청 ───────────────────────────────────────
  group('띠의 [다시 시도] · [되돌리기] 는 다음 사람에게 넘어가지 않는다', () {
    // 화면이 띠에 다는 일 그대로 — 컨테이너를 쥐고 저장소로 보낸다
    final requests =
        <(String, Future<void> Function(ProviderContainer container))>[
          (
            '메모 저장(새로 만들기)',
            (c) async => (await c.read(
              memoRepositoryProvider.future,
            )).create(title: '앨리스의 메모'),
          ),
          (
            '예산 복사(월 총 예산 새로 만들기)',
            (c) async => (await c.read(budgetRepositoryProvider.future)).create(
              budgetAmount: 1000,
              budgetYear: 2026,
              budgetMonth: 12,
              silent: true,
            ),
          ),
          (
            '알림 모두 읽음(번호 없음)',
            (c) async => (await c.read(
              notificationRepositoryProvider.future,
            )).markAllRead(),
          ),
          (
            '메모 삭제(번호)',
            (c) async =>
                (await c.read(memoRepositoryProvider.future)).delete(11),
          ),
          (
            '예산 복사 되돌리기(번호)',
            (c) async => (await c.read(
              budgetRepositoryProvider.future,
            )).delete(12, silent: true),
          ),
        ];

    for (final (name, request) in requests) {
      for (final when in _When.values) {
        for (final waiting in [false, true]) {
          testWidgets('$name — ${when.label}, ${waiting ? '기다리는' : '떠 있는'} 띠', (
            tester,
          ) async {
            final h = await _pumpApp(
              tester,
              signedInAs: _alice,
              realAuth: true,
            );
            final container = h.container;
            final host = PSnackbar.appHostKey.currentState!;
            if (waiting) {
              host.show(
                message: '앞 띠예요.',
                // 화면만 여는 액션 — 로그인이 끝나도 남아 뒤의 띠를 기다리게 한다
                action: PSnackbarAction(
                  label: '앞 일',
                  sendsRequest: false,
                  onPressed: () {},
                ),
              );
            }
            Object? failure;
            host.show(
              message: '하지 못했어요.',
              action: PSnackbarAction(
                label: '다시 시도',
                onPressed: () => unawaited(
                  request(container).catchError((Object e) {
                    failure = e;
                  }),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 200));

            await h.leaveTo(_bob, when);
            if (waiting && inBand('앞 일').evaluate().isNotEmpty) {
              await tester.tap(inBand('앞 일'));
              await h.settle();
            }
            final retry = inBand('다시 시도');
            final shown = retry.evaluate().isNotEmpty;
            if (shown) await tester.tap(retry, warnIfMissed: false);
            await h.settle();
            h.server.heldCheck?.complete();
            await h.settle();
            expect(shown, isFalse, reason: '앞사람의 요청을 보내는 띠가 남았다');
            expect(failure, isNull, reason: '띠가 눌렸다');
            expect(h.server.landedOn(_bob), isEmpty);
          });
        }
      }
    }

    // 띠를 누르지 않아도 하던 일이 이어서 보낼 수 있다 — 연결이 막는다
    for (final (name, request) in requests) {
      for (final when in _When.values) {
        testWidgets('$name — ${when.label}에 하던 일이 그냥 보낸다', (tester) async {
          final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
          final container = h.container;
          await container.read(dioProvider.future);
          await h.leaveTo(_bob, when);
          Object? failure;
          if (when == _When.switched) {
            // 앞 컨테이너는 버려졌다 — 보낼 연결을 새로 얻지 못한다
            expect(() => request(container), throwsA(anything));
          } else {
            unawaited(
              request(container).catchError((Object e) {
                failure = e;
              }),
            );
            await h.settle();
            expect((failure! as ApiException).isSessionEnded, isTrue);
          }
          expect(h.server.writes, isEmpty, reason: '아무 계정으로도 나가지 않는다');
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final when in [_When.checking, _When.switched]) {
      testWidgets('여러 건 중 첫 요청이 늦다 — ${when.label}에 이어지는 나머지', (tester) async {
        final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
        final first = h.server.heldWrite = Completer<void>();
        final repo = await h.container.read(budgetRepositoryProvider.future);
        final failed = <int>[];
        unawaited(() async {
          for (var i = 0; i < 3; i++) {
            try {
              await repo.create(
                budgetAmount: i,
                budgetYear: 2026,
                budgetMonth: 12,
                silent: true,
              );
            } catch (_) {
              failed.add(i);
            }
          }
        }());
        await h.settle();
        await h.leaveTo(_bob, when);
        first.complete();
        await h.settle();
        h.server.heldCheck?.complete();
        await h.settle();
        expect(h.server.landedOn(_bob), isEmpty);
        expect(h.server.writes, hasLength(1), reason: '이미 떠난 한 건뿐이다');
        expect(failed, [1, 2]);
      });
    }

    testWidgets('교환을 보내기 전에 닫는다 — 서버가 교환을 받았을 때 이미 닫혀 있다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      final gate = h.container.read(sessionGateProvider);
      final seen = <bool>[];
      h.server.onExchange = () => seen.add(gate.isOpen);
      // 로그인한 채로 링크로 다른 사람의 코드가 온다 — 앞의 로그아웃이 닫아 주지 않는다
      expect(gate.isOpen, isTrue);
      h.server.heldCheck = Completer<void>();
      final container = h.container;
      h.exchange(_bob);
      await h.settle();
      expect(seen, [false]);
      unawaited(
        Future(() async {
          final repo = await container.read(memoRepositoryProvider.future);
          await repo.create(title: '앨리스의 메모');
        }).catchError((_) {}),
      );
      await h.settle();
      expect(h.server.writes, isEmpty);
      h.server.heldCheck!.complete();
      await h.settle();
      expect(h.server.writes, isEmpty);
      expect(await h.storedSession(), 'bob');
    });

    testWidgets('로그인한 채 받은 코드가 거절되면 쓰던 사람은 그대로 보낸다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.server.rejectsExchange = true;
      h.exchange(_bob);
      await h.settle();
      await h.createMemo();
      expect(h.server.landedOn(_alice), ['POST /memo']);
    });

    testWidgets('교환 뒤 확인만 실패하면 앞사람 화면에 머물지 않는다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.server.failsCheck = true;
      h.exchange(_bob);
      await h.settle();
      final auth = h.container.read(authProvider);
      expect(auth.hasError, isTrue);
      expect(auth.value, isNull);
      expect(h.container.read(sessionGateProvider).isOpen, isFalse);
    });

    testWidgets('요청이 401 이면(로그인이 풀림) 그 띠를 버린다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.showRetryBand();
      h.server.expired = true;
      await tester.pump(const Duration(milliseconds: 200));
      await h.createMemo();
      expect(h.container.read(authProvider).value, isNull);
      expect(inBand('다시 시도'), findsNothing);
    });
  });

  // ─── 로그인이 이어지면 막지 않는다 ─────────────────────────────
  group('쓰던 사람의 요청은 막히지 않는다', () {
    testWidgets('앱을 가렸다가 앞으로 가져와도', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.showRetryBand();
      await h.background();
      await h.foreground();
      expect(inBand('다시 시도'), findsOneWidget);
      await tester.tap(inBand('다시 시도'));
      await h.settle();
      expect(h.server.landedOn(_alice), ['POST /memo']);
    });

    testWidgets('오프라인이었다가 돌아와도 — 세션 확인까지 연결로 실패했어도', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.showRetryBand();
      h.server.offline = true;
      await h.createMemo();
      h.container.invalidate(authProvider);
      await h.settle();
      expect(h.container.read(authProvider).hasError, isTrue);
      expect(h.server.writes, isEmpty);
      expect(inBand('다시 시도'), findsOneWidget);

      h.server.offline = false;
      await tester.tap(inBand('다시 시도'));
      await h.settle();
      expect(h.server.landedOn(_alice), ['POST /memo']);
    });

    testWidgets('서버가 토큰을 새로 주면 저장하고 이어 쓴다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.server.renews = true;
      await h.createMemo();
      await h.createMemo();
      expect(h.server.landedOn(_alice), ['POST /memo', 'POST /memo']);
      expect(await h.storedSession(), 'alice');
    });

    testWidgets('같은 사람이 다시 로그인하면 보낼 수 있다 — 앞 띠의 [다시 시도] 는 버렸다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      h.showRetryBand();
      await tester.pump(const Duration(milliseconds: 200));
      await h.leaveTo(_alice, _When.switched);
      expect(inBand('다시 시도'), findsNothing);
      await h.createMemo();
      expect(h.server.landedOn(_alice), ['POST /memo']);
    });
  });

  // ─── 앞사람의 늦은 답 ─────────────────────────────────────────
  group('앞사람의 늦은 답', () {
    testWidgets('답이 가져온 쿠키로 새 사람의 로그인을 덮지 않는다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      final held = h.server.heldWrite = Completer<void>();
      h.server.renews = true;
      await h.createMemo();
      expect(h.server.landedOn(_alice), ['POST /memo'], reason: '이미 떠났다');
      await h.leaveTo(_bob, _When.switched);
      expect(await h.storedSession(), 'bob');
      held.complete();
      await h.settle();
      expect(await h.storedSession(), 'bob');
    });

    testWidgets('로그아웃으로 지운 쿠키를 되살리지 않는다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      final held = h.server.heldWrite = Completer<void>();
      h.server.renews = true;
      await h.createMemo();
      await h.leaveTo(_bob, _When.signedOut);
      held.complete();
      await h.settle();
      expect(await h.storedSession(), isNull);
    });

    for (final tone in [PSnackbarTone.neutral, PSnackbarTone.critical]) {
      testWidgets('사람이 바뀐 뒤에는 ${tone.name} 띠도 띄우지 않는다', (tester) async {
        final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
        final snack = PSnackbar.of(
          tester.element(find.byType(Navigator).first),
        );
        await h.leaveTo(_bob, _When.switched);
        snack.show(message: '앨리스의 결과예요.', tone: tone);
        await h.settle();
        expect(inBand('앨리스의 결과예요.'), findsNothing);
        // 새 사람의 띠는 뜬다
        PSnackbar.of(
          tester.element(find.byType(Navigator).first),
        ).show(message: '밥의 결과예요.', tone: tone);
        await h.settle();
        expect(inBand('밥의 결과예요.'), findsOneWidget);
      });
    }

    testWidgets('막힌 쓰기의 실패는 띠로 알리지 않는다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      final container = h.container;
      final snack = PSnackbar.of(tester.element(find.byType(Navigator).first));
      await h.leaveTo(_bob, _When.checking);
      unawaited(() async {
        try {
          final repo = await container.read(memoRepositoryProvider.future);
          await repo.create(title: '앨리스의 메모');
        } catch (_) {
          snack.show(message: '못 했어요.', tone: PSnackbarTone.critical);
        }
      }());
      await h.settle();
      expect(inBand('못 했어요.'), findsNothing);
    });

    testWidgets('로그인이 풀려 실패한 저장은 액션 없는 글로 알린다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      final container = h.container;
      final snack = PSnackbar.of(tester.element(find.byType(Navigator).first));
      h.server.expired = true;
      unawaited(() async {
        try {
          final repo = await container.read(memoRepositoryProvider.future);
          await repo.create(title: '앨리스의 메모');
        } catch (_) {
          snack.show(message: '메모를 못 했어요.', tone: PSnackbarTone.critical);
        }
      }());
      await h.settle();
      expect(h.container.read(authProvider).value, isNull);
      expect(inBand('메모를 못 했어요.'), findsOneWidget);
    });
  });

  // ─── 액션 없는 띠 ─────────────────────────────────────────────
  group('액션 없는 띠', () {
    testWidgets('로그인 화면과 같은 사람의 재로그인에는 남는다', (tester) async {
      final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
      PSnackbar.appHostKey.currentState!.show(message: '저장했어요.');
      await h.leaveTo(_alice, _When.signedOut);
      expect(inBand('저장했어요.'), findsOneWidget);
      await h.leaveTo(_alice, _When.switched);
      expect(inBand('저장했어요.'), findsOneWidget);
    });

    for (final waiting in [false, true]) {
      testWidgets(
        '다른 사람의 화면에는 한 프레임도 비치지 않는다 — ${waiting ? '기다리는' : '떠 있는'} 띠',
        (tester) async {
          final h = await _pumpApp(tester, signedInAs: _alice, realAuth: true);
          final alices = h.container;
          final host = PSnackbar.appHostKey.currentState!;
          if (waiting) {
            host.show(
              message: '앞 띠예요.',
              action: PSnackbarAction(
                label: '열기',
                sendsRequest: false,
                onPressed: () {},
              ),
            );
          }
          host.show(message: '앨리스의 거래를 저장했어요.');
          await h.leaveTo(_bob, _When.checking);
          expect(
            inBand(waiting ? '앞 띠예요.' : '앨리스의 거래를 저장했어요.'),
            findsOneWidget,
            reason: '전제 — 확인이 끝나기 전에는 떠 있다',
          );
          h.server.heldCheck!.complete();
          for (var i = 0; i < 80; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            if (identical(h.container, alices)) continue;
            expect(inBand('앞 띠예요.'), findsNothing);
            expect(inBand('앨리스의 거래를 저장했어요.'), findsNothing);
          }
          expect(identical(h.container, alices), isFalse);
        },
      );
    }
  });

  // ─── 저장하는 사이 폼이 사라진다 ─────────────────────────────
  group('저장하는 사이 폼이 사라지면 실패를 띠로 알린다', () {
    const later = ' 잠시 뒤 다시 시도해주세요.';
    Finder save() => buttonLabeled('저장');
    // 폼 맨 위의 실패 글 — 띠는 늘 대상의 이름으로 시작하는 두 문장이거나 [다시 시도] 를 단다
    final inForm = find.descendant(
      of: find.byWidgetPredicate((w) => w is PCallout || w is FormErrorCallout),
      matching: findTextContaining('하지 못했어요.'),
    );

    Future<_Harness> open(
      WidgetTester tester,
      void Function(BuildContext) show,
    ) async {
      final h = await _pumpApp(
        tester,
        signedInAs: _alice,
        realAuth: true,
        assets: [_bank, _card, _invest],
        categories: [_food],
      );
      show(tester.element(find.byType(DashboardScreen)));
      await h.settle();
      if (save().evaluate().isEmpty) {
        // 매매는 새 기록이라 채운다 — 미리보기가 끝난 뒤에 돌려준다
        await tester.enterText(find.byType(TextField).at(0), '3');
        await tester.enterText(find.byType(TextField).at(1), '150000');
        await h.settle();
      }
      return h;
    }

    Future<void> submit(WidgetTester tester) => tester.tap(
      (save().evaluate().isEmpty ? buttonLabeled('매수 기록') : save()).last,
    );

    for (final (name, show, failed) in _forms) {
      testWidgets('$name — 로그인이 풀리면 로그인 화면에서 말한다', (tester) async {
        final h = await open(tester, show);
        h.server.expired = true;
        await submit(tester);
        await h.settle();
        expect(h.container.read(authProvider).value, isNull);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(inForm, findsNothing);
        expect(inBand('$failed$later'), findsOneWidget);
        expect(inBand('다시 시도'), findsNothing);
      });

      testWidgets('$name — 업데이트 화면이 앞을 막은 뒤의 실패', (tester) async {
        final h = await open(tester, show);
        final held = h.server.heldWrite = Completer<void>();
        h.server.writeStatus = 500;
        await submit(tester);
        await h.settle();
        await h.releaseUpdate();
        expect(find.byType(UpdateGateScreen), findsOneWidget);
        expect(inForm, findsNothing);
        held.complete();
        await h.settle();
        // 메모는 쓴 글을 쥐고 있어 [다시 시도] 를 단다
        final memo = name == '메모';
        expect(inBand(memo ? failed : '$failed$later'), findsOneWidget);
        expect(inBand('다시 시도'), memo ? findsOneWidget : findsNothing);
      });

      testWidgets('$name — 폼이 그대로면 폼만 말한다', (tester) async {
        final h = await open(tester, show);
        h.server.writeStatus = 500;
        await submit(tester);
        await h.settle();
        expect(inForm, findsOneWidget);
        expect(inBand(failed), findsNothing);
        expect(inBand('$failed$later'), findsNothing);
      });
    }

    for (final (name, status, code, form, text) in [
      ('거절', 400, 'X', 3, '할 일을 저장하지 못했어요.'),
      ('잦은 요청', 429, 'X', 3, '할 일을 저장하지 못했어요.$later'),
      ('메모의 거절', 400, 'X', 4, '메모를 저장하지 못했어요.'),
      (
        '까닭이 있는 거절',
        400,
        'AST_036',
        9,
        '자산을 저장하지 못했어요. 외화 자산은 환율을 입력해야 저장할 수 있어요.',
      ),
      ('보유 수량 부족', 400, 'ASSET_012', 12, '매매 기록을 저장하지 못했어요. 보유 수량이 부족해요.'),
      ('응답 없음', null, null, 3, '저장됐는지 확인하지 못했어요.'),
      ('메모의 응답 없음', null, null, 4, '저장됐는지 확인하지 못했어요.'),
    ]) {
      testWidgets('떠난 뒤 — $name', (tester) async {
        final h = await open(tester, _forms[form].$2);
        final held = h.server.heldWrite = Completer<void>();
        h.server
          ..writeStatus = status
          ..writeCode = code
          ..losesWrites = status == null;
        await submit(tester);
        await h.settle();
        await h.releaseUpdate();
        held.complete();
        await h.settle();
        expect(inBand(text), findsOneWidget);
        expect(inBand('다시 시도'), findsNothing);
      });
    }

    testWidgets('메모 — [다시 시도] 의 답이 없으면 또 보내게 하지 않는다', (tester) async {
      final h = await open(tester, _forms[4].$2);
      final held = h.server.heldWrite = Completer<void>();
      h.server.writeStatus = 500;
      await submit(tester);
      await h.settle();
      await h.releaseUpdate();
      held.complete();
      await h.settle();
      h.server.losesWrites = true;
      await tester.tap(inBand('다시 시도'));
      await h.settle();
      await h.settle();
      expect(inBand('저장됐는지 확인하지 못했어요.'), findsOneWidget);
      expect(inBand('다시 시도'), findsNothing);
      expect(h.server.writes, hasLength(2));
    });

    testWidgets('다른 사람이 로그인하면 그 띠는 남지 않는다', (tester) async {
      final h = await open(tester, _forms[3].$2);
      h.server.expired = true;
      await submit(tester);
      await h.settle();
      expect(inBand('할 일을 저장하지 못했어요.$later'), findsOneWidget);
      h.server.expired = false;
      h.exchange(_bob);
      await h.settle();
      expect(h.container.read(authProvider).value?.userId, 'bob');
      expect(inBand('할 일을 저장하지 못했어요.$later'), findsNothing);
    });
  });

  // ─── 왜 비우는 것으로는 안 되나 ───────────────────────────────
  test('dio 를 무효화하는 것으로는 부족하다 — 다시 받는 동안 앞사람 값이 남는다', () async {
    // 설계의 근거를 못 박는다. 무효화는 riverpod 에서 "비우기" 가 아니라 "다시 받기" 라,
    // 다시 받는 동안 이전 값을 그대로 들고 있다. 이 앱의 화면은 값이 있으면 그대로
    // 그리므로(껌뻑임 방지) 그 값이 Bob 의 화면에 뜬다. 그래서 컨테이너를 새로 만든다.
    final server = _Server()..signedIn = _alice;
    final container = ProviderContainer.test(overrides: [_fakeDio(server)]);

    final alice = await container.read(
      securitiesHoldingsProvider(SecuritiesBroker.namu).future,
    );
    expect(alice.items.single.name, _aliceHolding);

    server.signedIn = _bob;
    container.invalidate(dioProvider);
    final reloading = container.read(
      securitiesHoldingsProvider(SecuritiesBroker.namu),
    );

    expect(reloading.isLoading, isTrue);
    expect(
      reloading.value?.items.single.name,
      _aliceHolding,
      reason:
          '전제가 바뀌었다 — riverpod 이 다시 받는 동안 이전 값을 안 들고 있다면 '
          'SessionScope 의 근거를 다시 봐야 한다',
    );

    // 반면 새 컨테이너는 아무것도 들고 있지 않다.
    final fresh = ProviderContainer.test(overrides: [_fakeDio(server)]);
    expect(
      fresh.read(securitiesHoldingsProvider(SecuritiesBroker.namu)).hasValue,
      isFalse,
    );
    final bob = await fresh.read(
      securitiesHoldingsProvider(SecuritiesBroker.namu).future,
    );
    expect(bob.items.single.name, _bobHolding);
  });
}

/// 떠 있는 띠 안의 글 — 화면의 실패 자리에도 같은 이름의 버튼이 있다.
Finder inBand(String text) => find.descendant(
  of: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_PSnackbarItem'),
  matching: findText(text),
);

/// Alice 가 나간 뒤 어느 틈에 누르나.
enum _When {
  signedOut('로그인 화면'),
  checking('새 사람 확인 중'),
  switched('바뀐 뒤');

  const _When(this.label);
  final String label;
}

const _carol = User(
  rowId: 3,
  userId: 'carol',
  userName: 'Carol',
  userEmail: 'carol@example.com',
);

const _everyone = [_alice, _bob, _carol];

/// 업데이트 확인 — 처음에는 새 버전이 없다.
class _Update extends Notifier<UpdateStatus> {
  @override
  UpdateStatus build() => const UpdateStatus(currentBuild: 1, latest: null);

  void release() => state = const UpdateStatus(
    currentBuild: 1,
    latest: AppRelease(
      version: '9.9.9',
      buildNumber: 2,
      androidFile: 'a.apk',
      iosFile: 'a.ipa',
      notes: '',
      minBuildNumber: 2,
    ),
  );
}

final _update = NotifierProvider<_Update, UpdateStatus>(_Update.new);

// ─── 저장하는 사이 사라지는 폼 ─────────────────────────────────

const _bank = Asset(
  rowId: 8,
  assetName: '주거래',
  assetType: 'BANK_ACCOUNT',
  balance: 1200000,
  isIncludedInTotal: 'Y',
);
const _card = Asset(
  rowId: 7,
  assetName: '카드',
  assetType: 'CREDIT_CARD',
  balance: -500000,
  isIncludedInTotal: 'Y',
  creditLimit: 5000000,
  paymentDay: 14,
);
const _invest = Asset(
  rowId: 12,
  assetName: '투자',
  assetType: 'INVESTMENT',
  balance: 5000000,
  isIncludedInTotal: 'Y',
);
const _food = ExpenseCategory(
  rowId: 5,
  categoryName: '식비',
  icon: 'utensils',
  color: '#2c70bf',
  expenseType: 'EXPENSE',
);

/// 있던 것을 고치는 폼 — 바로 [저장] 할 수 있다. (이름, 여는 법, 떠난 뒤의 글)
final _forms = <(String, void Function(BuildContext), String)>[
  (
    '거래',
    (c) => showAddTxSheet(
      c,
      edit: const Expense(
        rowId: 1,
        expenseType: 'EXPENSE',
        amount: 5000,
        categoryRowId: 5,
        assetRowId: 8,
        expenseDate: '2026-12-01T10:00:00',
      ),
    ),
    '거래를 저장하지 못했어요.',
  ),
  (
    '이체',
    (c) => showAddTxSheet(
      c,
      editTransfer: const AssetTransfer(
        rowId: 1,
        fromAssetRowId: 8,
        toAssetRowId: 12,
        amount: 5000,
        transferDate: '2026-12-01T10:00:00',
      ),
    ),
    '이체를 저장하지 못했어요.',
  ),
  (
    '반복 거래',
    (c) => showRecurringFormSheet(
      c,
      recurring: const RecurringTransaction(
        rowId: 1,
        expenseType: 'EXPENSE',
        frequency: 'MONTHLY',
        amount: 5000,
        categoryRowId: 5,
        assetRowId: 8,
        dayOfMonth: 1,
        executionTime: '09:00:00',
        startDate: '2026-12-01',
      ),
    ),
    '반복 거래를 저장하지 못했어요.',
  ),
  (
    '할 일',
    (c) => showTodoEditDialog(c, edit: const Todo(rowId: 1, title: '장보기')),
    '할 일을 저장하지 못했어요.',
  ),
  (
    '메모',
    (c) => showMemoEditDialog(c, edit: const Memo(rowId: 1, title: '메모')),
    '메모를 저장하지 못했어요.',
  ),
  (
    '예산',
    (c) => showBudgetEditDialog(
      c,
      year: 2026,
      month: 12,
      edit: const Budget(
        rowId: 1,
        budgetAmount: 100000,
        budgetYear: 2026,
        budgetMonth: 12,
      ),
    ),
    '예산을 저장하지 못했어요.',
  ),
  (
    '저축 목표',
    (c) => showSavingGoalEditDialog(
      c,
      edit: const SavingGoal(rowId: 1, title: '여행', targetAmount: 100000),
    ),
    '저축 목표를 저장하지 못했어요.',
  ),
  (
    '일정',
    (c) => showCalendarEventDialog(
      c,
      edit: const CalendarEvent(
        rowId: 1,
        title: '회의',
        startDate: '2026-12-01T10:00:00',
        endDate: '2026-12-01T11:00:00',
      ),
    ),
    '일정을 저장하지 못했어요.',
  ),
  ('카테고리', (c) => showCategoryEditDialog(c, edit: _food), '카테고리를 저장하지 못했어요.'),
  ('계좌', (c) => showAssetEditForm(c, _bank), '자산을 저장하지 못했어요.'),
  ('카드', (c) => showAssetEditForm(c, _card), '자산을 저장하지 못했어요.'),
  ('투자', (c) => showAssetEditForm(c, _invest), '자산을 저장하지 못했어요.'),
  (
    '매매',
    (c) => showTradeFormSheet(
      c,
      asset: _invest,
      holding: const AssetHolding(
        rowId: 3,
        linked: true,
        tossSymbol: 'SPY',
        quantity: '10',
      ),
    ),
    '매매 기록을 저장하지 못했어요.',
  ),
];

// ─── 서버 대역 ─────────────────────────────────────────────────

/// 쿠키가 가리키는 사람에 따라 다르게 답하는 가짜 서버.
class _Server implements HttpClientAdapter {
  /// 지금 쿠키가 가리키는 사람 — 로그인하면 바뀌고, 로그아웃하면 비워진다.
  /// 인증 대역([_FakeAuth])이 쿠키 노릇까지 대신할 때 쓴다.
  User? signedIn;

  /// 켜면 [signedIn] 이 아니라 **요청에 실려 온 쿠키**로 사람을 가린다 — 진짜
  /// `AuthNotifier` 와 진짜 쿠키 저장소를 태울 때.
  bool readsCookie = false;

  /// 알림 목록을 물은 횟수 — 알림 폴러가 한 번 돌 때마다 하나.
  int notificationPolls = 0;

  /// 보유 종목을 **누구 쿠키로** 물었는지, 물은 순서대로.
  final holdingsAskedBy = <String>[];

  /// 세션 확인(`/auth/check`)이 들어온 횟수.
  int sessionChecks = 0;

  /// 세션 확인만 붙잡는다 — 새 사람의 쿠키는 이미 내려왔고 누구인지는 아직 모르는 틈.
  Completer<void>? heldCheck;

  /// 교환 요청이 닿은 순간 부른다.
  void Function()? onExchange;

  /// 교환을 거절한다 — 쿠키는 그대로다.
  bool rejectsExchange = false;

  /// 세션 확인이 서버 오류다.
  bool failsCheck = false;

  /// 로그인이 풀렸다 — 모든 요청이 401.
  bool expired = false;

  /// 쓰기를 이 상태로 거절한다([writeCode] — 서버 오류 코드).
  int? writeStatus;
  String? writeCode;

  /// 쓰기의 답을 잃는다 — 요청은 닿았다.
  bool losesWrites = false;

  /// 연결이 없다.
  bool offline = false;

  /// 답마다 토큰 쿠키를 새로 준다(서버의 세션 잇기).
  bool renews = false;

  /// 쓰기 요청 — 누구 쿠키로 무엇을 했고 서버가 받아들였는가. 번호가 달린 것은 모두 Alice 것이라 다른 사람이면 거절한다(서버의
  /// 소유자 확인과 같다). 번호가 없는 것은 그 쿠키의 사람 것이 된다.
  final writes = <({String who, String what, bool accepted})>[];

  /// 새 사람에게 남은 것.
  List<String> landedOn(User user) => [
    for (final w in writes)
      if (w.who == user.userId && w.accepted) w.what,
  ];

  /// 쓰기 하나를 붙잡는다 — 앞 사람이 시작한 여러 건의 첫 요청이 늦다.
  Completer<void>? heldWrite;

  /// 잡혀 있으면 요청이 답을 못 받고 기다린다 — 느린 네트워크.
  Completer<void>? _held;

  /// 지금부터 들어오는 요청의 답을 쥐고 있는다.
  void holdResponses() => _held = Completer<void>();

  /// 쥐고 있던 답을 전부 돌려준다.
  void releaseResponses() {
    _held?.complete();
    _held = null;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    // 누구의 요청인지는 **보낼 때의 쿠키**로 정해진다 — 늦게 답해도 바뀌지 않는다.
    final who = _sender(options);
    await _held?.future;
    final path = options.uri.path;
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }

    // 인증 — 진짜 `AuthNotifier` 를 태울 때만 온다.
    if (path.endsWith('/auth/check')) {
      sessionChecks++;
      await heldCheck?.future;
      if (failsCheck) return _json(500, null);
      return who == null ? _json(401, null) : _json(200, who.toJson());
    }
    if (path.endsWith('/auth/exchange-code')) {
      onExchange?.call();
      if (rejectsExchange) return _json(400, null);
      // 인가코드가 곧 로그인하는 사람이다. 세션은 응답의 쿠키로 내려간다.
      final code = (options.data as Map)['code'] as String;
      final user = _everyone.firstWhere((u) => code == 'code-of-${u.userId}');
      return _json(
        200,
        null,
        setCookie: '$_sessionCookie=${user.userId}; Path=/',
      );
    }
    // 로그아웃 — 쿠키는 앱이 자기 저장소에서 지운다.
    if (path.endsWith('/auth/logout')) return _json(200, null);
    if (who == null || expired) return _json(401, null);

    if (options.method != 'GET') {
      final held = heldWrite;
      heldWrite = null;
      final numbered = RegExp(r'/\d+').hasMatch(path);
      final accepted = !numbered || who == _alice;
      writes.add((
        who: who.userId,
        what: '${options.method} ${path.split('/api/v1').last}',
        accepted: accepted,
      ));
      await held?.future;
      if (losesWrites) {
        throw DioException.receiveTimeout(
          timeout: Duration.zero,
          requestOptions: options,
        );
      }
      if (writeStatus case final status?) {
        return _json(status, null, code: writeCode);
      }
      return accepted
          ? _json(
              200,
              {'rowId': 900},
              setCookie: renews
                  ? '$_sessionCookie=${who.userId}; Path=/'
                  : null,
            )
          : _json(403, null);
    }

    if (path.endsWith('/splits')) {
      return _json(200, {'splits': <Object>[]});
    }
    if (path.endsWith('/notifications')) {
      notificationPolls++;
      return _json(200, {'notifications': <Object>[]});
    }
    if (path.endsWith('/assets/summary')) {
      return _json(200, {
        'netWorth': who.userId == 'alice' ? 1234567 : 7654321,
      });
    }
    if (path.endsWith('/users/me/features')) {
      final broker = who.userId == 'carol' ? 'TOSS' : 'NAMU';
      return _json(200, {
        'features': ['SECURITIES'],
        'connectedBrokers': [broker],
        'primaryBroker': broker,
      });
    }
    if (path.endsWith('/securities/holdings') &&
        options.uri.queryParameters['broker'] == 'NAMU') {
      // 나무 국내 · 해외 잔고는 서버가 합쳐 한 번에 준다 — 사람마다 몇 번 물었는지 센다.
      holdingsAskedBy.add(who.userId);
      return _json(200, {
        'broker': 'NAMU',
        'accountId': '${who.userId}-account',
        'items': [
          {
            'symbol': '000001',
            'name': who.userId == 'alice' ? _aliceHolding : _bobHolding,
            'currency': 'KRW',
            'quantity': '3',
            'evalAmount': '1000',
            'profitLoss': '10',
            'profitRate': '1.0',
          },
        ],
        'byCurrency': [
          {
            'currency': 'KRW',
            'evalAmount': '1000',
            'profitLoss': '10',
            'profitRate': '1.0',
            'count': 1,
          },
        ],
        'totalKrw': null,
        'asOf': '2026-12-14T10:00:00+09:00',
      });
    }
    // 이 테스트가 보지 않는 조회 — 화면은 자기 에러 상태를 그린다.
    return _json(404, null);
  }

  User? _sender(RequestOptions options) {
    if (!readsCookie) return signedIn;
    final sent = '${options.headers[HttpHeaders.cookieHeader] ?? ''}';
    final id = RegExp('$_sessionCookie=(\\w+)').firstMatch(sent)?.group(1);
    return _everyone.where((u) => u.userId == id).firstOrNull;
  }

  ResponseBody _json(
    int status,
    Object? data, {
    String? setCookie,
    String? code,
  }) => ResponseBody.fromString(
    jsonEncode({
      'success': status == 200,
      'data': data,
      'message': 'fake',
      'code': ?code,
    }),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      if (setCookie != null) HttpHeaders.setCookieHeader: [setCookie],
    },
  );

  @override
  void close({bool force = false}) {}
}

/// dio 하나의 연결 — 닫으면 보내지 못한다(IOHttpClientAdapter 와 같다). 서버는 여럿이 함께 쓴다.
class _Adapter implements HttpClientAdapter {
  _Adapter(this._server);
  final _Server _server;
  bool _closed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (_closed) throw StateError('닫힌 연결');
    return _server.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _closed = true;
}

/// 진짜 repository 들이 가짜 서버를 타게 한다 — provider 를 하나씩 덮지 않는다.
/// 덮으면 "다시 물었는가" 를 볼 수 없다.
///
/// [cookies] 를 켜면 앱과 같이 쿠키 저장소를 끼운다 — 응답의 쿠키를 저장하고 요청에 싣는다.
Override _fakeDio(_Server server, {bool cookies = false}) =>
    dioProvider.overrideWith((ref) async {
      final dio = Dio(BaseOptions(baseUrl: '$_api'))
        ..httpClientAdapter = _Adapter(server);
      // 진짜 dioProvider 와 같다 — 버려진 컨테이너의 dio 는 더 보내지 못한다
      ref.onDispose(dio.close);
      if (cookies) {
        final jar = await ref.watch(cookieJarProvider.future);
        // 진짜 dioProvider 와 같은 순서 — dio_session_test 가 그 순서를 지킨다
        final gate = ref.watch(sessionGateProvider);
        dio.interceptors
          ..add(SessionCookieManager(jar, gate))
          ..add(SessionInterceptor(gate))
          ..add(
            AuthInterceptor(
              onUnauthorized: () => Future.microtask(() {
                if (!ref.mounted) return;
                ref.read(sessionExpiredProvider.notifier).bump();
              }),
            ),
          );
      }
      return dio;
    });

/// 인증 대역 — 서버의 쿠키([_Server.signedIn])와 같이 움직인다.
///
/// 진짜 [AuthNotifier] 는 SSO·쿠키 저장소를 물고 있어 여기서는 못 쓴다. 대신 상태를
/// **같은 순서로** 밟는다(로딩 → 확정). 새 컨테이너가 뜨면 [build] 가 쿠키로 세션을
/// 다시 확인하는 것도 같다.
class _FakeAuth extends AuthNotifier {
  _FakeAuth(this._server);
  final _Server _server;
  int _reauths = 0;

  @override
  Future<User?> build() async => _server.signedIn;

  void signInForTest(User user) {
    state = const AsyncLoading();
    _server.signedIn = user;
    state = AsyncData(user);
  }

  void signOutForTest() {
    state = const AsyncLoading();
    _server.signedIn = null;
    state = const AsyncData(null);
  }

  void reauthenticateForTest() {
    _reauths++;
    state = AsyncData(
      _server.signedIn!.copyWith(userName: 'Reauthenticated $_reauths'),
    );
  }
}

/// 쿠키 저장소 대역 — 기기 보안 저장소 대신 메모리에 둔다.
class _MemoryCookieStorage implements Storage {
  final _values = <String, String>{};

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<void> deleteAll(List<String> keys) async =>
      keys.forEach(_values.remove);
}

/// OAuth 흐름 보관소 대역 — 로그아웃이 남기는 "다음 로그인은 폼 강제" 표시만 받는다.
class _MemoryFlowStore extends OAuthFlowStore {
  bool _forcePrompt = false;

  @override
  Future<void> markForceLoginPrompt() async => _forcePrompt = true;

  @override
  Future<bool> isForceLoginPrompt() async => _forcePrompt;

  @override
  Future<void> clearForceLoginPrompt() async => _forcePrompt = false;
}

/// 생체인증 대역 — OS 프롬프트 없이 정해 둔 결과를 돌려준다.
class _FakeLock extends AppLockAuth {
  _FakeLock() : super(LocalAuthentication());

  AppLockAuthResult result = AppLockAuthResult.success;

  /// 본인 확인을 받은 횟수.
  int prompts = 0;

  @override
  Future<bool> isDeviceSupported() async => true;

  @override
  Future<AppLockAuthResult> authenticate({
    required String reason,
    required String signInTitle,
    required String cancelLabel,
  }) async {
    prompts++;
    return result;
  }
}

// ─── 하네스 ───────────────────────────────────────────────────

class _Harness {
  _Harness(this.tester, this.server, this._device);
  final WidgetTester tester;
  final _Server server;

  /// 기기의 쿠키 저장소 — 컨테이너가 몇 번 바뀌어도 하나다.
  final _MemoryCookieStorage _device;

  /// 기기에 저장된 세션 쿠키가 가리키는 사람. 없으면 `null`.
  ///
  /// 저장소를 **새로 열어** 읽는다 — 새 컨테이너가 보게 될 값이 이것이다.
  Future<String?> storedSession() async {
    final jar = PersistCookieJar(ignoreExpires: true, storage: _device);
    final cookies = await jar.loadForRequest(_api);
    return cookies
        .where((c) => c.name == _sessionCookie)
        .map((c) => c.value)
        .firstOrNull;
  }

  /// 앱을 백그라운드로 — 엔진이 보내는 순서 그대로.
  Future<void> background() => _lifecycle(const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  /// 앱이 앞으로 돌아온다 — 역순.
  Future<void> foreground() => _lifecycle(const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  Future<void> _lifecycle(List<AppLifecycleState> states) async {
    for (final s in states) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/lifecycle',
        const StringCodec().encodeMessage(s.toString()),
        (_) {},
      );
      await tester.pump();
    }
    await settle();
  }

  /// **지금** 앱이 쓰는 컨테이너 — 사람이 바뀌면 다른 것이 된다.
  ProviderContainer get container => ProviderScope.containerOf(
    tester.element(find.byType(GrooDamdaApp)),
    listen: false,
  );

  _FakeAuth get _auth => container.read(authProvider.notifier) as _FakeAuth;

  /// 진짜 [AuthNotifier] 의 동작을 부르고 끝날 때까지 민다(`realAuth` 로 띄웠을 때).
  Future<void> auth(Future<void> Function(AuthNotifier auth) act) async {
    Object? failure;
    unawaited(
      act(container.read(authProvider.notifier)).catchError((Object e) {
        failure = e;
      }),
    );
    await settle();
    expect(failure, isNull);
  }

  /// 진짜 [AuthNotifier] 로 나가고 [user] 가 들어온다 — [when] 의 틈에서 멈춘다.
  Future<void> leaveTo(User user, _When when) async {
    await auth((auth) => auth.logout());
    if (when == _When.signedOut) return;
    if (when == _When.checking) server.heldCheck = Completer<void>();
    exchange(user);
    await settle();
  }

  /// [user] 의 인가코드가 왔다 — 교환 · 확인을 시작한다. 실패는 상태로 본다.
  void exchange(User user) {
    unawaited(
      container
          .read(authProvider.notifier)
          .exchangeAndLoginWithCode(
            code: 'code-of-${user.userId}',
            codeVerifier: 'verifier',
            redirectUri: 'porestdesk://oauth/callback',
          )
          .catchError((Object _) => false),
    );
  }

  /// 새 버전이 나왔다 — 라우터가 업데이트 화면으로 앞을 막는다.
  /// 가짜 서버가 답하지 않는 조회의 띠는 걷는다 — 그 뒤에 뜨는 띠를 기다리게 한다.
  Future<void> releaseUpdate() async {
    container.read(_update.notifier).release();
    await settle();
    PSnackbar.appHostKey.currentState!.dismiss();
    await settle();
  }

  /// 지금 컨테이너로 메모를 만든다 — 실패는 삼킨다.
  Future<void> createMemo() async {
    final c = container;
    unawaited(
      Future(() async {
        final repo = await c.read(memoRepositoryProvider.future);
        await repo.create(title: '메모');
      }).catchError((Object _) {}),
    );
    await settle();
  }

  /// 메모를 다시 보내는 띠를 띄운다.
  void showRetryBand() {
    final c = container;
    PSnackbar.appHostKey.currentState!.show(
      message: '하지 못했어요.',
      action: PSnackbarAction(
        label: '다시 시도',
        onPressed: () => unawaited(
          Future(() async {
            final repo = await c.read(memoRepositoryProvider.future);
            await repo.create(title: '메모');
          }).catchError((Object _) {}),
        ),
      ),
    );
  }

  /// 지금 컨테이너가 들고 있는 기능권한 — 증권 화면은 실패를 그대로 던지는 원본(myFeaturesLoadProvider)을 읽는다.
  MyFeatures? get features => container.read(myFeaturesLoadProvider).value;

  /// 지금 컨테이너가 들고 있는 나무 보유 종목 이름들.
  List<String>? get holdingNames => container
      .read(securitiesHoldingsProvider(SecuritiesBroker.namu))
      .value
      ?.items
      .map((i) => i.name)
      .toList();

  /// [everyFrame] 을 주면 로그인 뒤 그려지는 프레임마다 부른다.
  Future<void> signIn(User user, {VoidCallback? everyFrame}) async {
    _auth.signInForTest(user);
    await settle(everyFrame: everyFrame);
  }

  Future<void> signOut() async {
    _auth.signOutForTest();
    await settle();
  }

  Future<void> reauthenticate() async {
    _auth.reauthenticateForTest();
    await settle();
  }

  /// 전체 탭의 증권 메뉴가 하는 일 그대로 — `/stocks` 를 push 한다.
  Future<void> openStocks() async {
    container.read(routerProvider).push('/stocks');
    await settle();
  }

  /// 조회가 끝나 화면이 자리를 잡을 때까지 프레임을 민다.
  /// `pumpAndSettle` 은 못 쓴다 — 로딩 스켈레톤이 무한 애니메이션이라 안 끝난다.
  ///
  /// 넉넉히 민다(1초). 로그아웃·로그인은 화면 전환 애니메이션을 끼고 있어서, 전환이
  /// 끝나기 전에 다음 전환을 걸면 셸의 GlobalKey 가 나가는 화면과 들어오는 화면에 동시에
  /// 걸린다. 실제로는 로그인이 브라우저를 다녀오므로 그 사이가 몇 초다.
  Future<void> settle({VoidCallback? everyFrame}) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      everyFrame?.call();
    }
  }
}

Future<_Harness> _pumpApp(
  WidgetTester tester, {
  required User signedInAs,
  bool realAuth = false,
  AppLockAuth? appLock,
  List<Asset> assets = const [],
  List<ExpenseCategory> categories = const [],
  String locale = 'ko',
}) async {
  // 로그인 화면을 거친다 — 테스트 폰트는 글자마다 정사각형이라 '그루 담다' 한 줄이
  // 390 폭에서 넘친다(테스트 환경 산물). 넘칠 자리를 준다.
  tester.view.physicalSize = const Size(520 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({
    PrefsKeys.locale: locale,
    if (appLock != null) PrefsKeys.appLock: true,
  });
  // 앞 테스트가 백그라운드로 보낸 채 끝났을 수 있다 — 매번 앞에서 시작한다.
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/lifecycle',
    const StringCodec().encodeMessage(AppLifecycleState.resumed.toString()),
    (_) {},
  );

  final server = _Server()
    ..signedIn = signedInAs
    ..readsCookie = realAuth;
  // 기기 저장소는 컨테이너 밖에 있다 — 컨테이너를 새로 만들어도 같은 것을 다시 연다.
  final device = _MemoryCookieStorage();
  final flowStore = _MemoryFlowStore();
  if (realAuth) {
    // 앱을 켜기 전부터 로그인돼 있던 사람의 쿠키.
    await PersistCookieJar(
      ignoreExpires: true,
      storage: device,
    ).saveFromResponse(_api, [
      Cookie(_sessionCookie, signedInAs.userId)..path = '/',
    ]);
  }
  await tester.pumpWidget(
    SessionScope(
      overrides: [
        if (realAuth) ...[
          // 진짜 notifier 가 만지는 기기 저장소만 메모리로 바꾼다(플러그인 채널이 없다).
          cookieJarProvider.overrideWith(
            (ref) async =>
                PersistCookieJar(ignoreExpires: true, storage: device),
          ),
          oauthFlowStoreProvider.overrideWithValue(flowStore),
        ] else
          authProvider.overrideWith(() => _FakeAuth(server)),
        if (appLock != null) appLockAuthProvider.overrideWithValue(appLock),
        _fakeDio(server, cookies: realAuth),
        // 홈 셸이 읽는 것 — 이 테스트가 보는 조회가 아니라 빈 값으로 채워 조용히 둔다.
        // (순자산 요약은 덮지 않는다 — 가짜 서버가 사람마다 다르게 답한다.)
        categoriesProvider.overrideWith((_) => Future.value(categories)),
        assetsProvider.overrideWith((_) => Future.value(assets)),
        updateStatusProvider.overrideWith((ref) => ref.watch(_update)),
        monthExpensesProvider.overrideWith((_, _) => Future.value(<Expense>[])),
      ],
      child: const GrooDamdaApp(),
    ),
  );
  final h = _Harness(tester, server, device);
  await h.settle();
  return h;
}
