// 나무 화면의 맨 위 투자 띠는 화면의 첫 영역이다 — 화면이 통째로 기다릴 때 이 띠가 화면을 대신해 기다리고, 5초에 "평소보다
// 오래 걸리고 있어요." 를 화면에도 보인다(skeleton.md "오래 걸림 글" — 한 화면에 한 번). 토스 _InvestBand 와 같다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_model.dart';
import 'package:groo_damda_app/features/stocks/data/securities_dto.dart';
import 'package:groo_damda_app/features/stocks/presentation/namu_stocks_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/plain_text.dart';

void main() {
  testWidgets('받는 동안 — 첫 영역이라 5초에 오래 걸림 글이 화면에 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: GrooTheme.light(),
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PLoadingAnnouncer(
            child: Scaffold(
              body: NamuInvestBand(
                holdingsAsync: const AsyncValue<SecuritiesHoldings>.loading(),
                view: holdingsViewOf(null, null),
                loading: true,
                failed: false,
                masked: false,
                onRetry: () {},
              ),
            ),
          ),
        ),
      ),
    );
    final region = tester.widget<PLoadingRegion>(find.byType(PLoadingRegion));
    expect(region.showSlowText, isTrue);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(findText('평소보다 오래 걸리고 있어요.'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(findText('평소보다 오래 걸리고 있어요.'), findsOneWidget);
  });
}
