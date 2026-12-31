// 갈 제목이 없는 화면 — [다시 시도] 가 사라져도 초점은 그 라우트 안에 남고, 뒤에 가려진 화면의 제목 · 단추로 나가지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';

import '../../support/plain_text.dart';
import '../../support/tab_to.dart';

class _Untitled extends StatefulWidget {
  const _Untitled({required this.ownScope});

  /// 실패 화면이 제 초점 범위를 가진다 — 성공하면 범위째 사라진다.
  final bool ownScope;

  @override
  State<_Untitled> createState() => _UntitledState();
}

class _UntitledState extends State<_Untitled> {
  bool _failed = true;

  @override
  Widget build(BuildContext context) {
    if (!_failed) {
      return Scaffold(
        body: Center(
          child: PButton(label: '새 단추', onPressed: () {}),
        ),
      );
    }
    final failure = Column(
      children: [
        PButton(label: '앞 단추', onPressed: () {}),
        PResultSection(
          kind: PResultKind.failure,
          title: '불러오지 못했어요',
          primaryAction: PResultAction(
            label: '다시 시도',
            onPressed: () => setState(() => _failed = false),
          ),
        ),
      ],
    );
    return Material(
      child: widget.ownScope ? FocusScope(child: failure) : failure,
    );
  }
}

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    PFocusReturn.debugReset();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final ownScope in [false, true]) {
    testWidgets('제목 없는 화면(범위째 바뀜 $ownScope) — 초점은 그 라우트 안, Tab 은 새 단추', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Builder(
            builder: (context) => Scaffold(
              appBar: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: PTopNavigation(title: '뒤 화면'),
              ),
              body: PButton(
                label: '열기',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _Untitled(ownScope: ownScope),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(findText('열기'));
      await tester.pumpAndSettle();
      await tabTo(tester, () => focusedText() == '다시 시도');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final route = ModalRoute.of(tester.element(findText('새 단추')));
      final focus = FocusManager.instance.primaryFocus!;
      expect(ModalRoute.of(focus.context!), same(route), reason: '$focus');
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final at = FocusManager.instance.primaryFocus!;
        expect(focusedText(), isNot('뒤 화면'));
        expect(focusedText(), isNot('열기'), reason: '$at');
      }
    });
  }
}
