// AX5 en 확인창 단추 — 쌓은 뒤에도 들지 않는 라벨은 줄을 바꿔 다 보이고, 읽는 이름은 이음 문자 없는 라벨 그대로다
// (button.md "긴 라벨").
//
// iPhone 16 Pro 402 × 874 · iOS 글자 크기 AX5(본문 17 → 53, 배율 53/17) · en · 실제 글꼴(Pretendard). 확인창 바닥의 단추를
// 모두 본다 — 떠나기 확인(작성 중 나가기)의 [Keep editing] · [Leave], 지우기 확인의 [Cancel] · [Delete], 알리기의 버튼 하나.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/real_fonts.dart';

/// iOS AX5 — UIFontTextStyleBody 53pt ÷ 기본 17pt(Flutter iOS 가 넘기는 textScaler).
const _ax5 = 53 / 17;

typedef _Open = Future<bool> Function(BuildContext context, AppLocalizations l);

Future<void> _show(WidgetTester tester, _Open open) async {
  // iPhone 16 Pro 402 × 874
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(_ax5)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: GestureDetector(
              key: const ValueKey('open'),
              behavior: HitTestBehavior.opaque,
              onTap: () => open(context, AppLocalizations.of(context)),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
  expect(find.byType(PAlertDialogView), findsOneWidget);
}

/// 확인창의 단추 노드(isButton)마다 읽는 이름 — 보조 기술이 읽는 노드 그대로.
List<String> _buttonNodeLabels(WidgetTester tester) {
  final out = <String>[];
  bool visit(SemanticsNode n) {
    if (n.getSemanticsData().flagsCollection.isButton) out.add(n.label);
    n.visitChildren(visit);
    return true;
  }

  // 확인창 노드(알림 대화상자) 아래
  visit(tester.getSemantics(find.byType(PAlertDialogView)));
  return out;
}

/// 확인창 안 단추마다 — 라벨 · 보이는 글이 줄을 바꿨는가 · 그 라벨로 읽히는 단추 노드가 있는가.
List<({String label, bool wrapped, bool readsWhole})> _buttons(
  WidgetTester tester,
) {
  final nodes = _buttonNodeLabels(tester);
  final out = <({String label, bool wrapped, bool readsWhole})>[];
  final buttons = find.descendant(
    of: find.byType(PAlertDialogView),
    matching: find.byType(PButton),
  );
  for (final e in buttons.evaluate()) {
    final button = e.widget as PButton;
    final paragraph = tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byWidget(button),
            matching: find.byType(RichText),
          )
          .first,
    );
    out.add((
      label: button.label!,
      wrapped:
          paragraph.size.height >
          1.5 *
              paragraph.textScaler.scale(paragraph.text.style!.fontSize!) *
              paragraph.text.style!.height!,
      readsWhole: nodes.where((l) => l == button.label).length == 1,
    ));
  }
  return out;
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('떠나기 확인 — [Keep editing] 이 줄을 바꿔도 읽는 이름은 "Keep editing"', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    late AppLocalizations copy;
    await _show(tester, (context, l) {
      copy = l;
      return PAlertDialog.confirmLeave(
        context,
        PLeaveConfirmCopy(
          title: l.sheetLeaveTitle,
          description: l.sheetLeaveDescription,
          stayLabel: l.sheetLeaveStay,
          leaveLabel: l.sheetLeaveLeave,
        ),
      );
    });
    final got = _buttons(tester);
    expect(
      got.map((b) => b.label),
      unorderedEquals([copy.sheetLeaveStay, copy.sheetLeaveLeave]),
    );
    final stay = got.firstWhere((b) => b.label == copy.sheetLeaveStay);
    // 쌓은 버튼 폭에도 들지 않아 줄을 바꾼다(이 조건이 재현되지 않으면 아래 단언은 헛통과다)
    expect(
      stay.wrapped,
      isTrue,
      reason: 'AX5 en 402 에서 "Keep editing" 은 한 줄에 들지 않는다',
    );
    for (final b in got) {
      expect(
        b.readsWhole,
        isTrue,
        reason:
            '"${b.label}" 단추 노드가 라벨 전체로 읽혀야 한다 — ${_buttonNodeLabels(tester)}',
      );
    }
    semantics.dispose();
  });

  testWidgets('지우기 확인 — [Cancel] · [Delete] 읽는 이름은 라벨 전체', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      (context, l) => PAlertDialog.show(
        context,
        title: l.sheetLeaveTitle,
        description: l.sheetLeaveDescription,
        cancelLabel: l.actionCancel,
        actionLabel: l.actionDelete,
        destructive: true,
      ),
    );
    final got = _buttons(tester);
    expect(got, hasLength(2));
    for (final b in got) {
      expect(
        b.readsWhole,
        isTrue,
        reason:
            '"${b.label}" 단추 노드가 라벨 전체로 읽혀야 한다 — ${_buttonNodeLabels(tester)}',
      );
    }
    semantics.dispose();
  });

  testWidgets('알리기(버튼 하나) — 말줄임되는 긴 라벨도 읽는 이름은 라벨 전체', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      (context, l) => PAlertDialog.show(
        context,
        title: l.sheetLeaveTitle,
        description: l.sheetLeaveDescription,
        actionLabel: l.sheetLeaveStay,
      ),
    );
    final single = _buttons(tester);
    expect(single, hasLength(1));
    expect(single.single.readsWhole, isTrue);
    semantics.dispose();
  });
}
