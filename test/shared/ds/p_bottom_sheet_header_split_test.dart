// Bottom Sheet 머리 아래 16 의 나눔(groo-design #276) — 머리 바로 아래가 끝 흐림 없는 본문이면 머리 12 + 본문 위 안쪽 4,
// 끝 흐림 본문이면 머리 16 그대로(본문 위 20 이 고리 자리). 첫 줄 컨트롤(Button small 36)의 키보드 초점 고리(바깥 4)가 본문
// 스크롤 칸 안에 드는지도 잰다(DESIGN.md › 터치 영역 › 스크롤 칸 가장자리).
//
// 앱의 [PBottomSheetContent] 는 머리 바로 아래가 늘 본문이다 — 머리와 본문 사이에 칸을 받는 자리가 없고, 머리 동작(⋮) ·
// 닫기 · ← 는 머리 안에 겹쳐 선다(웹 레시피가 건너뛰는 형제 칸). 그래서 "사이 칸이 있으면 16" 경우는 앱에 생기지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

Widget _app(PBottomSheetContent content) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(body: PBottomSheetView(content: content)),
);

PBottomSheetContent _content({
  bool fog = false,
  bool tall = false,
  Widget? headerAction,
  VoidCallback? onBack,
}) => PBottomSheetContent(
  title: '기간',
  closeLabel: '닫기',
  scrollFog: fog,
  headerAction: headerAction,
  onBack: onBack,
  backLabel: onBack == null ? null : '뒤로',
  body: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PButton(
        key: const ValueKey('first'),
        label: '첫 줄',
        size: PButtonSize.small,
        onPressed: () {},
      ),
      if (tall)
        for (var i = 0; i < 40; i++) const SizedBox(height: 48),
    ],
  ),
  footer: [PButton(label: '적용', size: PButtonSize.large, onPressed: () {})],
);

Rect _rect(WidgetTester tester, Key key) =>
    tester.getRect(find.byKey(key).first);

/// 본문 스크롤 칸(뷰포트) — 끝 흐림 본문도 같은 [Scrollable] 하나다.
Rect _scrollBox(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(PBottomSheetContent),
    matching: find.byType(Scrollable),
  ),
);

void _viewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('끝 흐림 없는 본문 — 머리 아래 12 + 본문 위 안쪽 4, 머리 글 끝 → 첫 줄 16', (
    tester,
  ) async {
    _viewport(tester);
    await tester.pumpWidget(_app(_content()));
    final title = _rect(tester, const ValueKey('p-bottom-sheet-title'));
    final scroll = _scrollBox(tester);
    final first = _rect(tester, const ValueKey('first'));
    expect(scroll.top - title.bottom, PSpacing.x3);
    expect(first.top - scroll.top, PSpacing.x1);
    expect(first.top - title.bottom, PSpacing.x4);
  });

  testWidgets('끝 흐림 본문 — 머리 아래 16 그대로, 본문 안 위 20', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(_app(_content(fog: true)));
    final title = _rect(tester, const ValueKey('p-bottom-sheet-title'));
    final scroll = _scrollBox(tester);
    final first = _rect(tester, const ValueKey('first'));
    expect(scroll.top - title.bottom, PSpacing.x4);
    expect(first.top - scroll.top, 20);
  });

  testWidgets('머리 동작(⋮) · 뒤로(←)가 있어도 본문은 머리 바로 아래다 — 12 + 4', (tester) async {
    _viewport(tester);
    await tester.pumpWidget(
      _app(
        _content(
          headerAction: const SizedBox(width: 36, height: 36),
          onBack: () {},
        ),
      ),
    );
    final title = _rect(tester, const ValueKey('p-bottom-sheet-title'));
    final scroll = _scrollBox(tester);
    final first = _rect(tester, const ValueKey('first'));
    expect(scroll.top - title.bottom, PSpacing.x3);
    expect(first.top - title.bottom, PSpacing.x4);
  });

  testWidgets('첫 줄 Button small 36 의 초점 고리가 본문 스크롤 칸 안에 든다(넘치는 본문 · 맨 위)', (
    tester,
  ) async {
    _viewport(tester);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(_app(_content(tall: true)));
    Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byKey(const ValueKey('first')),
              matching: find.byType(GestureDetector),
            )
            .first,
      ),
    ).requestFocus();
    await tester.pump();
    final ring = _rect(tester, const ValueKey('focus-ring'));
    final scroll = _scrollBox(tester);
    // 고리 바깥 4 = 본문 위 안쪽 4 — 위 변에 딱 맞게 든다
    expect(ring.top - scroll.top, 0);
    expect(ring.top, greaterThanOrEqualTo(scroll.top));
  });
}
