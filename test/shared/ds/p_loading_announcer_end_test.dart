// 기다림이 끝나면 숨은 라이브 영역(1×1)의 "불러오는 중…" 도 곧바로 사라진다 — 정상 · 오류 · 영역이 빠짐 · 여럿 겹침,
// en · ko. QA(앱 3204, 안드로이드): 받는 것이 없는데 숨은 노드의 "불러오는 중…" 이 8초 넘게 남았다(설치 직후 계정 · 홈).
//
// 옛 announcer 는 라이브 영역을 프레임이 끝난 뒤에 바꾸면서, 비울지를 아직 그리지 않은 값(_live)으로 정했다. 1초 알림과
// 기다림의 끝이 한 프레임 안에 오면(타이머가 "불러오는 중…" 을 예약한 뒤, 그 프레임이 그려지기 전에 내용 · 오류가 와
// 영역이 빠짐) 끝에서 "이미 비어 있다" 고 보고 건너뛰고, 뒤이어 예약된 글이 들어가 다음 기다림까지 남았다.
//
// 시험 트리는 실제 앱처럼 MaterialApp.builder 에서 syncIntlLocale 을 부르고 그 안쪽에 announcer 를 둔다. 안드로이드처럼
// 플랫폼이 알림을 받지 않게(supportsAnnounce false) 해 라이브 영역 길을 탄다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

/// 실제 앱(lib/app/app.dart)과 같은 자리 — builder 에서 포맷 로케일을 맞추고 announcer 를 둔다.
Widget _app(String locale, Widget body) => MaterialApp(
  theme: GrooTheme.light(),
  locale: Locale(locale),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) {
    syncIntlLocale(Localizations.localeOf(context));
    return PLoadingAnnouncer(child: child ?? const SizedBox.shrink());
  },
  home: Scaffold(body: body),
);

/// 의미 트리의 라이브 영역 글 모음.
List<String> _liveLabels(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.flagsCollection.isLiveRegion && d.label.isNotEmpty) out.add(d.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return out;
}

/// 기다림이 끝난 뒤 — 곧바로(다음 프레임), 그리고 8초가 지나도 라이브 영역 글이 없다.
Future<void> _expectNoLiveAfterEnd(WidgetTester tester, String why) async {
  await tester.pump();
  await tester.pump();
  expect(_liveLabels(tester), isEmpty, reason: '$why — 끝난 바로 뒤');
  await tester.pump(const Duration(seconds: 8));
  await tester.pump();
  expect(_liveLabels(tester), isEmpty, reason: '$why — 8초 뒤');
}

/// 기다리는 영역의 상태 — 받는 중 · 다 옴 · 실패 · 영역이 빠짐.
enum _S { loading, done, failed, gone }

/// 화면의 쿼리 하나처럼 — 받는 중이면 loadingRegion, 오면 내용, 실패면 실패 글, 빠지면 아무것도 없음.
Widget _query(ValueNotifier<_S> s, {bool inline = false}) =>
    ValueListenableBuilder<_S>(
      valueListenable: s,
      builder: (context, v, _) => switch (v) {
        _S.loading =>
          inline
              ? loadingInline(const PSkeleton(width: 40, height: 19))
              : loadingRegionWithText(const PSkeleton(height: 40)),
        _S.done => const Text('내용'),
        _S.failed => const Text('못 불러왔어요'),
        _S.gone => const SizedBox.shrink(),
      },
    );

