// 거래 금액을 고친 뒤 "더치페이도 바꿀까요?" — 물을 대상 · 이미 낸 사람 셈 · 설명 문장(사용자 결정 5)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/core/format/krw.dart';
import 'package:groo_damda_app/features/dutch_pay/domain/dutch_pay.dart';
import 'package:groo_damda_app/features/dutch_pay/presentation/dutch_follow.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

DutchPayParticipant _p(int id, {bool payer = false, bool paid = false}) =>
    DutchPayParticipant(rowId: id, amount: 10000, isPayer: payer, isPaid: paid);

// 지어낸 값
DutchPay _d(
  int id, {
  int? source = 50,
  int total = 30000,
  bool settled = false,
  List<DutchPayParticipant> ps = const [],
}) => DutchPay(
  rowId: id,
  sourceExpenseRowId: source,
  title: '저녁',
  totalAmount: total,
  isSettled: settled,
  participants: ps,
);

void main() {
  test('이 거래로 만든 것 중 총액이 새 금액과 다른 것만 묻는다', () {
    final list = [
      _d(1),
      _d(2, total: 45000),
      _d(3, source: 51),
      _d(4, source: null),
    ];
    expect(dutchFollowTargets(list, 50, 45000).map((d) => d.rowId), [1]);
    expect(dutchFollowTargets([_d(2, total: 45000)], 50, 45000), isEmpty);
  });

  test('정산이 끝난 건은 빼고, 끝난 것뿐이면 묻지 않는다', () {
    final list = [_d(1, settled: true), _d(2), _d(3, settled: true)];
    expect(dutchFollowTargets(list, 50, 45000).map((d) => d.rowId), [2]);
    expect(dutchFollowTargets([_d(1, settled: true)], 50, 45000), isEmpty);
  });

  test('이미 낸 사람은 결제자를 빼고 세고, 여러 더치페이는 더한다', () {
    final a = _d(
      1,
      ps: [_p(1, payer: true, paid: true), _p(2, paid: true), _p(3)],
    );
    final b = _d(2, ps: [_p(4, paid: true)]);
    expect(paidOthersCount([a]), 1);
    expect(paidOthersCount([a, b]), 2);
  });

  group('설명 문장', () {
    Future<AppLocalizations> load(String lang) async {
      syncIntlLocale(Locale(lang));
      return AppLocalizations.delegate.load(Locale(lang));
    }

    test('하나 · 낸 사람 1명 — ko', () async {
      final l = await load('ko');
      final msg = dutchFollowMessage(
        l,
        targets: [
          _d(1, ps: [_p(1, payer: true), _p(2, paid: true)]),
        ],
        to: 45000,
        masked: false,
      );
      expect(
        msg,
        '"저녁" 더치페이 총액이 30,000원에서 45,000원으로 바뀌고, 몫은 지금 비율대로 다시 나눠요. 이미 낸 1명의 몫도 바뀌어요.',
      );
    });

    test('여럿 · 낸 사람 2명 — en 복수', () async {
      final l = await load('en');
      final msg = dutchFollowMessage(
        l,
        targets: [
          _d(1, ps: [_p(1, payer: true), _p(2, paid: true)]),
          _d(2, ps: [_p(3, paid: true)]),
        ],
        to: 45000,
        masked: false,
      );
      expect(msg, contains('The totals of 2 Dutch pays'));
      expect(msg, contains('₩45,000'));
      expect(
        msg,
        endsWith(
          'This also changes the shares of 2\u00a0people who already paid.',
        ),
      );
      syncIntlLocale(const Locale('ko'));
    });

    test('금액 가리기 — 금액 자리는 점만', () async {
      final l = await load('ko');
      final msg = dutchFollowMessage(
        l,
        targets: [_d(1)],
        to: 45000,
        masked: true,
      );
      expect(msg, contains('$kHideMask에서 $kHideMask으로'));
    });
  });
}
