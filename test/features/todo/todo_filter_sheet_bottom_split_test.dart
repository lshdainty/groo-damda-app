// Bottom Sheet 바닥 위 12 의 나눔(groo-design #279) — 바닥 바로 위가 끝 흐림 없는 본문이면 본문 아래 안쪽 4 + 바닥 8, 스크롤
// 여유는 바닥이 있든 없든 아래 4(bottom-sheet.yaml body.paddingBottomAboveFooter · body.scrollPadding · footer.paddingTop).
// 키보드로 마지막 줄까지 내려가도 초점 고리(바깥 4)가 본문 스크롤 칸에 잘리지 않고, 가만히 있을 때 보이는 거리는 그대로다.
//
// 실제 화면 — 할 일 거르기 시트(끝 흐림 없는 본문 + 바닥 [초기화] [완료]). 태그 칩이 많아 본문이 넘치는 작은 화면에서 잰다.
// 끝 흐림 본문 · 바닥 없는 시트는 나누지 않는다(바닥 위 12 · 본문 아래 80 / 본문 아래 16 그대로).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/todo/application/todo_providers.dart';
import 'package:groo_damda_app/features/todo/domain/todo_ledger.dart';
import 'package:groo_damda_app/features/todo/domain/todo_tag.dart';
import 'package:groo_damda_app/features/todo/presentation/widgets/todo_filter_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

final _tags = [for (var i = 0; i < 24; i++) '태그 이름 $i'];

Widget _app(Widget home) => ProviderScope(
  overrides: [
    todoTagListProvider.overrideWith(
      (ref) async => [
        for (var i = 0; i < _tags.length; i++)
          TodoTag(rowId: i + 1, tagName: _tags[i]),
      ],
    ),
  ],
  child: MaterialApp(
    theme: GrooTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ko'),
    home: home,
  ),
);

