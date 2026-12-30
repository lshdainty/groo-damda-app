// 내보내기 미리보기 줄 — 이름을 붙이는 열 · 예산 연-월 제목 · 핵심 숫자는 뒤 값 · 이름과 값은 한 덩어리(웹 ExportPreviewList 와 같다).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/checkbox/p_checkbox.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

class _Repo extends ExportRepository {
  _Repo(this.table) : super(Dio());
  final ExportPreviewTable table;

  /// 다시 받는 응답을 붙잡아 둔다
  Completer<void>? gate;

  @override
  Future<List<ExportPreviewTable>> preview(Map<String, dynamic> body) async {
    await gate?.future;
    return [table];
  }

  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async =>
      const [];
}

ExportPreviewTable _table(
  String type,
  Map<String, String> columns,
  List<List<String>> rows,
) => ExportPreviewTable(
  type: type,
  columns: [
    for (final MapEntry(:key, value: kind) in columns.entries)
      ExportPreviewColumn(key: key, kind: kind),
  ],
  rows: rows,
  totalCount: rows.length,
);

const _assetColumns = {
  'assetName': 'text',
  'type': 'assetType',
  'balance': 'text',
  'currency': 'text',
  'institution': 'text',
  'memo': 'text',
  'includedInTotal': 'boolean',
  'amountHidden': 'boolean',
};
const _budgetColumns = {
  'year': 'text',
  'month': 'text',
  'category': 'text',
  'budgetAmount': 'text',
};

Future<List<PListItem>> _open(
  WidgetTester tester,
  ExportPreviewTable table, {
  Locale locale = const Locale('ko'),
  double textScale = 1,
  Completer<void>? later,
}) async {
  final repo = _Repo(table);
  tester.view.physicalSize = const Size(375 * 3, 4000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => const ExportScreen())],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      child: MaterialApp.router(
        theme: GrooTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    findWidgetWithText(PButton, lookupAppLocalizations(locale).exportPreview),
  );
  await tester.pumpAndSettle();
  repo.gate = later;
  return [
    for (final i in tester.widgetList<PListItem>(find.byType(PListItem)))
      if (i.key is GlobalKey) i,
  ];
}

List<String> _tags(PListItem i) => switch (i.detailChild) {
  final PTagGroup g => [for (final t in g.items) plainOf(t.label)],
  _ => const [],
};

String? _value(PListItem i) => switch (i.suffix) {
  PListValue(child: final Text t) => plainOf(t.data!),
  _ => null,
};

/// 화면에 놓인 줄마다의 글(실제 줄바꿈 자리).
List<String> _lines(WidgetTester tester, Finder tagGroup) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: tagGroup, matching: find.byType(RichText)),
  );
  final text = p.text.toPlainText(includeSemanticsLabels: false);
  final lines = <double, StringBuffer>{};
  for (var i = 0; i < text.length; i++) {
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    (lines[(boxes.first.top / 2).roundToDouble()] ??= StringBuffer()).write(
      text[i],
    );
  }
  return [
    for (final l in lines.values)
      if (plainOf('$l').trim().isNotEmpty) plainOf('$l').trim(),
  ];
}

