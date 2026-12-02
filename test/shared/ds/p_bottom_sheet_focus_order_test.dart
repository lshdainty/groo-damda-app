// Bottom Sheet 초점 차례 — 보이는 차례 머리 → 본문 → 바닥, 거꾸로도 같다(WCAG 2.4.3 · 웹은 DOM 차례 + Radix 초점 가둠 넘김).
//
// - 본문 첫 칸 Shift+Tab → 머리의 마지막 초점 칸(← · 동작 · 닫기 중 마지막 = 닫기)
// - 본문 끝 칸 Tab → 바닥 첫 단추
// - 바닥 끝 단추 Tab → 머리 첫 칸(넘김)
// - 머리 첫 칸 Shift+Tab → 바닥 끝 단추(넘김)
// 머리 안은 ← → 동작 → 닫기(bottom-sheet.yaml focusOrder). 머리 닫기 · ← 는 Tab 으로 닿고 Enter 로 누른다(WCAG 2.1.1) —
// 전에는 GestureDetector 뿐이라 초점 노드가 없어 키보드로 닫기에 닿을 길이 없었다. 머리에 초점 칸이 없으면 본문 ↔ 바닥이 넘는다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const _count = 4;

Widget _app(Widget home) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: home,
);

Future<void> _tab(WidgetTester tester, {bool back = false}) async {
  if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// 지금 초점이 있는 칸의 이름 — 키가 붙은 가장 가까운 위젯.
String _where() {
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return '-';
  String? name;
  void check(Element e) {
    final key = e.widget.key;
    if (name == null && key is ValueKey<String>) name = key.value;
  }

  check(c as Element);
  c.visitAncestorElements((e) {
    check(e);
    return name == null;
  });
  return name ?? '?';
}

/// 시트를 라우트로 띄운다. [header] 면 ← · ⋮ · 닫기를 단다.
Future<void> _open(
  WidgetTester tester, {
  bool header = true,
  VoidCallback? onBack,
}) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );
  await tester.pumpWidget(
    _app(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => PBottomSheetContent(
                  title: '기간',
                  showCloseButton: header,
                  closeLabel: '닫기',
                  onBack: header ? (onBack ?? () {}) : null,
                  backLabel: '뒤로',
                  headerAction: header
                      ? PButton.icon(
                          key: const ValueKey('action'),
                          icon: LucideIcons.ellipsisVertical,
                          semanticLabel: '더보기',
                          variant: PButtonVariant.ghost,
                          size: PButtonSize.small,
                          onPressed: () {},
                        )
                      : null,
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: PSpacing.x3,
                    children: [
                      for (var i = 0; i < _count; i++)
                        PButton(
                          key: ValueKey('b$i'),
                          label: '버튼 $i',
                          size: PButtonSize.small,
                          onPressed: () {},
                        ),
                    ],
                  ),
                  footer: [
                    PButton(
                      key: const ValueKey('reset'),
                      label: '초기화',
                      size: PButtonSize.large,
                      variant: PButtonVariant.neutralWeak,
                      onPressed: () {},
                    ),
                    PButton(
                      key: const ValueKey('apply'),
                      label: '적용',
                      size: PButtonSize.large,
                      onPressed: () {},
                    ),
                  ],
                ),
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
}

/// 한 바퀴 — 지금 칸에서 [n] 번 옮기며 지난 칸 이름.
Future<List<String>> _walk(
  WidgetTester tester,
  int n, {
  bool back = false,
}) async {
  final out = <String>[];
  for (var i = 0; i < n; i++) {
    await _tab(tester, back: back);
    out.add(_where());
  }
  return out;
}

const _body = ['b0', 'b1', 'b2', 'b3'];
const _cycle = [
  'p-bottom-sheet-back',
  'action',
  'p-bottom-sheet-close',
  ..._body,
  'reset',
  'apply',
];

void main() {
  testWidgets('Tab 한 바퀴 — 머리(← · 동작 · 닫기) → 본문 → 바닥 → 머리 처음으로 넘김', (
    tester,
  ) async {
    await _open(tester);
    // 처음 초점은 시트 — Tab 하면 머리 첫 칸부터
    final forward = await _walk(tester, _cycle.length + 1);
    expect(forward, [..._cycle, _cycle.first]);
  });

  testWidgets('Shift+Tab 한 바퀴 — 같은 차례를 거꾸로', (tester) async {
    await _open(tester);
    await _tab(tester); // 머리 첫 칸(←)
    expect(_where(), _cycle.first);
    final backward = await _walk(tester, _cycle.length, back: true);
    // 바닥 끝 → … → 머리 첫(←)으로 한 바퀴
    expect(backward, _cycle.reversed.toList());
  });

  testWidgets(
    '네 경우 — 본문 첫 ⇧Tab → 닫기 · 본문 끝 Tab → 바닥 첫 · 바닥 끝 Tab → 머리 첫 · 머리 첫 ⇧Tab → 바닥 끝',
    (tester) async {
      await _open(tester);
      Future<void> focus(String key) async {
        // 키 안의 첫 초점 노드
        final target = find.byKey(ValueKey(key)).evaluate().single;
        final node = FocusManager.instance.rootScope.descendants.firstWhere((
          n,
        ) {
          final c = n.context;
          if (c == null || n is FocusScopeNode || !n.canRequestFocus) {
            return false;
          }
          if (c == target) return true;
          var found = false;
          c.visitAncestorElements((e) {
            found = e == target;
            return !found;
          });
          return found;
        });
        node.requestFocus();
        await tester.pump();
        expect(_where(), key);
      }

      await focus('b0');
      await _tab(tester, back: true);
      expect(_where(), 'p-bottom-sheet-close');

      await focus('b3');
      await _tab(tester);
      expect(_where(), 'reset');

      await focus('apply');
      await _tab(tester);
      expect(_where(), 'p-bottom-sheet-back');

      await _tab(tester, back: true);
      expect(_where(), 'apply');
    },
  );

  testWidgets('머리에 초점 칸이 없으면 — 본문 ↔ 바닥이 넘는다', (tester) async {
    await _open(tester, header: false);
    final forward = await _walk(tester, _body.length + 3);
    expect(forward, [..._body, 'reset', 'apply', 'b0']);
    final backward = await _walk(tester, 3, back: true);
    expect(backward, ['apply', 'reset', 'b3']);
  });

  testWidgets('머리 닫기 · ← — 키보드 초점에 원 둘레 링, Enter 로 누른다', (tester) async {
    var backs = 0;
    await _open(tester, onBack: () => backs++);
    await _tab(tester); // ←
    expect(_where(), 'p-bottom-sheet-back');
    final ring = find.byKey(const ValueKey('focus-ring'));
    expect(ring, findsOneWidget);
    // 링 = 원 40 + 바깥 4 씩
    expect(tester.getSize(ring), const Size(48, 48));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(backs, 1);

    await _walk(tester, 2); // 동작 → 닫기
    expect(_where(), 'p-bottom-sheet-close');
    // 원 28 + 바깥 4 씩
    expect(tester.getSize(ring), const Size(36, 36));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(PBottomSheetContent), findsNothing);
  });
}
