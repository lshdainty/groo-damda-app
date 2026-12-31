// 더치페이 상세 참여자 줄 — [요청] · [받음] 짝 단추 사이는 다른 짝 단추와 같은 8, 쌓여도 8.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/settings_notifier.dart';
import 'package:groo_damda_app/features/dutch_pay/application/dutch_pay_providers.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_pay_detail_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _dutch = DutchPay(
  rowId: 1,
  title: '송년회',
  totalAmount: 122667,
  dutchPayDate: '2026-12-30',
  isSettled: false,
  participants: [
    DutchPayParticipant(
      rowId: 11,
      participantName: '나',
      amount: 61334,
      isPayer: true,
      isPaid: false,
    ),
    DutchPayParticipant(
      rowId: 12,
      participantName: '김민지',
      amount: 61333,
      isPayer: false,
      isPaid: false,
    ),
  ],
);

Future<void> _open(
  WidgetTester tester, {
  required double scale,
  String lang = 'ko',
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dutchPayListProvider.overrideWith((ref) async => [_dutch]),
        hideCardProvider.overrideWith((ref, card) => false),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showDutchPayDetailSheet(ctx, dpId: 1),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

Rect _button(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate((w) => w is PButton && w.label == label),
);

void main() {
  setUpAll(loadRealFonts);

  testWidgets('나란할 때 사이 8 — 폭 360 에서 "김민지" 는 단추 옆에 남는다', (tester) async {
    await _open(tester, scale: 1);
    final request = _button(tester, '요청');
    final received = _button(tester, '받음');
    expect(received.top, request.top);
    expect(received.left - request.right, 8);
    final name = tester.getRect(findText('김민지'));
    expect(request.top, lessThan(name.bottom));
  });

  testWidgets('쌓일 때 사이 8', (tester) async {
    await _open(tester, scale: 53 / 17, lang: 'en');
    final request = _button(tester, 'Request');
    final received = _button(tester, 'Received');
    expect(received.top - request.bottom, 8);
  });
}
