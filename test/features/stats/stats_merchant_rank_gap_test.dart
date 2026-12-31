// 많이 쓴 가맹점 TOP 5 — 순위 숫자와 이름 사이는 글자를 키워도 10 이상 남는다. 숫자 칸이 16 으로 묶여 있어 큰 글자의 숫자가
// 칸을 넘어 이름에 붙었다(QA iOS 최대 글자).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stats/domain/stats_models.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/offline_shot.dart';
import '../../support/real_fonts.dart';

final _merchants = [
  for (final (i, name) in ['쿠팡', '이마트', '스타벅스', '배달의민족', '다이소'].indexed)
    MerchantSummary(
      merchant: name,
      totalAmount: 500000 - i * 80000,
      count: 5 - i,
    ),
];

Future<void> _pump(
  WidgetTester tester,
  double scale,
  List<MerchantSummary>? merchants,
) async {
  tester.view.physicalSize = const Size(402, 1500) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatsMerchantsSection(merchants: merchants, masked: false),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

/// 줄바꿈을 막는 보이지 않는 글자(U+2060 · U+200B)를 뺀 글
String _plain(String s) => s.replaceAll(RegExp('[\u2060\u200B]'), '');

RenderParagraph _rich(WidgetTester tester, bool Function(String) test) =>
    tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate(
        (w) => w is RichText && test(_plain(w.text.toPlainText())),
      ),
    );

/// 그려진 글의 왼쪽 · 오른쪽 끝
(double, double) _ink(RenderParagraph p) {
  final box = p
      .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1))
      .first;
  final x = p.localToGlobal(Offset.zero).dx;
  return (x + box.left, x + box.right);
}

void main() {
  setUpAll(() async {
    await loadRealFonts();
    await loadOfflineShotFonts();
  });

  for (final scale in [1.0, 2.0, 3.12]) {
    testWidgets('글자 ${(scale * 100).round()}% — 숫자와 이름 사이 10 이상, 이름은 같은 자리', (
      tester,
    ) async {
      await _pump(tester, scale, null);
      final waiting = tester.getTopLeft(find.byType(PSkeleton).at(1)).dx;

      await _pump(tester, scale, _merchants);
      await offlineShotScreen(tester, 'rank_${(scale * 100).round()}');
      final starts = <double>{};
      for (final (i, m) in _merchants.indexed) {
        final (_, digitEnd) = _ink(_rich(tester, (t) => t == '${i + 1}'));
        final (nameStart, _) = _ink(
          _rich(tester, (t) => t.startsWith(m.merchant!)),
        );
        expect(nameStart - digitEnd, greaterThanOrEqualTo(9.99));
        starts.add(nameStart);
      }
      expect(starts, hasLength(1), reason: '다섯 이름이 같은 자리에서 시작한다');
      expect(waiting, closeTo(starts.single, 0.01), reason: '기다리는 동안과 같은 자리');
      if (scale == 1) expect(starts.single, 24 + 16 + 10);
    });
  }
}
