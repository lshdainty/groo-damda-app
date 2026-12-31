// 확인창이 닫힌 뒤 초점 — 연 자리로, 연 자리가 사라졌으면 그 줄 → 목록 머리(alert-dialog.md 175 "닫힌 뒤").
//
// 수정 시트 바닥 [삭제] · 밀기 트레이 [삭제] 가 연 확인창을 손가락으로 누른 그대로 재현한다 — 손가락 누름은 초점을 옮기지
// 않으므로 연 자리(단추)는 열 때 초점이 없다. 확정하면 목록은 확인창이 닫힌 뒤에 다시 받아 줄이 빠진다(예산 · 저축 목표의
// invalidate 와 같은 차례). 웹 desk-front #782 의 같은 시험과 짝이다.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/swipe_actions/p_swipe_actions.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/forms/form_delete_footer.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../support/plain_text.dart';
import '../../support/tab_to.dart';

/// 머리 + 줄 셋. 줄을 누르면 수정 시트(바닥 왼쪽 [삭제]), 밀면 트레이 [수정] · [삭제]. 확정하면 20ms 뒤 줄이 빠진다.
class _Manager extends StatefulWidget {
  const _Manager({
    this.removeAfter = const Duration(milliseconds: 20),
    this.head = true,
  });

  /// 목록 머리 — 없으면 화면 본문(상단 바 제목 자리)으로 간다.
  final bool head;

  /// 확정 뒤 줄이 빠지기까지 — 목록을 다시 받는 시간. 확인창 닫힘(100ms)보다 길면 줄이 남아 있는 동안 닫힌다.
  final Duration removeAfter;

  @override
  State<_Manager> createState() => _ManagerState();
}

class _ManagerState extends State<_Manager> {
  final _rows = ['식비', '교통', '여가'];

  Future<bool> _confirm(BuildContext context, String name) => PAlertDialog.show(
    context,
    title: '$name 삭제할까요?',
    description: '되돌릴 수 없어요.',
    cancelLabel: '취소',
    actionLabel: '삭제',
    destructive: true,
    onAction: () {
      // 지우기 요청 뒤 목록을 다시 받는다 — 줄은 확인창이 닫힌 다음에 빠진다
      Timer(widget.removeAfter, () {
        if (mounted) setState(() => _rows.remove(name));
      });
    },
  );

