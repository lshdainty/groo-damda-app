import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';

/// 금액 글 색 — DESIGN.desk.md 「금액 색」: 수입만 `fg-brand`("+" 부호와 짝), 지출 · 이체는 `fg-neutral`.
///
/// **0 은 `fg-neutral`** 이다 — 0 에는 "+" 를 붙이지 않으니(`krwSigned`, content-placeholder.md "정말 0 이면 '0원'")
/// 짝인 수입 색도 없다. 가린 금액([masked])은 0 인지 드러내지 않게 종류 색 그대로 둔다(점에는 부호도 없다).
Color amountColor(
  PColors c, {
  required bool income,
  required num amount,
  bool masked = false,
}) => income && (masked || amount != 0) ? c.fgBrand : c.fgNeutral;
