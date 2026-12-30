// 띠의 자리 — 바닥 버튼 위 8(snackbar.md 자리). 시트가 움직여도 그 버튼을 따라간다.
// 띠가 떠 있는 채 시트를 열면 시트가 화면 아래에 있을 때 한 번만 재고 말아, 다 올라온 [수정] 위에 띠가 얹혔다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import '../../support/offline_shot.dart';

const _bottom = 874.0 - 34 - 8;
final _band = find.byKey(const ValueKey('snackbar-band'));
final _edit = find.byWidgetPredicate((w) => w is PButton && w.label == '수정');

void main() {
  setUpAll(loadOfflineShotFonts);

  testWidgets('시트를 열고 · 높이가 바뀌고 · 키보드가 오르내리고 · 닫는 동안 바닥 버튼 위 8 이다', (t) async {
    t.view.physicalSize = const Size(402 * 3, 874 * 3);
    t.view.devicePixelRatio = 3;
    t.view.viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    addTearDown(t.view.reset);
    late BuildContext page;
    final height = ValueNotifier<double>(300);
    addTearDown(height.dispose);
    await t.pumpWidget(
      RepaintBoundary(
        key: offlineShotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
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
      ),
    );

    /// [ms] 동안 프레임마다 띠와 버튼이 겹친 높이의 최대
    Future<double> pass(int ms) async {
      var over = 0.0;
      await t.pump();
      for (var i = 0; i < ms; i += 16) {
        await t.pump(const Duration(milliseconds: 16));
        if (_band.evaluate().isEmpty || _edit.evaluate().isEmpty) continue;
        final hit = t.getRect(_band).intersect(t.getRect(_edit));
        if (hit.width > 0 && hit.height > over) over = hit.height;
      }
      return over;
    }

    double gap() => t.getRect(_edit).top - t.getRect(_band).bottom;
    void show() => PSnackbar.of(page).show(
      message: '더치페이를 바꾸지 못했어요.',
      tone: PSnackbarTone.critical,
      action: PSnackbarAction(label: '다시 시도', onPressed: () {}),
    );

    show();
    await pass(500);
    expect(t.getRect(_band).bottom, _bottom);

    PBottomSheet.show<void>(
      page,
      builder: (_) => PBottomSheetContent(
        title: '지출 상세',
        closeLabel: '닫기',
        body: ValueListenableBuilder(
          valueListenable: height,
          builder: (_, h, _) => SizedBox(height: h),
        ),
        footer: [
          PButton(label: '수정', size: PButtonSize.large, onPressed: () {}),
        ],
      ),
    );
    await pass(800);
    await offlineShot(t, 'band_over_sheet');
    final opened = gap();

    height.value = 500;
    await pass(500);
    final taller = gap();

    show();
    t.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
    await pass(500);
    final keyboard = gap();
    final keyboardTop = 874.0 - 336;
    final aboveKeyboard = t.getRect(_band).bottom <= keyboardTop - 8 + .01;
    t.view.viewInsets = FakeViewPadding.zero;
    await pass(500);
    final settled = gap();

    show();
    await pass(300);
    Navigator.of(t.element(_edit)).pop();
    final closing = await pass(800);

    expect(opened, moreOrLessEquals(8));
    expect(taller, moreOrLessEquals(8));
    expect(keyboard, moreOrLessEquals(8));
    expect(aboveKeyboard, isTrue);
    expect(settled, moreOrLessEquals(8));
    expect(closing, 0, reason: '닫히는 동안 버튼을 덮지 않는다');
    expect(t.getRect(_band).bottom, _bottom);
    await pass(12000);
    expect(_band, findsNothing);
  });
}
