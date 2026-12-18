// iOS 글자 크기 AX5(본문 17 → 53, 배율 53/17 ≈ 3.12) en 확인창의 줄바꿈(QA 4b — "Your ch anges" · "accoun t").
//
// Typography(DESIGN.md "줄바꿈"): 줄은 낱말 사이에서만 바꾸고, 한 줄보다 긴 낱말만 칸 끝에서 끊는다. 확인창 글 칸은 232
// (최대 272 − 안쪽 20 × 2). 실측 — AX5 제목(t7 · 700 → 62.4)에서 "changes" 251.9 · "account" 239.4, 본문(t5 → 49.9)에서
// "transactions" 275.3 으로 셋 다 칸보다 길다. 그래서 그 셋은 끊기는 것이 맞고, 칸에 드는 낱말은 하나도 끊기지 않아야 한다.
// 확인창 제목 · 설명은 공용 부품(PAlertDialogView)의 KeepAllFitText(keepAllFit)를 지난다 — 칸보다 긴 낱말은 웹 break-word 처럼
// 새 줄 맨 앞에서 시작해 칸 끝에서 끊긴다(디자인시스템 판정 2026-12-18 A — "Your ch" / "anges" 가 아니라 "Your" / "change" / "s").
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/alert_dialog/p_alert_dialog.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

import '../../support/real_fonts.dart';

/// iOS AX5 — UIFontTextStyleBody 53pt ÷ 기본 17pt(Flutter iOS 가 넘기는 textScaler).
const _ax5 = 53 / 17;

const _word = '⁠';

/// 보이는 글(이음 문자 포함)을 실제 칸 폭으로 놓았을 때의 줄들 — 이음 문자는 걷어서 돌려준다.
List<String> _lines(RenderParagraph p) {
  final tp = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  final text = p.text.toPlainText();
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(text.substring(r.start, r.end).replaceAll(_word, '').trim());
    start = r.end;
    while (start < text.length && (text[start] == ' ' || text[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return out;
}

/// 낱말 하나의 폭(같은 글자 · 같은 배율).
double _wordWidth(RenderParagraph p, String w) {
  final tp = TextPainter(
    text: TextSpan(text: w, style: (p.text as TextSpan).style),
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout();
  final width = tp.width;
  tp.dispose();
  return width;
}

/// 줄 사이에 갈라진 낱말 — 원래 글의 낱말 가운데 어느 줄에도 통째로 없는 것.
List<String> _splitWords(String original, List<String> lines) {
  final whole = {for (final line in lines) ...line.split(' ')};
  return [
    for (final w in original.split(' ').toSet())
      if (!whole.contains(w)) w,
  ];
}

Future<Map<String, (List<String>, RenderParagraph)>> _pump(
  WidgetTester tester, {
  required String title,
  required String description,
  required String cancel,
  required String action,
}) async {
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
        body: Center(
          child: PAlertDialogView(
            title: title,
            description: description,
            cancelLabel: cancel,
            actionLabel: action,
            destructive: true,
          ),
        ),
      ),
    ),
  );
  final out = <String, (List<String>, RenderParagraph)>{};
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    final shown = p.text.toPlainText();
    final plain = shown.replaceAll(_word, '').replaceAll('\n', ' ');
    if (plain == title || plain == description) out[plain] = (_lines(p), p);
  }
  expect(out.keys, containsAll([title, description]));
  return out;
}

/// 칸에 드는 낱말은 갈라지지 않고, 갈라진 낱말은 모두 칸보다 길다.
void _expectWordWrap(
  Map<String, (List<String>, RenderParagraph)> got, {
  required Set<String> longWords,
}) {
  final splitAll = <String>{};
  for (final MapEntry(key: text, value: (lines, p)) in got.entries) {
    final split = _splitWords(text, lines);
    for (final w in split) {
      expect(
        _wordWidth(p, w),
        greaterThan(p.constraints.maxWidth),
        reason: '"$w" 는 칸(${p.constraints.maxWidth})에 드는데 갈라졌다 — $lines',
      );
    }
    for (final w in text.split(' ')) {
      if (_wordWidth(p, w) <= p.constraints.maxWidth) {
        expect(
          lines.any((l) => l.split(' ').contains(w)),
          isTrue,
          reason: '칸에 드는 "$w" 가 한 줄에 통째로 있어야 한다 — $lines',
        );
      }
    }
    splitAll.addAll(split);
  }
  // 한 줄보다 긴 낱말은 끊긴다(한 줄을 넘쳐 잘리지 않는다)
  expect(splitAll, longWords);
  // 그리고 새 줄 맨 앞에서 시작한다 — 앞 낱말과 한 줄에 이어 쓰지 않는다(웹 break-word, 판정 2026-12-18 A)
  for (final w in longWords) {
    final starts = [
      for (final (lines, _) in got.values)
        for (final line in lines)
          if (line.split(' ').first case final head
              when head != w && w.startsWith(head) && head.length > 1)
            line,
    ];
    expect(starts, isNotEmpty, reason: '"$w" 가 새 줄 맨 앞에서 시작해야 한다');
  }
}

