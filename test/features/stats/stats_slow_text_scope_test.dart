// 오래 걸림 글은 한 화면에 한 번 — 화면의 첫 영역이 화면 전체를 대신해 기다릴 때만 보인다(skeleton.md "오래 걸림 글").
// 함께 기다리는 부속 영역(카드 하나 · 섹션 하나)은 보이는 글 없이 보조 기술 알림만 한다.
//
// 결함(QA 5차) — 통계 열지도만 5초 넘게 기다리면 열지도가 "맨 처음 알린 영역" 이 되어 "This is taking longer than usual." 을
// 보이는 글로 그렸고, 이미 떠 있는 아래 "Top spending category" 를 약 35pt 밀었다가 로드되면 되돌렸다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_model.dart';
import 'package:groo_damda_app/features/stats/presentation/stats_parts.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

import '../../support/real_fonts.dart';

const _slow = 'This is taking longer than usual.';
const _below = ValueKey('below');

final _period = StatsPeriod(
  seg: StatsSeg.month,
  from: DateTime(2026, 12),
  to: DateTime(2026, 12, 31),
);

/// 알림을 받는 플랫폼(iOS)의 앱 — [sent] 에 보낸 알림 글이 쌓인다.
Widget _app(Widget body) => MaterialApp(
  theme: GrooTheme.light(),
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(supportsAnnounce: true, textScaler: const TextScaler.linear(2)),
    child: child!,
  ),
  home: PLoadingAnnouncer(
    child: Scaffold(
      body: SingleChildScrollView(child: SizedBox(width: 327, child: body)),
    ),
  ),
);

/// 이미 떠 있는 아래 내용 — "Top spending category" 줄.
const _belowLine = Text('Top spending category', key: _below);

List<String> _captureAnnouncements(WidgetTester tester) {
  final sent = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (message) async {
      sent.add(message.toString());
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return sent;
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() => Intl.defaultLocale = 'en');
  tearDown(() => Intl.defaultLocale = null);

  testWidgets('부속 영역(통계 열지도만 기다림) — 5초가 지나도 보이는 글 0, 아래 내용 이동 0, 알림은 1회', (
    tester,
  ) async {
    final sent = _captureAnnouncements(tester);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            StatsHeatmapSection(period: _period, cells: null, masked: false),
            _belowLine,
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    final before = tester.getTopLeft(find.byKey(_below)).dy;

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text(_slow), findsNothing, reason: '부속 영역은 보이는 글을 두지 않는다');
    expect(
      tester.getTopLeft(find.byKey(_below)).dy,
      before,
      reason: '아래 내용이 밀리지 않는다',
    );
    expect(
      sent.where((m) => m.contains(_slow)),
      hasLength(1),
      reason: '보조 기술에는 한 번 읽힌다',
    );
  });

  testWidgets('첫 영역(통계 카테고리 도넛 — 탭이 통째로 기다림) — 5초에 글이 나오고, 로드되면 사라진다', (
    tester,
  ) async {
    final sent = _captureAnnouncements(tester);
    Widget screen({required bool loaded}) => _app(
      Column(
        children: [
          if (loaded)
            const SizedBox(height: 200)
          else
            StatsDonutSection(
              period: _period,
              onPickPeriod: () {},
              summary: null,
              categories: null,
              masked: false,
            ),
          _belowLine,
        ],
      ),
    );
    await tester.pumpWidget(screen(loaded: false));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text(_slow), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text(_slow), findsOneWidget);
    expect(sent.where((m) => m.contains(_slow)), hasLength(1));

    await tester.pumpWidget(screen(loaded: true));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_slow), findsNothing);
  });

  testWidgets('기본값은 부속 영역 — PLoadingRegion · loadingRegion 은 글 없이 알림만', (
    tester,
  ) async {
    final sent = _captureAnnouncements(tester);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            const PLoadingRegion(
              pending: true,
              fallback: PSkeleton(height: 40),
              child: SizedBox.shrink(),
            ),
            loadingRegion(const PSkeleton(height: 40)),
            _belowLine,
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    final before = tester.getTopLeft(find.byKey(_below)).dy;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text(_slow), findsNothing);
    expect(tester.getTopLeft(find.byKey(_below)).dy, before);
    expect(sent.where((m) => m.contains(_slow)), hasLength(1));
  });

  testWidgets('첫 영역 표시(loadingRegionWithText)는 한 줄을 더한다', (tester) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            loadingRegionWithText(const PSkeleton(height: 40)),
            _belowLine,
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 6100));
    await tester.pump();
    expect(find.text(_slow), findsOneWidget);
  });
}
