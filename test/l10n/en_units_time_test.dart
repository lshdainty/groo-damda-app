// 영어 단위 · 시각 · 현재가 — 디자인시스템 판정(2026-12-16)의 가드. en_screen_names_test.dart 와 같은 방식(arb 를 읽어 본다).
// ① 수수료 · 실현손익은 ko · en 모두 단위를 붙인다("수수료 1,000원" · "Fee ₩1,000" · "Realized P/L +₩152,000").
// ② 연동 종목 줄은 ko 짜임(현재가 + 연동)을 따른다 — "3 shares · Current price ₩71,500 (linked)"(연동은 괄호 — 디자인시스템 판정 2026-12-16). 현재가의 en 이름은 current price 하나.
// ③ 시간 줄임은 "5 min · 2 hr" 꼴 — "{h} hr {m} min" · "({seconds} sec)". 한 글자 줄임 h · m · s 는 쓰지 않는다.
// ④ en 시각 "10:07 PM" 의 시각과 AM/PM 사이는 U+00A0. 한국어 "오후 10:07" 은 그대로.
// ⑥ en 시각은 12시간 — 24시간 꼴("18:05")이 en 문구 · 날짜+시각 포매터에 남지 않고, 매매 상세 거래 일시는 거래 상세 머리와 같은 꼴
//   (QA web4b 매매 상세 "2026-12-05 18:05" — 웹 ⑥ 과 같은 가드). 날짜 + 시각은 International Design 날짜 표
//   `E, MMM d 'at' h:mm a` — "Sat, Dec 5 at 6:05 PM". "at" 없이 붙은 꼴은 틀린다.
// 웹 시험(groo-damda-front tests/en-units-time-copy.test.ts)도 같은 값을 지킨다 — 한쪽을 바꾸면 다른 쪽도 함께 바꾼다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_detail_dialog.dart'
    show tradeDateTimeText;
import 'package:groo_damda_app/features/expense/presentation/tx_detail_rules.dart';
import 'package:groo_damda_app/features/expense/presentation/widgets/expense_row.dart'
    show txTimeLabel;
import 'package:groo_damda_app/features/recurring/presentation/recurring_format.dart';
import 'package:groo_damda_app/features/stocks/application/stocks_model.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';

Map<String, String> _load(String lang) {
  final raw =
      jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

/// 24시간 꼴 시각 — 12시간으로 읽히지 않는 시(0 · 13~23)의 "HH:MM", 뒤에 AM/PM 이 없는 것(웹 `clock24` 와 같은 식).
List<String> clock24(String s) => [
  for (final m in RegExp(
    r'(?<![\d.:])(0\d|1[3-9]|2[0-3]):[0-5]\d(?![\d\u00a0 ]*(AM|PM))',
  ).allMatches(s))
    m.group(0)!,
];

/// lib 아래 손으로 쓴 Dart 파일(생성물 · l10n 제외)
List<(String, List<String>)> _sources() => [
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File &&
        f.path.endsWith('.dart') &&
        !f.path.endsWith('.g.dart') &&
        !f.path.endsWith('.freezed.dart') &&
        !f.path.contains('/l10n/'))
      (f.path, f.readAsLinesSync()),
];

/// 이름표 키 바로 뒤(같은 줄 조각)에서 금액을 숫자만(`unit: false` · 맨 `krw(`)으로 내는 줄
List<int> unitlessAfter(List<String> lines, String label) => [
  for (var i = 0; i < lines.length; i++)
    if (lines[i].contains('l.$label') &&
        RegExp(
          r'unit: false|[^\w.]krw\(',
        ).hasMatch(lines.skip(i).take(6).join('\n')))
      i + 1,
];

/// 값 안에서 숫자(또는 숫자 자리) 뒤의 한 글자 시간 줄임 — "{h}h" · "5 m" · "({seconds}s)"
List<String> letterTimeUnits(String value) => [
  for (final m in RegExp(
    '(?:\\{\\w+\\}|\\d)[ \\u00A0]?[hms](?![\\w{])',
  ).allMatches(value))
    m[0]!,
];

