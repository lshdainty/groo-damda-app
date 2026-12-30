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

/// 라우터의 화면이 요청을 마친 뒤 자기를 닫는다 — 위에 다른 창이 떠 있으면 그 창이 닫힌 뒤에 닫는다. 화면은 [closeOwnRoute] 처럼
/// 창 아래에서 빼낼 수 없다: 위에 뜬 창은 그 화면에 딸려 있어 함께 사라진다(답하지 않은 물음이 없어진다).
mixin PCloseOwnPage<T extends StatefulWidget> on State<T> {
  VoidCallback? _leave;
  bool _current = true;

  /// 이 화면이 맨 위면 바로, 아니면 맨 위가 되는 때 [leave] 를 한 번 부른다.
  void closeOwnPage(VoidCallback leave) {
    if (!mounted) return;
    if (_current) {
      leave();
    } else {
      _leave = leave;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    if (!_current || _leave == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_current) return;
      final leave = _leave;
      _leave = null;
      leave?.call();
    });
  }
}