void main() {
  setUp(() {
    // 알림을 받지 않는 플랫폼(안드로이드) — 상태 글은 숨은 라이브 영역으로 읽힌다
    TestWidgetsFlutterBinding.ensureInitialized()
            .platformDispatcher
            .accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
  });
  tearDown(
    () => TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .clearAccessibilityFeaturesTestValue(),
  );

  for (final locale in ['ko', 'en']) {
    final l10n = lookupAppLocalizations(Locale(locale));

    group('[$locale] 기다림이 끝나면 라이브 영역 글이 남지 않는다', () {
      // 1초 알림과 끝이 한 프레임 안에 온다 — 1초 타이머 바로 뒤에 끝을 낸다(같은 시각, 먼저 만든 영역 타이머가 먼저 돈다)
      for (final (end, inline) in [
        (_S.done, false),
        (_S.failed, false),
        (_S.gone, false),
        (_S.done, true),
      ]) {
        testWidgets('1초 알림과 같은 프레임에 ${end.name}${inline ? ' (값 조각)' : ''}', (
          tester,
        ) async {
          final h = tester.ensureSemantics();
          final s = ValueNotifier(_S.loading);
          addTearDown(s.dispose);
          await tester.pumpWidget(_app(locale, _query(s, inline: inline)));
          Timer(PLoadingTiming.showAfter, () => s.value = end);
          await tester.pump(PLoadingTiming.showAfter);
          await _expectNoLiveAfterEnd(tester, end.name);
          h.dispose();
        });
      }

      testWidgets('여럿 겹쳐 한 프레임에 함께 끝남(정상 · 오류 · 빠짐 · 값 조각)', (tester) async {
        final h = tester.ensureSemantics();
        final qs = [for (var i = 0; i < 4; i++) ValueNotifier(_S.loading)];
        for (final q in qs) {
          addTearDown(q.dispose);
        }
        await tester.pumpWidget(
          _app(
            locale,
            Column(
              children: [
                _query(qs[0]),
                _query(qs[1]),
                _query(qs[2]),
                _query(qs[3], inline: true),
              ],
            ),
          ),
        );
        Timer(PLoadingTiming.showAfter, () {
          qs[0].value = _S.done;
          qs[1].value = _S.failed;
          qs[2].value = _S.gone;
          qs[3].value = _S.done;
        });
        await tester.pump(PLoadingTiming.showAfter);
        await _expectNoLiveAfterEnd(tester, '겹침');
        h.dispose();
      });

      testWidgets('여럿 겹쳐 차례로 끝남 — 마지막이 끝날 때까지 글이 있고, 끝나면 없다', (tester) async {
        final h = tester.ensureSemantics();
        final qs = [for (var i = 0; i < 3; i++) ValueNotifier(_S.loading)];
        for (final q in qs) {
          addTearDown(q.dispose);
        }
        await tester.pumpWidget(
          _app(locale, Column(children: [for (final q in qs) _query(q)])),
        );
        await tester.pump(const Duration(milliseconds: 1001));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        qs[0].value = _S.done;
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        qs[1].value = _S.failed;
        // 5초 — 남은 하나가 오래 걸림
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingSlow]);
        // 마지막이 빠진다
        qs[2].value = _S.gone;
        await _expectNoLiveAfterEnd(tester, '차례로');
        h.dispose();
      });

      testWidgets('5초 알림과 같은 프레임에 끝남', (tester) async {
        final h = tester.ensureSemantics();
        final s = ValueNotifier(_S.loading);
        addTearDown(s.dispose);
        await tester.pumpWidget(_app(locale, _query(s)));
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        Timer(
          PLoadingTiming.slowAfter - const Duration(seconds: 2),
          () => s.value = _S.done,
        );
        await tester.pump(
          PLoadingTiming.slowAfter - const Duration(seconds: 2),
        );
        await _expectNoLiveAfterEnd(tester, '5초');
        h.dispose();
      });

      testWidgets('캐시로 1초 안에 끝남 — 글을 넣지 않고, 다음 기다림은 처음부터 읽는다', (tester) async {
        final h = tester.ensureSemantics();
        final s = ValueNotifier(_S.loading);
        addTearDown(s.dispose);
        await tester.pumpWidget(_app(locale, _query(s)));
        await tester.pump(const Duration(milliseconds: 300));
        s.value = _S.done;
        await _expectNoLiveAfterEnd(tester, '캐시');
        // 다시 받기 — 앞 기다림의 "이미 읽음" 이 남지 않아 1초에 다시 읽는다
        s.value = _S.loading;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1001));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        s.value = _S.done;
        await _expectNoLiveAfterEnd(tester, '두 번째');
        h.dispose();
      });

      testWidgets('끝과 다음 기다림의 1초가 한 프레임에 오면 그 기다림의 글은 남는다', (tester) async {
        final h = tester.ensureSemantics();
        final a = ValueNotifier(_S.loading);
        final b = ValueNotifier(_S.gone);
        addTearDown(a.dispose);
        addTearDown(b.dispose);
        await tester.pumpWidget(
          _app(locale, Column(children: [_query(a), _query(b)])),
        );
        await tester.pump(const Duration(milliseconds: 1001));
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        // a 가 끝나는 프레임에 b 가 이미 1초를 넘겨 기다리는 중 — 끝난 a 때문에 b 의 글이 지워지면 안 된다
        b.value = _S.loading;
        await tester.pump();
        Timer(PLoadingTiming.showAfter, () => a.value = _S.done);
        await tester.pump(PLoadingTiming.showAfter);
        await tester.pump();
        expect(_liveLabels(tester), [l10n.dsLoadingWaiting]);
        b.value = _S.done;
        await _expectNoLiveAfterEnd(tester, 'b 끝');
        h.dispose();
      });
    });
  }
}
