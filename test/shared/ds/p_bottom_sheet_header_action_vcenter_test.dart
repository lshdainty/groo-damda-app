// Bottom Sheet 머리 동작의 세로 자리 — 단추 실제 높이와 상관없이 가운데가 닫기 원 가운데(= 제목 첫 줄 가운데 − 1)에 선다
// (groo-design #316 · bottom-sheet.yaml headerAction.centerY). 웹은 글자 200% 에서 [Done] 이 54 로 커져 가운데가 9 아래에
// 섰다(레시피가 단추 높이를 36 으로 박아 셈한 결함, 웹 #769). 앱은 누르는 자리(44 이상)의 가운데를 닫기 원 가운데에 두므로 단추
// 높이가 셈에 들지 않는다 — 여기서 그 관계를 고정한다.
//
// - 한 단계 시트(← + 제목 + [Done] · [완료], 닫기 없음): 기준은 제목 첫 줄 가운데 − 1 — 닫기 원이 있었을 자리(위 24 + 제목
//   줄이 커진 몫 ÷ 2 + 원 28 ÷ 2)와 같다.
// - ⋮ 머리(닫기 있음): 기준은 닫기 원 가운데.
// - 한 줄일 때 머리 높이는 동작이 없을 때와 같다. 동작이 제목 아래 줄로 내려가면 제목 끝 ↔ 보이는 단추 8.
// 글자 100% · 200%(선형 2) · AX5(iOS 53 / 17) × en · ko. 기기는 iPhone 17 Pro(402 × 874). 낱말 폭이 내려가는 판정에 들어가므로
// 앱 글꼴(Pretendard)을 싣는다.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/forms/step_done.dart';
import '../../support/plain_text.dart';

const _scalers = <(String, TextScaler)>[
  ('100%', TextScaler.noScaling),
  ('200%', TextScaler.linear(2)),
  ('AX5', TextScaler.linear(53 / 17)),
];
const _locales = [Locale('en'), Locale('ko')];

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

/// 한 단계 시트 머리 — ← + 제목 + [Done] · [완료], 닫기 없음(add_tx_sheet 금액 단계와 같은 짜임). [action] 이 없으면 동작 없는 같은 머리.
PBottomSheetContent _step(
  AppLocalizations l, {
  String? title,
  bool action = true,
}) => PBottomSheetContent(
  title: title ?? l.expAmount,
  closeLabel: l.actionClose,
  showCloseButton: false,
  onBack: () {},
  backLabel: l.actionBack,
  headerAction: action
      ? StepDoneButton(label: l.actionDone, onPressed: () {})
      : null,
  flushBody: true,
  scrollFog: true,
  body: const SizedBox(height: 80),
);

/// ⋮ 머리 — 제목 + ⋮ + 닫기.
PBottomSheetContent _more(AppLocalizations l, {bool action = true}) =>
    PBottomSheetContent(
      title: l.localeName == 'ko' ? '거래 상세' : 'Transaction details',
      closeLabel: l.actionClose,
      headerAction: action
          ? PButton.icon(
              icon: LucideIcons.ellipsisVertical,
              semanticLabel: 'More',
              variant: PButtonVariant.ghost,
              ghostColor: PButtonGhostColor.neutralSubtle,
              size: PButtonSize.small,
              onPressed: () {},
            )
          : null,
      body: const SizedBox(height: 80),
    );

Future<void> _open(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 186, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 186, bottom: 102);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(app);
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// 보이는 동작 단추(PButton).
Rect _action(WidgetTester t) => t.getRect(
  find.descendant(of: find.byKey(_actionKey), matching: find.byType(PButton)),
);

/// 제목 첫 줄 가운데(세로) — 위 끝 + 실제 줄 높이 ÷ 2.
double _titleFirstLineCenter(WidgetTester t) {
  final of = find.byKey(_titleKey);
  final rp = t.renderObject<RenderParagraph>(
    find.descendant(of: of, matching: find.byType(RichText), matchRoot: true),
  );
  final style = rp.text.style!;
  final line = rp.textScaler.scale(style.fontSize!) * style.height!;
  return t.getRect(of).top + line / 2;
}

/// 제목 한 줄 높이 — t8 22 / 30 × 글자 배율.
double _titleLine(TextScaler scaler) => scaler.scale(22) * 30 / 22;

