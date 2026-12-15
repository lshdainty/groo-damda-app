import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/currency.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/line_breaks.dart';

/// 목록 글 값의 낱말 단위 줄바꿈(v114 keepAll)이 부호 금액 때문에 빠지지 않는지 — 공용 포매터가 부호 뒤에 U+2060(`joinSign`)을
/// 두면서(#710), 목록이 "이음 문자가 든 글 = 이미 keepAll 을 건 글" 로 보고 값 전체를 건너뛰었다. 그래서 ko 화면의 외화 부호
/// 금액 + 한글 낱말 값이 좁은 폭에서 낱말 중간에 꺾였다. keepAll 이 멱등이 되어 목록은 가려내지 않고 늘 건다.
final _wj = String.fromCharCode(0x2060);
final _zw = String.fromCharCode(0x200B);

Widget _host(Locale locale, Widget value, {required double width}) =>
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: PList(
              semanticLabel: '값',
              children: [
                PListItem(
                  prefix: const Icon(LucideIcons.wallet),
                  title: '항목',
                  suffix: value,
                ),
              ],
            ),
          ),
        ),
      ),
    );

/// 목록이 그린 값 글 — 이음 문자를 빼고 [label] 인 Text(keepAll 이 걸렸든 아니든 같은 값을 찾는다)
Finder _value(String label) => find.byWidgetPredicate((w) {
  if (w is! Text) return false;
  final plain = w.data ?? w.textSpan?.toPlainText(includePlaceholders: false);
  return plain?.replaceAll(_wj, '') == label.replaceAll(_wj, '');
});

void main() {
  tearDown(() => Intl.defaultLocale = null);

  group('keepAll 멱등', () {
    test('두 번 걸어도 같다 — 이음 문자 옆에 또 넣지 않는다', () {
      for (final t in [
        '해외 결제 수수료',
        'Refund received',
        '😀👍🏽 가나',
        '가\r\n나',
        '${joinSign(kMinus)}\$12.50 해외결제',
        '${joinSign(kMinus)}₩1,234,567',
      ]) {
        expect(keepAll(keepAll(t)), keepAll(t), reason: t);
      }
    });

    test('부호 뒤 이음 문자가 든 글에도 낱말 안 글자 사이가 모두 이어진다(이음 문자 두 겹 없음)', () {
      final raw = '${joinSign(kMinus)}\$12.50 해외결제';
      final k = keepAll(raw);
      expect(k.replaceAll(_wj, ''), raw.replaceAll(_wj, ''));
      expect(k.contains('$_wj$_wj'), isFalse);
      // 낱말 안 모든 글자 사이에 이음 문자 하나
      expect(k, '−$_wj\$${_wj}1${_wj}2$_wj.${_wj}5${_wj}0 해$_wj외$_wj결$_wj제');
    });

    test('keepAllAmount 의 쉼표 뒤 줄바꿈 자리(U+200B)는 그대로 끊을 자리다', () {
      final a = keepAllAmount('−1,234,567원');
      expect(keepAll(a), a);
      expect(keepAllAmount(a), a);
      expect(a.contains(',$_zw'), isTrue);
    });
  });

  group('목록 글 값 — 부호 금액이 든 값에도 keepAll', () {
    testWidgets('ko 외화 부호 금액 + 한글 낱말(Text) — 좁은 폭에서 낱말 중간에 꺾이지 않는다', (
      tester,
    ) async {
      Intl.defaultLocale = 'ko';
      final raw = '${formatOriginalAmount(-12.5, 'USD', 'ko')} 해외결제수수료포함';
      expect(raw.contains(_wj), isTrue, reason: '외화 부호 뒤에 U+2060(#710)');
      await tester.pumpWidget(_host(const Locale('ko'), Text(raw), width: 300));
      expect(tester.takeException(), isNull);
      final shown = _value(raw);
      expect(shown, findsOneWidget);
      // 두 줄로 접혔고(한 줄로 다 들어가면 시험이 아무것도 보지 않는다), 띄어쓰기에서만 꺾였다
      expect(tester.getSize(shown).height, greaterThan(30));
      expect(midWordBreaks(tester, shown), isEmpty);
      // 보이는 글은 keepAll 이 걸린 글, 읽는 이름은 원래 글
      expect(tester.widget<Text>(shown).data, keepAll(raw));
      expect(tester.widget<Text>(shown).semanticsLabel, raw);
    });

    testWidgets(
      'ko 외화 부호 금액 + 한글 낱말(Text.rich) — 한 TextSpan 에 함께 든 값도 낱말 중간에 꺾이지 않는다',
      (tester) async {
        Intl.defaultLocale = 'ko';
        final amount = formatAssetAmount(-1280, 'JPY', 'ko');
        expect(amount.contains(_wj), isTrue, reason: '외화 부호 뒤에 U+2060(#710)');
        // 금액과 낱말이 한 조각 — 조각마다 가려내던 판별이 이 조각을 통째로 건너뛰었다
        final mixed = '$amount 해외결제수수료포함';
        const tail = ' 기준';
        final label = '$mixed$tail';
        await tester.pumpWidget(
          _host(
            const Locale('ko'),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: mixed),
                  const TextSpan(text: tail),
                ],
              ),
              semanticsLabel: label,
            ),
            width: 300,
          ),
        );
        expect(tester.takeException(), isNull);
        final shown = _value(label);
        expect(shown, findsOneWidget);
        expect(tester.getSize(shown).height, greaterThan(30));
        expect(midWordBreaks(tester, shown), isEmpty);
        final spans = (tester.widget<Text>(shown).textSpan! as TextSpan)
            .children!
            .cast<TextSpan>();
        expect(spans[0].text, keepAll(mixed));
        expect(spans[1].text, keepAll(tail));
      },
    );

    testWidgets('en 원화 부호 금액 — 한 덩어리로 남는다(부호 · ₩ · 숫자 사이에서 꺾이지 않는다)', (
      tester,
    ) async {
      Intl.defaultLocale = 'en';
      final amount = krwSigned(-1234567, false, unit: true);
      expect(amount.startsWith('−$_wj₩'), isTrue);
      final raw = 'Refunded $amount';
      await tester.pumpWidget(_host(const Locale('en'), Text(raw), width: 300));
      expect(tester.takeException(), isNull);
      final shown = _value(raw);
      expect(shown, findsOneWidget);
      // 금액 앞 띄어쓰기에서 접혔고 금액은 한 줄에 남았다
      expect(tester.getSize(shown).height, greaterThan(30));
      expect(midWordBreaks(tester, shown), isEmpty);
      // 금액 낱말 안 글자 사이가 모두 이어졌다(두 겹 없이)
      final data = tester.widget<Text>(shown).data!;
      expect(data, keepAll(raw));
      expect(data.endsWith(keepAll(amount)), isTrue);
      expect(data.contains('$_wj$_wj'), isFalse);
    });
  });
}
