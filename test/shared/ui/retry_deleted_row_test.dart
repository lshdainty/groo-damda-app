// 지운 뒤에 남은 실패 띠의 [다시 시도] — 없는 줄로 요청을 또 보내지 않는다(거래 · 이체는 retry_after_delete_test).
//
// 지우기가 한 번 실패하면 "…하지 못했어요." + [다시 시도] 가 6초 떠 있다. 그 사이 같은 것을 다시 지워 성공하고 남은
// [다시 시도] 를 누르면, 없는 줄을 또 지우려다 서버가 404 를 주고 지워졌는데도 실패 띠가 다시 떴다.
//
// 화면 · 저장소 · Dio 는 진짜고 서버만 가짜다 — 지운 것은 404. 시험마다 새 번호를 쓴다(지운 표시는 앱이 떠 있는 동안 남는다).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/format/now_tick.dart';
import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart';
import 'package:groo_damda_app/features/budget/application/budget_providers.dart';
import 'package:groo_damda_app/features/budget/domain/budget.dart';
import 'package:groo_damda_app/features/budget/presentation/budget_edit_dialog.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_event.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_actions.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_labels_screen.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_manage_screen.dart';
import 'package:groo_damda_app/features/category/presentation/category_screen.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_pay_actions.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/file/application/file_providers.dart';
import 'package:groo_damda_app/features/file/presentation/file_attachment_section.dart';
import 'package:groo_damda_app/features/memo/application/memo_providers.dart';
import 'package:groo_damda_app/features/memo/domain/memo.dart';
import 'package:groo_damda_app/features/memo/presentation/memo_actions.dart';
import 'package:groo_damda_app/features/memo/presentation/memo_edit_dialog.dart';
import 'package:groo_damda_app/features/memo/presentation/memo_tag_management_screen.dart';
import 'package:groo_damda_app/features/notification/application/notification_providers.dart';
import 'package:groo_damda_app/features/notification/presentation/notification_screen.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/features/preset/presentation/preset_screen.dart';
import 'package:groo_damda_app/features/recurring/application/recurring_providers.dart';
import 'package:groo_damda_app/features/recurring/domain/recurring_transaction.dart';
import 'package:groo_damda_app/features/recurring/presentation/recurring_actions.dart';
import 'package:groo_damda_app/features/saving_goal/application/saving_goal_providers.dart';
import 'package:groo_damda_app/features/saving_goal/domain/saving_goal.dart';
import 'package:groo_damda_app/features/saving_goal/presentation/saving_goal_edit_dialog.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_providers.dart';
import 'package:groo_damda_app/features/stocks/data/watch_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/watch_actions.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/presentation/broker_connect_screen.dart';
import 'package:groo_damda_app/features/todo/application/todo_providers.dart';
import 'package:groo_damda_app/features/todo/domain/todo.dart';
import 'package:groo_damda_app/features/todo/presentation/todo_actions.dart';
import 'package:groo_damda_app/features/todo/presentation/todo_tag_management_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/pin_format_now.dart';
import '../../support/plain_text.dart';

/// 시험마다 새 번호
int _id = 9000;

class _NoAuth extends AuthNotifier {
  @override
  Future<User?> build() async => null;
}

/// 1분마다 도는 시계를 세운다 — 시험이 끝난 뒤 타이머가 남지 않게
class _FixedNow extends NowTick {
  @override
  DateTime build() => DateTime(2026, 12, 15);
}

class _Server implements HttpClientAdapter {
  /// 켜져 있으면 쓰기가 500 으로 실패한다
  bool failing = true;

  /// 켜져 있으면 읽기도 500 으로 실패한다
  bool failingReads = false;

  /// 있으면 쓰기의 응답을 붙든다
  Completer<void>? hold;

