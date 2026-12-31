// [다시 시도] 가 성공해 사라진 뒤 초점 — Result Section 을 쓰지 않는 자리(Callout · 줄 · 글 단추)와, 성공하면 맨 위에 이름 글이 서는
// 영역(순자산 요약 · 총 예산 · 카드 결제).
//
// 키보드 사용자처럼 Tab 으로 앞 단추를 지나 [다시 시도] 에 가서 Enter 를 누른다. 그대로 두면 Flutter 가 바로 앞 단추를 되살려, 이어 누른
// Enter 가 그 단추를 누른다. 갈 곳은 셋이다 — 그 영역의 제목(맨 위에서 그 영역의 이름이 되는 보이는 글) → 시트 · 대화상자의 표면 → 화면
// 본문(result-section.md "다시 시도에 성공해 결과가 내용으로 바뀜").
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_summary.dart';
import 'package:groo_damda_app/features/asset/domain/card_billing.dart';
import 'package:groo_damda_app/features/asset/domain/net_worth_point.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_screen.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_chat_sheet.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_settings_section.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_screen.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/dashboard/application/dashboard_providers.dart';
import 'package:groo_damda_app/features/dashboard/presentation/dashboard_screen.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/domain/expense.dart';
import 'package:groo_damda_app/features/expense/presentation/expense_screen.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/features/notification/application/user_preferences_providers.dart';
import 'package:groo_damda_app/features/notification/data/user_preferences_repository.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/settings/presentation/appearance_section.dart';
import 'package:groo_damda_app/features/stats/application/stats_providers.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/focus_ring/p_text_focus_ring.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';

import '../support/tab_to.dart';
import '../support/text_ring.dart';

AssistantStatus _status() => const AssistantStatus(
  available: true,
  enabled: true,
  consentAt: '2026-11-30T05:02:00',
  consentRequired: false,
  dailyCostLimit: '0.30',
  dailyCostCustom: false,
  dailyCostMax: '1.00',
  keyRegistered: true,
  keyRegisteredAt: '2026-11-30T05:03:00',
);

/// 서버 응답을 기다리는 시간 — [다시 시도] 를 누른 바로 그 그림에서 내용이 오지 않는다.
const _wait = Duration(milliseconds: 250);

class _SettingsRepo extends AssistantSettingsRepository {
  _SettingsRepo() : super(Dio());
  bool fail = false;

  @override
  Future<AssistantStatus> getStatus() async {
    if (fail) throw ApiException(code: 'X', message: '');
    await Future<void>.delayed(_wait);
    return _status();
  }
}

class _ChatRepo extends AssistantChatRepository {
  _ChatRepo() : super(Dio());
  StreamController<AssistantStreamEvent>? flow;
  bool listFail = false;
  bool openFail = false;

  @override
  Stream<AssistantStreamEvent> ask({
    required String question,
    String? conversation,
    required CancelToken cancelToken,
  }) {
    flow = StreamController<AssistantStreamEvent>();
    return flow!.stream;
  }

  @override
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    if (listFail) {
      throw ApiException(code: 'X', message: '');
    }
    return AssistantConversationPage(
      items: [
        for (var i = 0; i < 3; i++)
          AssistantConversationSummary(
            id: 'C$page$i',
            title: '지어낸 대화 $page-$i',
            turnCount: 1,
            closed: false,
          ),
      ],
      page: page,
      totalPages: 1,
    );
  }

  @override
  Future<AssistantConversation> getConversation(String id) async {
    if (openFail) throw ApiException(code: 'X', message: '');
    return AssistantConversation(
      id: id,
      title: '지어낸 대화',
      closed: false,
      canContinue: true,
      turns: const [],
    );
  }
}

final _l = lookupAppLocalizations(const Locale('ko'));

const _card = Asset(
  rowId: 9,
  assetName: '숲빛카드',
  assetType: 'CREDIT_CARD',
  balance: -125000,
  paymentDay: 12,
);

const _summary = AssetSummary(netWorth: 1000, totalAssets: 1000);
const _trend = [
  NetWorthPoint(year: 2026, month: 11, netWorth: 900),
  NetWorthPoint(year: 2026, month: 12, netWorth: 1000),
];

