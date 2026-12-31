// 줄 단추 내리기(list.md "줄 단추가 넓으면 단추를 본문 아래로" · list.yaml suffix.controlsBelow, groo-design #329) —
// 뒤 붙이개가 단추 · 링크뿐인 줄에서 단추 폭 > 줄 안 폭 − 앞 자리 − 본문 최소 폭이면 단추가 본문 아래 8, 오른쪽 끝으로
// 내려간다. 본문 최소 폭 = min(max(제목 가장 긴 낱말, 설명 가장 긴 낱말), 본문 자리 절반) + 뒤 여백 10.
// 100%(402)에서는 어느 줄도 내려가지 않아 모양이 그대로다. 값 + 단추 줄 · 꺾쇠 · 스위치 · 체크 줄은 늘 줄 끝(범위 밖).
// 390 · 200% 의 카드 결제일 줄은 문턱 근처라 어느 쪽이어도 된다 — 고정하지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/list/list_row.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/switch/p_switch.dart';

import '../../support/real_fonts.dart';

const _ax5 = 53 / 17;

Widget _host(Widget child, {required double width, required double scale}) =>
    MaterialApp(
      theme: GrooTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 900),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );

void _noop() {}

/// 카드 상세 결제일 없음 줄 · 연결된 계정 줄 · 더치 참여자 줄(둘)을 화면과 같은 짜임으로
Widget _rows() => PList(
  children: [
    PListItem(
      key: const ValueKey('row-payment-day'),
      title: 'Payment day',
      suffix: PListAction(
        child: PButton(
          key: const ValueKey('payment-day-missing'),
          label: 'Please set a payment day',
          variant: PButtonVariant.ghost,
          size: PButtonSize.small,
          flush: PButtonFlush.right,
          onPressed: _noop,
        ),
      ),
    ),
    PListItem(
      key: const ValueKey('row-google'),
      prefix: const SizedBox.square(dimension: 22),
      title: 'Google',
      detail: 'tester@example.com',
      suffix: PListAction(
        child: PButton(
          key: const ValueKey('disconnect'),
          label: 'Disconnect',
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.small,
          onPressed: _noop,
        ),
      ),
    ),
    for (final name in ['Alexandra', 'Ben'])
      PListItem(
        key: ValueKey('row-$name'),
        prefix: const SizedBox.square(dimension: 36),
        title: name,
        detail: '₩12,000 to send',
        suffix: PListAction(
          child: Row(
            key: ValueKey('dutch-actions-$name'),
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            // 더치 상세(판정 ①)와 같은 짜임 — 두 단추가 Flexible 이라 내려간 칸이 좁으면 라벨이 "…" 로 준다
            children: [
              const Flexible(
                child: PButton(
                  label: 'Request',
                  variant: PButtonVariant.neutralWeak,
                  size: PButtonSize.small,
                  onPressed: null,
                ),
              ),
              Flexible(
                child: PButton(
                  label: 'Received',
                  variant: PButtonVariant.neutralWeak,
                  size: PButtonSize.small,
                  onPressed: _noop,
                ),
              ),
            ],
          ),
        ),
      ),
  ],
);

RenderPListControlsWrap _wrapOf(WidgetTester tester, String row) =>
    tester.renderObject<RenderPListControlsWrap>(
      find
          .descendant(
            of: find.byKey(ValueKey(row)),
            matching: find.byType(PListControlsWrap),
          )
          .first,
    );

