// 일정이 보이는 달 목록 — 저장 · 삭제 뒤 비울 달 키. 달을 걸친 일정을 뒤쪽 달에서 고치거나 지워도 걸친 모든 달 키를 비우고(I-09b
// 코드 검수 A1), 앞뒤 이웃 달 칸에 보이는 달 키도 함께 비운다(QA 12-25 안드 A8 — 12월 격자의 1월 1일).
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/features/calendar/presentation/calendar_event_actions.dart';

void main() {
  test('이웃 달 칸에 걸치지 않으면 그 달 하나', () {
    // 2026-10-14 — 9월 격자(~10/3) · 11월 격자(11/1~) 어디에도 없다
    expect(
      calendarMonthsShowing(DateTime(2026, 10, 14), DateTime(2026, 10, 14, 11)),
      [(year: 2026, month: 10)],
    );
  });

  test('달을 걸치면 시작 달부터 끝 달까지 모두', () {
    expect(
      calendarMonthsShowing(
        DateTime(2026, 10, 14, 10),
        DateTime(2026, 11, 12, 11),
      ),
      [(year: 2026, month: 10), (year: 2026, month: 11)],
    );
  });

  test('1월 1일 일정은 그 칸을 보이는 12월 격자 키도 비운다(해 넘김)', () {
    expect(
      calendarMonthsShowing(DateTime(2027, 1, 1), DateTime(2027, 1, 1, 23)),
      [(year: 2026, month: 12), (year: 2027, month: 1)],
    );
  });

  test('말일 일정은 그 칸을 보이는 다음 달 격자가 있을 때만 그 키도 비운다', () {
    // 2026-10-31(토) — 11월 격자는 11/1(일)부터라 안 보인다. 2026-09-30(수)은 10월 격자(9/27~)에 보인다
    expect(
      calendarMonthsShowing(DateTime(2026, 10, 31), DateTime(2026, 10, 31)),
      [(year: 2026, month: 10)],
    );
    expect(
      calendarMonthsShowing(DateTime(2026, 9, 30), DateTime(2026, 9, 30)),
      [(year: 2026, month: 9), (year: 2026, month: 10)],
    );
  });

  test('끝이 시작보다 앞서도(저장 전 잘못된 값) 시작 날 하나로 본다', () {
    expect(
      calendarMonthsShowing(DateTime(2026, 10, 14), DateTime(2026, 9, 1)),
      [(year: 2026, month: 10)],
    );
  });
}
