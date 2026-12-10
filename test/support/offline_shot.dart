// 오프라인 시간표 시험의 그림 — `OFFLINE_SHOT_OUT` 폴더에 PNG 를 쓴다(없으면 건너뜀). `OFFLINE_SHOT_TAG` 가 파일 이름 끝에
// 붙는다(before · after). 실제 글꼴(Pretendard · Lucide)로 그린다 — 시험 기본 글꼴은 글자마다 네모라 읽을 수 없다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'real_fonts.dart';

final String? offlineShotOut = Platform.environment['OFFLINE_SHOT_OUT'];
final String offlineShotTag = Platform.environment['OFFLINE_SHOT_TAG'] ?? 'now';

/// 그림 자리 — 찍을 위젯을 [RepaintBoundary] 로 감쌀 때 이 키를 단다.
final GlobalKey offlineShotKey = GlobalKey(debugLabel: 'offline-shot');

/// 그림 한 장 — `<name>_<tag>.png`.
Future<void> offlineShot(WidgetTester tester, String name) async {
  final out = offlineShotOut;
  if (out == null) return;
  Directory(out).createSync(recursive: true);
  await tester.runAsync(() async {
    final r =
        offlineShotKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final img = await r.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File(
      '$out/${name}_$offlineShotTag.png',
    ).writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

/// 그림을 찍을 때만 실제 글꼴을 올린다(배치를 재는 다른 시험과 섞이지 않게).
Future<void> loadOfflineShotFonts() async {
  if (offlineShotOut == null) return;
  await loadRealFonts();
  const pkg = 'packages/lucide_icons_flutter';
  final fonts = {
    'Lucide': 'assets/lucide.ttf',
    for (final w in [100, 200, 300, 400, 500, 600])
      'Lucide$w': 'assets/build_font/LucideVariable-w$w.ttf',
  };
  for (final MapEntry(key: family, value: asset) in fonts.entries) {
    final bytes = await rootBundle.load('$pkg/$asset');
    await (FontLoader('$pkg/$family')..addFont(Future.value(bytes))).load();
  }
}

/// 화면 한 장 — [of](기본: 맨 앞 [Scaffold])를 담은 가장 가까운 그림 경계(길 하나)를 찍는다. 시험 화면을
/// [offlineShotKey] 로 감싸지 않은 하네스(`pumpApp` 등)에서도 쓴다. 이름 · 폴더 규칙은 [offlineShot] 과 같다.
Future<void> offlineShotScreen(
  WidgetTester tester,
  String name, {
  Finder? of,
}) async {
  final out = offlineShotOut;
  if (out == null) return;
  Directory(out).createSync(recursive: true);
  RenderObject? ro = tester.renderObject((of ?? find.byType(Scaffold)).first);
  while (ro != null && ro is! RenderRepaintBoundary) {
    ro = ro.parent;
  }
  final boundary = ro! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await boundary.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File(
      '$out/${name}_$offlineShotTag.png',
    ).writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
