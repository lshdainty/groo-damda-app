// 띠와 로그인 — 끝나면 요청을 보내는 띠를, 사람이 바뀌면 모든 띠를 버린다(디자인시스템 추가 판정 2026-12-31).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

void main() {
  late PSnackbarHostState host;
  late BuildContext inside;

  Future<void> pump(WidgetTester tester) async {
    final key = GlobalKey<PSnackbarHostState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        home: PSnackbarHost(
          key: key,
          closeLabel: '닫기',
          child: Builder(
            builder: (c) {
              inside = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    host = key.currentState!;
  }

  PSnackbarAction action(String label, {bool sendsRequest = true}) =>
      PSnackbarAction(
        label: label,
        sendsRequest: sendsRequest,
        onPressed: () {},
      );
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('끝나면 요청을 보내는 띠는 버리고, 기다리던 액션 없는 띠는 뜬다', (tester) async {
    await pump(tester);
    host
      ..show(message: '못 지웠어요.', action: action('다시 시도'))
      ..show(message: '저장했어요.');
    await settle(tester);
    host.endSession();
    await settle(tester);
    expect(findText('못 지웠어요.'), findsNothing);
    expect(findText('저장했어요.'), findsOneWidget);
  });

  testWidgets('화면만 여는 액션은 남고, 그 뒤에서 기다리던 요청 띠만 버린다', (tester) async {
    await pump(tester);
    host
      ..show(
        message: '정산이 끝났어요.',
        action: action('잔액 고치기', sendsRequest: false),
      )
      ..show(message: '못 지웠어요.', action: action('다시 시도'));
    await settle(tester);
    host.endSession();
    await settle(tester);
    expect(findText('정산이 끝났어요.'), findsOneWidget);
    expect(host.isShowing('못 지웠어요.'), isFalse);
  });

  testWidgets('앞 로그인에서 받아 둔 쪽은 다시 로그인한 뒤에도 요청 띠를 못 띄운다', (tester) async {
    await pump(tester);
    final before = PSnackbar.of(inside);
    host.endSession();
    final between = PSnackbar.of(inside)
      ..show(message: '사이.', action: action('다시 시도'));
    host.beginSession();
    for (final snack in [before, between]) {
      snack.show(message: '늦은 실패.', action: action('다시 시도'));
    }
    await settle(tester);
    expect(host.isShowing('사이.'), isFalse);
    expect(host.isShowing('늦은 실패.'), isFalse);
    // 같은 사람이면 액션 없는 띠는 뜬다
    before.show(message: '저장했어요.');
    await settle(tester);
    expect(findText('저장했어요.'), findsOneWidget);
    PSnackbar.of(inside).show(message: '새 실패.', action: action('다시 시도'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(host.isShowing('새 실패.'), isTrue);
  });

  testWidgets('막힌 쓰기 뒤에는 앞 로그인의 실패 띠만 버린다', (tester) async {
    await pump(tester);
    final before = PSnackbar.of(inside);
    host
      ..endSession()
      ..requestBlocked()
      ..endSession();
    before.show(message: '못 했어요.', tone: PSnackbarTone.critical);
    expect(host.isShowing('못 했어요.'), isFalse);
    before.show(message: '저장했어요.');
    await settle(tester);
    expect(findText('저장했어요.'), findsOneWidget);
  });

  testWidgets('사람이 바뀌면 다음 프레임에 하나도 없다 — 바뀌는 동안 받아 둔 쪽도 못 띄운다', (tester) async {
    await pump(tester);
    final before = PSnackbar.of(inside);
    host
      ..show(message: '앞.', action: action('열기', sendsRequest: false))
      ..show(message: '뒤.');
    await settle(tester);
    host.changePerson();
    await tester.pump();
    expect(findText('앞.'), findsNothing);
    expect(host.isShowing('뒤.'), isFalse);

    final during = PSnackbar.of(inside)..show(message: '늦은 답.');
    host.beginSession();
    before.show(message: '늦은 답.');
    during.show(message: '늦은 답.');
    await settle(tester);
    expect(findText('늦은 답.'), findsNothing);

    PSnackbar.of(inside).show(message: '새 사람 것.');
    before.dismiss();
    await settle(tester);
    expect(findText('새 사람 것.'), findsOneWidget);
  });
}
