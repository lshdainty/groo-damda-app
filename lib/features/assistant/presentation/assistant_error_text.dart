import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

/// "$0.30" — 금액 글자에 달러 기호를 붙인다(웹과 같은 꼴, 문구의 {amount} · {min} · {max} 자리).
String assistantDollars(String amount) => '\$$amount';

/// 망 오류(`NETWORK` — 서버에 닿지 못함) 글 — 기기가 오프라인이면 "인터넷에 연결돼 있지 않아요. 연결을 …", 온라인인데 연결만 못 했으면
/// "서버에 연결하지 못했어요. …". 웹 `assistant:error.offline` · `error.network` 와 같은 두 갈래다.
String assistantNetworkText(AppLocalizations l) => DeviceConnectivity.isOffline
    ? l.assistantErrOffline
    : l.assistantErrNetwork;

/// 오류 코드 → 화면 문장(문서 §6). 서버 글은 쓰지 않는다 — 화면 문장은 i18n 몫이다. 웹 `assistant.error.*` 와 한 벌.
String assistantErrorText(
  AppLocalizations l,
  Object error, {
  String maxLimit = '1.00',
}) {
  if (error is! ApiException) return l.assistantErrUnknown;
  return switch (error.code) {
    'ASSIST_001' => l.assistantErrAssist001,
    'ASSIST_002' => l.assistantErrAssist002,
    'ASSIST_003' => l.assistantErrAssist003,
    'ASSIST_004' => l.assistantErrAssist004,
    'ASSIST_005' => l.assistantErrAssist005,
    'ASSIST_006' => l.assistantErrAssist006,
    'ASSIST_007' => l.assistantErrAssist007,
    'ASSIST_008' => l.assistantErrAssist008(
      assistantDollars(kAssistantMinLimit),
      assistantDollars(maxLimit),
    ),
    'ASSIST_012' => l.assistantErrAssist012,
    'NETWORK' => assistantNetworkText(l),
    _ => l.assistantErrUnknown,
  };
}
