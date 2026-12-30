// [다시 시도] 에 성공해 결과가 내용으로 바뀌면 — 초점이 그 단추에 있었으면 그 영역의 제목으로 옮긴다. 제목이 없으면 화면 제목(main),
// 시트 · 대화상자 안이면 그 표면이다. 그사이 초점이 다른 곳으로 갔으면 옮기지 않는다(result-section.md Behavior, groo-design#351 —
// 웹 #860 과 짝). 제목 자리는 초점을 받되 탭 차례에는 들지 않고(웹 tabindex="-1") 읽는 나무는 그대로다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsFlag;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/card/p_card.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';

import '../../support/plain_text.dart';

/// 실패 → [다시 시도] → [delay] 뒤 성공(내용 "받은 내용").
class _Region extends StatefulWidget {
  const _Region({this.delay = const Duration(milliseconds: 50)});

  final Duration delay;

  @override
  State<_Region> createState() => _RegionState();
}

class _RegionState extends State<_Region> {
  bool _failed = true;
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    if (!_failed) return const Text('받은 내용');
    return PResultSection(
      kind: PResultKind.failure,
      size: PResultSize.medium,
      title: '불러오지 못했어요',
      primaryAction: PResultAction(
        label: '다시 시도',
        loading: _loading,
        onPressed: () {
          setState(() => _loading = true);
          Timer(widget.delay, () {
            if (mounted) setState(() => _failed = false);
          });
        },
      ),
    );
  }
}

Widget _screen({Widget? head, Widget region = const _Region()}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Builder(
    builder: (context) => Scaffold(
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
        child: PTopNavigation(title: '화면 제목'),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PButton(label: '앞 단추', onPressed: () {}),
            ?head,
            region,
            PButton(label: '뒤 단추', onPressed: () {}),
          ],
        ),
      ),
    ),
  ),
);

/// 지금 초점이 든 자리의 첫 글 — 제목 자리면 그 제목, 범위 · 표면이면 (종류).
String _focusedAt() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null) return '(없음)';
  final ctx = node.context;
  if (ctx == null) return '(떨어짐 ${node.debugLabel})';
  if (node is FocusScopeNode) return '(범위 ${node.debugLabel})';
  final texts = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text) {
      final s = w.data ?? w.textSpan?.toPlainText(includePlaceholders: false);
      if (s != null && s.trim().isNotEmpty) texts.add(plainOf(s).trim());
    }
    e.visitChildren(visit);
  }

  (ctx as Element).visitChildren(visit);
  return texts.isEmpty ? '(${node.debugLabel})' : texts.first;
}

Finder get _retry => findWidgetWithText(PButton, '다시 시도');

/// 키보드로 [다시 시도] 에 초점을 두고 누른다.
Future<void> _pressRetryByKeyboard(WidgetTester tester) async {
  Focus.of(
    tester.element(find.descendant(of: _retry, matching: find.byType(Text))),
  ).requestFocus();
  await tester.pump();
  expect(_focusedAt(), '다시 시도');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  testWidgets('영역 제목(목록 머리)이 있으면 그 제목으로', (tester) async {
    await tester.pumpWidget(_screen(head: const PListHeader(title: '구역 제목')));
    await _pressRetryByKeyboard(tester);
    await tester.pumpAndSettle();
    expect(findText('받은 내용'), findsOneWidget);
    expect(_focusedAt(), '구역 제목');
  });

  testWidgets('카드 머리도 영역 제목이다', (tester) async {
    await tester.pumpWidget(
      _screen(
        region: const PCard(
          children: [
            PCardHeader(title: '카드 제목'),
            _Region(),
          ],
        ),
      ),
    );
    await _pressRetryByKeyboard(tester);
    await tester.pumpAndSettle();
    expect(_focusedAt(), '카드 제목');
  });

  testWidgets('영역 제목이 없으면 화면 제목(main)으로', (tester) async {
    await tester.pumpWidget(_screen());
    await _pressRetryByKeyboard(tester);
    await tester.pumpAndSettle();
    expect(findText('받은 내용'), findsOneWidget);
    expect(_focusedAt(), '화면 제목');
  });

  testWidgets('시트 안 — 영역 제목이 있으면 그 제목, 없으면 시트 표면', (tester) async {
    for (final head in [true, false]) {
      PFocusReturn.debugReset();
      await tester.pumpWidget(_screen(region: const SizedBox.shrink()));
      final ctx = tester.element(find.byType(Scaffold));
      unawaited(
        PBottomSheet.show<void>(
          ctx,
          builder: (_) => PBottomSheetContent(
            title: '시트 제목',
            closeLabel: '닫기',
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (head) const PListHeader(title: '시트 구역'),
                const _Region(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _pressRetryByKeyboard(tester);
      await tester.pumpAndSettle();
      expect(findText('받은 내용'), findsOneWidget);
      if (head) {
        expect(_focusedAt(), '시트 구역');
      } else {
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'PBottomSheet');
      }
      Navigator.of(tester.element(findText('받은 내용'))).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('그사이 초점이 다른 곳으로 갔으면 옮기지 않는다', (tester) async {
    await tester.pumpWidget(_screen(head: const PListHeader(title: '구역 제목')));
    await _pressRetryByKeyboard(tester);
    // 받는 동안 다른 단추로 옮겼다
    Focus.of(
      tester.element(
        find.descendant(
          of: findWidgetWithText(PButton, '뒤 단추'),
          matching: find.byType(Text),
        ),
      ),
    ).requestFocus();
    await tester.pumpAndSettle();
    expect(findText('받은 내용'), findsOneWidget);
    expect(_focusedAt(), '뒤 단추');
  });

  testWidgets('손가락으로 눌렀으면(초점이 단추에 없었다) 옮기지 않는다', (tester) async {
    await tester.pumpWidget(_screen(head: const PListHeader(title: '구역 제목')));
    await tester.tap(_retry);
    await tester.pumpAndSettle();
    expect(findText('받은 내용'), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      isNot('PFocusPlace'),
      reason: '터치 사용에는 초점 자리가 생기지 않는다',
    );
  });

  testWidgets('제목 자리는 탭 차례에 들지 않고 읽는 나무도 그대로(초점 자리 · 단추로 읽히지 않음)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_screen(head: const PListHeader(title: '구역 제목')));
    // 앞 단추에서 Tab — 제목 자리를 건너뛰고 [다시 시도]
    Focus.of(
      tester.element(
        find.descendant(
          of: findWidgetWithText(PButton, '앞 단추'),
          matching: find.byType(Text),
        ),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_focusedAt(), '다시 시도');
    for (final title in ['화면 제목', '구역 제목']) {
      final node = tester.getSemantics(find.bySemanticsLabel(title));
      final data = node.getSemanticsData();
      expect(data.hasFlag(SemanticsFlag.isHeader), isTrue, reason: title);
      expect(data.hasFlag(SemanticsFlag.isFocusable), isFalse, reason: title);
      expect(data.hasFlag(SemanticsFlag.isButton), isFalse, reason: title);
      expect(find.bySemanticsLabel(title), findsOneWidget, reason: '한 번만 읽는다');
    }
    handle.dispose();
  });
}