  void _edit(String name) {
    PBottomSheet.show<void>(
      context,
      builder: (sheetContext) => PBottomSheetContent(
        title: '$name 수정',
        closeLabel: '닫기',
        body: const SizedBox(height: 40, child: Text('본문')),
        footerRow: Builder(
          builder: (inner) => PFormDeleteFooter(
            deleteLabel: '삭제',
            onDelete: () async {
              final sheet = PBottomSheet.of(inner);
              final ok = await _confirm(inner, name);
              if (ok) sheet.close();
            },
            save: PButton(
              label: '저장',
              size: PButtonSize.large,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.head
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: PTopNavigation(title: '예산 관리'),
            ),
      body: PSwipeActionsProvider(
        child: ListView(
          children: [
            if (widget.head) const PListHeader(title: '카테고리별 예산'),
            PList(
              children: [
                for (final name in _rows)
                  PSwipeActions(
                    key: ValueKey(name),
                    rowLabel: name,
                    actions: [
                      PSwipeAction(
                        label: '수정',
                        icon: LucideIcons.pencil,
                        kind: PSwipeActionKind.primary,
                        onSelect: () => _edit(name),
                      ),
                      PSwipeAction(
                        label: '삭제',
                        icon: LucideIcons.trash2,
                        kind: PSwipeActionKind.destructive,
                        onSelect: () => _confirm(context, name),
                      ),
                    ],
                    child: PListButtonItem(
                      title: name,
                      onTap: () => _edit(name),
                      // ⋮ — 같은 동작을 Menu Sheet 로(시트가 다 닫힌 뒤 확인창이 뜬다)
                      suffix: PSwipeActionsMore(
                        rowLabel: name,
                        actions: [
                          PSwipeAction(
                            label: '삭제',
                            icon: LucideIcons.trash2,
                            kind: PSwipeActionKind.destructive,
                            onSelect: () => _confirm(context, name),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _app({
  Duration removeAfter = const Duration(milliseconds: 20),
  bool head = true,
}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: _Manager(removeAfter: removeAfter, head: head),
);

/// [지우기] 를 누르면 [answer] 를 받은 뒤 확인창을 연다. [auto] 면 누르지 않아도 연다. 입력 칸의 [완료] 도 같은 창이다.
Widget _slow(Future<void> answer, {bool auto = false}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(body: _Slow(answer, auto)),
);

class _Slow extends StatefulWidget {
  const _Slow(this.answer, this.auto);
  final Future<void> answer;
  final bool auto;

  @override
  State<_Slow> createState() => _SlowState();
}

class _SlowState extends State<_Slow> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.auto) unawaited(_ask());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    await widget.answer;
    if (!mounted) return;
    await PAlertDialog.show(
      context,
      title: '지울까요?',
      description: '되돌릴 수 없어요.',
      cancelLabel: '취소',
      actionLabel: '삭제',
      onAction: () {},
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PButton(label: '지우기', onPressed: () => unawaited(_ask())),
      PButton(label: '다른 단추', onPressed: () {}),
      PInput(
        controller: _text,
        semanticLabel: '이름',
        onSubmitted: (_) => unawaited(_ask()),
      ),
    ],
  );
}

/// 지금 초점이 있는 곳 — 그 자리의 글(줄 제목 · 단추 글 · 머리 제목)로 말한다. 범위(라우트 · 시트 몸통)면 그 이름.
String _focusedAt() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null) return '(없음)';
  final ctx = node.context;
  if (ctx == null) return '(떨어짐 ${node.debugLabel})';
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
  if (node is FocusScopeNode || texts.isEmpty) {
    return '(${node.runtimeType} ${node.debugLabel})';
  }
  return texts.first;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  // 목록을 다시 받는 20ms · 초점을 옮기는 다음 그림까지
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

/// 그림을 50ms 씩 [total] 만큼 — 닫히는 모션 · 라우트 정리가 여러 그림에 걸친다.
Future<void> _frames(WidgetTester tester, Duration total) async {
  for (
    var t = Duration.zero;
    t < total;
    t += const Duration(milliseconds: 50)
  ) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openTray(WidgetTester tester, int row) async {
  final g = await tester.startGesture(
    tester.getCenter(find.byKey(const ValueKey('swipe-row')).at(row)),
  );
  for (var i = 0; i < 6; i++) {
    await g.moveBy(const Offset(-60, 0));
    await tester.pump();
  }
  await g.up();
  await tester.pumpAndSettle();
}

Finder _alertButton(String label) => find.descendant(
  of: find.byType(PAlertDialogView),
  matching: findWidgetWithText(PButton, label),
);

void main() {
  // 앱 뿌리가 거는 누름 기록 — 시험마다 지난 기록을 비운다
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
  });

  group('수정 시트 [삭제] 가 연 확인창', () {
    Future<void> openSheetConfirm(WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.tap(findText('교통'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PFormDeleteFooter),
          matching: findWidgetWithText(PButton, '삭제'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PAlertDialogView), findsOneWidget);
    }

    testWidgets('[취소] — 연 자리(시트 [삭제])로 돌아간다', (tester) async {
      await openSheetConfirm(tester);
      await tester.tap(_alertButton('취소'));
      await _settle(tester);
      expect(findText('교통 수정'), findsOneWidget, reason: '시트는 남는다');
      expect(_focusedAt(), '삭제');
    });

    testWidgets('[삭제] 확정 — 시트도 닫히고 줄이 빠지면 목록 머리', (tester) async {
      await openSheetConfirm(tester);
      await tester.tap(_alertButton('삭제'));
      await _settle(tester);
      expect(findText('교통 수정'), findsNothing);
      expect(findText('교통'), findsNothing, reason: '줄이 빠졌다');
      expect(_focusedAt(), '카테고리별 예산');
    });
  });

  group('밀기 트레이 [삭제] 가 연 확인창', () {
    Future<void> openTrayConfirm(WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await _openTray(tester, 1);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('swipe-tray')).at(1),
          matching: findTextContaining('삭제'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PAlertDialogView), findsOneWidget);
    }

    testWidgets('[취소] — 트레이는 닫혔으니 그 줄', (tester) async {
      await openTrayConfirm(tester);
      await tester.tap(_alertButton('취소'));
      await _settle(tester);
      expect(_focusedAt(), '교통');
    });

    testWidgets('[삭제] 확정 — 줄이 빠지면 목록 머리', (tester) async {
      await openTrayConfirm(tester);
      await tester.tap(_alertButton('삭제'));
      await _settle(tester);
      expect(findText('교통'), findsNothing);
      expect(_focusedAt(), '카테고리별 예산');
    });
  });

  group('⋮ Menu Sheet [삭제] 가 연 확인창', () {
    Future<void> openMenuConfirm(WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.tap(find.byType(PSwipeActionsMore).at(1));
      await tester.pumpAndSettle();
      await tester.tap(findText('삭제').last);
      await tester.pumpAndSettle();
      expect(find.byType(PAlertDialogView), findsOneWidget);
    }

    testWidgets('[취소] — 메뉴 항목은 사라졌으니 메뉴를 연 ⋮', (tester) async {
      await openMenuConfirm(tester);
      await tester.tap(_alertButton('취소'));
      await _settle(tester);
      final more = find.byType(PSwipeActionsMore).at(1);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.descendant(of: more, matching: find.byWidget(focused.widget)),
        findsOneWidget,
        reason: '교통 줄의 ⋮ 에 초점 — 지금 ${_focusedAt()}',
      );
    });

    testWidgets('[삭제] 확정 — ⋮ 도 줄과 함께 빠지면 목록 머리', (tester) async {
      await openMenuConfirm(tester);
      await tester.tap(_alertButton('삭제'));
      await _settle(tester);
      expect(findText('교통'), findsNothing);
      expect(_focusedAt(), '카테고리별 예산');
    });
  });

  group('목록을 늦게 다시 받는다 — 닫힐 때 줄이 아직 있다', () {
    testWidgets('트레이 확정 — 처음엔 그 줄, 줄이 빠지면 목록 머리로 옮긴다', (tester) async {
      await tester.pumpWidget(
        _app(removeAfter: const Duration(milliseconds: 600)),
      );
      await _openTray(tester, 1);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('swipe-tray')).at(1),
          matching: findTextContaining('삭제'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_alertButton('삭제'));
      await _frames(tester, const Duration(milliseconds: 300));
      expect(findText('교통'), findsOneWidget, reason: '아직 빠지지 않았다');
      expect(_focusedAt(), '교통');
      await _frames(tester, const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findText('교통'), findsNothing);
      expect(_focusedAt(), '카테고리별 예산');
    });

    testWidgets('시트 확정 — 시트 · 줄이 차례로 사라져도 목록 머리', (tester) async {
      await tester.pumpWidget(
        _app(removeAfter: const Duration(milliseconds: 600)),
      );
      await tester.tap(findText('교통'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PFormDeleteFooter),
          matching: findWidgetWithText(PButton, '삭제'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_alertButton('삭제'));
      await _frames(tester, const Duration(milliseconds: 400));
      expect(findText('교통 수정'), findsNothing, reason: '시트는 닫혔다');
      expect(_focusedAt(), '교통', reason: '시트를 연 줄');
      await _frames(tester, const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(_focusedAt(), '카테고리별 예산');
    });

    testWidgets('사용자가 그 사이 다른 곳을 누르면 따라가지 않는다', (tester) async {
      await tester.pumpWidget(
        _app(removeAfter: const Duration(milliseconds: 600)),
      );
      await _openTray(tester, 1);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('swipe-tray')).at(1),
          matching: findTextContaining('삭제'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_alertButton('삭제'));
      await _frames(tester, const Duration(milliseconds: 300));
      expect(_focusedAt(), '교통');
      // 빈 곳을 누른다 — 초점은 Flutter 에 맡긴다
      await tester.tapAt(const Offset(400, 590));
      await _frames(tester, const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(findText('교통'), findsNothing);
      expect(_focusedAt(), isNot('카테고리별 예산'));
    });
  });

  // 키보드로만 — Tab 으로 앞 줄들을 지나온다. 줄이 빠질 때 Flutter 가 바로 앞 단추를 되살리면 이어 누른 Enter 가 엉뚱한 줄을 연다
  group('키보드로 지우기', () {
    for (final (wait, name) in [
      (const Duration(milliseconds: 20), '바로'),
      (const Duration(milliseconds: 600), '늦게'),
    ]) {
      for (final head in [true, false]) {
        final to = head ? '카테고리별 예산' : '예산 관리';

        testWidgets('⋮ → [삭제] — 줄이 $name 빠지면 $to', (tester) async {
          await tester.pumpWidget(_app(removeAfter: wait, head: head));
          final more = find.byType(PSwipeActionsMore).at(1);
          await tabTo(
            tester,
            () => find
                .descendant(
                  of: more,
                  matching: find.byWidget(
                    FocusManager.instance.primaryFocus!.context!.widget,
                  ),
                )
                .evaluate()
                .isNotEmpty,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          await tabTo(tester, () => focusedText() == '삭제');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.byType(PAlertDialogView), findsOneWidget);
          if (focusedText() != '삭제') {
            await tabTo(tester, () => focusedText() == '삭제');
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await _frames(tester, const Duration(milliseconds: 1200));
          expect(find.byType(PAlertDialogView), findsNothing);
          expect(findText('교통'), findsNothing);
          expect(_focusedAt(), to);
        });

        testWidgets('줄 → 수정 시트 [삭제] — 줄이 $name 빠지면 $to', (tester) async {
          await tester.pumpWidget(_app(removeAfter: wait, head: head));
          await tabTo(tester, () => focusedText() == '교통');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          await tabTo(tester, () => focusedText() == '삭제');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.byType(PAlertDialogView), findsOneWidget);
          if (focusedText() != '삭제') {
            await tabTo(tester, () => focusedText() == '삭제');
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await _frames(tester, const Duration(milliseconds: 1200));
          expect(find.byType(PAlertDialogView), findsNothing);
          expect(findText('교통 수정'), findsNothing);
          expect(findText('교통'), findsNothing);
          expect(_focusedAt(), to);
        });
      }
    }
  });

  // 응답을 받은 뒤 여는 창 — 누름과 창 사이가 길어도(느린 기기 · 서버) 누른 자리로 돌아온다. 시험의 시계가 아니라 실제 시각으로 재던
  // 때는 기계가 바쁘면 가까운 누름도 놓쳤다
  for (final reader in [false, true]) {
    testWidgets(
      '${reader ? '화면 낭독기로' : '손가락으로'} 누르고 한참 뒤에 열린 창 — [취소] 하면 누른 단추로',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var at = DateTime(2026, 12, 21, 9);
        PFocusReturn.now = () => at;
        addTearDown(() => PFocusReturn.now = DateTime.now);
        final answer = Completer<void>();
        await tester.pumpWidget(_slow(answer.future));
        if (reader) {
          tester.semantics.tap(find.semantics.byLabel('지우기'));
        } else {
          await tester.tap(findText('지우기'));
        }
        await tester.pump();
        at = at.add(const Duration(seconds: 5));
        answer.complete();
        await tester.pumpAndSettle();
        expect(find.byType(PAlertDialogView), findsOneWidget);
        await tester.tap(_alertButton('취소'));
        await _settle(tester);
        expect(focusedText(), '지우기');
        semantics.dispose();
      },
    );
  }

  testWidgets('기다리는 동안 다른 곳을 눌렀으면 — 그 자리로', (tester) async {
    final answer = Completer<void>();
    await tester.pumpWidget(_slow(answer.future));
    await tester.tap(findText('지우기'));
    await tester.tap(findText('다른 단추'));
    answer.complete();
    await tester.pumpAndSettle();
    await tester.tap(_alertButton('취소'));
    await _settle(tester);
    expect(focusedText(), '다른 단추');
  });

  testWidgets('입력 칸을 눌렀다가 키보드를 닫은 뒤 저절로 열린 창 — 입력 칸으로 돌아가 키보드를 올리지 않는다', (
    tester,
  ) async {
    final answer = Completer<void>();
    await tester.pumpWidget(_slow(answer.future, auto: true));
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    answer.complete();
    await tester.pumpAndSettle();
    await tester.tap(_alertButton('취소'));
    await _settle(tester);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('단추를 누른 뒤 입력 칸으로 옮겨 [완료] 로 연 창 — 앞서 누른 단추로 가지 않는다', (
    tester,
  ) async {
    final answer = Completer<void>()..complete();
    await tester.pumpWidget(_slow(answer.future));
    await tester.tap(findText('다른 단추'));
    // 단추를 누른 뒤 화면이 초점을 입력 칸으로 옮겼다
    tester
        .state<EditableTextState>(find.byType(EditableText))
        .widget
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(PAlertDialogView), findsOneWidget);
    await tester.tap(_alertButton('취소'));
    await _settle(tester);
    expect(focusedText(), isNot('다른 단추'));
  });

  testWidgets(
    '목록 머리 초점 자리는 읽기 트리의 플래그 · 동작을 바꾸지 않는다 — 초점이 오면 그 머리 노드로 focus 이벤트',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final events = <Map<Object?, Object?>>[];
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, (
            message,
          ) async {
            events.add(message! as Map<Object?, Object?>);
            return null;
          });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              null,
            ),
      );
      await tester.pumpWidget(_app());
      final head = tester.getSemantics(findText('카테고리별 예산'));
      final data = head.getSemanticsData();
      expect(data.flagsCollection.isHeader, isTrue);
      expect(
        data.flagsCollection.isFocused,
        Tristate.none,
        reason: '포커스 자리로 읽지 않는다',
      );
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);

      // 트레이 [삭제] → 확정 — 줄이 빠지고 초점이 머리로 오면 그 머리 노드로 focus 이벤트가 간다
      await _openTray(tester, 1);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('swipe-tray')).at(1),
          matching: findTextContaining('삭제'),
        ),
      );
      await tester.pumpAndSettle();
      events.clear();
      await tester.tap(_alertButton('삭제'));
      await _settle(tester);
      expect(_focusedAt(), '카테고리별 예산');
      final headId = tester.getSemantics(findText('카테고리별 예산')).id;
      expect(
        events.where((e) => e['type'] == 'focus' && e['nodeId'] == headId),
        hasLength(1),
        reason: '머리 노드(#$headId)로 focus 이벤트 — 받은 것 $events',
      );
      semantics.dispose();
    },
  );
}