void main() {
  setUpAll(loadRealFonts);
  final l = lookupAppLocalizations(const Locale('en'));

  testWidgets(
    'AX5 en 나가기 창 — 드는 낱말은 안 끊기고, 칸보다 긴 "changes" 만 새 줄 맨 앞에서 시작해 끊긴다(Your / change / s)',
    (tester) async {
      final got = await _pump(
        tester,
        title: l.sheetLeaveTitle,
        description: l.sheetLeaveDescription,
        cancel: l.sheetLeaveStay,
        action: l.sheetLeaveLeave,
      );
      final (lines, title) = got[l.sheetLeaveTitle]!;
      expect(title.constraints.maxWidth, 232);
      expect(_wordWidth(title, 'changes'), greaterThan(232));
      // 웹과 같은 모양 — 고치기 전에는 [Your ch, anges, will be, lost]
      expect(lines, ['Your', 'change', 's will', 'be lost']);
      _expectWordWrap(got, longWords: {'changes'});
    },
  );

  testWidgets(
    'AX5 en 계좌 삭제 창 — 드는 낱말은 안 끊기고, 칸보다 긴 "account" · "transactions" 만 새 줄 맨 앞에서 끊긴다',
    (tester) async {
      final got = await _pump(
        tester,
        title: l.assetAccountDelete,
        description: l.assetAccountDeleteConfirm('QA통장2'),
        cancel: 'Cancel',
        action: 'Delete',
      );
      final (_, title) = got[l.assetAccountDelete]!;
      expect(_wordWidth(title, 'account'), greaterThan(232));
      _expectWordWrap(got, longWords: {'account', 'transactions'});
    },
  );

  testWidgets('글자 크기 그대로(1.0)면 en 확인창에서 끊기는 낱말이 없다', (tester) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Center(
            child: PAlertDialogView(
              title: l.sheetLeaveTitle,
              description: l.assetAccountDeleteConfirm('QA통장2'),
              cancelLabel: l.sheetLeaveStay,
              actionLabel: l.sheetLeaveLeave,
            ),
          ),
        ),
      ),
    );
    for (final p in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    )) {
      final plain = p.text
          .toPlainText()
          .replaceAll(_word, '')
          .replaceAll('\n', ' ');
      if (plain != l.sheetLeaveTitle &&
          plain != l.assetAccountDeleteConfirm('QA통장2')) {
        continue;
      }
      expect(_splitWords(plain, _lines(p)), isEmpty, reason: plain);
    }
  });

  group('keepAllFit — 칸에 드는 낱말 · 한국어 어절은 keepAll 그대로, 긴 보통 낱말만 앞에서 줄을 바꾼다', () {
    const style = PTypography.t5;
    String fit(String t, double w, [double scale = 1]) => keepAllFit(
      t,
      style: style,
      scaler: TextScaler.linear(scale),
      maxWidth: w,
    );

    test('모두 칸에 들면 keepAll 과 같다(ko · en)', () {
      for (final t in [
        '삭제한 거래는 되돌릴 수 없어요.',
        "This can't be undone.",
        '작성한 내용이 사라져요',
      ]) {
        expect(fit(t, 120), keepAll(t), reason: t);
        expect(fit(t, 1000), keepAll(t), reason: t);
      }
    });

    test('긴 한국어 어절도 새 줄 맨 앞에서 시작한다 — 짧은 어절 사이는 띄어쓰기 그대로', () {
      const t = '이름 가나다라마바사아자차카타파하가나다라마바사 끝';
      final out = fit(t, 120);
      expect(out.split('\n').first, keepAll('이름'));
      expect(out.endsWith(' ${keepAll('끝')}'), isTrue);
    });

    test('긴 금액은 그대로 앞뒤 모두 새 줄(Typography v114) · 구간 기호가 든 낱말은 띄어쓰기 그대로', () {
      expect(fit('이체 123,456,789,012원 끝', 60, 2).split('\n').length, 3);
      final range = fit('기간 2026년10월1일~2026년10월31일', 120);
      expect(range.contains('\n'), isFalse);
    });

    test('같은 글 · 폭은 다시 재지 않는다(결과가 같다)', () {
      const t = 'Your changes will be lost';
      final title = PTypography.t7.copyWith(fontWeight: FontWeight.w700);
      String ax5(String t) => keepAllFit(
        t,
        style: title,
        scaler: const TextScaler.linear(53 / 17),
        maxWidth: 232,
      );
      expect(ax5(t), ax5(t));
      expect(ax5(t).split('\n').first, keepAll('Your'));
    });
  });
}
