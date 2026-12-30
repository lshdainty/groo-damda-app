// 시트는 자기 창만 닫는다 — 시트의 저장이 도는 사이 스낵바 [다시 시도]가 다른 확인창을 위에 띄우면, 저장이 끝날 때
// 그 확인창이 닫히고 시트가 남았다. 이미 닫히는 중이면 아래 화면을 닫지 않는다(확인창 #848 과 같은 규칙)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

/// 저장 시트 — [저장] 을 누르면 [request] 가 끝난 뒤 닫는다
class _Sheet extends StatefulWidget {
  const _Sheet(this.request, {required this.busy});
  final Future<void> request;
  final bool busy;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  Future<void> _save() async {
    final sheet = PBottomSheet.of(context);
    if (widget.busy) sheet.setBusy(true);
    await widget.request;
    if (mounted) sheet.close();
    if (widget.busy) sheet.setBusy(false);
  }

  @override
  Widget build(BuildContext context) => PBottomSheetContent(
    title: '거래 수정',
    closeLabel: '닫기',
    body: TextButton(onPressed: _save, child: const Text('저장')),
  );
}

void main() {
  late BuildContext page;
  late Completer<void> request;
  var closed = false;

  /// 화면 '목록' → '거래' 위에서 시트를 연다
  Future<void> open(WidgetTester tester, {bool busy = true}) async {
    request = Completer<void>();
    closed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: Builder(
                    builder: (context) {
                      page = context;
                      return TextButton(
                        onPressed: () async {
                          await PBottomSheet.show<Object>(
                            context,
                            builder: (_) => _Sheet(request.future, busy: busy),
                          );
                          closed = true;
                        },
                        child: const Text('거래'),
                      );
                    },
                  ),
                ),
              ),
            ),
            child: const Text('목록'),
          ),
        ),
      ),
    );
    await tester.tap(findText('목록'));
    await tester.pumpAndSettle();
    await tester.tap(findText('거래'));
    await tester.pumpAndSettle();
  }

  testWidgets('저장이 도는 사이 스낵바가 다른 확인창을 띄워도 시트만 닫고 확인창은 남는다', (tester) async {
    await open(tester);
    bool? answer;
    await tester.tap(findText('저장'));
    await tester.pump(const Duration(milliseconds: 100));
    PSnackbar.maybeOf(page)!.show(
      message: '더치페이를 바꾸지 못했어요.',
      tone: PSnackbarTone.critical,
      action: PSnackbarAction(
        label: '다시 시도',
        onPressed: () => unawaited(
          PAlertDialog.show(
            page,
            title: '더치페이도 바꿀까요?',
            description: '총액을 바꿔요.',
            cancelLabel: '그대로 두기',
            actionLabel: '바꾸기',
          ).then((v) => answer = v),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('snackbar-action')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
    request.complete();
    await tester.pumpAndSettle();
    expect(findText('더치페이도 바꿀까요?'), findsOneWidget);
    expect(findText('거래 수정'), findsNothing);
    expect(closed, isTrue);
    expect(answer, isNull);
    await tester.tap(findText('바꾸기'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
    expect(findText('거래'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('닫히는 중에 요청이 끝나도 아래 화면을 닫지 않는다', (tester) async {
    await open(tester, busy: false);
    await tester.tap(findText('저장'));
    await tester.pump(const Duration(milliseconds: 100));
    PBottomSheet.of(tester.element(findText('저장'))).close();
    await tester.pump(const Duration(milliseconds: 50));
    request.complete();
    await tester.pumpAndSettle();
    expect(findText('거래'), findsOneWidget);
  });
}