void main() {
  final ko = lookupAppLocalizations(const Locale('ko'));
  final en = lookupAppLocalizations(const Locale('en'));

  testWidgets('자산 — 잔액은 뒤 값, 예 · 아니오에 열 이름', (tester) async {
    final rows = await _open(
      tester,
      _table('asset', _assetColumns, [
        ['생활 통장', 'BANK_ACCOUNT', '-5000', 'KRW', '', '월급 통장', 'true', 'false'],
      ]),
    );
    expect(rows.single.title, '생활 통장');
    expect(_value(rows.single), '-5000');
    expect(_tags(rows.single), [
      ko.assetTypeBankAccount,
      'KRW',
      '월급 통장',
      '총자산 포함 예',
      '금액 숨김 아니오',
    ]);
  });

  testWidgets('en 자산 · 이름과 값', (tester) async {
    final rows = await _open(
      tester,
      _table('asset', _assetColumns, [
        ['Card', 'CREDIT_CARD', '-5000', 'KRW', '', '', 'true', 'false'],
      ]),
      locale: const Locale('en'),
    );
    expect(_value(rows.single), '-5000');
    expect(_tags(rows.single), [
      en.assetTypeCreditCard,
      'KRW',
      'Include in total assets Yes',
      'Amount hidden No',
    ]);
  });

  testWidgets('이름을 붙이는 열 — 웹 목록과 같다(그 밖의 글 열은 값만)', (tester) async {
    const columns = {
      'title': 'text',
      'refunded': 'boolean',
      'pinned': 'boolean',
      'allDay': 'boolean',
      'includedInTotal': 'boolean',
      'amountHidden': 'boolean',
      'sortOrder': 'text',
      'createdAt': 'text',
      'start': 'text',
      'end': 'text',
      'dueDate': 'text',
      'completedAt': 'text',
      'fee': 'text',
      'receivedAmount': 'text',
      // 이름 없이도 뜻이 보이는 값
      'date': 'text',
      'category': 'text',
      'parentCategory': 'text',
      'currency': 'text',
      'location': 'text',
      'calendar': 'text',
      'content': 'text',
    };
    final row = [
      '제목',
      for (var i = 0; i < 5; i++) 'false',
      for (var i = 0; i < columns.length - 6; i++) 'v$i',
    ];
    var rows = await _open(tester, _table('todo', columns, [row]));
    expect(_tags(rows.single), [
      '환불 아니오',
      '고정 아니오',
      '종일 아니오',
      '총자산 포함 아니오',
      '금액 숨김 아니오',
      '정렬순서 v0',
      '생성일 v1',
      '시작 v2',
      '종료 v3',
      '마감일 v4',
      '완료일 v5',
      '수수료 v6',
      '받는 금액 v7',
      for (var i = 8; i < 15; i++) 'v$i',
    ]);
    rows = await _open(
      tester,
      _table('todo', columns, [row]),
      locale: const Locale('en'),
    );
    expect(_tags(rows.single), [
      'Refunded No',
      'Pinned No',
      'All day No',
      'Include in total assets No',
      'Amount hidden No',
      'Sort order v0',
      'Created at v1',
      'Start v2',
      'End v3',
      'Due date v4',
      'Completed at v5',
      'Fee v6',
      'Received v7',
      for (var i = 8; i < 15; i++) 'v$i',
    ]);
  });

  testWidgets('예산 — 제목 연-월 · 예산액은 뒤 값 · 카테고리가 없으면 설명 없음', (tester) async {
    final hold = Completer<void>();
    final rows = await _open(
      tester,
      later: hold,
      _table('budget', _budgetColumns, [
        ['2026', '12', '식비', '600000'],
        ['2026', '1', '', '1500000'],
      ]),
    );
    expect([for (final r in rows) r.title], ['2026-12', '2026-01']);
    expect([for (final r in rows) _value(r)], ['600000', '1500000']);
    expect(_tags(rows[0]), ['식비']);
    expect(rows[1].detailChild, isNull, reason: '빈 설명 자리를 두지 않는다');

    // 가리기를 바꿔 기다리는 동안에도 설명 없는 줄은 높이가 그대로다
    final heights = [
      for (final r in rows) tester.getSize(find.byKey(r.key!)).height,
    ];
    await tester.tap(find.byType(PCheckbox));
    await tester.pump();
    final skeleton = find.byKey(const ValueKey('export-preview-skeleton-row'));
    expect([
      for (final e in skeleton.evaluate()) e.size!.height + PSpacing.x3 * 2,
    ], heights);
    expect(
      find.descendant(of: skeleton.at(1), matching: find.byType(PSkeleton)),
      findsNWidgets(2),
      reason: '설명 없는 줄은 제목 · 금액 자리만',
    );
    hold.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('첫 열은 이름 없이 제목이다', (tester) async {
    final rows = await _open(
      tester,
      _table(
        'event',
        {'start': 'text', 'title': 'text'},
        [
          ['2026-12-30', '송년회'],
        ],
      ),
    );
    expect(rows.single.title, '2026-12-30');
    expect(_tags(rows.single), ['송년회']);
  });

  testWidgets('낭독 — 이름과 값을 보통 띄어쓰기로 읽는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(
      tester,
      _table(
        'todo',
        {'title': 'text', 'dueDate': 'text', 'content': 'text'},
        [
          ['관리비 내기', '2026-12-25', '자동 이체'],
        ],
      ),
    );
    expect(
      find.bySemanticsLabel(RegExp('마감일 2026-12-25, 자동 이체')),
      findsWidgets,
    );
    handle.dispose();
  });

  group('줄바꿈(실제 글꼴)', () {
    setUpAll(loadRealFonts);

    testWidgets('이름 + 값은 한 덩어리 — 구분 뒤에서만 바뀐다', (tester) async {
      await _open(
        tester,
        _table('asset', _assetColumns, [
          [
            '생활 통장',
            'BANK_ACCOUNT',
            '1523400',
            'KRW',
            '신한은행',
            '월급 통장',
            'true',
            'false',
          ],
        ]),
      );
      expect(_lines(tester, find.byType(PTagGroup)), [
        '입출금 · KRW · 신한은행 · 월급 통장 ·',
        '총자산 포함 예 · 금액 숨김 아니오',
      ]);
    });

    testWidgets('할 일 — 완료일의 날짜와 시각도 갈라지지 않는다', (tester) async {
      await _open(
        tester,
        _table(
          'todo',
          {
            'title': 'text',
            'type': 'todoType',
            'status': 'todoStatus',
            'priority': 'todoPriority',
            'category': 'text',
            'dueDate': 'text',
            'completedAt': 'text',
          },
          [
            [
              '관리비 내기',
              'TASK',
              'COMPLETED',
              'HIGH',
              '집',
              '2026-12-25',
              '2026-12-24 21:15',
            ],
          ],
        ),
      );
      expect(_lines(tester, find.byType(PTagGroup)), [
        '할 일 · 완료 · 중요 · 집 · 마감일 2026-12-25 ·',
        '완료일 2026-12-24 21:15',
      ]);
    });

    testWidgets('덩어리가 칸보다 길 때만 안의 띄어쓰기에서 바뀐다', (tester) async {
      await _open(
        tester,
        _table(
          'todo',
          {'title': 'text', 'completedAt': 'text'},
          [
            ['관리비 내기', '2026-12-24 21:15'],
          ],
        ),
        textScale: 3,
      );
      final lines = _lines(tester, find.byType(PTagGroup));
      expect(lines.length, greaterThan(1));
      expect(lines.join(' '), '완료일 2026-12-24 21:15');
    });
  });
}
