// 거래 추가 1단계 금액 칸 · 큰 글자(iOS AX5 — 53/17) en — 키보드가 뜨면 머리가 본문과 함께 스크롤되어 위로 밀려나고 금액 칸
// 전부가 보인다(bottom-sheet.md 키보드 규정, 결정 "나"). QA 실기기(402 × 874, 키보드 위 572)에서 지금 짜임은 머리 292 · 바닥
// 127 에 본문 91 이라 칸 일부만 보였다. 맨 위로 올리면 머리가 보이고, 키보드를 내리면 원래 짜임 · 입력값 · 초점이 남는다.
// 낭독 트리에서 머리(제목 · 닫기)는 밀려나도 남는다. 100% ko 는 지금 짜임 그대로다. 가로 폰 AX5 en 은 키보드 없이도 머리 +
// 바닥이 시트를 넘어(넘침) 같은 짜임이다(groo-design #313 · #315).
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/expense/application/expense_providers.dart';
import 'package:groo_damda_app/features/expense/data/expense_repository.dart';
import 'package:groo_damda_app/features/expense/presentation/add_tx_sheet.dart';
import 'package:groo_damda_app/features/preset/application/preset_providers.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/scroll_fog/p_scroll_fog.dart';
import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';
import '../../support/sheet_keyboard_probe.dart';

const _keyboard = 302.0;
const _ax5 = 53 / 17;

Finder get _editable => find.byType(EditableText).first;

/// 금액 칸 — Field 한 벌.
Finder get _field =>
    find.ancestor(of: _editable, matching: find.byType(PField)).first;

