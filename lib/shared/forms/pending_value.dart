import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/async/load_failure.dart';

/// 저장된 값이 있는데 이름을 줄 목록이 아직 없을 때 보이는 글 — "없음 · 선택" 으로 말하지 않는다.
const String kPendingValue = '…';

extension PendingValue<T> on AsyncValue<T> {
  /// [id] 가 정해져 있는데 목록을 받기 전이거나 못 받았으면 자기 자신, 아니면 null — 고르는 줄의 `pending` 에 넘긴다.
  AsyncValue<Object?>? pendingFor(int? id) =>
      id != null && !hasValue ? this : null;

  /// [kPendingValue] 의 읽는 글 — 처음 받는 중 "불러오는 중" · 못 받음 "불러오지 못했어요"(실패 뒤 다시 받는 동안도 — [loadFailed],
  /// 웹과 같다). "…" 로 읽히면 값이 없는 것처럼 들린다(디자인시스템 판정 2026-12-31).
  String pendingLabel(AppLocalizations l) =>
      loadFailed ? l.calFormCalendarLoadFailed : l.dsProgressCircleLabel;
}
