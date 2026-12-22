// 날짜 · 시각 조각(FormPieceGroup · FormPiece) — 일정 폼 시작 · 종료 줄과 거래 추가 날짜 줄이 함께 쓰는 부품.
//  1. 가로: 조각마다 좌우 안쪽 여백 4, 묶음 간격 0 — 글 사이 8 · 누르는 자리가 맞닿는다(웹 Piece px-x1 · PieceGroup). 값 글자 끝은
//     다른 줄과 같은 선이다(묶음이 4 만큼 줄 끝으로 블리드 — 웹 -mr-x1), 좁은 줄에서 제목 아래로 내려가면 제목 글 앞에 맞는다(-ml-x1).
//  2. 누름: 누르는 자리 전체(번짐 포함)에 bg-neutral-weak-pressed · 모서리 r2. 키보드 초점이면 안쪽 링(웹 outline-offset −2), 손가락이면 없다.
//  3. 큰 글자: 번짐 max(0, (44 − 줄 높이) ÷ 2), 두 줄 간격 = 번짐 × 2(100% 22 · 200% 0).
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/calendar/presentation/calendar_event_form_rows.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';

const _day = '12월 22일 (화)';
const _time = '오후 1:35';

int _dayTaps = 0;
int _timeTaps = 0;

Future<void> _pump(
  WidgetTester t, {
  double width = 390,
  double scale = 1,
  String day = _day,
}) async {
  _dayTaps = 0;
  _timeTaps = 0;
  t.view.physicalSize = Size(width, 600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: GrooTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 600),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: ListView(
            children: [
              // 값 글자 끝을 맞춰 볼 이웃 줄(글 값)
              const PListItem(
                title: '반복',
                suffix: Text('반복 안 함', key: ValueKey('plain-value')),
              ),
              PListItem(
                title: '날짜',
                suffix: FormPieceGroup(
                  children: [
                    FormPiece(
                      label: '날짜, $day',
                      text: day,
                      onTap: () => _dayTaps++,
                    ),
                    FormPiece(
                      label: '시각, $_time',
                      text: _time,
                      onTap: () => _timeTaps++,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// 줄 제목 "날짜" 글(낱말 붙임 문자를 걷고 맞춘다)
final _title = find.byWidgetPredicate(
  (w) =>
      w is RichText &&
      w.text.toPlainText().replaceAll(RegExp('[\u2060\u200b]'), '') == '날짜',
);

Finder _piece(int i) => find.byType(FormPiece).at(i);
Finder _pieceText(String s) =>
    find.descendant(of: find.byType(FormPiece), matching: find.text(s));
Finder _surface(int i) => find.descendant(
  of: _piece(i),
  matching: find.byKey(const ValueKey('form-piece-surface')),
);

/// 조각의 놓인 자리 — 글 줄 높이 × (글 + 좌우 안쪽 여백)
Rect _pieceRect(WidgetTester t, int i) => t.getRect(
  find.descendant(
    of: _piece(i),
    matching: find.byKey(const ValueKey('form-piece-box')),
  ),
);

BoxDecoration _surfaceDeco(WidgetTester t, int i) =>
    t.widget<DecoratedBox>(_surface(i)).decoration as BoxDecoration;

void main() {
  group('1 가로 — 조각 안쪽 여백 4 · 묶음 간격 0', () {
    testWidgets('390 · 100%: 조각은 글 + 좌우 4, 두 조각이 맞닿고 글 사이는 8', (t) async {
      await _pump(t);
      final a = _pieceRect(t, 0);
      final b = _pieceRect(t, 1);
      final ta = t.getRect(_pieceText(_day));
      final tb = t.getRect(_pieceText(_time));
      expect(ta.left - a.left, PSpacing.x1, reason: '날짜 조각 왼쪽 안쪽 여백');
      expect(a.right - ta.right, PSpacing.x1, reason: '날짜 조각 오른쪽 안쪽 여백');
      expect(tb.left - b.left, PSpacing.x1, reason: '시각 조각 왼쪽 안쪽 여백');
      expect(b.right - tb.right, PSpacing.x1, reason: '시각 조각 오른쪽 안쪽 여백');
      expect(b.top, a.top, reason: '한 줄');
      expect(b.left, a.right, reason: '묶음 간격 0 — 누르는 자리가 맞닿는다');
      expect(tb.left - ta.right, PSpacing.x2, reason: '글 사이 8');
      // 누름 바탕도 맞닿는다(사이 빈자리 없음)
      expect(t.getRect(_surface(1)).left, t.getRect(_surface(0)).right);
    });

    testWidgets('값 글자 끝이 다른 줄의 값 끝과 같은 선이다(묶음이 안쪽 여백만큼 줄 끝으로 블리드)', (t) async {
      await _pump(t);
      final plainEnd = t
          .getRect(find.byKey(const ValueKey('plain-value')))
          .right;
      expect(t.getRect(_pieceText(_time)).right, closeTo(plainEnd, 0.01));
      expect(_pieceRect(t, 1).right, closeTo(plainEnd + PSpacing.x1, 0.01));
    });

    testWidgets('320 · 200%: 제목 아래로 내려가면 날짜 글 앞이 제목 글 앞과 같은 선이다', (t) async {
      await _pump(t, width: 320, scale: 2);
      final title = t.getRect(_title);
      final day = t.getRect(_pieceText(_day));
      expect(
        day.top,
        greaterThan(title.bottom - 0.01),
        reason: '값이 제목 아래로 내려갔다',
      );
      expect(day.left, closeTo(title.left, 0.01), reason: '앞쪽으로 블리드');
      expect(_pieceRect(t, 0).left, closeTo(title.left - PSpacing.x1, 0.01));
      // 다음 줄로 내려간 시각 조각도 앞에 맞춘다(time-picker.md #333 — 왼쪽에 맞추고)
      final time = t.getRect(_pieceText(_time));
      expect(time.top, greaterThan(day.bottom - 0.01), reason: '시각 조각이 다음 줄');
      expect(time.left, closeTo(title.left, 0.01), reason: '시각 조각도 앞 맞춤');
    });
  });

  group('2 누름 피드백 · 초점 링', () {
    testWidgets('누르는 동안 누르는 자리 전체에 bg-neutral-weak-pressed · r2, 떼면 걷힌다', (
      t,
    ) async {
      await _pump(t);
      final c = t.element(_piece(0)).colors;
      expect(_surfaceDeco(t, 0).color!.a, 0, reason: '쉴 때는 바탕이 없다');

      final g = await t.startGesture(t.getCenter(_piece(0)));
      await t.pump(const Duration(milliseconds: 150));
      await t.pump(const Duration(milliseconds: 300));
      final deco = _surfaceDeco(t, 0);
      expect(deco.color, c.bgNeutralWeakPressed);
      expect(deco.borderRadius, BorderRadius.circular(PRounded.r2));
      expect(_surfaceDeco(t, 1).color!.a, 0, reason: '이웃 조각은 그대로');
      // 바탕은 누르는 자리 44(번짐 위아래 11 포함) × 조각 폭이다
      final surface = t.getRect(_surface(0));
      final piece = _pieceRect(t, 0);
      expect(surface.height, closeTo(PTouch.min, 0.01));
      expect(surface.left, piece.left);
      expect(surface.right, piece.right);
      expect(surface.center.dy, closeTo(piece.center.dy, 0.01));

      await g.up();
      await t.pumpAndSettle();
      expect(_surfaceDeco(t, 0).color!.a, 0);
      expect(_dayTaps, 1);
    });

    testWidgets('키보드로 초점이 오면 조각 안쪽에 링(r2) — Space · Enter 로 연다', (t) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      await _pump(t);
      final ring = find.byKey(const ValueKey('focus-ring'));
      expect(ring, findsNothing);

      // 날짜 조각에 초점이 올 때까지 Tab
      for (var i = 0; i < 10; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
        if (find
            .descendant(of: _piece(0), matching: ring)
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(find.descendant(of: _piece(0), matching: ring), findsOneWidget);
      final deco =
          t
                  .widget<DecoratedBox>(
                    find.descendant(of: _piece(0), matching: ring),
                  )
                  .decoration
              as BoxDecoration;
      expect(
        deco.borderRadius,
        BorderRadius.circular(PRounded.r2),
        reason: '안쪽 링',
      );
      expect(
        t.getRect(ring),
        t.getRect(_surface(0)),
        reason: '누르는 자리 상자 안쪽에 그린다',
      );

      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(_dayTaps, 1);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(find.descendant(of: _piece(1), matching: ring), findsOneWidget);
      expect(find.descendant(of: _piece(0), matching: ring), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(_timeTaps, 1);
    });

    testWidgets('손가락으로 눌러 생긴 초점에는 링이 없다', (t) async {
      await _pump(t);
      await t.tap(_piece(0));
      await t.pumpAndSettle();
      expect(_dayTaps, 1);
      expect(find.byKey(const ValueKey('focus-ring')), findsNothing);
    });

    testWidgets(
      '조각의 읽는 이름은 "날짜, …" · "시각, …" 로 따로 붙고 각자 단추다(time-picker.md #333)',
      (t) async {
        final handle = t.ensureSemantics();
        await _pump(t);
        for (final name in ['날짜, $_day', '시각, $_time']) {
          final data = t
              .getSemantics(find.bySemanticsLabel(name))
              .getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue, reason: name);
          expect(data.hasAction(SemanticsAction.tap), isTrue, reason: name);
        }
        handle.dispose();
      },
    );
  });

  group('3 큰 글자 — 번짐 · 두 줄 간격이 줄 높이를 따른다', () {
    testWidgets('100%: 번짐 11 · 두 줄 간격 22(그대로)', (t) async {
      // 다른 해 날짜 · 좁은 폭으로 시각 조각을 다음 줄로 내린다
      await _pump(t, width: 280, day: '2027년 1월 3일 (일)');
      final a = _pieceRect(t, 0);
      final b = _pieceRect(t, 1);
      expect(b.top, greaterThan(a.bottom), reason: '두 줄로 내려갔다');
      expect(b.top - a.bottom, closeTo(22, 0.01), reason: '두 줄 간격 22');
      expect(t.getRect(_surface(0)).height, closeTo(PTouch.min, 0.01));
      expect(
        t.getRect(_surface(1)).top,
        closeTo(t.getRect(_surface(0)).bottom, 0.01),
        reason: '위아래 누르는 자리가 맞닿는다',
      );
      expect(t.getRect(_pieceText(_time)).top, greaterThan(a.bottom));
    });

    testWidgets(
      '320 · 200%: 번짐 0 · 두 줄 간격 0 — 두 조각 상자가 겹치지 않고 맞닿는다, 글은 자르지 않는다',
      (t) async {
        await _pump(t, width: 320, scale: 2);
        final a = _pieceRect(t, 0);
        final b = _pieceRect(t, 1);
        expect(a.height, closeTo(PTouch.min, 0.01), reason: '줄 높이 44');
        expect(b.top, closeTo(a.bottom, 0.01), reason: '두 줄 간격 0');
        final sa = t.getRect(_surface(0));
        final sb = t.getRect(_surface(1));
        expect(sa, a, reason: '번짐 0 — 바탕이 놓인 자리 그대로');
        expect(sb.top, closeTo(sa.bottom, 0.01), reason: '맞닿는다(겹침 0)');
        // 제목 글과도 겹치지 않는다
        expect(sa.top, greaterThanOrEqualTo(t.getRect(_title).bottom - 0.01));
        for (final s in [_day, _time]) {
          final text = t.widget<Text>(_pieceText(s));
          expect(text.overflow, isNot(TextOverflow.ellipsis));
          expect(text.maxLines, isNull);
        }
        expect(t.takeException(), isNull);
      },
    );
  });
}