Future<AppLocalizations> _open(
  WidgetTester tester,
  double scale,
  String lang, {
  Size size = const Size(402, 874),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  if (lang == 'en') {
    Intl.defaultLocale = 'en';
    addTearDown(() => Intl.defaultLocale = null);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) async => const []),
        assetsProvider.overrideWith((ref) async => const []),
        presetListProvider.overrideWith((ref) async => const []),
        expenseRepositoryProvider.overrideWith(
          (ref) async => ExpenseRepository(Dio()),
        ),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAddTxSheet(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
  return AppLocalizations.delegate.load(Locale(lang));
}

Future<void> _focusAndKeyboard(WidgetTester tester, double height) async {
  await tester.showKeyboard(_editable);
  await tester.pumpAndSettle();
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets(
    'AX5 en — 키보드가 뜨면 머리가 스크롤로 들어가고 금액 칸 전부가 보인다 · 맨 위면 머리 · 내리면 원래 짜임',
    (tester) async {
      final l = await _open(tester, _ax5, 'en');
      addTearDown(tester.view.resetViewInsets);
      final semantics = tester.ensureSemantics();
      expect(sheetHeaderScrolls(), isFalse);
      final headerBefore = tester.getRect(find.byKey(sheetHeaderKey)).height;

      await _focusAndKeyboard(tester, _keyboard);
      final visible = sheetVisibleBody(tester);
      // ignore: avoid_print
      print(
        'amount AX5 en — 머리 $headerBefore · 보이는 본문 $visible, 칸 ${tester.getRect(_field).height}',
      );
      expect(sheetHeaderScrolls(), isTrue, reason: '머리가 본문과 함께 스크롤');
      expectFieldFullyShown(tester, _field, keyboardTop: 874 - _keyboard);
      final footer = tester.getRect(find.byKey(sheetFooterKey));
      expect(footer.bottom, lessThanOrEqualTo(874 - _keyboard + 0.5));

      // 낭독 트리 — 머리(시트 이름 · 닫기)가 밀려나도 남는다
      // 본문 스크롤 안에 그대로 있다(ExcludeSemantics 로 빼지 않는다 — 칸 밖 낭독 노드는 플랫폼이 스크롤해 읽는다)
      expect(
        find.descendant(
          of: sheetScrollable,
          matching: find.bySemanticsLabel(l.actionClose),
        ),
        findsOneWidget,
      );

      // 맨 위로 올리면 머리가 보인다
      sheetScrollPosition(tester).jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(sheetHeaderKey)).top,
        greaterThanOrEqualTo(sheetScrollBox(tester).top - 0.5),
      );

      await tester.enterText(_editable, '12000');
      await tester.pumpAndSettle();
      final focusBefore = FocusManager.instance.primaryFocus;
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(sheetHeaderScrolls(), isFalse, reason: '키보드가 내려가면 머리 고정');
      expect(FocusManager.instance.primaryFocus, same(focusBefore));
      expect(
        plainOf(tester.widget<EditableText>(_editable).controller.text),
        contains('12,000'),
      );
      semantics.dispose();
    },
  );

  testWidgets('100% ko — 지금 짜임 그대로', (tester) async {
    await _open(tester, 1.0, 'ko');
    addTearDown(tester.view.resetViewInsets);
    final header = tester.getRect(find.byKey(sheetHeaderKey));
    await _focusAndKeyboard(tester, _keyboard);
    expect(sheetHeaderScrolls(), isFalse);
    expectFieldFullyShown(tester, _field, keyboardTop: 874 - _keyboard);
    expect(tester.getRect(find.byKey(sheetHeaderKey)).height, header.height);
  });

  // 조건은 화면 방향을 가리지 않는다 — 가로 폰(874 × 402)에서도 같은 규칙이다(groo-design #313)
  testWidgets('가로 폰 AX5 en — 키보드가 뜨면 머리가 밀려난다', (tester) async {
    const keyboard = 162.0;
    await _open(tester, _ax5, 'en', size: const Size(874, 402));
    addTearDown(tester.view.resetViewInsets);
    await _focusAndKeyboard(tester, keyboard);
    // ignore: avoid_print
    print(
      'amount 가로 AX5 en — 보이는 본문 ${sheetVisibleBody(tester)}, 칸 ${tester.getRect(_field).height}',
    );
    expect(sheetHeaderScrolls(), isTrue, reason: '머리가 본문과 함께 스크롤');
    final footer = tester.getRect(find.byKey(sheetFooterKey));
    expect(footer.bottom, lessThanOrEqualTo(402 - keyboard + 0.5));
    // 머리는 칸 위로 밀려났다
    expect(
      tester.getRect(find.byKey(sheetHeaderKey)).bottom,
      lessThanOrEqualTo(tester.getRect(_field).top + 0.5),
    );
  });

  // 넘침 — 키보드가 없어도 머리 + 바닥 + 스크롤 여유가 시트를 넘으면(본문 자리 0 이하) 같은 짜임이다(groo-design #313 · #315).
  // 가로 AX5 en 은 머리 292 + 바닥 127 > 시트 362 로 키보드 없이 57 넘쳤다
  testWidgets('가로 폰 AX5 en — 키보드 없이도 넘치면 머리가 스크롤되고 바닥은 고정 · 넘침 0', (
    tester,
  ) async {
    await _open(tester, _ax5, 'en', size: const Size(874, 402));
    addTearDown(tester.view.resetViewInsets);
    // 넘침 경고(RenderFlex overflowed)가 한 프레임도 없다
    expect(tester.takeException(), isNull);
    expect(sheetHeaderScrolls(), isTrue, reason: '키보드 없이도 머리가 본문과 함께 스크롤');
    final root = tester.getRect(find.byKey(sheetRootKey));
    final box = sheetScrollBox(tester);
    final footer = tester.getRect(find.byKey(sheetFooterKey));
    // ignore: avoid_print
    print(
      'amount 가로 AX5 en 키보드 없음 — 시트 ${root.height} · 스크롤 칸 ${box.height} · 바닥 ${footer.height}',
    );
    // 바닥은 시트 아래에 고정 · 스크롤 칸은 바닥 위 · 시트는 화면 안
    expect(footer.bottom, lessThanOrEqualTo(root.bottom + 0.5));
    expect(footer.bottom, lessThanOrEqualTo(402 + 0.5));
    expect(box.bottom, lessThanOrEqualTo(footer.top + 0.5));
    expect(sheetVisibleBody(tester), greaterThan(0));
    // 스크롤을 내리면 머리가 밀려나고 바닥은 그대로다
    final pos = sheetScrollPosition(tester);
    expect(pos.maxScrollExtent, greaterThan(0));
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(sheetFooterKey)), footer);
    expect(
      tester.getRect(find.byKey(sheetHeaderKey)).top,
      lessThan(box.top),
      reason: '머리가 스크롤로 밀려났다',
    );
    expect(tester.takeException(), isNull);
  });

  // 키보드 조건 → 넘침 조건 — 키보드를 내려도 여전히 넘치면 머리 스크롤이 이어진다. 짜임이 한 프레임도 풀렸다 다시 걸리지 않고
  // (깜빡임 없음) 스크롤 위치 · 입력값 · 초점도 그대로다
  testWidgets('가로 폰 AX5 en — 키보드를 올렸다 내려도 넘치면 머리 스크롤이 이어진다(풀렸다 다시 걸리지 않는다)', (
    tester,
  ) async {
    const keyboard = 162.0;
    await _open(tester, _ax5, 'en', size: const Size(874, 402));
    addTearDown(tester.view.resetViewInsets);
    expect(sheetHeaderScrolls(), isTrue);
    await _focusAndKeyboard(tester, keyboard);
    expect(sheetHeaderScrolls(), isTrue);
    await tester.enterText(_editable, '12000');
    await tester.pumpAndSettle();
    final focusBefore = FocusManager.instance.primaryFocus;
    final scrollable = tester.state<ScrollableState>(sheetScrollable);
    final offset = sheetScrollPosition(tester).pixels;
    expect(offset, greaterThan(0), reason: '키보드 위로 칸을 드러내려 스크롤했다');

    // 키보드를 내린다 — 프레임마다 짜임을 본다
    tester.view.viewInsets = FakeViewPadding.zero;
    final frames = <bool>[];
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      frames.add(sheetHeaderScrolls());
    }
    await tester.pumpAndSettle();
    frames.add(sheetHeaderScrolls());
    expect(frames, everyElement(isTrue), reason: '한 프레임도 풀리지 않는다');
    // 같은 스크롤 상자가 이어진다(새로 붙지 않았다) · 위치를 이어받는다 — 맨 위로 돌아가지 않고 머리는 밀려난 채, 금액 칸은
    // 다 보인다(키보드가 닫힌 뒤 다시 드러내기는 칸이 이미 보이면 움직이지 않는다)
    expect(tester.state<ScrollableState>(sheetScrollable), same(scrollable));
    final after = sheetScrollPosition(tester).pixels;
    // ignore: avoid_print
    print('amount 가로 AX5 en 키보드 내림 — 스크롤 $offset → $after');
    expect(after, greaterThan(0));
    // 키보드가 떠 있을 때 칸을 위 흐림 띠 밖에 두었으므로 내린 뒤에도 칸은 이미 보인다 — 위치는 그대로다(QA 5차 13). 전에는
    // 키보드 동안 칸 윗변이 흐림 띠 안(4.4)에 놓여, 내릴 때 다시 드러내기가 15.6 끌어올렸다(491.6 → 476.0)
    expect(after, closeTo(offset, 1), reason: '칸이 이미 보이면 위치 그대로');
    expect(
      tester.getRect(find.byKey(sheetHeaderKey)).bottom,
      lessThanOrEqualTo(tester.getRect(_field).top + 0.5),
      reason: '머리는 밀려난 채',
    );
    expectFieldFullyShown(tester, _field, keyboardTop: 402);
    expect(FocusManager.instance.primaryFocus, same(focusBefore));
    expect(
      plainOf(tester.widget<EditableText>(_editable).controller.text),
      contains('12,000'),
    );
    expect(tester.takeException(), isNull);
  });

  // QA 5차 13(iOS 실기기 가로 AX5 en) — 키보드가 뜨면 스크롤 칸(113)이 칸 + 여유(91 + 20 + 80)보다 낮다. 여유를 같은 비율로
  // 줄이면 칸 윗변이 위 흐림 띠 안(4.4)에 놓여 값이 흐렸고, 키보드를 내리면 다시 드러내기가 그만큼 위치를 옮겼다. 위 흐림 20 을
  // 먼저 비우고(칸 전체는 늘 칸 안) 남는 자리를 아래 여유로 쓴다. 셈은 플랫폼과 상관없다 — iOS · 안드로이드 같은 값이다
  testWidgets(
    '가로 폰 AX5 en — 키보드가 뜨면 금액 칸이 위 흐림 띠 밖 · 내려도 위치 그대로',
    (tester) async {
      const keyboard = 162.0;
      await _open(tester, _ax5, 'en', size: const Size(874, 402));
      addTearDown(tester.view.resetViewInsets);
      final fog = scrollFogMetrics(PScrollFogUse.overlayBody);
      await _focusAndKeyboard(tester, keyboard);
      expect(sheetHeaderScrolls(), isTrue);
      final box = sheetScrollBox(tester);
      final field = tester.getRect(_field);
      final up = sheetScrollPosition(tester).pixels;
      // ignore: avoid_print
      print(
        'amount 가로 AX5 en 키보드 올림 ($defaultTargetPlatform) — 스크롤 칸 ${box.height} · 칸 ${field.height} · 칸 위 − 칸 윗변 ${field.top - box.top} · 위치 $up',
      );
      expect(
        field.top,
        greaterThanOrEqualTo(box.top + fog.fogStart - 0.5),
        reason: '칸 윗변이 위 흐림 띠 아래 끝 이하에 있지 않다',
      );
      expectFieldFullyShown(tester, _field, keyboardTop: 402 - keyboard);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final down = sheetScrollPosition(tester).pixels;
      // ignore: avoid_print
      print(
        'amount 가로 AX5 en 키보드 내림 ($defaultTargetPlatform) — 위치 $up → $down',
      );
      expect(sheetHeaderScrolls(), isTrue);
      expect(down, closeTo(up, 1), reason: '칸이 이미 보이면 위치 그대로');
      final after = tester.getRect(_field);
      final boxAfter = sheetScrollBox(tester);
      expect(
        after.top,
        greaterThanOrEqualTo(boxAfter.top + fog.fogStart - 0.5),
      );
      expect(
        after.bottom,
        lessThanOrEqualTo(boxAfter.bottom - fog.fogEnd + 0.5),
        reason: '키보드가 없으면 아래 흐림 띠 밖',
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    '가로 폰 AX5 en — 안드로이드도 같은 셈(키보드 올림 칸 위 흐림 밖 · 내림 위치 그대로)',
    (tester) async {
      const keyboard = 162.0;
      await _open(tester, _ax5, 'en', size: const Size(874, 402));
      addTearDown(tester.view.resetViewInsets);
      final fog = scrollFogMetrics(PScrollFogUse.overlayBody);
      await _focusAndKeyboard(tester, keyboard);
      final up = sheetScrollPosition(tester).pixels;
      expect(
        tester.getRect(_field).top,
        greaterThanOrEqualTo(sheetScrollBox(tester).top + fog.fogStart - 0.5),
      );
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final down = sheetScrollPosition(tester).pixels;
      // ignore: avoid_print
      print('amount 가로 AX5 en ($defaultTargetPlatform) — 위치 $up → $down');
      expect(down, closeTo(up, 1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  // 조건이 풀리면(자리가 넉넉해지면) 원래 짜임으로 돌아오고 입력값 · 초점은 이어진다 — 가로 → 세로로 돌린다
  testWidgets('가로 → 세로 AX5 en — 넘침이 풀리면 원래 짜임 · 입력값 · 초점 그대로', (tester) async {
    await _open(tester, _ax5, 'en', size: const Size(874, 402));
    addTearDown(tester.view.resetViewInsets);
    expect(sheetHeaderScrolls(), isTrue);
    await tester.showKeyboard(_editable);
    await tester.enterText(_editable, '12000');
    await tester.pumpAndSettle();
    final focusBefore = FocusManager.instance.primaryFocus;
    tester.view.physicalSize = const Size(402, 874);
    await tester.pumpAndSettle();
    expect(sheetHeaderScrolls(), isFalse, reason: '세로는 자리가 넉넉해 머리 고정');
    expect(FocusManager.instance.primaryFocus, same(focusBefore));
    expect(
      plainOf(tester.widget<EditableText>(_editable).controller.text),
      contains('12,000'),
    );
    expect(tester.takeException(), isNull);
  });

  // 보통 글자 · ko · 세로 폰은 키보드가 없을 때도 지금 짜임 그대로다
  testWidgets('100% ko 세로 · 키보드 없음 — 지금 짜임 그대로', (tester) async {
    await _open(tester, 1.0, 'ko');
    expect(tester.takeException(), isNull);
    expect(sheetHeaderScrolls(), isFalse);
    final header = tester.getRect(find.byKey(sheetHeaderKey));
    expect(header.bottom, lessThanOrEqualTo(sheetScrollBox(tester).top + 0.5));
  });
}
