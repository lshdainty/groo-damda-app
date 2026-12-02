// 할 일 거르기 시트 — 태그 목록 응답이 시트를 연 뒤에 와도 태그 칩을 그린다(QA 2026-12-02: 처음 열면 태그 자리가 비고,
// 다시 열어야 보였다). 시트는 태그 목록을 지켜보고, 기다리는 동안은 칩 자리에 스켈레톤(0 ~ 1초 틀만 — skeleton.md)을 둔다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/todo/application/todo_providers.dart';
import 'package:groo_damda_app/features/todo/domain/todo_ledger.dart';
import 'package:groo_damda_app/features/todo/domain/todo_tag.dart';
import 'package:groo_damda_app/features/todo/presentation/widgets/todo_filter_sheet.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/chip/p_chip.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';

const _skeleton = ValueKey('todo-filter-tags-skeleton');

Future<void> _open(
  WidgetTester tester,
  Future<List<TodoTag>> Function() tags,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [todoTagListProvider.overrideWith((ref) => tags())],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showTodoFilterSheet(
                  context,
                  initial: TodoFilterState.empty,
                  todos: const [],
                  onApply: (_) {},
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Finder _tagChip(String name) => find.widgetWithText(PChipToggle, name);

void main() {
  testWidgets('시트를 연 뒤 태그 응답이 오면 그 자리에서 칩을 그린다 — 기다리는 동안은 칩 자리 스켈레톤', (
    tester,
  ) async {
    final tags = Completer<List<TodoTag>>();
    await _open(tester, () => tags.future);

    // 기다리는 중 — 머리 글은 그대로, 칩 자리는 스켈레톤(비워 두지 않는다), 태그 칩은 아직 없다
    expect(find.byKey(_skeleton), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_skeleton),
        matching: find.byType(PSkeleton),
      ),
      findsNWidgets(3),
    );
    expect(_tagChip('QA태그'), findsNothing);
    // 칩 자리 높이 = 칩 높이(글이 와도 줄이 밀리지 않는다)
    final bone = tester.getSize(find.byType(PSkeleton).first);
    expect(bone.height, chipHeight(PChipSize.medium, TextScaler.noScaling));

    // 응답이 온다 — 시트를 다시 열지 않아도 칩이 그려지고 스켈레톤은 빠진다
    tags.complete([const TodoTag(rowId: 1, tagName: 'QA태그')]);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_skeleton), findsNothing);
    expect(_tagChip('QA태그'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('태그 목록을 못 받으면 기다림을 끝내고 할 일에 있는 이름만 그린다', (tester) async {
    await _open(tester, () async => throw Exception('net'));
    await tester.pump();
    expect(find.byKey(_skeleton), findsNothing);
    // 우선순위 칩은 그대로다
    expect(find.byType(PChipToggle), findsWidgets);
    await tester.pumpAndSettle();
  });
}
