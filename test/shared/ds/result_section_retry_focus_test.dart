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
import '../../support/tab_to.dart';

/// 실패 → [다시 시도] → [delay] 뒤 성공(내용 "받은 내용").
class _Region extends StatefulWidget {
  const _Region({
    this.delay = const Duration(milliseconds: 50),
    this.content = const Text('받은 내용'),
  });

  final Duration delay;
  final Widget content;

  @override
  State<_Region> createState() => _RegionState();
}

class _RegionState extends State<_Region> {
  bool _failed = true;
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    if (!_failed) return widget.content;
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

/// 그려지며 제 자리에 초점을 두는 내용.
class _TakesFocus extends StatefulWidget {
  const _TakesFocus({required this.auto});

  final bool auto;

  @override
  State<_TakesFocus> createState() => _TakesFocusState();
}

class _TakesFocusState extends State<_TakesFocus> {
  final _node = FocusNode();

  @override
  void initState() {
    super.initState();
    if (!widget.auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _node.requestFocus());
    }
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    autofocus: widget.auto,
    child: const Text('내용 자리'),
  );
}

/// 실패 화면과 받은 화면이 저마다 상단 바를 갖는다 — 성공하면 실패 화면의 제목도 함께 사라진다.
class _WholeScreen extends StatefulWidget {
  const _WholeScreen();

  @override
  State<_WholeScreen> createState() => _WholeScreenState();
}

class _WholeScreenState extends State<_WholeScreen> {
  bool _failed = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: ValueKey(_failed),
    appBar: PreferredSize(
      preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
      child: PTopNavigation(title: _failed ? '앞 제목' : '새 제목'),
    ),
    body: _failed
        ? Column(
            children: [
              PButton(label: '화면 앞 단추', onPressed: () {}),
              PResultSection(
                kind: PResultKind.failure,
                size: PResultSize.medium,
                title: '불러오지 못했어요',
                primaryAction: PResultAction(
                  label: '다시 시도',
                  onPressed: () => setState(() => _failed = false),
                ),
              ),
            ],
          )
        : const Text('받은 화면'),
  );
}

