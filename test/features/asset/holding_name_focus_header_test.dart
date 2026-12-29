// QA 12-25 F4 — 투자 수정에서 직접 입력 종목의 이름 칸에 초점이 가면 시트 머리가 밀려 사라졌다. 이름 칸만 Field 한 벌로
// 감싸지 않아 초점 칸이 바깥 "보유 종목" Field(추가 단추 · 모든 줄)로 잡혔고, 키보드 위 보이는 자리보다 커서 시트가 머리를
// 밀어냈다(bottom-sheet.md 키보드 — 머리는 보이는 자리 < 초점 칸일 때만 밀린다).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_form_sheet.dart';
import 'package:groo_damda_app/features/stocks/application/live_prices.dart';
import 'package:groo_damda_app/features/subscription/application/subscription_providers.dart';
import 'package:groo_damda_app/features/subscription/data/subscription_repository.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

import '../../support/plain_text.dart';

const _manual = AssetHolding(
  rowId: 1,
  holdingName: 'QAF-IOS 종목',
  quantity: '12',
  holdingValue: 120100,
  totalCost: 100100,
);

const _invest = Asset(
  rowId: 40,
  assetName: '수동 증권',
  assetType: 'INVESTMENT',
  institution: '키움증권',
  balance: 120100,
  holdingBalance: 120100,
  isIncludedInTotal: 'Y',
  holdings: [_manual],
);

void main() {
  testWidgets('402 × 874 · 키보드 336 — 이름 칸에 초점이 가도 시트 머리가 남는다', (tester) async {
    final l = await AppLocalizations.delegate.load(const Locale('ko'));
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          assetsProvider.overrideWith((ref) async => [_invest]),
          myFeaturesProvider.overrideWith(
            (ref) async => const MyFeatures(features: [], connectedBrokers: []),
          ),
          livePricesProvider.overrideWith(
            (ref, key) async => const LivePrices.empty(),
          ),
          assetRepositoryProvider.overrideWith(
            (ref) async => AssetRepository(Dio()),
          ),
        ],
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showInvestmentEditDialog(ctx, _invest),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(findText('open'));
    await tester.pumpAndSettle();
    final title = findText(
      l.assetFormTitleEdit(lowerFirst(l.assetTypeInvestment)),
    );
    expect(title, findsOneWidget);
    final top = tester.getRect(title).top;

    // 이름 칸을 끝까지 내려 보이게 한 뒤 누르고 키보드를 올린다
    final name = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is PInput && w.semanticLabel == l.assetHoldingItemName,
      ),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(name);
    await tester.pumpAndSettle();
    await tester.tap(name);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final after = tester.getRect(title);
    expect(after.top, lessThanOrEqualTo(top + 0.5), reason: '머리는 시트 맨 위');
    expect(after.top, greaterThanOrEqualTo(0), reason: '머리가 밀려 사라지지 않는다');
    // 머리 제목이 정말 보인다 — 화면 안 · 이름 칸보다 위
    expect(after.bottom, lessThan(tester.getRect(name).top));
  });
}
