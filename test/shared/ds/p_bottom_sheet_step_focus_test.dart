// 두 단계 시트의 초점(bottom-sheet.md "두 단계 시트의 머리 ← · 초점 · 뒤로 가기") — ds 가 맡는다(PStepFocus →
// PFocusReturn.stepChanged).
//
// - 들어가면 새 단계 제목(PStepTitle 자리 — 탭 차례 밖, 받으면 화면 낭독에 focus 이벤트)
// - ← 로 돌아오면 앞 단계에서 누른 단추 — 다시 그려져 노드가 바뀌었어도 같은 글 · 열쇠의 단추
// - 누른 단추가 돌아온 단계에 없으면 그 단계의 제목
// - 새 단계가 제 첫 자리(글 칸)를 정했으면 그대로
// - 셋째 단계(step 2)에서 ← 두 번 — 단계마다 누른 단추로
// - 같은 깊이에서 열쇠(stepKey)가 바뀌면 새 단계 제목
// - 손가락 · 키보드(Enter) 둘 다
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';

import '../../support/step_focus.dart';

enum _S { list, form, sub, done }

class _Flow extends StatefulWidget {
  const _Flow({super.key, this.autoField = false, this.explicitDepth = true});

  final bool autoField;

  /// 셋째 단계에 깊이 2 를 주는지 — 아니면 열쇠만 바꾸고 ← 로 방향을 가른다(나눈 내역 목록 → 한 줄 꼴)
  final bool explicitDepth;

  @override
  State<_Flow> createState() => _FlowState();
}

class _FlowState extends State<_Flow> {
  _S s = _S.list;

  /// 돌아올 목록에서 "삼성" 을 뺀다(지운 종목)
  bool hide = false;

  PButton _btn(String label, VoidCallback onPressed, {Key? key}) =>
      PButton(key: key, label: label, onPressed: onPressed);

  @override
  Widget build(BuildContext context) {
    final title = switch (s) {
      _S.list => '종목',
      _S.form => '매수',
      _S.sub => '결제 계좌',
      _S.done => '완료',
    };
    return PBottomSheetContent(
      title: title,
      closeLabel: '닫기',
      backLabel: '뒤로',
      onBack: s == _S.list
          ? null
          : () => setState(() => s = s == _S.sub ? _S.form : _S.list),
      step: s == _S.sub && widget.explicitDepth ? 2 : null,
      stepKey: switch (s) {
        _S.done => 'done',
        _S.sub => 'sub',
        _ => null,
      },
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: switch (s) {
          _S.list => [
            _btn('가람', () => setState(() => s = _S.form)),
            if (!hide) _btn('삼성', () => setState(() => s = _S.form)),
          ],
          _S.form => [
            if (widget.autoField) const _AutoField(),
            _btn('계좌 고르기', () => setState(() => s = _S.sub)),
            _btn('기록', () => setState(() => s = _S.done)),
          ],
          _S.sub => [_btn('입출금', () {})],
          _S.done => [const Text('기록했어요')],
        },
      ),
    );
  }
}

class _AutoField extends StatefulWidget {
  const _AutoField();

  @override
  State<_AutoField> createState() => _AutoFieldState();
}

class _AutoFieldState extends State<_AutoField> {
  final _node = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  // 시트 안 글 칸 — 시트에는 Material 이 없어 투명 Material 로 감싼다
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: TextField(key: const ValueKey('auto-field'), focusNode: _node),
  );
}

final _flowKey = GlobalKey<_FlowState>();

