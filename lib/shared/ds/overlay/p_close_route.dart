import 'package:flutter/widgets.dart';

/// [context] 가 든 **창만** 닫는다 — 확인창 · 시트의 요청이 도는 사이 다른 창이 위에 떴으면(스낵바의 [다시 시도]) 맨 위를 닫는
/// pop 은 그 창을 닫고 이 창을 남긴다. 이미 닫히는 중이면 아무것도 하지 않는다(pop 이 아래 화면을 닫는다).
void closeOwnRoute(BuildContext context, [Object? result]) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}
