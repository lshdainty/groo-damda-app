import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/auth/session_gate.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/forms/save_failure.dart';

/// 저장하는 사이 사라진 폼의 실패를 critical 스낵바로 알린다(디자인시스템 판정 2026-12-31, 웹 `LeftSaveNotice` 와 같은 글).
///
/// 저장 중에는 시트가 닫히지 않으니 폼이 사라지는 길은 화면이 통째로 바뀔 때뿐이다 — 로그인이 풀려 로그인 화면으로 가거나 업데이트
/// 화면이 앞을 막는다. 폼 맨 위 Callout 을 그릴 자리가 없고 쓴 값도 남아 있지 않아 [다시 시도] 는 두지 않는다.
/// - 다시 하면 될 수 있는 실패 — "{대상}을 저장하지 못했어요. 잠시 뒤 다시 시도해주세요."
/// - 서버가 거절 — 첫 문장만. 폼 없이도 뜻이 통하는 까닭([reason])이 있으면 둘째 문장으로 잇는다
/// - 응답 없음 — "저장됐는지 확인하지 못했어요."(목록은 폼이 비운다)
///
/// 요청을 **보내기 전에** 만든다 — 실패를 받았을 때는 `context` 가 없다.
class LeftSaveNotice {
  LeftSaveNotice.of(BuildContext context, {this.reason})
    : _snack = PSnackbar.maybeOf(context),
      l = AppLocalizations.of(context),
      _gate = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(sessionGateProvider);

  /// 서버가 거절한 까닭 가운데 폼 없이도 뜻이 통하는 것 — 오류 코드로 고른다.
  final String? Function(String code)? reason;

  final PSnackbarApi? _snack;
  final AppLocalizations l;
  final SessionGate _gate;

  /// 폼이 사라졌는가 — 로그인이 풀린 실패는 폼이 아직 떠 있어도 곧 로그인 화면으로 바뀌므로 사라진 것으로 본다.
  bool left(Object error, {required bool mounted}) =>
      !mounted || signedOut(error);

  /// 쓴 값을 쥐고 있는 폼이 [다시 시도] 를 달아도 되는가 — 로그인이 풀렸으면 다른 계정에 저장될 수 있고, 거절은 다시 해도 안 되고,
  /// 응답이 없었으면 두 번 저장된다.
  bool canRetry(Object error) =>
      !signedOut(error) && !isUnconfirmedSave(error) && !_refused(error);

  /// [failed] — 무엇을 저장하지 못했나, 한 문장("할 일을 저장하지 못했어요.").
  void show(Object? error, String failed) {
    final second = _refused(error)
        ? reason?.call((error as ApiException).code)
        : l.saveRetryLater;
    _snack?.show(
      message: isUnconfirmedSave(error)
          ? unconfirmedWriteText(l, WriteKind.save)
          : second == null
          ? failed
          : '$failed $second',
      tone: PSnackbarTone.critical,
    );
  }

  /// 로그인이 풀렸는가 — 이 실패로, 또는 저장하는 사이에.
  bool signedOut(Object? error) =>
      !_gate.isOpen || (error is ApiException && error.isUnauthorized);

  /// 다시 해도 안 되는 거절(4xx) — 로그인 풀림(401) · 시간 초과(408) · 잦은 요청(429)은 다시 하면 될 수 있다.
  static bool _refused(Object? error) {
    if (error is! ApiException || error.isUnauthorized) return false;
    final status = error.statusCode ?? 0;
    return status >= 400 && status < 500 && status != 408 && status != 429;
  }
}
