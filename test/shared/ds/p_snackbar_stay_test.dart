// 띠의 자리 — 시트의 바닥 버튼 위 8. 확인창이 열리고 닫히는 동안에도 그 자리다(snackbar.md, 웹 #894 와 같다).
// 확인창이 시트를 덮으면 바닥 버튼을 더는 피하지 않아, 떠 있던 띠가 내려가 딤 뒤의 버튼을 덮었다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/plain_text.dart';

final _band = find.byKey(const ValueKey('snackbar-band'));

void main() {
  late BuildContext page;

  Future<void> pass(WidgetTester t, int ms) async {
    await t.pump();
    for (var i = 0; i < ms; i += 50) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> mount(WidgetTester t) async {
    t.view.physicalSize = const Size(402 * 3, 874 * 3);
    t.view.devicePixelRatio = 3;
    t.view.viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
  }

  void sheet() => PBottomSheet.show<void>(
    page,
    builder: (_) => PBottomSheetContent(
      title: '지출 상세',
      closeLabel: '닫기',
      body: const SizedBox(height: 300),
      footer: [PButton(label: '수정', size: PButtonSize.large, onPressed: () {})],
    ),
  );

  void fail() => PSnackbar.of(page).show(
    message: '더치페이를 바꾸지 못했어요.',
    tone: PSnackbarTone.critical,
    action: PSnackbarAction(label: '다시 시도', onPressed: () {}),
  );

  void confirm() => PAlertDialog.show(
    page,
    title: '거래 삭제',
    description: '삭제한 거래는 되돌릴 수 없어요.',
    cancelLabel: '취소',
    actionLabel: '삭제',
  );

  Rect edit(WidgetTester t) =>
      t.getRect(find.byWidgetPredicate((w) => w is PButton && w.label == '수정'));

  void expectAbove(WidgetTester t) =>
      expect(t.getRect(_band).bottom, lessThanOrEqualTo(edit(t).top - 8 + .01));

  testWidgets('떠 있던 띠는 확인창이 열리고 닫히는 동안 시트의 바닥 버튼 위 그 자리에 있다', (t) async {
    await mount(t);
    sheet();
    await pass(t, 600);
    fail();
    await pass(t, 500);
    final before = t.getRect(_band);
    expectAbove(t);
    confirm();
    for (var i = 0; i < 12; i++) {
      await pass(t, 50);
      expect(t.getRect(_band), before);
    }
    await t.tap(findText('취소'));
    for (var i = 0; i < 12; i++) {
      await pass(t, 50);
      expect(t.getRect(_band), before);
    }
    await pass(t, 7000);
  });

  testWidgets('확인창이 열린 동안 새로 온 띠는 화면 바닥에 서고, 닫히면 바닥 버튼 위로 간다(지금 그대로)', (
    t,
  ) async {
    await mount(t);
    sheet();
    await pass(t, 600);
    confirm();
    await pass(t, 500);
    fail();
    await pass(t, 500);
    expect(t.getRect(_band).bottom, 874 - 34 - 8);
    await t.tap(findText('취소'));
    await pass(t, 600);
    expectAbove(t);
    await pass(t, 7000);
  });
}