  /// 읽기 응답 — 경로 끝으로 고른다
  final reads = <String, Object>{};
  final writes = <String>[];
  final _gone = <String>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final gone = _gone.any((g) => path == g || path.startsWith('$g/'));
    var status = 200;
    Object data = <String, Object>{};
    if (options.method == 'GET') {
      data = reads[path] ?? data;
      if (gone) status = 404;
      if (failingReads) status = 500;
    } else {
      writes.add('${options.method} $path');
      await hold?.future;
      if (gone) {
        status = 404;
      } else if (path == '/calendar/calendars/join') {
        _gone.remove('/calendar/calendars/$_id');
        data = {'rowId': _id, 'calendarName': '가족'};
      } else if (path == '/saving-goal') {
        data = {'rowId': _id, 'title': '비상금', 'targetAmount': 1000000};
      } else if (failing) {
        status = 500;
      } else if (options.method == 'DELETE') {
        _gone.add(path);
      } else if (path.endsWith('/leave') ||
          path.endsWith('/transfer-ownership')) {
        _gone.add('/calendar/calendars/$_id');
      }
    }
    return ResponseBody.fromString(
      jsonEncode({'success': status == 200, 'code': 'E$status', 'data': data}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

typedef _Open = void Function(BuildContext context, WidgetRef ref);

late _Server _server;
late ProviderContainer _c;

/// [home] 을 띄우거나, [open] 이면 단추 하나를 띄우고 누른다.
Future<void> _pump(
  WidgetTester tester, {
  Widget? home,
  _Open? open,
  Map<String, Object> reads = const {},
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  _server = _Server()..reads.addAll(reads);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid'))
    ..httpClientAdapter = _server;
  _c = ProviderContainer(
    overrides: [
      dioProvider.overrideWith((ref) async => dio),
      authProvider.overrideWith(_NoAuth.new),
      nowTickProvider.overrideWith(_FixedNow.new),
      ...overrides,
    ],
    retry: (_, _) => null,
  );
  addTearDown(_c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: _c,
      child: MaterialApp.router(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (_, child) => PSnackbarHost(closeLabel: '닫기', child: child!),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) =>
                  home ??
                  Scaffold(
                    body: Consumer(
                      builder: (context, ref, _) => TextButton(
                        onPressed: () => open!(context, ref),
                        child: const Text('열기'),
                      ),
                    ),
                  ),
            ),
            GoRoute(
              path: '/settings/calendar-share',
              builder: (_, _) => const Text('목록'),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (home == null) await _tap(tester, findText('열기'));
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.tap(what.last);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, List<String> labels) async {
  for (final label in labels) {
    await _tap(tester, findText(label));
  }
}

final _retry = find.byKey(const ValueKey('snackbar-action'));

/// 실패 띠가 떠 있는 사이 [again] 으로 지우고 남은 [다시 시도] 를 누른다 — 요청도 띠도 없다.
Future<void> _goneThenRetry(
  WidgetTester tester,
  Future<void> Function() again,
) async {
  expect(_retry, findsOneWidget, reason: '첫 요청은 실패했다');
  _server.failing = false;
  var done = false;
  unawaited(again().then((_) => done = true));
  await tester.pumpAndSettle();
  expect(done, isTrue, reason: '다시 지우기는 성공한다');
  final sent = [..._server.writes];
  await _tap(tester, _retry);
  expect(_server.writes, sent, reason: '없는 줄로 요청하지 않는다');
  expect(_retry, findsNothing);
  expect(findPlainContaining('못했어요'), findsNothing);
  expect(tester.takeException(), isNull);
}

Future<void> _del<T>(
  FutureProvider<T> repo,
  Future<void> Function(T) delete,
) async => delete(await _c.read(repo.future));

DutchPay _dutch() => DutchPay(
  rowId: _id,
  title: '회식',
  totalAmount: 30000,
  dutchPayDate: '2026-12-14',
  participants: const [
    DutchPayParticipant(rowId: 1, participantName: '나', isPayer: true),
    DutchPayParticipant(rowId: 2, participantName: '철수', amount: 15000),
  ],
);

RecurringTransaction _recurring() => RecurringTransaction(
  rowId: _id,
  expenseType: 'EXPENSE',
  frequency: 'MONTHLY',
  merchant: '구독',
  isActive: 'Y',
);

Map<String, Object> _calendar({bool owner = true, bool member = false}) => {
  '/calendar/calendars': {
    'calendars': [
      {
        'rowId': _id,
        'calendarName': '가족',
        'isOwner': owner,
        'myRole': owner ? 'OWNER' : 'EDIT',
        'memberCount': member ? 2 : 1,
      },
    ],
  },
  '/calendar/calendars/$_id/members': {
    'members': [
      {'rowId': 1, 'userRowId': 1, 'userName': '나', 'permission': 'OWNER'},
      if (member)
        {
          'rowId': _id + 1,
          'userRowId': 2,
          'userName': '철수',
          'permission': 'EDIT',
        },
    ],
  },
};

void main() {
  pinFormatNow(DateTime(2026, 12, 15));
  setUp(() => _id += 10);

  testWidgets('일정', (tester) async {
    await _pump(
      tester,
      open: (context, _) => askDeleteCalendarEvent(
        context,
        _c,
        CalendarEvent(
          rowId: _id,
          title: '회의',
          eventType: 'PERSONAL',
          startDate: '2026-12-15T10:00:00',
          endDate: '2026-12-15T11:00:00',
        ),
        onRetried: () {},
      ),
    );
    await _tapText(tester, ['삭제']);
    await _goneThenRetry(
      tester,
      () => _del(calendarRepositoryProvider, (r) => r.deleteEvent(_id)),
    );
  });

  testWidgets('일정 라벨', (tester) async {
    await _pump(
      tester,
      home: const CalendarLabelsScreen(),
      reads: {
        '/calendar/labels': {
          'labels': [
            {'rowId': _id, 'labelName': '운동', 'color': 'blue'},
          ],
        },
      },
    );
    await _tapText(tester, ['운동', '삭제', '삭제']);
    await _goneThenRetry(
      tester,
      () => _del(calendarRepositoryProvider, (r) => r.deleteLabel(_id)),
    );
  });

  group('캘린더', () {
    testWidgets('삭제', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(),
      );
      await _tapText(tester, ['캘린더 삭제', '삭제']);
      await _goneThenRetry(
        tester,
        () => _del(userCalendarRepositoryProvider, (r) => r.delete(_id)),
      );
    });

    testWidgets('멤버 내보내기', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(member: true),
      );
      await _tapText(tester, ['철수', '내보내기', '내보내기']);
      await _goneThenRetry(
        tester,
        () => _del(
          userCalendarRepositoryProvider,
          (r) => r.removeMember(_id, _id + 1),
        ),
      );
    });

    testWidgets('내보낸 멤버의 권한 바꾸기', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(member: true),
      );
      await _tapText(tester, ['철수', '읽기 전용으로']);
      await _goneThenRetry(
        tester,
        () => _del(
          userCalendarRepositoryProvider,
          (r) => r.removeMember(_id, _id + 1),
        ),
      );
    });

    testWidgets('넘기고 나가기 — 다시 넘긴 뒤', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(member: true),
      );
      await _tapText(tester, ['소유자 넘기고 나가기', '철수', '넘기고 나가기']);
      await _goneThenRetry(
        tester,
        () => _del(
          userCalendarRepositoryProvider,
          (r) => r.transferOwnership(_id, _id + 1),
        ),
      );
    });

    testWidgets('넘기고 나가기 — 캘린더를 지운 뒤', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(member: true),
      );
      await _tapText(tester, ['소유자 넘기고 나가기', '철수', '넘기고 나가기']);
      await _goneThenRetry(
        tester,
        () => _del(userCalendarRepositoryProvider, (r) => r.delete(_id)),
      );
    });

    testWidgets('나가기', (tester) async {
      await _pump(
        tester,
        home: CalendarManageScreen(calendarId: _id),
        reads: _calendar(owner: false, member: true),
      );
      await _tapText(tester, ['캘린더 나가기', '나가기']);
      await _goneThenRetry(
        tester,
        () => _del(userCalendarRepositoryProvider, (r) => r.leave(_id)),
      );
    });
  });

  testWidgets('다시 참여한 캘린더의 나가기는 보낸다', (tester) async {
    await _pump(
      tester,
      home: CalendarManageScreen(calendarId: _id),
      reads: _calendar(owner: false, member: true),
    );
    await _tapText(tester, ['캘린더 나가기', '나가기']);
    _server.failing = false;
    unawaited(
      _del(userCalendarRepositoryProvider, (r) async {
        await r.leave(_id);
        await r.joinByCode('CODE');
      }),
    );
    await tester.pumpAndSettle();
    await _tap(tester, _retry);
    expect(_server.writes.where((w) => w.endsWith('/leave')), hasLength(3));
    expect(findPlainContaining('못했어요'), findsNothing);
  });

  testWidgets('카테고리', (tester) async {
    await _pump(
      tester,
      home: const CategoryScreen(),
      reads: {
        '/expense/categories': {
          'categories': [
            {'rowId': _id, 'categoryName': '교통', 'expenseType': 'EXPENSE'},
          ],
        },
      },
    );
    await _tapText(tester, ['교통']);
    await _tap(tester, find.bySemanticsLabel('교통 더보기'));
    await _tapText(tester, ['삭제', '삭제']);
    await _goneThenRetry(
      tester,
      () => _del(expenseRepositoryProvider, (r) => r.deleteCategory(_id)),
    );
  });

  testWidgets('예산', (tester) async {
    await _pump(
      tester,
      open: (context, _) => confirmDeleteBudget(
        context,
        key: (year: 2026, month: 12),
        budget: Budget(
          rowId: _id,
          budgetAmount: 1,
          budgetYear: 2026,
          budgetMonth: 12,
        ),
        title: '예산',
        description: '지울까요',
      ),
    );
    await _tapText(tester, ['삭제']);
    await _goneThenRetry(
      tester,
      () => _del(budgetRepositoryProvider, (r) => r.delete(_id)),
    );
  });

  group('더치페이', () {
    Future<void> delete() =>
        _del(dutchPayRepositoryProvider, (r) => r.delete(_id));

    testWidgets('삭제', (tester) async {
      await _pump(
        tester,
        open: (context, _) => deleteDutchWithConfirm(context, _dutch()),
      );
      await _tapText(tester, ['삭제']);
      await _goneThenRetry(tester, delete);
    });

    testWidgets('지운 더치페이의 모두 받음', (tester) async {
      await _pump(tester, open: (context, _) => settleDutch(context, _dutch()));
      await _goneThenRetry(tester, delete);
    });

    testWidgets('지운 더치페이의 받음', (tester) async {
      await _pump(
        tester,
        open: (context, _) =>
            markDutchPaid(context, _dutch(), _dutch().participants.last),
      );
      await _goneThenRetry(tester, delete);
    });
  });

  testWidgets('첨부 파일', (tester) async {
    await _pump(
      tester,
      home: const Scaffold(
        body: FileAttachmentSection(
          referenceType: 'EXPENSE',
          referenceRowId: 1,
        ),
      ),
      reads: {
        '/files': {
          'files': [
            {'rowId': _id, 'originalName': '영수증.pdf'},
          ],
        },
      },
    );
    await _tap(tester, find.byIcon(LucideIcons.x));
    await _tapText(tester, ['삭제']);
    await _goneThenRetry(
      tester,
      () => _del(fileRepositoryProvider, (r) => r.delete(_id)),
    );
  });

  testWidgets('메모', (tester) async {
    await _pump(
      tester,
      open: (context, _) =>
          memoActions.confirmAndDelete(context, Memo(rowId: _id, title: '장보기')),
    );
    await _tapText(tester, ['삭제']);
    await _goneThenRetry(
      tester,
      () => _del(memoRepositoryProvider, (r) => r.delete(_id)),
    );
  });

  testWidgets('화면이 바뀐 뒤 실패한 메모 저장 — 지운 메모면 다시 저장하지 않는다', (tester) async {
    await _pump(
      tester,
      open: (context, _) => showMemoEditDialog(
        context,
        edit: Memo(rowId: _id, title: '장보기'),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '장보기 2');
    await tester.pumpAndSettle();
    _server.hold = Completer();
    await tester.tap(findText('저장').last);
    await tester.pump(const Duration(milliseconds: 100));
    // 저장 중에 화면이 통째로 바뀐다
    GoRouter.of(tester.element(findText('열기'))).go('/settings/calendar-share');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(TextField), findsNothing, reason: '폼이 사라졌다');
    _server.hold!.complete();
    _server.hold = null;
    await tester.pumpAndSettle();
    await _goneThenRetry(
      tester,
      () => _del(memoRepositoryProvider, (r) => r.delete(_id)),
    );
  });

  for (final (name, screen, path, delete) in [
    (
      '메모 태그',
      const MemoTagManagementScreen() as Widget,
      '/memo-tags',
      () => _del(memoTagRepositoryProvider, (r) => r.delete(_id)),
    ),
    (
      '할 일 태그',
      const TodoTagManagementScreen() as Widget,
      '/todo-tags',
      () => _del(todoTagRepositoryProvider, (r) => r.delete(_id)),
    ),
  ]) {
    testWidgets(name, (tester) async {
      await _pump(
        tester,
        home: screen,
        reads: {
          path: {
            'tags': [
              {'rowId': _id, 'tagName': '여행'},
            ],
          },
        },
      );
      await _tapText(tester, ['여행', '삭제', '삭제']);
      await _goneThenRetry(tester, delete);
    });
  }

  group('알림', () {
    Map<String, Object> reads() => {
      '/notifications': {
        'notifications': [
          {
            'rowId': _id,
            'title': '예산 알림',
            'isRead': false,
            'createAt': '2026-12-14T00:00:00',
            'notificationType': 'BUDGET_ALERT',
          },
        ],
      },
    };
    Future<void> delete() =>
        _del(notificationRepositoryProvider, (r) => r.delete(_id));

    testWidgets('삭제', (tester) async {
      await _pump(tester, home: const NotificationScreen(), reads: reads());
      await _tap(tester, find.byKey(ValueKey('noti-more-$_id')));
      await _tapText(tester, ['삭제', '삭제']);
      await _goneThenRetry(tester, delete);
    });

    testWidgets('지운 알림의 읽음', (tester) async {
      await _pump(tester, home: const NotificationScreen(), reads: reads());
      await _tapText(tester, ['예산 알림']);
      await _goneThenRetry(tester, delete);
    });
  });

  group('프리셋', () {
    Map<String, Object> reads() => {
      '/expense-templates': {
        'templates': [
          {'rowId': _id, 'templateName': '점심', 'expenseType': 'EXPENSE'},
        ],
      },
      '/expense/categories': {'categories': <Object>[]},
    };
    Future<void> delete() =>
        _del(presetRepositoryProvider, (r) => r.delete(_id));

    testWidgets('상세의 삭제', (tester) async {
      await _pump(tester, home: const PresetScreen(), reads: reads());
      await _tapText(tester, ['점심', '삭제', '삭제']);
      await _goneThenRetry(tester, delete);
    });

    testWidgets('밀기의 삭제', (tester) async {
      await _pump(tester, home: const PresetScreen(), reads: reads());
      await tester.drag(findText('점심'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, ['삭제', '삭제']);
      await _goneThenRetry(tester, delete);
    });
  });

  group('반복 거래', () {
    Future<void> delete() =>
        _del(recurringRepositoryProvider, (r) => r.delete(_id));

    testWidgets('삭제', (tester) async {
      await _pump(
        tester,
        open: (context, ref) =>
            deleteRecurringWithNotice(context, ref, _recurring()),
      );
      await _tapText(tester, ['삭제']);
      await _goneThenRetry(tester, delete);
    });

    testWidgets('지운 반복의 일시정지', (tester) async {
      await _pump(
        tester,
        open: (context, ref) =>
            toggleRecurringWithNotice(context, ref, _recurring()),
      );
      await _goneThenRetry(tester, delete);
    });
  });

  group('저축 목표', () {
    Future<void> delete() =>
        _del(savingGoalRepositoryProvider, (r) => r.delete(_id));

    testWidgets('삭제', (tester) async {
      await _pump(
        tester,
        open: (context, _) => confirmDeleteSavingGoal(
          context,
          SavingGoal(rowId: _id, title: '비상금', targetAmount: 1),
        ),
      );
      await _tapText(tester, ['삭제']);
      await _goneThenRetry(tester, delete);
    });

    testWidgets('지운 목표의 첫 납입', (tester) async {
      await _pump(
        tester,
        open: (context, _) => showSavingGoalEditDialog(context, edit: null),
      );
      for (final (i, v) in ['비상금', '1000000', '50000'].indexed) {
        await tester.enterText(find.byType(TextField).at(i), v);
      }
      await tester.pumpAndSettle();
      await _tap(tester, find.byType(PButton));
      await _goneThenRetry(tester, delete);
    });
  });

  testWidgets('관심 그룹', (tester) async {
    await _pump(
      tester,
      open: (context, ref) => confirmDeleteWatchGroup(
        context,
        ref,
        StockWatchGroup(
          rowId: _id,
          groupName: '배당',
          sortOrder: 0,
          items: const [],
        ),
      ),
    );
    await _tapText(tester, ['그룹 삭제']);
    await _goneThenRetry(
      tester,
      () => _del(stocksRepositoryProvider, (r) => r.deleteWatchGroup(_id)),
    );
  });

  // 확인창이 말한 수보다 함께 잃는 것이 늘었으면 다시 묻는다 — 그대로거나 줄었으면 바로 한다
  group('확인창이 말한 것이 달라지면', () {
    Map<String, Object> groups(List<int> items) => {
      '/stock-watch/groups': [
        {
          'rowId': _id,
          'groupName': '배당',
          'items': [
            for (final i in items)
              {'rowId': i, 'stockMasterRowId': i, 'symbol': 'S$i'},
          ],
        },
      ],
    };
    Map<String, Object> tags(String path, int count) => {
      path: {
        'tags': [
          {'rowId': _id, 'tagName': '여행', 'usageCount': count},
        ],
      },
    };

    for (final (name, path, before, same, more, asked, left, write) in [
      (
        '관심 그룹',
        '/stock-watch/groups',
        () => groups([1, 2]),
        [
          () => groups([1, 2]),
          () => groups([2]),
        ],
        [
          () => groups([1, 2, 3]),
          () => groups([1, 3]),
        ],
        ['종목 3개가', '종목 2개가'],
        '그룹을 삭제하지 못했어요. 잠시 뒤 다시 시도해주세요.',
        () => _del(stocksRepositoryProvider, (r) => r.addWatchItem(_id, 'S3')),
      ),
      for (final (name, path, write) in [
        (
          '메모 태그',
          '/memo-tags',
          () => _del(memoRepositoryProvider, (r) => r.create(tag: '여행')),
        ),
        (
          '할 일 태그',
          '/todo-tags',
          () => _del(
            todoRepositoryProvider,
            (r) => r.create(title: '빨래', category: '여행'),
          ),
        ),
      ])
        (
          name,
          path,
          () => tags(path, 2),
          [() => tags(path, 2), () => tags(path, 1)],
          [() => tags(path, 3)],
          ['3건은'],
          '태그를 삭제하지 못했어요. 잠시 뒤 다시 시도해주세요.',
          write,
        ),
    ]) {
      Future<void> fail(WidgetTester tester) async {
        await _pump(
          tester,
          reads: before(),
          home: switch (name) {
            '메모 태그' => const MemoTagManagementScreen(),
            '할 일 태그' => const TodoTagManagementScreen(),
            _ => null,
          },
          open: (context, ref) => confirmDeleteWatchGroup(
            context,
            ref,
            StockWatchGroup.fromJson(
              (before()[path]! as List).first as Map<String, dynamic>,
            ),
          ),
        );
        await _tapText(
          tester,
          name == '관심 그룹' ? ['그룹 삭제'] : ['여행', '삭제', '삭제'],
        );
        expect(_retry, findsOneWidget);
        _server.failing = false;
      }

      final delete = name == '관심 그룹' ? '그룹 삭제' : '삭제';
      int deletes() =>
          _server.writes.where((w) => w.startsWith('DELETE')).length;

      for (final (i, now) in same.indexed) {
        testWidgets('$name — ${i == 0 ? '그대로면' : '줄었으면'} 바로 지운다', (
          tester,
        ) async {
          await fail(tester);
          _server.reads.addAll(now());
          await _tap(tester, _retry);
          expect(deletes(), 2);
          expect(find.byType(PAlertDialogView), findsNothing);
        });
      }

      for (final (i, now) in more.indexed) {
        testWidgets('$name — ${i == 0 ? '늘었으면' : '새 것이 섞였으면'} 다시 묻는다', (
          tester,
        ) async {
          await fail(tester);
          _server.reads.addAll(now());
          await _tap(tester, _retry);
          expect(deletes(), 1);
          expect(findPlainContaining(asked[i]), findsOneWidget);
          await _tapText(tester, [delete]);
          expect(deletes(), 2);
          expect(find.byType(PAlertDialogView), findsNothing);
        });
      }

      testWidgets('$name — 늘리는 저장이 도는 중이면 끝난 뒤에 본다', (tester) async {
        await fail(tester);
        final hold = _server.hold = Completer();
        unawaited(write().catchError((_) {}));
        await tester.pumpAndSettle();
        _server.hold = null;
        await tester.tap(_retry);
        await tester.pump(const Duration(milliseconds: 100));
        expect(deletes(), 1);
        _server.reads.addAll(more.first());
        hold.complete();
        await tester.pumpAndSettle();
        expect(deletes(), 1);
        expect(findPlainContaining(asked.first), findsOneWidget);
      });

      testWidgets('$name — 지금 값을 못 받으면 지우지 않고 띠가 다시 뜬다', (tester) async {
        await fail(tester);
        _server.failingReads = true;
        await _tap(tester, _retry);
        expect(deletes(), 1);
        expect(_retry, findsOneWidget);
      });

      testWidgets('$name — 화면을 떠났고 늘었으면 지우지 못했다고만 알린다', (tester) async {
        await fail(tester);
        GoRouter.of(
          tester.element(find.byType(Scaffold).first),
        ).go('/settings/calendar-share');
        await tester.pumpAndSettle();
        _server.reads.addAll(more.first());
        await _tap(tester, _retry);
        expect(deletes(), 1);
        expect(find.byType(PAlertDialogView), findsNothing);
        expect(findPlain(left), findsOneWidget);
        expect(_retry, findsNothing);
      });
    }
  });

  testWidgets('할 일', (tester) async {
    await _pump(
      tester,
      open: (context, ref) => todoActions.confirmAndDelete(
        context,
        ref,
        Todo(rowId: _id, title: '빨래'),
      ),
    );
    await _tapText(tester, ['삭제']);
    await _goneThenRetry(
      tester,
      () => _del(todoRepositoryProvider, (r) => r.delete(_id)),
    );
  });

  for (final (name, status) in [('연결했으면', 200), ('연결됐는지 모르면', 0)]) {
    testWidgets('증권 연동 — 그 사이 키를 다시 넣어 $name 그 연결을 끊지 않는다', (tester) async {
      const path = '/users/me/securities-credentials';
      await _pump(
        tester,
        home: const BrokerConnectScreen(broker: 'TOSS'),
        reads: {
          path: [
            {
              'broker': 'TOSS',
              'displayName': '토스증권',
              'connected': true,
              'verified': true,
              'primary': true,
            },
          ],
        },
      );
      await _tapText(tester, ['연결 해제', '연결 해제']);
      _server
        ..failing = false
        ..hold = Completer();
      var registered = false;
      unawaited(
        _c
            .read(subscriptionRepositoryProvider.future)
            .then((r) => r.registerBrokerCredential('TOSS', 'k', 's'))
            .then((_) => registered = true, onError: (_) => registered = true),
      );
      await tester.pumpAndSettle();
      // 연결하는 중에 눌러도 끝난 뒤에 본다
      await tester.tap(_retry);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_server.writes, ['DELETE $path/TOSS', 'POST $path/TOSS']);
      status == 200
          ? _server.hold!.complete()
          : _server.hold!.completeError(
              DioException(
                requestOptions: RequestOptions(),
                type: DioExceptionType.receiveTimeout,
              ),
            );
      _server.hold = null;
      await tester.pumpAndSettle();
      expect(registered, isTrue);
      expect(_server.writes, ['DELETE $path/TOSS', 'POST $path/TOSS']);
      expect(find.byKey(const ValueKey('snackbar-action')), findsNothing);
      expect(findPlainContaining('해제했어요'), findsNothing);
    });
  }

  group('자산', () {
    Future<void> deleteAsset() => _del(
      assetRepositoryProvider,
      (r) => r.delete(_id + 1, stopRecurrings: true),
    );

    for (final (name, delete) in [
      (
        '매매 거래 취소',
        () => _del(assetRepositoryProvider, (r) => r.deleteTrade(_id)),
      ),
      ('지운 자산의 매매 거래 취소', deleteAsset),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(
          tester,
          open: (context, _) => showTradeDetailSheet(
            context,
            trade: AssetTrade(
              rowId: _id,
              assetRowId: _id + 1,
              tradeType: 'BUY',
              holdingKey: '삼성전자',
              quantity: '1',
              amount: 1000,
              tradeDate: '2026-12-14T10:00:00',
            ),
            masked: false,
          ),
        );
        await _tapText(tester, ['거래 취소', '거래 취소']);
        await _goneThenRetry(tester, delete);
      });
    }

    for (final (name, delete) in [
      (
        '카드 결제 취소',
        () => _del(assetRepositoryProvider, (r) => r.cancelCardPayment(_id)),
      ),
      ('지운 카드의 결제 취소', deleteAsset),
    ]) {
      testWidgets(name, (tester) async {
        final card = Asset(
          rowId: _id + 1,
          assetName: '현대카드',
          assetType: 'CREDIT_CARD',
          balance: -125000,
          paymentDay: 12,
          paymentAssetRowId: 3,
        );
        await _pump(
          tester,
          home: AssetDetailScreen(assetId: _id + 1),
          overrides: [
            assetsProvider.overrideWith((ref) async => [card]),
            hideCardProvider.overrideWith((ref, c) => false),
          ],
          reads: {
            '/asset/${_id + 1}/billing': {
              'cardAssetRowId': _id + 1,
              'upcomingAmount': 40000,
              'nextPaymentDate': '2027-01-12',
              'upcomingPeriodStart': '2026-12-01',
              'upcomingPeriodEnd': '2026-12-31',
              'history': [
                {
                  'rowId': _id,
                  'cardAssetRowId': _id + 1,
                  'billingAmount': 50000,
                  'periodStart': '2026-12-01',
                  'periodEnd': '2026-12-31',
                  'paymentDate': '2026-12-10',
                  'status': 'COMPLETED',
                },
              ],
            },
          },
        );
        await _tapText(tester, ['결제 취소', '결제 취소']);
        await _goneThenRetry(tester, delete);
      });
    }
  });
}