void _setUp(WidgetTester tester, {Size size = const Size(390, 640)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
}

/// 할 일 거르기 시트를 라우트로 띄운다.
Future<void> _openFilter(WidgetTester tester) async {
  await tester.pumpWidget(
    _app(
      // 태그 목록은 할 일 화면처럼 미리 받아 둔다 — 시트가 처음부터 칩을 그려 초점 노드가 트리 차례로 붙는다
      Consumer(
        builder: (context, ref, child) {
          ref.watch(todoTagListProvider);
          return child!;
        },
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showTodoFilterSheet(
                  context,
                  initial: TodoFilterState.empty,
                  todos: const [],
                  onApply: (_) {},
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

/// 본문 스크롤 칸(뷰포트).
Finder get _scrollable => find.descendant(
  of: find.byType(PBottomSheetContent),
  matching: find.byType(Scrollable),
);

Rect _scrollBox(WidgetTester tester) => tester.getRect(_scrollable.first);

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(_scrollable.first).position;

/// 그려진 초점 고리.
Rect _ring(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('focus-ring')).first);

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

bool _isUnder(BuildContext context, Element target) {
  if (context == target) return true;
  var found = false;
  context.visitAncestorElements((a) {
    found = a == target;
    return !found;
  });
  return found;
}

/// 시트 본문 안에서 Tab 으로 닿는 초점 노드들(트리 차례).
List<FocusNode> _bodyNodes() {
  final body = find.byKey(const ValueKey('p-bottom-sheet-body')).evaluate();
  final target = body.first;
  return FocusManager.instance.rootScope.descendants
      .where(
        (n) =>
            n is! FocusScopeNode &&
            n.context != null &&
            n.canRequestFocus &&
            !n.skipTraversal &&
            _isUnder(n.context!, target),
      )
      .toList();
}

/// 바닥 [완료] 단추.
Rect _done(WidgetTester tester, AppLocalizations l) =>
    tester.getRect(find.widgetWithText(PButton, l.actionDone));

void main() {
  final l = lookupAppLocalizations(const Locale('ko'));

  group('할 일 거르기 시트 — 끝 흐림 없는 본문 + 바닥', () {
    testWidgets('Tab 으로 맨 아래 칸까지 — 칸이 움직인 걸음마다 고리 아랫변 − 칸 아랫변 ≤ 0', (
      tester,
    ) async {
      _setUp(tester);
      await _openFilter(tester);
      final nodes = _bodyNodes();
      expect(nodes.length, greaterThan(_tags.length));
      nodes.first.requestFocus();
      await tester.pump();
      expect(_position(tester).pixels, 0);

      var moved = 0;
      final gaps = <double>[];
      for (var i = 1; i < nodes.length; i++) {
        final before = _position(tester).pixels;
        await _tab(tester);
        expect(FocusManager.instance.primaryFocus, nodes[i]);
        if (_position(tester).pixels != before) {
          moved++;
          final gap = _ring(tester).bottom - _scrollBox(tester).bottom;
          gaps.add(gap);
          expect(gap, lessThanOrEqualTo(0), reason: '걸음 $i 고리가 칸 아래로 잘린다');
        }
      }
      expect(moved, greaterThan(3));
      // 칩(바깥 고리) 걸음은 고리 아랫변이 칸 아랫변에 딱 붙는다 — 여유 4 만큼 더 내려 멈춘다
      expect(gaps.where((g) => g == 0), isNotEmpty);
      // 맨 아래 칸 — 끝까지 내려가고 고리가 칸 안에 든다
      final pos = _position(tester);
      expect(pos.pixels, pos.maxScrollExtent);
      expect(
        _ring(tester).bottom - _scrollBox(tester).bottom,
        lessThanOrEqualTo(0),
      );
    });

    testWidgets('넘김(처음에서 Shift+Tab)으로 끝 칸에 가도 고리 아랫변 − 칸 아랫변 ≤ 0', (
      tester,
    ) async {
      _setUp(tester);
      await _openFilter(tester);
      final nodes = _bodyNodes();
      // 맨 아래 칩(우선순위 마지막)이 칸 밖에 숨은 채로 — 끝 칸으로 넘어갈 때 아래로 드러낸다
      nodes.first.requestFocus();
      await tester.pump();
      expect(_position(tester).pixels, 0);
      // 처음 → 끝: 바닥 단추를 지나 본문 마지막 칸까지 Shift+Tab 으로 오른다(바닥은 본문을 움직이지 않는다)
      for (var i = 0; i < 6; i++) {
        await _tab(tester, back: true);
        if (FocusManager.instance.primaryFocus == nodes.last) break;
      }
      expect(FocusManager.instance.primaryFocus, nodes.last);
      final pos = _position(tester);
      expect(pos.pixels, greaterThan(100));
      expect(pos.pixels, pos.maxScrollExtent);
      expect(
        _ring(tester).bottom - _scrollBox(tester).bottom,
        lessThanOrEqualTo(0),
      );
      expect(_ring(tester).bottom, lessThanOrEqualTo(_done(tester, l).top));
      // 끝 칸(화면 폭 줄 — 안쪽 고리)은 칸 아랫변에서 4 위 — 본문 아래 안쪽 4 가 끝의 고리 자리다(전에는 0)
      expect(
        _scrollBox(tester).bottom -
            FocusManager.instance.primaryFocus!.rect.bottom,
        PSpacing.x1,
      );

      // 끝 칸 바로 위 칩(바깥 고리) — 칸 아래에 숨은 칩을 아래로 드러내면(Tab 과 같은 keepVisibleAtEnd) 4 더 내려 멈춘다
      final chip = nodes[nodes.length - 2];
      await tester.pump();
      _position(tester).jumpTo(0);
      await tester.pump();
      chip.requestFocus();
      await tester.pump();
      await Scrollable.ensureVisible(
        chip.context!,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await tester.pump();
      expect(_ring(tester).bottom - _scrollBox(tester).bottom, 0);
    });

    testWidgets('가만히 있을 때 — 본문 마지막 줄 → 바닥 내용 12 그대로(본문 아래 안쪽 4 + 바닥 8)', (
      tester,
    ) async {
      // 넘치지 않는 화면 — 본문이 끝에 닿은 채 가만히 있다
      _setUp(tester, size: const Size(390, 1400));
      await _openFilter(tester);
      expect(_position(tester).maxScrollExtent, 0);
      final lastRow = tester.getRect(find.byType(PListSwitchItem));
      final body = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-body')),
      );
      final footer = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-footer')),
      );
      // 전(본문 아래 0 + 바닥 위 12) · 후(본문 아래 안쪽 4 + 바닥 위 8) 모두 12
      expect(_done(tester, l).top - lastRow.bottom, PSpacing.x3);
      expect(body.bottom - lastRow.bottom, PSpacing.x1);
      expect(_done(tester, l).top - footer.top, PSpacing.x2);
      expect(footer.top, body.bottom);
    });
  });

  testWidgets('바닥 없는 시트 — 본문 아래 16 그대로', (tester) async {
    _setUp(tester, size: const Size(390, 800));
    await tester.pumpWidget(
      _app(const Scaffold(body: PBottomSheetView(content: _NoFooter()))),
    );
    await tester.pumpAndSettle();
    final sheet = tester.getRect(
      find.byKey(const ValueKey('p-bottom-sheet-root')),
    );
    final last = tester.getRect(find.byKey(const ValueKey('last')));
    expect(sheet.bottom - last.bottom, PSpacing.x4);
    expect(find.byKey(const ValueKey('p-bottom-sheet-footer')), findsNothing);
  });

  group('끝 흐림 본문 — 나누지 않는다', () {
    PBottomSheetContent fogContent() => PBottomSheetContent(
      title: '기간',
      closeLabel: '닫기',
      scrollFog: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: PSpacing.x3,
        children: [
          for (var i = 0; i < 16; i++)
            PButton(
              key: ValueKey('b$i'),
              label: '버튼 $i',
              size: PButtonSize.small,
              onPressed: () {},
            ),
        ],
      ),
      footer: [PButton(label: '적용', size: PButtonSize.large, onPressed: () {})],
    );

    testWidgets('가만히 있을 때 — 바닥 위 12 · 본문 아래 80', (tester) async {
      _setUp(tester, size: const Size(390, 1400));
      await tester.pumpWidget(
        _app(Scaffold(body: PBottomSheetView(content: fogContent()))),
      );
      await tester.pumpAndSettle();
      final body = _scrollBox(tester);
      final last = tester.getRect(find.byKey(const ValueKey('b15')));
      final footer = tester.getRect(
        find.byKey(const ValueKey('p-bottom-sheet-footer')),
      );
      final apply = tester.getRect(find.widgetWithText(PButton, '적용'));
      expect(body.bottom - last.bottom, 80);
      expect(apply.top - footer.top, PSpacing.x3);
    });

    // 끝 흐림 본문의 스크롤 여유는 위 20 · 아래 80(bottom-sheet.yaml body.scrollPadding) — 키보드로 옮긴 칸이 흐림 띠에 멈추지
    // 않는다. 띠 밖에 다 든 칸은 그대로다
    testWidgets(
      'Tab 으로 내려갈 때 · Shift+Tab 으로 올라갈 때 — 컨트롤이 아래 흐림 80 위 · 위 흐림 20 아래에 멈춘다',
      (tester) async {
        _setUp(tester);
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    onPressed: () => PBottomSheet.show<void>(
                      context,
                      builder: (_) => fogContent(),
                    ),
                    child: const Text('열기'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('열기'));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        Focus.of(
          tester.element(
            find
                .descendant(
                  of: find.byKey(const ValueKey('b0')),
                  matching: find.byType(GestureDetector),
                )
                .first,
          ),
        ).requestFocus();
        await tester.pump();
        var moved = 0;
        for (var i = 1; i < 16; i++) {
          final before = _position(tester).pixels;
          await _tab(tester);
          final rect = FocusManager.instance.primaryFocus!.rect;
          if (_position(tester).pixels != before) {
            moved++;
            expect(rect.bottom, _scrollBox(tester).bottom - 80);
          } else {
            expect(
              rect.bottom,
              lessThanOrEqualTo(_scrollBox(tester).bottom - 80),
            );
          }
        }
        expect(moved, greaterThan(3));
        // 다시 위로 — 위 흐림 20 아래에 멈춘다
        moved = 0;
        for (var i = 14; i >= 0; i--) {
          final before = _position(tester).pixels;
          await _tab(tester, back: true);
          final rect = FocusManager.instance.primaryFocus!.rect;
          if (_position(tester).pixels != before) {
            moved++;
            expect(rect.top, _scrollBox(tester).top + 20);
          } else {
            expect(rect.top, greaterThanOrEqualTo(_scrollBox(tester).top + 20));
          }
        }
        expect(moved, greaterThan(3));
        expect(_position(tester).pixels, 0);
      },
    );
  });
}

/// 바닥 없는 시트 — 본문 끝에 칸 하나.
class _NoFooter extends StatelessWidget {
  const _NoFooter();

  @override
  Widget build(BuildContext context) => PBottomSheetContent(
    title: '기간',
    closeLabel: '닫기',
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PButton(
          key: const ValueKey('last'),
          label: '버튼',
          size: PButtonSize.small,
          onPressed: () {},
        ),
      ],
    ),
  );
}