void main() {
  setUpAll(() async {
    final bytes = File('assets/fonts/PretendardVariable.ttf').readAsBytesSync();
    await (FontLoader(
      'Pretendard',
    )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  group('한 단계 시트 [Done] — 기준은 제목 첫 줄 가운데 − 1(닫기 원이 있었을 자리)', () {
    for (final locale in _locales) {
      for (final (name, scaler) in _scalers) {
        testWidgets('$name ${locale.languageCode} — d = 0', (tester) async {
          await _open(
            tester,
            _app(locale: locale, scaler: scaler, content: _step),
          );
          final done = _action(tester);
          final title = tester.getRect(find.byKey(_titleKey));
          final header = tester.getRect(find.byKey(_headerKey));
          final ref = _titleFirstLineCenter(tester) - 1;
          // 닫기 원이 있었을 자리 — 위 24 + 제목 줄이 커진 몫 ÷ 2 + 원 28 ÷ 2
          expect(
            ref,
            closeTo(header.top + 24 + (_titleLine(scaler) - 30) / 2 + 14, 0.01),
            reason: '$name 기준 = 닫기 원 자리',
          );
          if (done.top < title.bottom) {
            expect(done.center.dy - ref, closeTo(0, 0.5), reason: '$name d');
          } else {
            // 제목 아래 줄로 내려갔다 — 제목 끝 ↔ 보이는 단추 8
            expect(scaler, isNot(TextScaler.noScaling));
            expect(done.top - title.bottom, closeTo(8, 0.01));
          }
        });
      }
    }

    testWidgets('글자 200% 의 [Done] 은 36 보다 크다 — 그래도 가운데는 기준에 선다', (
      tester,
    ) async {
      await _open(
        tester,
        _app(
          locale: const Locale('en'),
          scaler: const TextScaler.linear(2),
          content: _step,
        ),
      );
      final done = _action(tester);
      expect(done.height, greaterThan(36));
      expect(
        done.center.dy - (_titleFirstLineCenter(tester) - 1),
        closeTo(0, 0.5),
      );
    });

    for (final locale in _locales) {
      for (final (name, scaler) in _scalers) {
        testWidgets(
          '$name ${locale.languageCode} — 한 줄이면 머리 높이는 동작이 없을 때와 같다',
          (tester) async {
            await _open(
              tester,
              _app(
                locale: locale,
                scaler: scaler,
                content: (l) => _step(l, action: false),
              ),
            );
            final plain = tester.getRect(find.byKey(_headerKey)).height;
            await tester.pumpWidget(const SizedBox.shrink());
            await _open(
              tester,
              _app(locale: locale, scaler: scaler, content: _step),
            );
            final done = _action(tester);
            final title = tester.getRect(find.byKey(_titleKey));
            if (done.top >= title.bottom) return; // 내려간 경우는 위에서 본다
            expect(
              tester.getRect(find.byKey(_headerKey)).height,
              closeTo(plain, 0.01),
              reason: '$name 머리 높이',
            );
          },
        );
      }
    }

    testWidgets(
      'AX5 en "Amount" + [Done] 은 아랫줄로 내려가 제목 끝 ↔ 단추 8, 오른쪽 끝은 한 줄일 때와 같다',
      (tester) async {
        await _open(
          tester,
          _app(
            locale: const Locale('en'),
            scaler: const TextScaler.linear(53 / 17),
            content: _step,
          ),
        );
        final done = _action(tester);
        final title = tester.getRect(find.byKey(_titleKey));
        final header = tester.getRect(find.byKey(_headerKey));
        expect(done.top, greaterThanOrEqualTo(title.bottom), reason: '내려감');
        expect(done.top - title.bottom, closeTo(8, 0.01));
        // 글자 끝 화면 여백 24 — 보이는 상자 끝은 24 − 14 = 10
        expect(done.right, closeTo(402 - 10, 0.01));
        expect(
          done.bottom,
          lessThanOrEqualTo(header.bottom + 0.01),
          reason: '머리 안',
        );
      },
    );
  });

  group('⋮ 머리(닫기 있음) — 기준은 닫기 원 가운데', () {
    for (final locale in _locales) {
      for (final (name, scaler) in _scalers) {
        testWidgets('$name ${locale.languageCode} — d = 0 · 한 줄이면 머리 높이 그대로', (
          tester,
        ) async {
          await _open(
            tester,
            _app(
              locale: locale,
              scaler: scaler,
              content: (l) => _more(l, action: false),
            ),
          );
          final plain = tester.getRect(find.byKey(_headerKey)).height;
          await tester.pumpWidget(const SizedBox.shrink());
          await _open(
            tester,
            _app(locale: locale, scaler: scaler, content: _more),
          );
          final more = _action(tester);
          final close = tester.getRect(find.byKey(_closeKey));
          final title = tester.getRect(find.byKey(_titleKey));
          expect(more.size, const Size.square(36), reason: '$name ⋮ 36 고정');
          expect(
            close.center.dy,
            closeTo(_titleFirstLineCenter(tester) - 1, 0.01),
            reason: '$name 닫기 원 = 제목 첫 줄 가운데 − 1',
          );
          if (more.top < title.bottom) {
            expect(more.center.dy - close.center.dy, closeTo(0, 0.5));
            expect(
              tester.getRect(find.byKey(_headerKey)).height,
              closeTo(plain, 0.01),
              reason: '$name 머리 높이',
            );
          } else {
            expect(scaler, isNot(TextScaler.noScaling));
            expect(more.top - title.bottom, closeTo(8, 0.01));
          }
        });
      }
    }
  });
}
