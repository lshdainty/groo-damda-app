// 초대 코드 새로 만들기 · 공유 끄기의 [다시 시도] 는 처음 누를 때의 코드 그대로일 때만 보낸다 — 그 뒤 새로 만든 코드를
// 무효로 만들거나 다시 켠 공유를 끄지 않는다.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/calendar/application/calendar_providers.dart';
import 'package:groo_damda_app/features/calendar/data/user_calendar_repository.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_manage_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';

class _NoAuth extends AuthNotifier {
  @override
  Future<User?> build() async => null;
}

class _Repo extends UserCalendarRepository {
  _Repo(this.code) : super(Dio());

  /// 서버의 초대 코드 — null 이면 공유 꺼짐.
  String? code;
  bool gone = false;
  bool fail = true;

  /// 목록 읽기가 던질 오류 코드.
  String? listError;
  Completer<void>? hold;
  int made = 0;
  int regenerates = 0;
  int stops = 0;
  int lists = 0;

  @override
  Future<List<UserCalendar>> list() async {
    lists++;
    if (listError != null) throw ApiException(code: listError!, message: 'x');
    return [
      if (!gone)
        UserCalendar(rowId: 2, calendarName: '가족 일정', inviteCode: code),
    ];
  }

  @override
  Future<List<CalendarMember>> members(int id) async => const [];

  @override
  Future<void> regenerateInviteCode(int id) async {
    regenerates++;
    if (hold != null) await hold!.future;
    if (fail) throw ApiException(code: 'X', message: 'boom');
    code = 'NEW${++made}';
  }

  @override
  Future<void> stopSharing(int id) async {
    stops++;
    if (fail) throw ApiException(code: 'X', message: 'boom');
    code = null;
  }
}

Future<void> _open(WidgetTester tester, _Repo repo) async {
  tester.view.physicalSize = const Size(360, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_NoAuth.new),
        userCalendarRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp.router(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (c, child) => PSnackbarHost(closeLabel: '닫기', child: child!),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const CalendarManageScreen(calendarId: 2),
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
}

/// [label] 을 눌러 실패시킨다 — 그 뒤 요청은 성공한다.
Future<void> _failOnce(WidgetTester tester, _Repo repo, String label) async {
  await tester.tap(findText(label));
  await tester.pumpAndSettle();
  expect(findText('다시 시도'), findsOneWidget);
  repo.fail = false;
}

Future<void> _retry(WidgetTester tester) async {
  await tester.tap(findText('다시 시도'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  group('새로 만들기', () {
    testWidgets('코드가 그대로면 새로 만든다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '새로 만들기');
      await _retry(tester);
      expect(repo.code, 'NEW1');
      expect(findPlain('초대 코드를 새로 만들었어요.'), findsOneWidget);
      expect(findText('NEW1'), findsOneWidget);
    });

    testWidgets('꺼진 채 그대로여도(처음 만들기) 만든다', (tester) async {
      final repo = _Repo(null);
      await _open(tester, repo);
      await _failOnce(tester, repo, '만들기');
      repo.code = ''; // null 과 빈 글은 같은 상태
      await _retry(tester);
      expect(repo.code, 'NEW1');
    });

    testWidgets('그 뒤 새로 만든 코드는 그대로 두고 화면만 맞춘다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '새로 만들기');
      repo.code = 'SHARED';
      await _retry(tester);
      expect(repo.code, 'SHARED');
      expect(repo.regenerates, 1);
      expect(findText('SHARED'), findsOneWidget);
      expect(findPlain('초대 코드를 새로 만들었어요.'), findsNothing);
      expect(findText('다시 시도'), findsNothing);
    });

    testWidgets('그 뒤 공유를 껐으면 다시 켜지 않는다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '새로 만들기');
      repo.code = null;
      await _retry(tester);
      expect(repo.code, isNull);
      expect(repo.regenerates, 1);
    });

    testWidgets('캘린더가 없어졌으면 보내지 않는다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '새로 만들기');
      repo.gone = true;
      await _retry(tester);
      expect(repo.regenerates, 1);
      expect(findText('다시 시도'), findsNothing);
    });

    testWidgets('새 코드를 만드는 중이면 끝난 뒤에 견준다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '새로 만들기');
      repo.hold = Completer<void>();
      await tester.tap(findText('새로 만들기'));
      await tester.pump(const Duration(milliseconds: 100));
      final lists = repo.lists;
      await tester.tap(findText('다시 시도'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.lists, lists, reason: '만들기가 끝나기 전에는 읽지 않는다');
      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(repo.regenerates, 2, reason: '실패한 것 + 직접 누른 것');
      expect(repo.code, 'NEW1');
    });
  });

  group('끄기', () {
    testWidgets('코드가 그대로면 끈다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '끄기');
      await _retry(tester);
      expect(repo.code, isNull);
      expect(findPlain('초대 코드를 껐어요. 이미 참여한 사람은 그대로예요.'), findsOneWidget);
    });

    testWidgets('그 뒤 새 코드로 켠 공유는 끄지 않는다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '끄기');
      repo.code = 'SHARED';
      await _retry(tester);
      expect(repo.code, 'SHARED');
      expect(repo.stops, 1);
      expect(findText('SHARED'), findsOneWidget);
    });

    testWidgets('이미 꺼졌으면 보내지 않는다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '끄기');
      repo.code = null;
      await _retry(tester);
      expect(repo.stops, 1);
      expect(findText('OLD'), findsNothing);
      expect(findText('다시 시도'), findsNothing);
    });
  });

  for (final error in ['X', kApiNoResponseCode, kApiParseErrorCode]) {
    testWidgets('지금 상태를 못 읽으면($error) 보내지 않고 실패 띠를 다시 띄운다', (tester) async {
      final repo = _Repo('OLD');
      await _open(tester, repo);
      await _failOnce(tester, repo, '끄기');
      repo.listError = error;
      await _retry(tester);
      expect(repo.stops, 1);
      expect(findPlain('초대 코드를 끄지 못했어요.'), findsOneWidget);
      expect(findText('다시 시도'), findsOneWidget);
    });
  }
}