Widget _screen({
  Widget? head,
  Widget region = const _Region(),
  VoidCallback? onFront,
}) => MaterialApp(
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
            PButton(label: '앞 단추', onPressed: onFront ?? () {}),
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

/// 실제 사용처럼 Tab 만으로 [다시 시도] 까지 간다 — 앞 단추를 지나온다 — 그리고 Enter.
Future<void> _tabToRetryAndPress(WidgetTester tester) async {
  final passed = await tabTo(tester, () => _focusedAt() == '다시 시도');
  expect(passed, isNotEmpty, reason: '앞 자리를 지나왔다');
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

  // QA 안드로이드(e7f063e5) — Tab 으로 앞 단추를 지나 [다시 시도] 에 오면, 단추가 사라질 때 Flutter 가 그 범위의 바로 앞 초점(앞 단추)을
  // 되살린다. 그것은 사용자가 옮긴 초점이 아니다 — 제목으로 가야 하고, 이어 누른 Enter 가 앞 단추를 누르면 안 된다.
  group('Tab 으로 앞 단추를 지나왔어도', () {
    testWidgets('영역 제목으로 — 이어 누른 Enter 가 앞 단추를 누르지 않는다', (tester) async {
      var front = 0;
      await tester.pumpWidget(
        _screen(
          head: const PListHeader(title: '구역 제목'),
          onFront: () => front++,
        ),
      );
      await _tabToRetryAndPress(tester);
      await tester.pumpAndSettle();
      expect(findText('받은 내용'), findsOneWidget);
      expect(_focusedAt(), '구역 제목');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(front, 0);
      // 다음 Tab 은 제목 뒤에서 이어진다
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusedAt(), '뒤 단추');
    });

    testWidgets('영역 제목이 없으면 화면 제목으로', (tester) async {
      await tester.pumpWidget(_screen());
      await _tabToRetryAndPress(tester);
      await tester.pumpAndSettle();
      expect(_focusedAt(), '화면 제목');
    });

    for (final head in [true, false]) {
      testWidgets('시트 안 — ${head ? '영역 제목으로' : '제목이 없으면 시트 표면으로'}', (
        tester,
      ) async {
        await tester.pumpWidget(_screen(region: const SizedBox.shrink()));
        unawaited(
          PBottomSheet.show<void>(
            tester.element(find.byType(Scaffold)),
            builder: (_) => PBottomSheetContent(
              title: '시트 제목',
              closeLabel: '닫기',
              body: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (head) const PListHeader(title: '시트 구역'),
                  PButton(label: '시트 단추', onPressed: () {}),
                  const _Region(),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _tabToRetryAndPress(tester);
        await tester.pumpAndSettle();
        expect(findText('받은 내용'), findsOneWidget);
        if (head) {
          expect(_focusedAt(), '시트 구역');
        } else {
          expect(
            FocusManager.instance.primaryFocus?.debugLabel,
            'PBottomSheet',
          );
        }
      });
    }

    testWidgets('갈 제목도 표면 노드도 없는 대화상자 — 앞 단추가 아니라 그 대화상자의 범위에 남는다', (
      tester,
    ) async {
      await tester.pumpWidget(_screen(region: const SizedBox.shrink()));
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(Scaffold)),
          builder: (_) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PButton(label: '대화상자 단추', onPressed: () {}),
                const _Region(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tabToRetryAndPress(tester);
      await tester.pumpAndSettle();
      expect(findText('받은 내용'), findsOneWidget);
      final node = FocusManager.instance.primaryFocus;
      expect(node, isA<FocusScopeNode>());
      expect(
        ModalRoute.of(node!.context!),
        same(ModalRoute.of(tester.element(findText('받은 내용')))),
      );
    });

    for (final back in [true, false]) {
      testWidgets('받는 중에 ${back ? 'Shift+Tab' : 'Tab'} 으로 옮긴 초점은 그대로 남는다', (
        tester,
      ) async {
        await tester.pumpWidget(
          _screen(head: const PListHeader(title: '구역 제목')),
        );
        await _tabToRetryAndPress(tester);
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        final moved = back ? '앞 단추' : '뒤 단추';
        expect(_focusedAt(), moved);
        await tester.pumpAndSettle();
        expect(findText('받은 내용'), findsOneWidget);
        expect(_focusedAt(), moved);
      });
    }

    for (final auto in [true, false]) {
      testWidgets('받은 내용이 스스로 초점을 받으면(${auto ? 'autofocus' : '첫 프레임 뒤'}) 그대로', (
        tester,
      ) async {
        await tester.pumpWidget(
          _screen(
            head: const PListHeader(title: '구역 제목'),
            region: _Region(content: _TakesFocus(auto: auto)),
          ),
        );
        await _tabToRetryAndPress(tester);
        await tester.pumpAndSettle();
        expect(_focusedAt(), '내용 자리');
      });
    }
  });

  testWidgets('성공하면 상단 바째 새로 그려지는 화면 — 새 화면 제목으로(증권 연동 문)', (tester) async {
    await tester.pumpWidget(_screen(region: const SizedBox.shrink()));
    unawaited(
      Navigator.of(
        tester.element(find.byType(Scaffold)),
      ).push(MaterialPageRoute<void>(builder: (_) => const _WholeScreen())),
    );
    await tester.pumpAndSettle();
    await _tabToRetryAndPress(tester);
    await tester.pumpAndSettle();
    expect(findText('받은 화면'), findsOneWidget);
    expect(_focusedAt(), '새 제목');
  });

  testWidgets('초점이 든 다른 자리와 결과 자리가 함께 떼어져도 오류가 없다(검색 시트가 닫힘)', (tester) async {
    await tester.pumpWidget(
      _screen(head: const Focus(autofocus: true, child: Text('검색칸'))),
    );
    await tester.pump();
    expect(_focusedAt(), '검색칸');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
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
