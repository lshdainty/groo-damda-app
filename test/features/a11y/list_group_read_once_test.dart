// 고르기 묶음(PListRadioGroup · PListCheckGroup)도 한 번만 읽기 — QA 앱 4b 5.
// 언어 시트(ko) 제목 "언어" + 라디오 묶음 이름 "언어", 금액 가리기(en) 머리말 "Transaction type" + 체크 묶음 이름
// "Transaction type" 이 두 번 읽혔다. 바로 위 같은 글의 제목이 있으면 묶음은 이름을 따로 달지 않는다(groo-design #303,
// 웹 #762 의 aria-labelledby 와 같은 결과 — 한 번만 읽힌다).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/settings/hide_cards_repository.dart';
import 'package:groo_damda_app/core/storage/prefs_provider.dart';
import 'package:groo_damda_app/features/settings/presentation/appearance_section.dart';
import 'package:groo_damda_app/features/settings/presentation/hide_amounts_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import '../../support/hide_cards_fake.dart';
import '../../support/plain_text.dart';

/// 이름이 있는 노드의 이름 전부(트리 차례, 줄바꿈 보호 글자를 벗긴 글). 시트 제목은 경로 이름 노드(scopesRoute · namesRoute)에
/// 붙는데 `simulatedAccessibilityTraversal` 은 그 노드를 건너뛰어 제목 + 묶음 이름 두 번 읽힘을 못 본다 — 트리를 직접 돈다.
List<String> _reading(WidgetTester tester) {
  final out = <String>[];
  void visit(SemanticsNode n) {
    if (!n.isMergedIntoParent) {
      final label = plainOf(n.getSemanticsData().label);
      if (label.isNotEmpty) out.add(label);
    }
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return out;
}

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  required Locale locale,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWith((_) => SharedPreferences.getInstance()),
      hideCardsRepositoryProvider.overrideWith(
        (ref) async => OkHideCardsRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: GrooTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// 시트 열고 닫기 — 값 줄의 스켈레톤(서버 값 기다림)이 계속 움직여 settle 이 끝나지 않으니 시간만 흘린다.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('언어 시트(ko) — 제목 "언어" 는 한 번만 읽는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(
      tester,
      const AppearanceScreen(),
      locale: const Locale('ko'),
    );
    await tester.tap(findText('언어').first);
    await _settle(tester);
    final read = _reading(tester);
    expect(read.where((l) => l == '언어'), hasLength(1), reason: '$read');
    // 줄은 그대로 읽힌다
    expect(read.where((l) => l.contains('한국어')), hasLength(1), reason: '$read');
    handle.dispose();
  });

  testWidgets('표시 설정 시트 넷(en) — 시트 제목과 같은 묶음 이름을 다시 읽지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(
      tester,
      const AppearanceScreen(),
      locale: const Locale('en'),
    );
    for (final title in ['Theme', 'Language']) {
      await tester.tap(findText(title).first);
      await _settle(tester);
      final read = _reading(tester);
      expect(read.where((l) => l == title), hasLength(1), reason: '$read');
      await tester.tapAt(const Offset(10, 10));
      await _settle(tester);
    }
    handle.dispose();
  });

  testWidgets('금액 가리기(en) — 머리말 "Transaction type" 과 화면 묶음 머리말은 한 번만 읽는다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(
      tester,
      const HideAmountsScreen(),
      locale: const Locale('en'),
    );
    await tester.pumpAndSettle();
    final read = _reading(tester);
    expect(
      read.where((l) => l == 'Transaction type'),
      hasLength(1),
      reason: '$read',
    );
    // 전체 탭 — 화면마다 머리말(제목) + 그 화면 체크 묶음. 묶음이 머리말 글을 다시 이름으로 달지 않는다
    final groups = tester.widgetList<PListCheckGroup>(
      find.byType(PListCheckGroup),
    );
    expect(groups, isNotEmpty);
    final headers = tester
        .widgetList<PListHeader>(find.byType(PListHeader))
        .map((h) => h.title)
        .toSet();
    for (final g in groups) {
      expect(
        g.labelledByTitle || !headers.contains(g.semanticLabel),
        isTrue,
        reason: '"${g.semanticLabel}" 머리말이 있는데 묶음 이름을 또 단다',
      );
    }
    handle.dispose();
  });

  group('ds — labelledByTitle', () {
    Future<void> pumpDs(WidgetTester tester, Widget child) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );
      await tester.pump();
    }

    testWidgets('라디오 묶음 — 같은 글 머리말 아래면 제목을 한 번만, 이름만 있으면 묶음이 이름', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpDs(
        tester,
        Column(
          children: [
            const PListHeader(title: 'Currency'),
            PListRadioGroup<String>(
              semanticLabel: 'Currency',
              labelledByTitle: true,
              value: 'a',
              onChanged: (_) {},
              children: const [
                PListRadioItem<String>(value: 'a', title: 'KRW'),
                PListRadioItem<String>(value: 'b', title: 'USD'),
              ],
            ),
            PListRadioGroup<String>(
              semanticLabel: 'Period',
              value: 'x',
              onChanged: (_) {},
              children: const [
                PListRadioItem<String>(value: 'x', title: 'Week'),
                PListRadioItem<String>(value: 'y', title: 'Month'),
              ],
            ),
          ],
        ),
      );
      final read = _reading(tester);
      expect(read.where((l) => l == 'Currency'), hasLength(1), reason: '$read');
      // 머리말이 없는 묶음은 이름이 묶음 노드에 남는다
      expect(
        read.where((l) => l.contains('Period')),
        hasLength(1),
        reason: '$read',
      );
      handle.dispose();
    });

    testWidgets('체크 묶음 — 같은 글 머리말 아래면 제목을 한 번만', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpDs(
        tester,
        Column(
          children: [
            const PListHeader(title: 'Import options'),
            PListCheckGroup(
              semanticLabel: 'Import options',
              labelledByTitle: true,
              children: [
                PListCheckItem(title: 'Skip', checked: true, onChanged: (_) {}),
              ],
            ),
          ],
        ),
      );
      final read = _reading(tester);
      expect(
        read.where((l) => l == 'Import options'),
        hasLength(1),
        reason: '$read',
      );
      handle.dispose();
    });
  });
}