List<Override> _assetOverrides({
  Future<AssetSummary> Function()? summary,
  Future<List<NetWorthPoint>> Function()? trend,
}) => [
  assetsProvider.overrideWith(
    (ref) async => const [
      Asset(
        rowId: 1,
        assetName: '숲빛통장',
        assetType: 'BANK_ACCOUNT',
        balance: 1000,
      ),
      Asset(
        rowId: 7,
        assetName: '주식 계좌',
        assetType: 'INVESTMENT',
        balance: 3000,
        holdings: [AssetHolding(holdingName: '종목 하나', quantity: '1')],
      ),
    ],
  ),
  assetSummaryProvider.overrideWith(
    (ref, key) => (summary ?? () async => _summary)(),
  ),
  netWorthTrendProvider.overrideWith(
    (ref, months) => (trend ?? () async => _trend)(),
  ),
  investmentValuationMapProvider.overrideWith((ref) async => const {}),
  savingGoalListProvider.overrideWith((ref) async => const []),
];

class _PrefsRepo extends UserPreferencesRepository {
  _PrefsRepo() : super(Dio());
  bool fail = false;

  @override
  Future<UserPreferences> get() async {
    if (fail) throw StateError('x');
    await Future<void>.delayed(_wait);
    return const UserPreferences(
      pushEnabled: true,
      notifyPayment: true,
      notifyBudget: true,
      notifyAutoRecord: true,
      notifyDutchPay: true,
      notifyCalendar: true,
      notifyWeeklyReport: false,
      notifyMonthlyReport: false,
      budgetAlertThreshold: 85,
      quietHoursEnabled: false,
      quietHoursStart: '22:00',
      quietHoursEnd: '07:00',
      notificationSound: NotificationSound.defaultSound,
      vibrationEnabled: true,
      emailEnabled: false,
      emailFrequency: EmailFrequency.weekly,
      timezone: 'Asia/Seoul',
      defaultCurrency: 'KRW',
    );
  }
}

class _ExportRepo extends ExportRepository {
  _ExportRepo() : super(Dio());
  bool countsFail = false;
  bool previewFail = false;

  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async {
    if (countsFail) throw ApiException(code: 'X', message: '');
    await Future<void>.delayed(_wait);
    return const [ExportTypeCount(type: 'expense', count: 3)];
  }

  @override
  Future<List<ExportPreviewTable>> preview(Map<String, dynamic> body) async {
    if (previewFail) throw ApiException(code: 'X', message: '');
    await Future<void>.delayed(_wait);
    return const [
      ExportPreviewTable(
        type: 'expense',
        columns: [
          ExportPreviewColumn(key: 'date', kind: 'date'),
          ExportPreviewColumn(key: 'amount', kind: 'number'),
        ],
        rows: [
          ['2026-12-01', '1000'],
        ],
        totalCount: 1,
      ),
    ];
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  Size size = const Size(390, 3000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

/// 진행 원 · 스켈레톤이 도는 동안은 pumpAndSettle 이 끝나지 않는다 — 시간을 정해 민다.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 실패 자리([key]) 안의 단추.
Finder _in(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(PButton),
);

/// 키보드로 누르고, 초점이 글 자리에 섰으면 링이 화면 안에서 글만 감싸는지 본다. `OFFLINE_SHOT_OUT` 이면 그림도 남긴다.
Future<void> _press(WidgetTester tester, Finder at) async {
  await tabAndPress(tester, at, settle: () => _settle(tester));
  final ctx = FocusManager.instance.primaryFocus?.context;
  final label = FocusManager.instance.primaryFocus?.debugLabel;
  if (label == 'PFocusPlace' || label == 'PStepTitle') {
    expectTextRing(tester, ctx!);
  }
  await offlineShotScreen(
    tester,
    'ring_${++_shots}_${focusedText().replaceAll(RegExp(r'[^가-힣A-Za-z0-9]'), '')}',
    of: find.byType(Scaffold).last,
  );
}

var _shots = 0;

/// 앞에 다른 단추가 하나 있는 화면.
class _After extends StatelessWidget {
  const _After({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      children: [
        TextButton(onPressed: () {}, child: const Text('앞 단추')),
        child,
      ],
    ),
  );
}

/// 앞에 다른 단추가 하나 있는 화면 — 스스로 스크롤하는 내용.
class _Under extends StatelessWidget {
  const _Under({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(onPressed: () {}, child: const Text('앞 단추')),
        Expanded(child: child),
      ],
    ),
  );
}

void main() {
  setUpAll(loadOfflineShotFonts);
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
  });

