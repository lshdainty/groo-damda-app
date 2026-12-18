// Bottom Sheet 머리 오른쪽 동작의 폭 — 한 단계 시트의 [Done](글 단추)과 ⋮ 가 제목 · 닫기와 겹치지 않는다(QA 2026-12-18,
// iOS AX5 en 거래 금액 단계 — 제목 "Amount" 위에 "Done" 이 겹쳤다).
//
// - 제목 줄은 닫기가 있으면 닫기 몫 64 를 비운 폭이다. 제목은 그 안에서 동작의 보이는 폭 − 끝 블리드 + 12 를 비운다.
//   끝 블리드 — [완료] 글 버튼 14(글자 끝이 화면 여백 24), ⋮ 는 닫기가 있으면 8(닫기 원 왼쪽 사이 4) · 없으면 0.
// - 둘 중 하나면 동작이 제목 아래 줄 오른쪽 끝(한 줄일 때와 같은 자리)으로 내려간다 — 동작이 제목 줄 폭의 절반을 넘거나, 제목의
//   가장 긴 낱말이 동작 옆 제목 칸에 들지 않거나(카드 · 목록 머리와 같은 판정 `headerActionFitsInline`, groo-design #308 ~ #312).
//   평소 글자에서는 한 줄 그대로다.
// - 닫기 원은 늘 제목 첫 줄 오른쪽에 보이고 동작 · 제목이 덮지 않는다.
// 기기는 iPhone 17 Pro(402 × 874) · AX5 는 iOS 글자 배율 53 / 17. 낱말 폭이 판정에 들어가므로 앱 글꼴(Pretendard)을 싣는다.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/forms/step_done.dart';
import '../../support/plain_text.dart';

const _ax5 = TextScaler.linear(53 / 17);
const _actionKey = ValueKey('p-bottom-sheet-header-action');
const _titleKey = ValueKey('p-bottom-sheet-title');
const _headerKey = ValueKey('p-bottom-sheet-header');
const _closeKey = ValueKey('p-bottom-sheet-close-circle');

