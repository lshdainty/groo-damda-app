// 확인창 제목 — 글자 200% · 폭 360 에서 낱말 가운데가 끊기지 않는다(디자인시스템 판정 2026-12-31). 물음 대신 할 일의 이름을 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';

import '../support/offline_shot.dart';
import '../support/plain_text.dart';
import '../support/real_fonts.dart';

const _device = 'iPhone 17 Pro';

typedef _Dialog = ({String title, String description, String action});

Map<String, _Dialog> _dialogs(AppLocalizations l) => {
  'device': (
    title: l.devicesLogoutTitle(_device),
    description: l.devicesLogoutConfirm,
    action: l.devicesLogout,
  ),
  'all': (
    title: l.devicesLogoutAllTitle,
    description: l.devicesLogoutAllConfirm,
    action: l.devicesLogout,
  ),
  'plan': (
    title: l.subCancelConfirmTitle,
    description: l.subCancelConfirmMsg('1/1'),
    action: l.subCancel,
  ),
};

Future<void> _pump(WidgetTester tester, String locale, _Dialog d) async {
  tester.view.physicalSize = const Size(360 * 2, 1000 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: offlineShotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GrooTheme.light(),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Material(
          color: const Color(0xFF808080),
          child: Center(
            child: PAlertDialogView(
              title: d.title,
              description: d.description,
              cancelLabel: locale == 'ko' ? '취소' : 'Cancel',
              actionLabel: d.action,
              onCancel: () {},
              onAction: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// 그려진 줄들(이음 문자 없이).
List<String> _lines(WidgetTester tester, String title) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: findText(title).first,
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  );
  final s = p.text.toPlainText(includeSemanticsLabels: false);
  final lines = <int, StringBuffer>{};
  for (var i = 0; i < s.length; i++) {
    final b = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (b.isEmpty) continue;
    lines.putIfAbsent(b.first.top.round(), StringBuffer.new).write(s[i]);
  }
  return [for (final l in lines.values) plainOf(l.toString()).trim()];
}

void main() {
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });

  test('제목 문구', () {
    final ko = lookupAppLocalizations(const Locale('ko'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(ko.devicesLogoutTitle(_device), '$_device 로그아웃');
    expect(ko.devicesLogoutAllTitle, '모든 기기 로그아웃');
    expect(ko.subCancelConfirmTitle, '구독 해지');
    expect(en.devicesLogoutTitle(_device), 'Log out of $_device');
    expect(en.devicesLogoutAllTitle, 'Log out of all devices');
    expect(en.subCancelConfirmTitle, 'Cancel Pro plan');
    // 화면의 버튼 · 확정 버튼은 그대로다
    expect(en.subCancel, 'Cancel subscription');
  });

  for (final locale in ['ko', 'en']) {
    for (final name in ['device', 'all', 'plan']) {
      testWidgets('$locale · $name — 200% 에서 낱말이 끊기지 않는다', (tester) async {
        final d = _dialogs(lookupAppLocalizations(Locale(locale)))[name]!;
        await _pump(tester, locale, d);
        await offlineShot(tester, '${locale}_$name');
        final words = plainOf(d.title).split(' ');
        final drawn = [
          for (final l in _lines(tester, d.title)) ...l.split(' '),
        ];
        expect(drawn, words);
      });
    }
  }
}
