// 키보드 초점 링이 스크롤 칸에 잘리지 않는다 — 링은 자리를 차지하지 않아(PFocusRing) 바깥 링은 칸 끝에서 잘린다.
// 부모들이 자르는 칸(describeApproximatePaintClip)을 모두 겹쳐 링이 그 안에 온전히 드는지 본다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/chip/press_area.dart';
import 'package:groo_damda_app/shared/ds/segmented_control/p_segmented_control.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';

Widget _host(Widget child, {double width = 360, double scale = 1}) =>
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

final _ring = find.byKey(const ValueKey('focus-ring'));

Rect _global(RenderObject box, Rect rect) =>
    MatrixUtils.transformRect(box.getTransformTo(null), rect);

/// 지금 그린 링에서 보이는 부분
({Rect ring, Rect shown}) _visible(WidgetTester tester) {
  final box = tester.renderObject<RenderBox>(_ring);
  final ring = _global(box, box.paintBounds);
  var shown = ring;
  RenderObject child = box;
  for (var parent = child.parent; parent != null; parent = child.parent) {
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) shown = shown.intersect(_global(parent, clip));
    child = parent;
  }
  return (ring: ring, shown: shown);
}

/// [fog] — 줄 양 끝의 흐림(Scroll Fog row 좌우 20). 링이 그 아래에도 걸리지 않는다.
void _expectWhole(WidgetTester tester, String reason, {double fog = 0}) {
  expect(_ring, findsOneWidget, reason: '$reason: 링이 없다');
  final v = _visible(tester);
  // Line 탭은 말줄임하지 않아 목록보다 길 수 있다 — 그때는 위아래만 본다(좌우가 다 들 자리가 없다)
  final fits = v.ring.width <= 360 - 2 * fog;
  for (final (got, want) in [
    if (fits) (v.shown.left, v.ring.left),
    (v.shown.top, v.ring.top),
    if (fits) (v.shown.right, v.ring.right),
    (v.shown.bottom, v.ring.bottom),
  ]) {
    expect(got, moreOrLessEquals(want, epsilon: 0.01), reason: '$reason: $v');
  }
  if (!fits) return;
  expect(v.ring.left, greaterThanOrEqualTo(fog - 0.01), reason: reason);
  expect(v.ring.right, lessThanOrEqualTo(360 - fog + 0.01), reason: reason);
}