  group('챗봇', () {
    late _ChatRepo chat;
    late _SettingsRepo settings;

    Future<void> open(WidgetTester tester) async {
      await _pump(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAssistantChatSheet(context),
              child: const Text('열기'),
            ),
          ),
        ),
        size: const Size(390, 844),
        overrides: [
          assistantSettingsRepositoryProvider.overrideWith(
            (ref) async => settings,
          ),
          assistantChatRepositoryProvider.overrideWith((ref) async => chat),
          anyHiddenProvider.overrideWithValue(false),
        ],
      );
      await tester.tap(find.text('열기'));
      await _settle(tester);
    }

    setUp(() {
      chat = _ChatRepo();
      settings = _SettingsRepo();
    });

    testWidgets('질문 실패 [다시 묻기] — 시트 표면', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(EditableText), '식비는?');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('assistant-send')));
      await _settle(tester);
      chat.flow!.addError(ApiException(code: 'cut', message: ''));
      unawaited(chat.flow!.close());
      await _settle(tester);
      await _press(
        tester,
        find.byKey(const ValueKey('assistant-failure-action')),
      );
      expect(
        find.byKey(const ValueKey('assistant-failure-action')),
        findsNothing,
      );
      expect(focusedText(), 'PBottomSheet');
    });

    testWidgets('상태 불러오기 실패 — 시트 표면', (tester) async {
      settings.fail = true;
      await open(tester);
      final box = find.byKey(const ValueKey('assistant-status-error'));
      expect(box, findsOneWidget);
      settings.fail = false;
      await _press(tester, _in('assistant-status-error'));
      expect(box, findsNothing);
      expect(focusedText(), 'PBottomSheet');
    });

    testWidgets('대화 목록 실패 — 시트 표면', (tester) async {
      chat.listFail = true;
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
      await _settle(tester);
      final box = find.byKey(const ValueKey('assistant-history-error'));
      expect(box, findsOneWidget);
      chat.listFail = false;
      await _press(tester, _in('assistant-history-error'));
      expect(box, findsNothing);
      expect(focusedText(), 'PBottomSheet');
    });

    testWidgets('지난 대화 열기 실패 — 시트 표면', (tester) async {
      chat.openFail = true;
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('assistant-open-history')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('assistant-history-C00')));
      await _settle(tester);
      final box = find.byKey(const ValueKey('assistant-chat-load-error'));
      expect(box, findsOneWidget);
      chat.openFail = false;
      await _press(tester, _in('assistant-chat-load-error'));
      expect(box, findsNothing);
      expect(focusedText(), 'PBottomSheet');
    });

    testWidgets('설정 구역 실패 — 구역 제목', (tester) async {
      settings.fail = true;
      await _pump(
        tester,
        const _After(child: AssistantSettingsSection()),
        overrides: [
          assistantSettingsRepositoryProvider.overrideWith(
            (ref) async => settings,
          ),
        ],
      );
      settings.fail = false;
      final box = find.byKey(const ValueKey('assistant-settings-failed'));
      await _press(tester, _in('assistant-settings-failed'));
      expect(box, findsNothing);
      expect(focusedText(), _l.assistantSettingsSection);
    });
  });

  group('영역 제목이 서 있는 자리', () {
    testWidgets('가계부 이체만 실패 — 화면 본문', (tester) async {
      var fail = true;
      final now = DateTime.now();
      await _pump(
        tester,
        const Scaffold(body: ExpenseScreen()),
        overrides: [
          categoriesProvider.overrideWith((ref) async => const []),
          assetsProvider.overrideWith((ref) async => const []),
          assetTransfersProvider.overrideWith((ref, key) async {
            if (fail) throw Exception('x');
            await Future<void>.delayed(_wait);
            return const [];
          }),
          monthExpensesProvider.overrideWith(
            (ref, key) async => [
              Expense(
                rowId: 1,
                expenseType: 'EXPENSE',
                amount: 1234,
                expenseDate:
                    '${now.year}-${'${now.month}'.padLeft(2, '0')}-01T00:00:00',
              ),
            ],
          ),
        ],
      );
      fail = false;
      final box = find.byKey(const ValueKey('expense-transfers-error'));
      await _press(tester, _in('expense-transfers-error'));
      expect(box, findsNothing);
      expect(focusedText(), '(범위)');
    });

    testWidgets('투자 시세 실패(상자 전체가 누름) — 투자 묶음 제목', (tester) async {
      var fail = true;
      await _pump(
        tester,
        const _Under(child: AssetScreen()),
        overrides: [
          ..._assetOverrides(),
          valuationPriceFailedProvider.overrideWith((ref) {
            ref.watch(investmentValuationMapProvider);
            return fail;
          }),
        ],
      );
      final box = find.byKey(const ValueKey('asset-price-failure'));
      expect(box, findsOneWidget);
      fail = false;
      await _press(tester, box);
      expect(box, findsNothing);
      expect(focusedText(), '투자');
    });

    for (final first in [true, false]) {
      testWidgets(
        '표시 설정 ${first ? '기준 지역' : '기본 통화'}의 [다시 시도] — 두 줄이 함께 돌아와도 누른 줄',
        (tester) async {
          final repo = _PrefsRepo()..fail = true;
          await _pump(
            tester,
            const AppearanceScreen(),
            overrides: [
              userPreferencesRepositoryProvider.overrideWith(
                (ref) async => repo,
              ),
            ],
          );
          repo.fail = false;
          final retry = findWidgetWithText(PButton, '다시 시도');
          await _press(tester, first ? retry.first : retry.last);
          expect(findText('다시 시도'), findsNothing);
          expect(focusedText(), first ? '기준 지역' : '기본 통화');
          expect(FocusManager.instance.primaryFocus!.debugLabel, 'PListRow');
        },
      );
    }

    testWidgets('내보내기 건수 — 데이터 종류 제목', (tester) async {
      final repo = _ExportRepo()..countsFail = true;
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      repo.countsFail = false;
      await _press(tester, findWidgetWithText(PButton, '다시 시도'));
      expect(findText('다시 시도'), findsNothing);
      expect(focusedText(), startsWith('데이터 종류'));
    });

    testWidgets('내보내기 미리보기 — 새로 선 미리보기 제목', (tester) async {
      final repo = _ExportRepo()..previewFail = true;
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.tap(findWidgetWithText(PButton, '미리보기'));
      await _settle(tester);
      repo.previewFail = false;
      await _press(tester, findWidgetWithText(PButton, '다시 시도'));
      expect(findText('다시 시도'), findsNothing);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'PFocusPlace');
      expect(focusedText(), '미리보기');
    });
  });

  group('맨 위 이름 글이 그 영역의 제목', () {
    testWidgets('자산 순자산 요약 — "총 순자산"', (tester) async {
      var fail = true;
      await _pump(
        tester,
        const _Under(child: AssetScreen()),
        overrides: _assetOverrides(
          summary: () async {
            if (fail) throw Exception('x');
            await Future<void>.delayed(_wait);
            return _summary;
          },
        ),
      );
      fail = false;
      await _press(tester, findWidgetWithText(PButton, '다시 시도'));
      expect(findText('다시 시도'), findsNothing);
      expect(focusedText(), '총 순자산');
    });

    testWidgets('홈 순자산 — "순자산"', (tester) async {
      var fail = true;
      await _pump(
        tester,
        const _Under(child: DashboardScreen()),
        overrides: [
          assetSummaryProvider.overrideWith((ref, key) async {
            if (fail) throw Exception('x');
            await Future<void>.delayed(_wait);
            return _summary;
          }),
          dashboardRepositoryProvider.overrideWith(
            (ref) => Completer<Never>().future,
          ),
          rangeSummaryProvider.overrideWith(
            (ref, r) => Completer<Never>().future,
          ),
          monthBudgetsProvider.overrideWith(
            (ref, key) => Completer<Never>().future,
          ),
          categoriesProvider.overrideWith((ref) async => const []),
          assetsProvider.overrideWith((ref) async => const []),
        ],
      );
      fail = false;
      await _press(tester, findWidgetWithText(PButton, '다시 시도').first);
      expect(findText('다시 시도'), findsNothing);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'PFocusPlace');
      final place = FocusManager.instance.primaryFocus!.context!;
      final ring = place.findRenderObject()! as RenderPTextFocusRing;
      expect(ring.color, PColors.light.staticWhite);
      expect(
        find.descendant(
          of: find.byWidget(place.widget),
          matching: find.byKey(const ValueKey('card-hero-label')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('순자산 추이 — 보이는 이름이 없어 화면 본문', (tester) async {
      var fail = true;
      await _pump(
        tester,
        const _Under(child: AssetScreen()),
        overrides: _assetOverrides(
          trend: () async {
            if (fail) throw Exception('x');
            await Future<void>.delayed(_wait);
            return _trend;
          },
        ),
      );
      fail = false;
      await _press(tester, findWidgetWithText(PButton, '다시 시도'));
      expect(findText('다시 시도'), findsNothing);
      expect(focusedText(), '(범위)');
    });

    for (final none in [false, true]) {
      testWidgets('총 예산 — ${none ? '예산이 하나도 없으면 화면 본문' : '"n월 총 예산"'}', (
        tester,
      ) async {
        var fail = true;
        await _pump(
          tester,
          const BudgetScreen(),
          overrides: [
            hideCardProvider.overrideWith((ref, card) => false),
            categoriesProvider.overrideWith((ref) async => const []),
            monthBudgetsProvider.overrideWith(
              (ref, key) async => none
                  ? (fail ? throw Exception('x') : const [])
                  : [
                      Budget(
                        rowId: 1,
                        budgetAmount: 1000000,
                        budgetYear: key.year,
                        budgetMonth: key.month,
                      ),
                    ],
            ),
            rangeSummaryProvider.overrideWith((ref, r) async {
              if (fail) throw Exception('x');
              await Future<void>.delayed(_wait);
              return RangeSummary(
                startDate: r.startDate,
                endDate: r.endDate,
                totalExpense: 1000,
                categoryBreakdown: const [],
              );
            }),
            budgetComplianceProvider.overrideWith(
              (ref, months) async => const [],
            ),
          ],
        );
        fail = false;
        await _press(tester, findWidgetWithText(PButton, '다시 시도'));
        expect(findText('다시 시도'), findsNothing);
        final month = DateTime.now().month;
        expect(
          focusedText(),
          none ? '(범위)' : _l.budgetMonthOverallCap(month, _l.localeName),
        );
      });
    }

    for (final withDue in [false, true]) {
      testWidgets('카드 결제 — ${withDue ? '회차가 있으면 화면 본문' : '"이번 달 결제 예정"'}', (
        tester,
      ) async {
        var fail = true;
        await _pump(
          tester,
          Scaffold(body: AssetDetailScreen(assetId: _card.rowId)),
          overrides: [
            assetsProvider.overrideWith((ref) async => [_card]),
            hideCardProvider.overrideWith((ref, c) => false),
            cardBillingProvider.overrideWith((ref, id) async {
              if (fail) throw Exception('x');
              await Future<void>.delayed(_wait);
              return CardBilling(
                cardAssetRowId: id,
                upcomingAmount: withDue ? 125000 : 0,
                nextPaymentDate: withDue ? '2027-01-12' : null,
                paymentDay: withDue ? 12 : null,
              );
            }),
            cardPerformanceProvider.overrideWith(
              (ref, key) => Completer<Never>().future,
            ),
            assetBalanceTrendProvider.overrideWith(
              (ref, key) async => const [],
            ),
            assetTransfersProvider.overrideWith((ref, key) async => const []),
            expensesByAssetProvider.overrideWith((ref, key) async => const []),
            assetPeriodExpensesProvider.overrideWith(
              (ref, key) async => const [],
            ),
          ],
        );
        fail = false;
        await _press(tester, findWidgetWithText(PButton, '다시 시도').first);
        expect(findText('다시 시도'), findsNothing);
        // 회차가 있으면 맨 위가 누르는 단추라 이름 글이 아니다 — 화면 본문(상단 바 제목 자리)
        expect(focusedText(), withDue ? '카드 상세' : _l.assetDueThisMonth);
      });
    }
  });

  testWidgets('화면 범위에 남은 뒤 — 다음 Tab 은 본문의 첫 자리', (tester) async {
    // 상단 바가 화면(길잡이) 바깥에 있는 탭 화면
    final retry = ValueNotifier(true);
    addTearDown(retry.dispose);
    await _pump(
      tester,
      Column(
        children: [
          Material(
            child: TextButton(onPressed: () {}, child: const Text('바깥 단추')),
          ),
          Expanded(
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: Column(
                    children: [
                      TextButton(onPressed: () {}, child: const Text('본문 첫')),
                      TextButton(onPressed: () {}, child: const Text('본문 둘')),
                      ValueListenableBuilder(
                        valueListenable: retry,
                        builder: (_, failed, _) => failed
                            ? PResultSection(
                                kind: PResultKind.failure,
                                title: '못 불러왔어요',
                                primaryAction: PResultAction(
                                  label: '다시 시도',
                                  onPressed: () => retry.value = false,
                                ),
                              )
                            : const Text('내용'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    await _press(tester, findWidgetWithText(PButton, '다시 시도'));
    expect(focusedText(), '(범위)');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusedText(), '본문 첫');
  });
}