void main() {
  final en = _load('en');
  final ko = _load('ko');
  final nb = String.fromCharCode(0x00A0);

  group('① 수수료 · 실현손익은 단위를 붙인다', () {
    test('수수료 · 실현손익 이름표 뒤에 숫자만 내는 금액이 없다', () {
      expect([
        for (final (path, lines) in _sources())
          for (final label in [
            'transferFeePrefix',
            'tradeRealizedPreview',
            'tradeFxFeeKrw',
          ])
            for (final line in unitlessAfter(lines, label))
              '$path:$line ($label)',
      ], isEmpty);
    });

    test('검사기가 unit: false · 맨 krw( 를 잡고 unit: true 는 넘긴다', () {
      expect(
        unitlessAfter([
          "'\${l.transferFeePrefix} \${money(fee, code, unit: false)}',",
        ], 'transferFeePrefix'),
        [1],
      );
      expect(
        unitlessAfter([
          "'\${l.tradeRealizedPreview} \${krw(pl)}',",
        ], 'tradeRealizedPreview'),
        [1],
      );
      expect(
        unitlessAfter([
          "'\${l.transferFeePrefix} \${money(fee, code)}',",
        ], 'transferFeePrefix'),
        isEmpty,
      );
    });
  });

  group('② 현재가의 en 이름은 current price 하나 · 연동은 ko 처럼 따로', () {
    test('ko 에 현재가가 든 값은 en 에 current price 가 든다', () {
      expect([
        for (final e in ko.entries)
          if (e.value.contains('현재가') &&
              !RegExp(
                'current price',
                caseSensitive: false,
              ).hasMatch(en[e.key] ?? ''))
            '${e.key}: ${en[e.key]}',
      ], isEmpty);
    });

    test("en 값에 'linked at' · 'live at' 이 없다", () {
      expect([
        for (final e in en.entries)
          if (RegExp(
            r'\b(linked|live) at\b',
            caseSensitive: false,
          ).hasMatch(e.value))
            '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('연동 종목 줄 — 3 shares · Current price ₩71,500 (linked)', () {
      expect(
        en['assetHoldingLinkedDetail'],
        '{count, plural, =1{{qty}${nb}share · Current price {price} (linked)} '
        'other{{qty}${nb}shares · Current price {price} (linked)}}',
      );
      expect(
        en['assetHoldingLinkedDetailQty'],
        '{qty} · Current price {price} (linked)',
      );
      // 연동 금 — 주식 줄과 같은 짜임(수량 칸 · 현재가 칸), 값은 g 당이라 "/g"(웹 asset:holdings.linkedGoldSub 와 같은 글)
      expect(
        en['assetHoldingLinkedDetailGold'],
        '{qty} · Current price {price}/g (linked)',
      );
      expect(ko['assetHoldingLinkedDetailGold'], '{qty} · 현재가 g당 {price} 연동');
      expect(en['assetHoldingLinkedSub'], 'Current price {price} × quantity');
      // ko 는 그대로
      expect(ko['assetHoldingLinkedDetail'], '{qty}주 · 현재가 {price} 연동');
      expect(ko['assetHoldingLinkedSub'], '현재가 {price} × 수량');
    });
  });

  group('③ 시간 줄임은 hr · min · sec(숫자와 U+00A0)', () {
    test('영어 값에 한 글자 시간 줄임(h · m · s)이 없다', () {
      expect([
        for (final e in en.entries)
          if (letterTimeUnits(e.value).isNotEmpty) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test('일정 길이 · 다시 받기 카운트다운', () {
      expect(en['calDetailDurationH'], '{h}${nb}hr');
      expect(en['calDetailDurationHM'], '{h}${nb}hr {m}${nb}min');
      expect(en['calDetailDurationM'], '{m}${nb}min');
      expect(en['withdrawResendCooldown'], 'Send again ({seconds}${nb}sec)');
    });

    test('검사기가 h · m · s 줄임을 잡고 낱말 · 단위 기호는 넘긴다', () {
      expect(letterTimeUnits('{h}h {m}m'), ['{h}h', '{m}m']);
      expect(letterTimeUnits('Send again ({seconds}s)'), ['{seconds}s']);
      for (final v in [
        '{h}${nb}hr',
        '5${nb}min before',
        '1M',
        '3 months',
        '1st',
        '{n}${nb}shares',
        '2 hours',
      ]) {
        expect(letterTimeUnits(v), isEmpty, reason: v);
      }
    });
  });

  group('④ en 시각은 시각과 AM/PM 사이가 U+00A0', () {
    tearDown(() => Intl.defaultLocale = null);

    test('시각 · 반복 시각 · 체결 시각 · 시각 칸', () {
      Intl.defaultLocale = 'en';
      expect(timeOfDay12(DateTime(2026, 12, 15, 22, 7)), '10:07${nb}PM');
      expect(recClockText('09:00'), '9${nb}AM');
      expect(recClockText('09:30'), '9:30${nb}AM');
      expect(clock12Minutes('22:07:00'), '10:07${nb}PM');
      const enLabels = PTimePickerLabels(
        root: 'Select time',
        period: 'AM/PM',
        hour: 'Hour',
        minute: 'Minute',
        am: 'AM',
        pm: 'PM',
        periodAfter: true,
      );
      expect(
        formatTimeValue(const PTimeValue(22, 7), labels: enLabels),
        '10:07${nb}PM',
      );
    });

    test('한국어는 그대로 "오후 10:07"', () {
      Intl.defaultLocale = 'ko';
      expect(timeOfDay12(DateTime(2026, 12, 15, 22, 7)), '오후 10:07');
      expect(recClockText('09:30'), '오전 9:30');
      expect(clock12Minutes('22:07:00'), '오후 10:07');
      expect(formatTimeValue(const PTimeValue(22, 7)), '오후 10:07');
    });

    test(
      '코드에 AM/PM 앞이 U+0020 인 시각 꼴(`\$mm \${… AM}` · `\$clock \$period`)이 없다',
      () {
        final bad = RegExp(
          r"(\$\w+|\}) \$\{[^}]*'(AM|PM)'|\$clock \$period|[\d}] (AM|PM)\b",
        );
        expect([
          for (final (path, lines) in _sources())
            for (var i = 0; i < lines.length; i++)
              if (!lines[i].trimLeft().startsWith('//') &&
                  bad.hasMatch(lines[i]))
                '$path:${i + 1}',
        ], isEmpty);
      },
    );
  });

  group('⑥ en 시각은 12시간 — 24시간 꼴이 남지 않는다', () {
    setUpAll(() async => initializeDateFormatting());
    tearDown(() => Intl.defaultLocale = null);
    final y = DateTime.now().year;
    AssetTrade trade(String iso) => AssetTrade(
      rowId: 1,
      assetRowId: 2,
      tradeType: 'BUY',
      holdingKey: 'SPY',
      tradeDate: iso,
    );

    test('검사기가 24시간 꼴을 잡고 12시간 · 날짜 · 금액은 넘긴다', () {
      expect(clock24('2026-12-05 18:05'), ['18:05']);
      expect(clock24('Trade date 09:30'), ['09:30']);
      for (final v in [
        '6:05${nb}PM',
        '12:10${nb}PM',
        'Sat, Dec 5 6:05${nb}PM',
        '₩18,050',
        '1:30',
        '2026-12-05',
      ]) {
        expect(clock24(v), isEmpty, reason: v);
      }
    });

    test('en 값에 24시간 꼴 시각이 없다', () {
      final en = _load('en');
      expect([
        for (final e in en.entries)
          if (clock24(e.value).isNotEmpty) '${e.key}: ${e.value}',
      ], isEmpty);
    });

    test(
      '매매 상세 거래 일시 — 거래 상세 머리와 같은 꼴(en "Sat, Dec 5 at 6:05 PM" · ko "12월 5일 (토) 오후 6:05")',
      () {
        final iso = '$y-12-05T18:05:00';
        for (final lang in ['en', 'ko']) {
          Intl.defaultLocale = lang;
          expect(
            tradeDateTimeText(trade(iso)),
            txDetailDateTimeLabel(iso),
            reason: lang,
          );
        }
        Intl.defaultLocale = 'en';
        final dow = DateFormat.E('en').format(DateTime(y, 12, 5));
        expect(tradeDateTimeText(trade(iso)), '$dow, Dec 5 at 6:05${nb}PM');
        final prev = DateFormat.E('en').format(DateTime(y - 1, 12, 5));
        expect(
          txDetailDateTimeLabel('${y - 1}-12-05T09:05:00'),
          '$prev, Dec 5, ${y - 1} at 9:05${nb}AM',
        );
        Intl.defaultLocale = 'ko';
        expect(
          tradeDateTimeText(trade(iso)),
          matches(RegExp(r'^12월 5일 \(.\) 오후 6:05$')),
        );
      },
    );

    test(
      "en 날짜 + 시각은 '… at h:mm AM' — 'at' 없이 붙지 않고, U+00A0 은 시각과 AM/PM 사이만",
      () {
        Intl.defaultLocale = 'en';
        final at = RegExp(r'^\S.* at \d{1,2}(:\d{2})?\u00a0(AM|PM)$');
        final now = DateTime(y, 12, 18);
        final utc = DateTime(
          y,
          12,
          5,
          18,
          5,
        ).toUtc().toIso8601String().replaceAll(RegExp(r'\.\d+Z$'), '');
        final outs = {
          'tradeDateTimeText': tradeDateTimeText(trade('$y-12-05T18:05:00')),
          'txDetailDateTimeLabel':
              txDetailDateTimeLabel('$y-12-05T18:05:00') ?? '',
          'formatDayDowTime': formatDayDowTime(utc) ?? '',
          'formatMemoStamp': formatMemoStamp(utc, now: now),
          'recNextMoment': recNextMoment('$y-12-05', '09:00:00'),
          'joinDateTime': joinDateTime('Dec 5', '6:05${nb}PM'),
        };
        for (final MapEntry(:key, :value) in outs.entries) {
          expect(value, matches(at), reason: key);
          // "at" 앞뒤는 보통 띄어쓰기 — 묶음 공백은 AM/PM 앞 하나뿐
          expect(nb.allMatches(value).length, 1, reason: key);
        }
        // 검사기가 "at" 없는 꼴을 잡는다
        expect('Sat, Dec 5 6:05${nb}PM', isNot(matches(at)));
        Intl.defaultLocale = 'ko';
        expect(joinDateTime('12월 5일 (토)', '오후 6:05'), '12월 5일 (토) 오후 6:05');
      },
    );

    test('화면 코드가 날짜 글 뒤에 시각 포매터를 띄어 붙이지 않는다 — joinDateTime 으로 잇는다', () {
      final timeFn = RegExp(
        r"\$\{[^}]+\}\s\$\{\s*(timeOfDay12|recClockText|txTimeLabel|clock12Minutes)\(",
      );
      expect([
        for (final (path, lines) in _sources())
          for (var i = 0; i < lines.length; i++)
            if (timeFn.hasMatch(lines[i])) '$path:${i + 1}',
      ], isEmpty);
    });

    test('en 날짜+시각 · 시각 포매터는 오후 6:05 를 12시간으로 낸다', () {
      Intl.defaultLocale = 'en';
      final iso = '$y-12-05T18:05:00';
      final outs = {
        'tradeDateTimeText': tradeDateTimeText(trade(iso)),
        'txDetailDateTimeLabel': txDetailDateTimeLabel(iso) ?? '',
        'txTimeLabel': txTimeLabel(iso, en: true) ?? '',
        'timeOfDay12': timeOfDay12(DateTime(y, 12, 5, 18, 5)),
        'recClockText': recClockText('18:05'),
        'clock12Minutes': clock12Minutes('18:05:00'),
      };
      for (final MapEntry(:key, :value) in outs.entries) {
        expect(value, contains('6:05${nb}PM'), reason: key);
        expect(clock24(value), isEmpty, reason: key);
      }
    });
  });
}
