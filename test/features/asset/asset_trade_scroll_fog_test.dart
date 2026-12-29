// QA 12-25 F3 — 매수 · 매도 폼은 390 × 844 · 글자 100% · 보통 값에서 시트 90% 에 닿아 넘치는데 끝 흐림이 없었다.
// bottom-sheet.md "본문 끝 흐림" — 그런 본문은 끝 흐림(위 20 · 아래 80)을 늘 건다(자산 추가 · 수정 폼과 같다).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';

import '../../support/plain_text.dart';
import '../../support/trade_form_sheet.dart';

const _invest = Asset(
  rowId: 12,
  assetName: 'IBKR',
  assetType: 'INVESTMENT',
  balance: 5000000,
  institution: '키움증권',
  isIncludedInTotal: 'Y',
);

const _holding = AssetHolding(
  rowId: 3,
  linked: true,
  tossSymbol: 'SPY',
  quantity: '10',
);

void main() {
  for (final loc in ['ko', 'en']) {
    testWidgets('$loc · 390 × 844 — 매매 폼 본문에 끝 흐림', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            assetsProvider.overrideWith((ref) async => [_invest]),
          ],
          child: MaterialApp(
            theme: GrooTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(loc),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => showTradeFormSheet(
                    ctx,
                    asset: _invest,
                    holding: _holding,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(findText('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(PScrollFog), findsOneWidget);
    });
  }
}