const _long = ['Ledger', 'Investments', 'Statistics', 'Budget planning'];
const _short = ['가계부', '자산', '통계', '예산'];
final _many = [for (var i = 0; i < 9; i++) '긴 이름 $i'];

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  /// 첫 탭부터 끝 탭까지 → 로, 다시 ← 로 옮기며 본다
  Future<void> walk(
    WidgetTester tester,
    int count,
    String name, {
    double fog = 0,
  }) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    // 끝에서 한 번 더 가면 처음으로 돈다
    for (var i = 0; i <= count; i++) {
      _expectWhole(tester, '$name ${i % count + 1}번째', fog: fog);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }
    for (var i = 0; i <= count; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      _expectWhole(tester, '$name 되돌아 $i', fog: fog);
    }
  }

  /// 칩은 저마다 Tab 이 선다 — 끝까지 갔다가 Shift+Tab 으로 되돌아온다
  Future<void> walkChips(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      _expectWhole(tester, '칩 ${i + 1}번째', fog: 20);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    for (var i = count - 1; i > 0; i--) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      _expectWhole(tester, '칩 되돌아 $i번째', fog: 20);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  }

  List<PTab<int>> tabs(List<String> labels) => [
    for (var i = 0; i < labels.length; i++) PTab(value: i, label: labels[i]),
  ];

  for (final scale in [1.0, 2.0]) {
    for (final (name, labels, layout) in [
      ('Fill', _short, PTabsLayout.fill),
      ('Fill 넘침', _long, PTabsLayout.fill),
      ('Hug 넘침', _many, PTabsLayout.hug),
    ]) {
      for (final size in PTabsSize.values) {
        testWidgets('Line $name · ${size.name} · 글자 $scale', (tester) async {
          var value = 0;
          await tester.pumpWidget(
            _host(
              scale: scale,
              StatefulBuilder(
                builder: (context, setState) => PTabs<int>(
                  layout: layout,
                  size: size,
                  semanticLabel: '시험',
                  items: tabs(labels),
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                ),
              ),
            ),
          );
          await walk(tester, labels.length, name);
        });
      }
    }

    for (final size in PChipTabsSize.values) {
      testWidgets('Chip Tabs · ${size.name} · 글자 $scale', (tester) async {
        var value = 0;
        await tester.pumpWidget(
          _host(
            scale: scale,
            StatefulBuilder(
              builder: (context, setState) => PChipTabs<int>(
                size: size,
                semanticLabel: '시험',
                items: tabs(_many),
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        );
        await walk(tester, _many.length, 'Chip Tabs', fog: 20);
      });
    }

    for (final size in PChipSize.values) {
      testWidgets('칩 한 줄(필터) · ${size.name} · 글자 $scale', (tester) async {
        await tester.pumpWidget(
          _host(
            scale: scale,
            PChipGroup(
              layout: PChipGroupLayout.scroll,
              semanticLabel: '시험',
              children: [
                for (final label in _many)
                  PChip(size: size, label: label, onPressed: () {}),
              ],
            ),
          ),
        );
        await walkChips(tester, _many.length);
      });
    }
  }

  for (final scale in [1.0, 2.0]) {
    for (final size in PChipSize.values) {
      testWidgets('입력값 칩 한 줄 · ${size.name} · 글자 $scale', (tester) async {
        await tester.pumpWidget(
          _host(
            scale: scale,
            PChipGroup(
              layout: PChipGroupLayout.scroll,
              semanticLabel: '시험',
              children: [
                for (final label in [..._many, '줄보다 긴 이름이 들어간 입력값 칩 하나'])
                  PInputChip(
                    size: size,
                    label: label,
                    removeLabel: '$label 지우기',
                    onRemove: () {},
                  ),
              ],
            ),
          ),
        );
        await walkChips(tester, _many.length + 1);
      });
    }
  }

  // 320 보다 좁은 화면은 칸이 가로로 밀린다 — 링이 트랙 안쪽 4 자리에 온전히 든다
  for (final width in [360.0, 320.0, 280.0, 200.0]) {
    testWidgets('Segmented · 폭 $width', (tester) async {
      tester.view.physicalSize = Size(width, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var value = 0;
      const labels = ['카테고리', '이번 주', '최근 사용', '전체'];
      await tester.pumpWidget(
        _host(
          width: width,
          StatefulBuilder(
            builder: (context, setState) => PSegmentedControl<int>(
              semanticLabel: '시험',
              items: [
                for (var i = 0; i < labels.length; i++)
                  PSegmentedItem(value: i, label: labels[i]),
              ],
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      await walk(tester, labels.length, 'Segmented');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Line 의 링은 탭 안쪽 2px · 각진 모서리 — 탭과 막대의 자리는 그대로다', (tester) async {
    await tester.pumpWidget(
      _host(
        PTabs<int>(
          semanticLabel: '시험',
          items: tabs(_short),
          value: 1,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final tab = find.ancestor(
      of: find.text('자산'),
      matching: find.byType(PressArea),
    );
    final bar = find.byKey(const ValueKey('tabs-indicator'));
    final before = (tester.getRect(tab), tester.getRect(bar));
    expect(_ring, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect((tester.getRect(tab), tester.getRect(bar)), before);
    expect(tester.getRect(_ring), before.$1);
    final box = tester.widget<DecoratedBox>(_ring).decoration as BoxDecoration;
    expect(box.borderRadius, BorderRadius.zero);
    expect(
      box.border,
      Border.all(color: PColors.light.strokeFocusRing, width: 2),
    );
  });

  testWidgets('손으로 밀어 반쯤 가려진 고른 탭 · 칩으로 Tab 이 들어와도 링이 온전하다', (tester) async {
    for (final (name, key, fog, child) in [
      (
        'Line',
        'tabs-scroll',
        0.0,
        PTabs<int>(
          layout: PTabsLayout.hug,
          semanticLabel: '시험',
          items: tabs(_many),
          value: 0,
          onChanged: (_) {},
        ),
      ),
      (
        'Chip Tabs',
        'chip-tabs-scroll',
        20.0,
        PChipTabs<int>(
          semanticLabel: '시험',
          items: tabs(_many),
          value: 0,
          onChanged: (_) {},
        ),
      ),
    ]) {
      await tester.pumpWidget(
        _host(KeyedSubtree(key: Key(name), child: child)),
      );
      await tester.pumpAndSettle();
      final scroll = tester.widget<SingleChildScrollView>(
        find.byKey(ValueKey(key)),
      );
      scroll.controller!.jumpTo(60);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      _expectWhole(tester, name, fog: fog);
    }
  });
}