Widget _app({
  required Locale locale,
  required TextScaler scaler,
  required PBottomSheetContent Function(AppLocalizations l) content,
}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  builder: (c, child) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: scaler),
    child: child!,
  ),
  home: Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => PBottomSheet.show<void>(
            context,
            form: true,
            builder: (c) => content(AppLocalizations.of(c)),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

/// 거래 금액 단계 머리 — ← + 제목 "Amount" · "금액" + [Done] · [완료], 닫기 없음(add_tx_sheet `_buildAmountSub` 와 같은 짜임).
PBottomSheetContent _amountStep(AppLocalizations l, {VoidCallback? onDone}) =>
    PBottomSheetContent(
      title: l.expAmount,
      closeLabel: l.actionClose,
      showCloseButton: false,
      onBack: () {},
      backLabel: l.actionBack,
      headerAction: StepDoneButton(
        label: l.actionDone,
        onPressed: onDone ?? () {},
      ),
      flushBody: true,
      scrollFog: true,
      body: const SizedBox(height: 80),
    );

Future<void> _open(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(402, 874),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 186, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 186, bottom: 102);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Rect _rect(WidgetTester t, Finder f) => t.getRect(f);
Rect _title(WidgetTester t) => _rect(t, find.byKey(_titleKey));
Rect _header(WidgetTester t) => _rect(t, find.byKey(_headerKey));

/// 보이는 동작 단추(PButton).
Rect _action(WidgetTester t) => _rect(
  t,
  find.descendant(of: find.byKey(_actionKey), matching: find.byType(PButton)),
);

/// 동작 단추의 글 — 글자 끝 자리를 잰다.
Rect _actionText(WidgetTester t) => _rect(
  t,
  find
      .descendant(of: find.byKey(_actionKey), matching: find.byType(RichText))
      .first,
);

/// 제목 한 줄 높이 — t8 22 / 30 × 글자 배율.
double _titleLine(TextScaler scaler) => scaler.scale(22) * 30 / 22;

void main() {
  setUpAll(() async {
    final bytes = File('assets/fonts/PretendardVariable.ttf').readAsBytesSync();
    await (FontLoader(
      'Pretendard',
    )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  group('한 단계 시트 [Done] (← + 제목 + [Done], 닫기 없음)', () {
    for (final locale in const [Locale('en'), Locale('ko')]) {
      testWidgets(
        'AX5 ${locale.languageCode} 402 — 제목은 [Done] 의 실제 폭을 비우고 겹치지 않는다',
        (tester) async {
          await _open(
            tester,
            _app(locale: locale, scaler: _ax5, content: _amountStep),
          );
          final title = _title(tester);
          final done = _action(tester);
          final header = _header(tester);
          expect(title.overlaps(done), isFalse, reason: '제목 ↔ [Done] 겹침');
          expect(
            done.right,
            lessThanOrEqualTo(402 - 10 + 0.01),
            reason: '화면 안',
          );
          expect(done.top, greaterThanOrEqualTo(header.top), reason: '머리 안');
          expect(done.bottom, lessThanOrEqualTo(header.bottom), reason: '머리 안');
        },
      );
    }

    testWidgets(
      'AX5 en 402 — "Amount" 가 [Done] 옆 칸에 들지 않아 [Done] 이 아랫줄 오른쪽 끝, "Amount" 는 한 줄',
      (tester) async {
        await _open(
          tester,
          _app(locale: const Locale('en'), scaler: _ax5, content: _amountStep),
        );
        final title = _title(tester);
        final done = _action(tester);
        expect(title.height, closeTo(_titleLine(_ax5), 1), reason: '한 줄');
        expect(
          title.right,
          closeTo(402 - 24, 0.01),
          reason: '닫기 없음 — 한 줄 폭 전체',
        );
        expect(done.top, closeTo(title.bottom + 8, 0.01), reason: '제목 아래 8');
        // 끝 블리드 14 — 단추 상자는 화면 끝 10, 글자 끝이 화면 여백 24
        expect(done.right, closeTo(402 - 10, 0.01), reason: '화면 끝 10');
      },
    );

    testWidgets('AX5 ko 402 — "금액" 은 한 줄 그대로, [완료] 도 옆에 남는다', (tester) async {
      await _open(
        tester,
        _app(locale: const Locale('ko'), scaler: _ax5, content: _amountStep),
      );
      final title = _title(tester);
      final done = _action(tester);
      expect(title.height, closeTo(_titleLine(_ax5), 1), reason: '한 줄');
      expect(done.top, lessThan(title.bottom), reason: '옆(같은 줄)');
      expect(done.right, closeTo(402 - 10, 0.01));
      expect(title.right, lessThanOrEqualTo(done.left));
    });

    testWidgets('AX5 en 320 — [Done] 이 제목 줄의 절반을 넘으면 제목 아래 줄 오른쪽 끝으로 내려간다', (
      tester,
    ) async {
      await _open(
        tester,
        _app(locale: const Locale('en'), scaler: _ax5, content: _amountStep),
        size: const Size(320, 760),
      );
      final title = _title(tester);
      final done = _action(tester);
      // 제목은 ← 오른쪽부터 화면 여백까지 한 줄 폭 전체(닫기가 없으니 비우지 않는다)
      expect(title.left, closeTo(24 + 36, 0.01));
      expect(title.right, closeTo(320 - 24, 0.01));
      // [Done] 은 제목 아래 사이 8 · 바깥 끝은 한 줄일 때와 같은 화면 끝 10(끝 블리드 14)
      expect(done.top, closeTo(title.bottom + 8, 0.01));
      expect(done.right, closeTo(320 - 10, 0.01));
      // 머리는 사이 8 + 단추 한 줄만큼 높아진다(머리 아래 16)
      expect(_header(tester).bottom, closeTo(done.bottom + 16, 0.01));
      expect(title.overlaps(done), isFalse);
    });

    testWidgets('내려간 [Done] 을 누르면 완료된다', (tester) async {
      var done = 0;
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: _ax5,
          content: (l) => _amountStep(l, onDone: () => done++),
        ),
        size: const Size(320, 760),
      );
      await tester.tapAt(_action(tester).center);
      await tester.pump();
      expect(done, 1);
    });

    testWidgets('기본 글자 — 누르는 영역은 사방 4 넓은 44(보이는 단추 위 · 아래 3 을 눌러도 눌린다)', (
      tester,
    ) async {
      var done = 0;
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: TextScaler.noScaling,
          content: (l) => _amountStep(l, onDone: () => done++),
        ),
      );
      final button = _action(tester);
      await tester.tapAt(Offset(button.center.dx, button.top - 3));
      await tester.pump();
      expect(done, 1);
      await tester.tapAt(Offset(button.center.dx, button.bottom + 3));
      await tester.pump();
      expect(done, 2);
    });

    for (final locale in const [Locale('en'), Locale('ko')]) {
      testWidgets(
        '기본 글자 ${locale.languageCode} — [Done] 은 끝 블리드 14(글자 끝이 화면 여백 24 · 머리 위 38 가운데), 한 줄',
        (tester) async {
          await _open(
            tester,
            _app(
              locale: locale,
              scaler: TextScaler.noScaling,
              content: _amountStep,
            ),
          );
          final title = _title(tester);
          final done = _action(tester);
          final header = _header(tester);
          expect(done.right, closeTo(402 - 10, 0.01));
          expect(_actionText(tester).right, closeTo(402 - 24, 0.5));
          // 제목 끝 ↔ 보이는 단추 12
          expect(done.left - title.right, closeTo(12, 0.01));
          expect(done.center.dy - header.top, closeTo(38, 0.01));
          expect(title.top - header.top, closeTo(24, 0.01));
          expect(title.left, closeTo(24 + 36, 0.01));
          expect(title.height, 30, reason: '제목 한 줄');
          expect(header.height, 24 + 30 + 16, reason: '머리 높이 그대로');
          expect(title.overlaps(done), isFalse);
        },
      );
    }
  });

  group('닫기가 있는 머리(⋮ + X)', () {
    PBottomSheetContent more(AppLocalizations l, {Widget? action}) =>
        PBottomSheetContent(
          title: 'Edit food',
          closeLabel: l.actionClose,
          headerAction:
              action ??
              PButton.icon(
                icon: LucideIcons.ellipsisVertical,
                semanticLabel: 'More',
                variant: PButtonVariant.ghost,
                ghostColor: PButtonGhostColor.neutralSubtle,
                size: PButtonSize.small,
                onPressed: () {},
              ),
          body: const SizedBox(height: 80),
        );

    testWidgets('AX5 — 닫기 원이 보이고 ⋮ · 제목이 덮지 않는다', (tester) async {
      await _open(
        tester,
        _app(locale: const Locale('en'), scaler: _ax5, content: more),
      );
      final close = _rect(tester, find.byKey(_closeKey));
      final action = _action(tester);
      final title = _title(tester);
      expect(close.right, closeTo(402 - 24, 0.01));
      // 끝 블리드 8 — 제목 줄(닫기 몫 40 을 비운 폭) 끝에서 8 바깥, 닫기 원 왼쪽 사이 4
      expect(action.right, closeTo(402 - 24 - 40 + 8, 0.01));
      expect(close.left - action.right, closeTo(4, 0.01));
      expect(action.center.dy, closeTo(close.center.dy, 0.01));
      expect(title.overlaps(action), isFalse);
      expect(title.overlaps(close), isFalse);
      expect(action.overlaps(close), isFalse);
    });

    testWidgets('AX5 — 반 폭을 넘는 글 동작은 아래 줄로 내려가고 닫기 원은 제목 첫 줄 오른쪽에 그대로', (
      tester,
    ) async {
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: _ax5,
          content: (l) => more(
            l,
            action: PButton(
              label: 'Reorder',
              variant: PButtonVariant.ghost,
              size: PButtonSize.small,
              onPressed: () {},
            ),
          ),
        ),
      );
      final close = _rect(tester, find.byKey(_closeKey));
      final action = _action(tester);
      final title = _title(tester);
      // 제목은 닫기 자리 64 만 비운다
      expect(title.right, closeTo(402 - 64, 0.01));
      expect(action.top, closeTo(title.bottom + 8, 0.01));
      // 오른쪽은 한 줄일 때와 같은 자리 — 닫기 원 왼쪽 사이 4(끝 블리드 8). 웹 제목 줄(flex-wrap)과 같은 자리다
      expect(close.left - action.right, closeTo(4, 0.01));
      expect(action.right, closeTo(402 - 24 - 40 + 8, 0.01));
      // 글 단추는 제 폭 그대로(잘리지 않는다)
      expect(
        action.width,
        closeTo(
          tester
              .widget<PButton>(find.byType(PButton).last)
              .naturalWidth(tester.element(find.byType(PButton).last)),
          0.01,
        ),
      );
      expect(close.top, lessThan(title.bottom));
      expect(action.overlaps(close), isFalse);
      expect(title.overlaps(close), isFalse);
    });
  });

  group('끝 블리드 · 반 폭 기준(닫기 몫 64 를 뺀 제목 줄)', () {
    PBottomSheetContent sheet(
      AppLocalizations l, {
      required Widget action,
      bool close = true,
      String title = 'A',
    }) => PBottomSheetContent(
      title: title,
      closeLabel: l.actionClose,
      showCloseButton: close,
      headerAction: action,
      body: const SizedBox(height: 80),
    );
    Widget more() => PButton.icon(
      icon: LucideIcons.ellipsisVertical,
      semanticLabel: 'More',
      variant: PButtonVariant.ghost,
      ghostColor: PButtonGhostColor.neutralSubtle,
      size: PButtonSize.small,
      onPressed: () {},
    );

    testWidgets('⋮ 끝 블리드 — 닫기가 없으면 0(보이는 끝이 화면 여백 24), 제목은 36 + 12 를 비운다', (
      tester,
    ) async {
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: TextScaler.noScaling,
          content: (l) => sheet(l, action: more(), close: false),
        ),
      );
      final action = _action(tester);
      expect(action.right, closeTo(402 - 24, 0.01));
      expect(_title(tester).right, closeTo(402 - 24 - 48, 0.01));
    });

    testWidgets('⋮ 끝 블리드 — 닫기가 있으면 8(닫기 원 왼쪽 사이 4), 제목은 80 을 비운다', (
      tester,
    ) async {
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: TextScaler.noScaling,
          content: (l) => sheet(l, action: more()),
        ),
      );
      expect(_action(tester).right, closeTo(402 - 24 - 40 + 8, 0.01));
      expect(_title(tester).right, closeTo(402 - 24 - 80, 0.01));
    });

    // 제목 줄 = 402 − 48 − 닫기 몫 40 = 314, 반 = 157. 동작 폭 w(블리드 8) → 차지 w − 8 + 12 = w + 4
    for (final (w, inline) in const [(153.0, true), (154.0, false)]) {
      testWidgets(
        '반 폭 경계 — 닫기가 있으면 제목 줄(64 를 뺀 폭)의 반: 동작 $w 는 ${inline ? '한 줄' : '아랫줄'}',
        (tester) async {
          await _open(
            tester,
            _app(
              locale: const Locale('en'),
              scaler: TextScaler.noScaling,
              content: (l) => sheet(
                l,
                action: SizedBox(
                  key: const ValueKey('w'),
                  width: w,
                  height: 36,
                ),
              ),
            ),
          );
          final a = _rect(tester, find.byKey(const ValueKey('w')));
          final title = _title(tester);
          if (inline) {
            expect(a.top, lessThan(title.bottom));
            expect(title.right, closeTo(402 - 24 - 40 - (w + 4), 0.01));
          } else {
            expect(a.top, closeTo(title.bottom + 8, 0.01));
            expect(title.right, closeTo(402 - 24 - 40, 0.01));
          }
          expect(a.right, closeTo(402 - 24 - 40 + 8, 0.01));
        },
      );
    }
  });
}
