// 연결된 계정 Google 줄 앞 표시 — 글자 "G" 대신 G 로고(공식 네 색). 사용자 판정 안 1(2026-12-22).
//
// 잠그는 것: ① 글자 200% 에서도 로고는 22×22(틀 — 글자 배율 안 받음) ② 라이트 · 다크 같은 그림(상표 네 색, 토큰 밖)
// ③ 네 조각이 상표 네 색 그대로 ④ 줄 앞 자리에 글자 "G" 가 없다 ⑤ 막힌 줄에서도 제 색 그대로(비활성 색 · 불투명도 안 받음).
// 스펙: groo-design#330 list.md Prefix "로그인 제공자 줄은 제공자 로고 22".
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/auth/auth_notifier.dart';
import 'package:groo_damda_app/core/auth/user.dart';
import 'package:groo_damda_app/features/settings/application/oauth_link_providers.dart';
import 'package:groo_damda_app/features/settings/data/oauth_link_repository.dart';
import 'package:groo_damda_app/features/settings/presentation/account_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/icons/google_mark.dart';

class _FakeAuthUser extends AuthNotifier {
  @override
  Future<User?> build() async => const User(
    rowId: 1,
    userId: 'tester',
    userName: 'Tester',
    userEmail: 'tester@example.com',
  );
}

Future<void> _pumpAccount(
  WidgetTester tester, {
  required double scale,
  required bool dark,
}) async {
  tester.view.physicalSize = const Size(390 * 2, 3000 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final router = GoRouter(
    initialLocation: '/account',
    routes: [
      GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_FakeAuthUser.new),
        oauthProvidersProvider.overrideWith(
          (ref) async => const [
            OAuthProviderInfo(type: 'GOOGLE', name: 'Google', linked: true),
          ],
        ),
      ],
      child: MaterialApp.router(
        theme: dark ? GrooTheme.dark() : GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: PLoadingAnnouncer(child: child ?? const SizedBox.shrink()),
        ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 로고 하나를 [dark] 테마 아래에서 그려 RGBA 바이트로(240×240 — 한 변 22 를 넉넉히 키워 조각 안쪽을 잰다).
/// [row] 면 ds 줄 앞 자리에 넣어 그린다 — [disabled] 면 막힌 줄(onTap 없음).
Future<Uint8List> _markPixels(
  WidgetTester tester, {
  required bool dark,
  bool row = false,
  bool disabled = false,
}) async {
  final key = GlobalKey();
  final mark = RepaintBoundary(key: key, child: const PGoogleMark());
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? GrooTheme.dark() : GrooTheme.light(),
      home: Scaffold(
        body: row
            ? PList(
                children: [
                  PListButtonItem(
                    title: 'Google',
                    prefix: mark,
                    onTap: disabled ? null : () {},
                  ),
                ],
              )
            : Center(child: mark),
      ),
    ),
  );
  late Uint8List bytes;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 240 / PGoogleMark.size);
    bytes = (await img.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!.buffer.asUint8List();
  });
  return bytes;
}

/// 24 격자 좌표 (x, y) 의 색(240×240 그림 기준)
Color _at(Uint8List rgba, double x, double y) {
  final px = (x * 10).round();
  final py = (y * 10).round();
  final i = (py * 240 + px) * 4;
  return Color.fromARGB(rgba[i + 3], rgba[i], rgba[i + 1], rgba[i + 2]);
}

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'Google 줄 앞 자리는 로고 22×22 — ${dark ? '다크' : '라이트'} · 글자 ${(scale * 100).toInt()}%',
        (tester) async {
          await _pumpAccount(tester, scale: scale, dark: dark);
          final mark = find.byKey(const ValueKey('google-mark'));
          expect(mark, findsOneWidget);
          expect(tester.getSize(mark), const Size(22, 22));
          final row = find.ancestor(of: mark, matching: find.byType(PListItem));
          expect(row, findsOneWidget);
          // 글자 "G" 는 없다(옛 표시)
          expect(
            find.descendant(of: row, matching: find.text('G')),
            findsNothing,
          );
        },
      );
    }
  }

  testWidgets('라이트 · 다크가 같은 그림이고 네 조각이 상표 네 색이다', (tester) async {
    final light = await _markPixels(tester, dark: false);
    final dark = await _markPixels(tester, dark: true);
    expect(dark, equals(light));
    expect(_at(light, 18, 12), GoogleMarkPainter.blue); // 오른쪽 가로 막대
    expect(_at(light, 12, 21.5), GoogleMarkPainter.green); // 아래 호
    expect(_at(light, 2.5, 12), GoogleMarkPainter.yellow); // 왼쪽 호
    expect(_at(light, 12, 2.5), GoogleMarkPainter.red); // 위 호
  });

  for (final dark in [false, true]) {
    testWidgets('막힌 줄에서도 제 색 그대로 — ${dark ? '다크' : '라이트'}', (tester) async {
      final alone = await _markPixels(tester, dark: dark);
      final on = await _markPixels(tester, dark: dark, row: true);
      final off = await _markPixels(
        tester,
        dark: dark,
        row: true,
        disabled: true,
      );
      // 로고 위 어디에도 흐리게 하는 것이 없다(전환 애니메이션의 불투명 1 은 그대로)
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('google-mark')),
          matching: find.byWidgetPredicate(
            (w) =>
                (w is Opacity && w.opacity < 1) ||
                (w is FadeTransition && w.opacity.value < 1) ||
                w is ColorFiltered,
          ),
        ),
        findsNothing,
      );
      expect(on, equals(alone));
      expect(off, equals(alone));
    });
  }
}
