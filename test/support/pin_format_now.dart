// 날짜 글의 "올해" 를 고정한다 — 날짜 글은 올해가 아니면 연도를 붙이므로, 고정한 날짜로 기대값을 적은 시험은 해가 바뀌면 깨진다.
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/format/date.dart';

/// 이 자리(main · group)의 시험이 도는 동안 [formatNow] 를 [now] 로 둔다.
void pinFormatNow(DateTime now) {
  setUp(() => formatNow = () => now);
  tearDown(() => formatNow = DateTime.now);
}
