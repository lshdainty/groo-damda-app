// Input 한 줄 — 값이 칸보다 길 때(input.md Behavior "값이 칸보다 길 때", groo-design #331).
//
// 초점이 있는 동안은 캐럿을 따라 가로로 밀리고, 초점이 빠지면 값의 처음으로 돌아가 앞자리가 보이고 끝이 잘린다. 채워진 채 열린
// 칸도 처음부터 보인다. 웹은 브라우저 input 이 blur 때 처음으로 돌아간다 — 앱은 고치기 전 초점을 빼도 밀린 자리(끝)가 남았다.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/input/p_input.dart';

const _long = '서울특별시 강남구 테헤란로 123 그루빌딩 4층';

Widget _app(Widget field) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('ko'),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 160,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field,
            // 칸 밖 — 누르면 초점이 빠진다
            const SizedBox(key: ValueKey('outside'), height: 80, width: 160),
          ],
        ),
      ),
    ),
  ),
);

RenderEditable _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

double _offset(WidgetTester tester) => _editable(tester).offset.pixels;

/// 글 전체 폭 — 칸(값 칸)보다 넓어야 시험이 뜻이 있다.
double _textWidth(RenderEditable re) {
  final tp = TextPainter(
    text: re.text,
    textDirection: TextDirection.ltr,
    textScaler: re.textScaler,
  )..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

FocusNode _focus(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode;

void main() {
  testWidgets('입력하는 동안은 캐럿(끝)을 따라 밀리고, 초점이 빠지면 처음(0)으로 돌아간다', (tester) async {
    await tester.pumpWidget(_app(const PInput(semanticLabel: '주소')));
    await tester.enterText(find.byType(EditableText), _long);
    await tester.pumpAndSettle();
    final re = _editable(tester);
    expect(_textWidth(re), greaterThan(re.size.width));
    // 끝이 보인다 — 캐럿(끝)이 칸 안
    final caret = re.getLocalRectForCaret(TextPosition(offset: _long.length));
    expect(_offset(tester), greaterThan(0));
    expect(
      caret.right - _offset(tester),
      lessThanOrEqualTo(re.size.width + 0.5),
    );

    // 칸 밖을 눌러 초점을 뺀다
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('outside'))));
    await tester.pumpAndSettle();
    expect(_focus(tester).hasFocus, isFalse);
    expect(_offset(tester), 0, reason: '초점이 빠지면 앞자리가 보인다');

    // 다시 초점을 주면 캐럿을 따라간다
    await tester.showKeyboard(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(_offset(tester), greaterThan(0));
  });

  testWidgets('채워진 채 열린 칸은 초점을 받기 전까지 처음(0)부터 보인다', (tester) async {
    await tester.pumpWidget(
      _app(const PInput(semanticLabel: '주소', initialValue: _long)),
    );
    await tester.pumpAndSettle();
    final re = _editable(tester);
    expect(_textWidth(re), greaterThan(re.size.width));
    expect(_focus(tester).hasFocus, isFalse);
    expect(_offset(tester), 0);
  });

  testWidgets('입력한 프레임 안에 초점이 빠져도(캐럿 드러내기가 아직 남았어도) 처음으로 돌아간다', (tester) async {
    await tester.pumpWidget(_app(const PInput(semanticLabel: '주소')));
    await tester.enterText(find.byType(EditableText), _long);
    // 캐럿 드러내기는 다음 프레임 뒤에 돈다 — 그 전에 초점을 뺀다
    _focus(tester).unfocus();
    await tester.pumpAndSettle();
    expect(_focus(tester).hasFocus, isFalse);
    expect(_offset(tester), 0);
  });
}