Future<void> _open(
  WidgetTester tester, {
  bool autoField = false,
  bool explicitDepth = true,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  PFocusReturn.ensureInstalled();
  PFocusReturn.debugReset();
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ko'),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => PBottomSheet.show<void>(
                context,
                builder: (_) => _Flow(
                  key: _flowKey,
                  autoField: autoField,
                  explicitDepth: explicitDepth,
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

Finder _button(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(PButton));

String _titleNow() =>
    (find.byKey(const ValueKey('p-bottom-sheet-title')).evaluate().single.widget
            as Text)
        .data!
        .replaceAll('\u2060', '');

Finder _back() => find.byKey(const ValueKey('p-bottom-sheet-back-slot'));

Future<void> _press(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('들어가면 새 단계 제목 · ← 로 돌아오면 누른 단추', (tester) async {
    await _open(tester);
    await _press(tester, _button('삼성'));
    expect(_titleNow(), '매수');
    expect(focusedStepLabel(), 'title');
    await _press(tester, _back());
    expect(_titleNow(), '종목');
    expect(focusedStepLabel(), '삼성');
  });

  // 화면 낭독기의 두 번 탭은 semantics 동작이다 — 포인터도 키도 지나지 않고 입력 초점도 옮기지 않는다. 누른 자리는 단추의 누름
  // 동작에서 적는다(PFocusReturn.notePress)
  testWidgets('화면 낭독기(semantics 탭)로 눌러도 같다 — ← 뒤에 누른 단추', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    tester.semantics.tap(find.semantics.byLabel('삼성'));
    await tester.pumpAndSettle();
    expect(_titleNow(), '매수');
    expect(focusedStepLabel(), 'title');
    tester.semantics.tap(find.semantics.byLabel('뒤로'));
    await tester.pumpAndSettle();
    expect(_titleNow(), '종목');
    expect(focusedStepLabel(), '삼성');
    semantics.dispose();
  });

  testWidgets('키보드(Enter)로 눌러도 같다', (tester) async {
    await _open(tester);
    // 손가락 누름 기록이 낡을 만큼 시각을 옮긴다 — 키보드 초점만으로 누른 자리를 잡는지 본다
    final base = DateTime.now();
    PFocusReturn.now = () => base.add(const Duration(seconds: 5));
    addTearDown(() => PFocusReturn.now = DateTime.now);
    final node = Focus.of(
      tester.element(
        find.descendant(of: _button('가람'), matching: find.text('가람')),
      ),
    );
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_titleNow(), '매수');
    expect(focusedStepLabel(), 'title');
    final backNode = Focus.of(
      tester.element(find.descendant(of: _back(), matching: find.byType(Icon))),
    );
    backNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focusedStepLabel(), '가람');
  });

  testWidgets('누른 단추가 돌아온 단계에 없으면 그 단계의 제목', (tester) async {
    await _open(tester);
    await _press(tester, _button('삼성'));
    _flowKey.currentState!.hide = true;
    await _press(tester, _back());
    expect(_titleNow(), '종목');
    expect(focusedStepLabel(), 'title');
  });

  testWidgets('새 단계가 제 첫 자리(글 칸)를 정했으면 그대로 둔다', (tester) async {
    await _open(tester, autoField: true);
    await _press(tester, _button('가람'));
    final ctx = FocusManager.instance.primaryFocus!.context!;
    expect(
      ctx.findAncestorWidgetOfExactType<TextField>()?.key ??
          (ctx.widget is TextField ? ctx.widget.key : null),
      const ValueKey('auto-field'),
    );
  });

  for (final explicit in [true, false]) {
    testWidgets(
      explicit
          ? '셋째 단계(깊이 2) — 들어가면 제목, ← 로 둘째 단계의 누른 단추, 다시 ← 로 첫 단계의 누른 단추'
          : '셋째 단계(깊이는 같고 열쇠만 바뀜) — ← 를 누른 것으로 돌아오기를 가른다',
      (tester) async {
        await _open(tester, explicitDepth: explicit);
        await _press(tester, _button('가람'));
        await _press(tester, _button('계좌 고르기'));
        expect(_titleNow(), '결제 계좌');
        expect(focusedStepLabel(), 'title');
        await _press(tester, _back());
        expect(_titleNow(), '매수');
        expect(focusedStepLabel(), '계좌 고르기');
        await _press(tester, _back());
        expect(focusedStepLabel(), '가람');
      },
    );
  }

  testWidgets('같은 깊이에서 열쇠(stepKey)가 바뀌면 새 단계 제목 — 누른 단추가 사라져도 시트 밖으로 빠지지 않는다', (
    tester,
  ) async {
    await _open(tester);
    await _press(tester, _button('가람'));
    await _press(tester, _button('기록'));
    expect(_titleNow(), '완료');
    expect(focusedStepLabel(), 'title');
  });
}