void main() {
  setUpAll(loadRealFonts);

  const rows = ['row-payment-day', 'row-google', 'row-Alexandra', 'row-Ben'];

  testWidgets('100% 402 — 어느 줄도 내려가지 않는다(지금 모양 그대로)', (tester) async {
    await tester.pumpWidget(_host(_rows(), width: 402, scale: 1));
    expect(tester.takeException(), isNull);
    for (final r in rows) {
      expect(_wrapOf(tester, r).stacked, isFalse, reason: r);
    }
    // 조작 요소는 줄 끝, 본문과 세로 가운데가 같다
    final btn = tester.getRect(find.byKey(const ValueKey('disconnect')));
    final wrap = tester.getRect(
      find
          .descendant(
            of: find.byKey(const ValueKey('row-google')),
            matching: find.byType(PListControlsWrap),
          )
          .first,
    );
    expect(btn.right, moreOrLessEquals(wrap.right, epsilon: 0.5));
    expect(btn.center.dy, moreOrLessEquals(wrap.center.dy, epsilon: 0.5));
  });

  for (final (label, width, scale) in [
    ('AX5 320', 320.0, _ax5),
    ('AX5 402', 402.0, _ax5),
    ('3.0 320', 320.0, 3.0),
  ]) {
    testWidgets('$label — 넘침 0, 들지 않는 조작 요소는 본문 아래 오른쪽 끝', (tester) async {
      await tester.pumpWidget(_host(_rows(), width: width, scale: scale));
      expect(tester.takeException(), isNull);
      for (final r in rows) {
        final w = _wrapOf(tester, r);
        if (!w.stacked) continue;
        final wrapRect = tester.getRect(
          find
              .descendant(
                of: find.byKey(ValueKey(r)),
                matching: find.byType(PListControlsWrap),
              )
              .first,
        );
        final body = w.firstChild!;
        final controls = w.lastChild!;
        final cTop = (controls.parentData! as BoxParentData).offset.dy;
        // 본문 아래 8(list.yaml controlsBelowGap x2)
        expect(
          cTop,
          moreOrLessEquals(body.size.height + 8, epsilon: 0.5),
          reason: r,
        );
        final cRight =
            (controls.parentData! as BoxParentData).offset.dx +
            controls.size.width;
        expect(cRight, moreOrLessEquals(wrapRect.width, epsilon: 0.5));
        expect(body.size.width, wrapRect.width, reason: r);
      }
      // 결제일 줄은 큰 글자에서 꼭 내려간다(고치기 전: 본문 0, 넘침 181~263px)
      expect(_wrapOf(tester, 'row-payment-day').stacked, isTrue);
      // 짧은 제목(Ben)이라도 설명의 가장 긴 낱말(₩12,000)이 본문 최소 폭이 되어 단추가 내려간다
      expect(_wrapOf(tester, 'row-Ben').stacked, isTrue);
      expect(_wrapOf(tester, 'row-Alexandra').stacked, isTrue);
    });
  }

  for (final detail in [null, '₩12,000 to send']) {
    testWidgets('단추가 내려가도 앞 붙이개는 단추를 뺀 본문에 맞는다 — 설명 ${detail ?? '없음'}', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          PList(
            children: [
              PListItem(
                key: const ValueKey('row'),
                prefix: const SizedBox.square(
                  key: ValueKey('avatar'),
                  dimension: 36,
                ),
                title: 'Alexandra',
                detail: detail,
                suffix: PListAction(
                  child: PButton(
                    key: const ValueKey('button'),
                    label: 'Send request and receive',
                    size: PButtonSize.small,
                    onPressed: _noop,
                  ),
                ),
              ),
            ],
          ),
          width: 360,
          scale: 1,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_wrapOf(tester, 'row').stacked, isTrue);
      final avatar = tester.getRect(find.byKey(const ValueKey('avatar')));
      final body = tester.getRect(find.byKey(const ValueKey('plist-body')));
      final button = tester.getRect(find.byKey(const ValueKey('button')));
      final row = tester.getRect(find.byKey(const ValueKey('plist-row')));
      expect(avatar.center.dy, closeTo(body.center.dy, 0.5));
      expect(avatar.left, closeTo(row.left, 0.5));
      expect(body.left, closeTo(avatar.right + 12, 0.5));
      // 단추는 첫 줄(앞 붙이개 · 본문) 아래 8, 줄 오른쪽 끝
      final firstLine = avatar.expandToInclude(body).bottom;
      expect(button.top, closeTo(firstLine + 8, 0.5));
      expect(button.right, closeTo(row.right, 0.5));
    });
  }

  test('listControlsMinBody — 제목 · 설명 가운데 긴 낱말, 절반 상한, + 10', () {
    const t = TextStyle(fontSize: 16);
    const d = TextStyle(fontSize: 14);
    double run(String title, String? detail, double cap) => listControlsMinBody(
      title: title,
      detail: detail,
      titleStyle: t,
      detailStyle: d,
      scaler: TextScaler.noScaling,
      direction: TextDirection.ltr,
      cap: cap,
    );
    final titleOnly = run('Ben', null, 1000);
    final withDetail = run('Ben', '₩12,000 to send', 1000);
    expect(withDetail, greaterThan(titleOnly));
    expect(run('Ben', '₩12,000 to send', 20), 20 + 10);
  });

  testWidgets('AX5 320 — 줄 안 폭보다 긴 단추 라벨도 줄 밖으로 나가지 않고 줄을 바꿔 다 보인다', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        PList(
          children: [
            PListItem(
              key: const ValueKey('row-long'),
              title: 'Payment date',
              suffix: PListAction(
                child: PButton(
                  key: const ValueKey('long-label'),
                  label: 'Please set a payment day for this card',
                  variant: PButtonVariant.ghost,
                  size: PButtonSize.small,
                  onPressed: _noop,
                ),
              ),
            ),
          ],
        ),
        width: 320,
        scale: _ax5,
      ),
    );
    expect(tester.takeException(), isNull);
    final w = _wrapOf(tester, 'row-long');
    expect(w.stacked, isTrue);
    final wrapRect = tester.getRect(
      find
          .descendant(
            of: find.byKey(const ValueKey('row-long')),
            matching: find.byType(PListControlsWrap),
          )
          .first,
    );
    final btn = tester.getRect(find.byKey(const ValueKey('long-label')));
    expect(btn.right, lessThanOrEqualTo(wrapRect.right + 0.5));
    expect(btn.left, greaterThanOrEqualTo(wrapRect.left - 0.5));
    final label = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(const ValueKey('long-label')),
        matching: find.byType(RichText),
      ),
    );
    expect(label.didExceedMaxLines, isFalse);
    // 줄을 바꾼 단추는 줄 폭을 다 쓴다 — 좁아진 글 폭으로 본문 옆에 끼지 않는다
    expect(btn.width, closeTo(wrapRect.width, 0.5));
  });

  testWidgets('범위 — 값 + 단추 줄 · 꺾쇠 · 스위치 · 체크 줄은 AX5 320 에서도 내려가지 않는다', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        PList(
          children: [
            PListItem(
              key: const ValueKey('row-value-button'),
              title: 'Monthly budget',
              detail: 'Food and drinks',
              suffix: PListSuffix(
                children: [
                  const Text('₩1,200,000'),
                  PListAction(
                    child: PButton(
                      label: 'Change',
                      variant: PButtonVariant.neutralWeak,
                      size: PButtonSize.small,
                      onPressed: _noop,
                    ),
                  ),
                ],
              ),
            ),
            PListButtonItem(
              key: const ValueKey('row-chevron'),
              title: 'Notification settings',
              suffix: const Icon(Icons.chevron_right),
              onTap: _noop,
            ),
            PListSwitchItem(
              key: const ValueKey('row-switch'),
              title: 'Hide amounts',
              checked: true,
              onChanged: (_) {},
            ),
            PListCheckItem(
              key: const ValueKey('row-check'),
              title: 'Include transfers',
              checked: true,
              markPosition: PListMarkPosition.suffix,
              onChanged: (_) {},
            ),
          ],
        ),
        width: 320,
        scale: _ax5,
      ),
    );
    expect(tester.takeException(), isNull);
    for (final r in [
      'row-value-button',
      'row-chevron',
      'row-switch',
      'row-check',
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey(r)),
          matching: find.byType(PListControlsWrap),
        ),
        findsNothing,
        reason: r,
      );
    }
  });

  test('isListButtonControl — 단추 · 링크(감싸개 · 단추 묶음 안 포함)만 참', () {
    const b = PButton(label: 'A', onPressed: null);
    expect(isListButtonControl(const PListAction(child: b)), isTrue);
    expect(
      isListButtonControl(
        const Row(
          children: [
            Flexible(child: b),
            Flexible(child: b),
          ],
        ),
      ),
      isTrue,
    );
    expect(isListButtonControl(const Icon(Icons.chevron_right)), isFalse);
    expect(isListButtonControl(const PSwitchmark(checked: false)), isFalse);
    expect(isListButtonControl(const Row(children: [Text('x'), b])), isFalse);
  });
}
