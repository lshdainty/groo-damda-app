// 데이터 내보내기 · 가져오기 — I-05 39 ~ 53 (앱).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_screen.dart';
import 'package:groo_damda_app/features/import/data/import_repository.dart';
import 'package:groo_damda_app/features/import/presentation/import_view.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/attachment_input/p_attachment_input.dart';
import 'package:groo_damda_app/shared/ds/badge/p_badge.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/checkbox/p_checkbox.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/progress_circle/p_progress_circle.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/select_box/p_select_box.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/widgets/p_busy_scrim.dart';
import 'package:intl/intl.dart' show Intl;
import '../../support/plain_text.dart';

final _l = lookupAppLocalizations(const Locale('ko'));

/// keepAll 이 끼우는 보이지 않는 글자(U+2060)를 빼고 찾는다.
Finder _t(String part) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      plainOf(w.data ?? w.textSpan!.toPlainText()) == plainOf(part),
);

class _ExportRepo extends ExportRepository {
  _ExportRepo({
    this.fail = false,
    this.tables,
    this.stall = false,
    this.previewFail = false,
  }) : super(Dio());
  final bool fail;
  bool previewFail;
  final bool stall;
  final List<ExportPreviewTable>? tables;
  int downloads = 0;
  int previews = 0;
  final List<Object?> previewMasks = [];
  Completer<void>? gate;

  /// 이 요청의 응답을 붙잡아 둔다 — 응답이 거꾸로 오는 경우를 만든다
  Completer<void>? previewGate;
  List<ExportPreviewTable> Function(bool mask)? tablesFor;

  @override
  Future<List<ExportPreviewTable>> preview(Map<String, dynamic> body) async {
    previews++;
    previewMasks.add(body['mask']);
    final g = previewGate;
    if (g != null) await g.future;
    if (previewFail) throw ApiException(code: 'X', message: 'server raw');
    return tablesFor?.call(body['mask'] == true) ?? tables ?? const [];
  }

  @override
  Future<File> download({
    required Map<String, dynamic> body,
    required String filename,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    downloads++;
    if (stall) throw const ExportStalledException();
    throw ApiException(code: 'X', message: 'server raw');
  }

  @override
  Future<List<ExportTypeCount>> counts(Map<String, dynamic> body) async {
    await gate?.future;
    if (fail) throw ApiException(code: 'X', message: 'x');
    return const [
      ExportTypeCount(type: 'expense', count: 123456),
      ExportTypeCount(type: 'asset', count: 3),
    ];
  }
}

class _ImportRepo extends ImportRepository {
  _ImportRepo() : super(Dio());
  Completer<ImportExecuteResult>? execGate;
  ImportExecuteResult? result;

  /// 미리보기 줄 — 주지 않으면 중복 줄 + 날짜 오류 줄
  List<ImportPreviewRow>? preview;

  @override
  Future<ImportAnalyzeResult> analyze(File file, String source) async =>
      preview != null
      ? ImportAnalyzeResult(
          fileName: 'sample.csv',
          totalRows: preview!.length,
          validRows: preview!.where((r) => r.error == null).length,
          duplicateCount: preview!.where((r) => r.duplicate).length,
          columns: const [
            ImportColumn(index: 0, name: '일자'),
            ImportColumn(index: 1, name: '금액'),
          ],
          suggestedMapping: const {'DATE': 0, 'AMOUNT': 1},
          preview: preview!,
          blockedParents: const [],
        )
      : const ImportAnalyzeResult(
          fileName: 'sample.csv',
          totalRows: 12,
          validRows: 10,
          duplicateCount: 2,
          columns: [
            ImportColumn(index: 0, name: '일자'),
            ImportColumn(index: 1, name: '금액'),
          ],
          suggestedMapping: {'DATE': 0, 'AMOUNT': 1},
          preview: [
            ImportPreviewRow(
              lineNo: 1,
              date: '2026-10-01',
              type: 'EXPENSE',
              amount: 12000,
              category: '식비',
              memo: '점심',
              duplicate: true,
            ),
            ImportPreviewRow(lineNo: 2, error: '날짜 형식', duplicate: false),
          ],
          blockedParents: [],
        );

  @override
  Future<ImportExecuteResult> execute(
    File file, {
    required String source,
    required Map<String, int> mapping,
    required bool dupSkip,
    required bool autoCat,
  }) => result != null ? Future.value(result!) : execGate!.future;
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List overrides = const [],
  bool dark = false,
  double textScale = 1,
  double height = 2400,
  Locale locale = const Locale('ko'),
}) async {
  tester.view.physicalSize = Size(360 * 3, height * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => home),
      GoRoute(
        path: '/expense',
        builder: (_, _) => const Scaffold(body: Text('EXPENSE')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides],
      child: MaterialApp.router(
        theme: dark ? GrooTheme.dark() : GrooTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  // 기간 고르기의 날짜 글 — 구간에 올해가 아닌 날이 하나라도 있으면 양쪽에 모두 연도(date-picker.md "칸에 들어가는 값").
  // 1월에 보는 "최근 3개월" 은 늘 해를 걸친다.
  for (final (locale, now, want) in [
    ('ko', DateTime(2027, 1, 15), '2026년 11월 1일~2027년 1월 31일'),
    ('en', DateTime(2027, 1, 15), 'Nov 1, 2026–Jan 31, 2027'),
    ('ko', DateTime(2026, 12, 31), '10월 1일~12월 31일'),
    ('en', DateTime(2026, 12, 31), 'Oct 1–Dec 31'),
  ]) {
    testWidgets('기간 고르기 "최근 3개월" — $locale · ${now.year}년 ${now.month}월에 봄', (
      tester,
    ) async {
      formatNow = () => now;
      addTearDown(() => formatNow = DateTime.now);
      Intl.defaultLocale = locale;
      addTearDown(() => Intl.defaultLocale = null);
      await _pump(
        tester,
        const ExportScreen(),
        locale: Locale(locale),
        overrides: [
          clockProvider.overrideWithValue(() => now),
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      final box = tester
          .widgetList<PRadioSelectBox<String>>(
            find.byType(PRadioSelectBox<String>),
          )
          .firstWhere((b) => b.value == 'LAST_3_MONTHS');
      expect(box.description, want);
    });
  }

  group('내보내기 기간 계산 — 서버 PeriodResolver 와 같은 값', () {
    test('THIS_YEAR = 1/1 ~ 12/31 — 연초 · 연중 · 연말, 파일명도 같은 범위', () {
      for (final now in [
        DateTime(2026, 1, 1),
        DateTime(2026, 11, 7),
        DateTime(2026, 12, 31),
      ]) {
        final r = resolveExportRange('THIS_YEAR', now);
        expect(r.start, '2026-01-01', reason: '$now');
        expect(r.end, '2026-12-31', reason: '$now');
      }
      final r = resolveExportRange('THIS_YEAR', DateTime(2026, 11, 7));
      expect(
        buildExportFilename('CSV', ['EXPENSE'], r),
        'porest-expense-2026-01-01_2026-12-31.csv',
      );
      expect(
        buildExportFilename('CSV', ['EXPENSE', 'ASSET'], r),
        'groo-export-2026-01-01_2026-12-31.zip',
      );
    });
    test('1월의 LAST_MONTH 는 해를 넘겨 전년 12월 · LAST_3_MONTHS 도', () {
      final now = DateTime(2026, 1, 15);
      expect(resolveExportRange('LAST_MONTH', now), (
        start: '2025-12-01',
        end: '2025-12-31',
      ));
      expect(resolveExportRange('LAST_3_MONTHS', now), (
        start: '2025-11-01',
        end: '2026-01-31',
      ));
    });
    test('CUSTOM 은 고른 날 그대로, 안 골랐으면 빈 값', () {
      final now = DateTime(2026, 11, 7);
      expect(
        resolveExportRange(
          'CUSTOM',
          now,
          customFrom: DateTime(2026, 3, 5),
          customTo: DateTime(2026, 4, 9),
        ),
        (start: '2026-03-05', end: '2026-04-09'),
      );
      expect(resolveExportRange('CUSTOM', now), (start: '', end: ''));
    });
    test('다른 기간은 그대로', () {
      final now = DateTime(2026, 11, 7);
      expect(resolveExportRange('THIS_MONTH', now), (
        start: '2026-11-01',
        end: '2026-11-30',
      ));
      expect(resolveExportRange('LAST_3_MONTHS', now), (
        start: '2026-09-01',
        end: '2026-11-30',
      ));
    });
  });

  group('내보내기', () {
    testWidgets('기간 "올해" — 1월 1일부터 12월 31일까지(서버 THIS_YEAR 와 같다)', (
      tester,
    ) async {
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      await tester.pumpAndSettle();
      final group = tester.widget<PRadioSelectBoxGroup<String>>(
        find.byType(PRadioSelectBoxGroup<String>, skipOffstage: false).first,
      );
      final year = group.children.cast<PRadioSelectBox<String>>().firstWhere(
        (b) => b.value == 'THIS_YEAR',
      );
      expect(year.description, '1월 1일~12월 31일');
    });

    testWidgets('머리 · 탭 · 기간 1열 · 형식 1열 · 마스크 Checkbox · 바닥 짝', (tester) async {
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.byType(PTopNavigation), findsOneWidget);
      final tabs = tester.widget<PTabs<String>>(find.byType(PTabs<String>));
      expect(tabs.layout, PTabsLayout.fill);
      expect(tabs.semanticLabel, _l.exportTabsLabel);
      expect(tabs.items.map((e) => e.label), [_l.exportTab, _l.importTab]);

      // 기간 5 · 형식 3 — 모두 1열(Q5 5B)
      final groups = tester
          .widgetList<PRadioSelectBoxGroup<String>>(
            find.byType(PRadioSelectBoxGroup<String>, skipOffstage: false),
          )
          .toList();
      expect(groups, hasLength(2));
      expect(groups.every((g) => g.columns == 1), isTrue);
      expect(groups[0].children, hasLength(5));
      expect(groups[1].children, hasLength(3));

      // 기간 표기 — 스펙 Date Picker "9월 28일~10월 6일"(물결표를 앞뒤에 붙여 쓴다)
      final desc = groups[0].children
          .cast<PRadioSelectBox<String>>()
          .map((b) => b.description!)
          .where((d) => d.contains('~'))
          .toList();
      expect(desc, hasLength(4));
      expect(desc.any((d) => d.contains(' — ')), isFalse);
      // 탭 바로 아래 첫 구역 머리까지 위 24 + 머리 위 8
      final tabsBottom = tester.getRect(find.byType(PTabs<String>)).bottom;
      final headTop = tester.getRect(_t(_l.exportPeriodTitle).first).top;
      expect(headTop - tabsBottom, greaterThanOrEqualTo(PSpacing.x6));

      // 민감 정보 가리기 = ds Checkbox
      expect(find.byType(PCheckbox), findsOneWidget);

      // 바닥: [미리보기] neutralWeak · [내보내기] neutralSolid, 둘 다 large
      final b = tester.widgetList<PButton>(find.byType(PButton)).toList();
      final preview = b.firstWhere((x) => x.label == _l.exportPreview);
      final run = b.firstWhere((x) => x.label == _l.exportRun);
      expect(preview.variant, PButtonVariant.neutralWeak);
      expect(run.variant, PButtonVariant.neutralSolid);
      expect(preview.size, PButtonSize.large);
      expect(run.size, PButtonSize.large);
      expect(tester.takeException(), isNull);
    });

    testWidgets('데이터 종류 — 부모 "모두"의 세 상태 · 개수 값', (tester) async {
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      await tester.pumpAndSettle();
      PListCheckItem parent() =>
          tester.widgetList<PListCheckItem>(find.byType(PListCheckItem)).first;
      // 처음 3개 고름 → 일부(null)
      expect(parent().checked, isNull);
      expect(parent().markPosition, PListMarkPosition.suffix);
      await tester.tap(_t(_l.exportSelectAll));
      await tester.pump();
      expect(parent().checked, isTrue);
      await tester.tap(_t(_l.exportSelectAll));
      await tester.pump();
      expect(parent().checked, isFalse);
      // 개수 6자리
      expect(_t(_l.exportCount(123456)), findsOneWidget);
    });

    testWidgets(
      '종류 줄 — 앞 아이콘 22(타일 아님) · 줄 누르면 체크 · 불러오는 중 Skeleton · 설명 한 번',
      (tester) async {
        final gate = Completer<void>();
        final repo = _ExportRepo()..gate = gate;
        await _pump(
          tester,
          const ExportScreen(),
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pump();
        // 불러오는 중 — 값 자리가 글 자리 Skeleton(t5 줄 높이, 폭 x10)
        final sk = tester
            .widgetList<PSkeleton>(find.byType(PSkeleton))
            .toList();
        expect(sk, hasLength(7));
        expect(sk.first.width, PSpacing.x10);
        expect(
          sk.first.height,
          PTypography.t5.fontSize! * PTypography.t5.height!,
        );
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.byType(PSkeleton), findsNothing);

        final rows = tester
            .widgetList<PListCheckItem>(find.byType(PListCheckItem))
            .toList();
        expect(rows, hasLength(8)); // 모두 + 7종
        for (final r in rows.skip(1)) {
          expect(r.prefix, isA<Icon>(), reason: '앞은 맨 아이콘 — 40 타일이 아니다');
          expect(r.markPosition, PListMarkPosition.suffix);
        }
        expect(find.byType(PListTile), findsNothing);
        // 줄 전체가 누르는 자리 — 제목을 눌러도 체크가 바뀐다(처음 거래 내역은 골라져 있다)
        expect(rows[1].checked, isTrue);
        await tester.tap(_t(_l.exportTypeExpense));
        await tester.pump();
        expect(
          tester
              .widgetList<PListCheckItem>(find.byType(PListCheckItem))
              .toList()[1]
              .checked,
          isFalse,
        );
        // 아무것도 안 골라도 같은 설명 글이 두 번 나오지 않는다
        await tester.tap(_t(_l.exportSelectAll)); // 일부 → 모두
        await tester.tap(_t(_l.exportSelectAll)); // 모두 → 없음
        await tester.pump();
        expect(_t(_l.exportTypesDesc), findsOneWidget);
      },
    );

    testWidgets('바닥 짝 — 안전 영역 위, 아래 24', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34 * 3);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34 * 3);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(findWidgetWithText(PButton, _l.exportRun));
      expect(rect.bottom, 2400 - 34 - 24);
    });

    testWidgets('미리보기 — 금액 열은 뒤 값(R13) · 빈 표는 Result Section', (tester) async {
      final repo = _ExportRepo(
        tables: const [
          ExportPreviewTable(
            type: 'expense',
            columns: [
              ExportPreviewColumn(key: 'date', kind: 'text'),
              ExportPreviewColumn(key: 'description', kind: 'text'),
              ExportPreviewColumn(key: 'amount', kind: 'text'),
            ],
            rows: [
              ['2026-10-01', '점심', '12,000'],
            ],
            totalCount: 1,
          ),
          ExportPreviewTable(
            type: 'memo',
            columns: [ExportPreviewColumn(key: 'title', kind: 'text')],
            rows: [],
            totalCount: 0,
          ),
        ],
      );
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      final item = tester
          .widgetList<PListItem>(find.byType(PListItem))
          .firstWhere((i) => i.title == '2026-10-01');
      expect(item.suffix, isA<PListValue>(), reason: '금액은 줄 뒤 값');
      // 메모 탭 — 빈 표
      await tester.tap(
        find.descendant(
          of: find.byType(PTabs<String>).last,
          matching: _t('메모'),
        ),
      );
      await tester.pumpAndSettle();
      // 바닥 글 = 한 키 · 선택한 종류 수(3) · 합계(표 totalCount 합 1)
      expect(
        findText(_l.exportPreviewFooter(1, 3, 123459)),
        findsNothing,
        reason: '빈 표 탭에서는 그 탭의 행 수(0)',
      );
      // 합계 = 고른 종류(거래 내역 · 자산 · 예산)의 건수 합 — 예산은 건수가 없어 0, 미리보기 표 건수(1)가 아니다
      expect(findText(_l.exportPreviewFooter(0, 3, 123459)), findsOneWidget);
      final res = tester.widget<PResultSection>(find.byType(PResultSection));
      expect(res.kind, PResultKind.empty);
      expect(res.size, PResultSize.medium);
    });

    testWidgets('en 미리보기 — 탭 이름 · 셀 값은 키를 번역하고 한글이 없다', (tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      final hangul = RegExp('[ㄱ-ㆎ가-힣]');
      final repo = _ExportRepo(
        tables: const [
          ExportPreviewTable(
            type: 'expense',
            columns: [
              ExportPreviewColumn(key: 'date', kind: 'text'),
              ExportPreviewColumn(key: 'type', kind: 'expenseType'),
              ExportPreviewColumn(key: 'amount', kind: 'text'),
              ExportPreviewColumn(key: 'paymentMethod', kind: 'paymentMethod'),
              ExportPreviewColumn(key: 'refunded', kind: 'boolean'),
              ExportPreviewColumn(key: 'fee', kind: 'text'),
              ExportPreviewColumn(key: 'receivedAmount', kind: 'text'),
            ],
            rows: [
              ['2026-12-01 09:00', 'EXPENSE', '12000', 'CARD', 'false', '', ''],
              [
                '2026-12-02 10:00',
                'TRANSFER',
                '1300000',
                '',
                '',
                '500',
                '1000',
              ],
            ],
            totalCount: 2,
          ),
          ExportPreviewTable(
            type: 'asset',
            columns: [
              ExportPreviewColumn(key: 'assetName', kind: 'text'),
              ExportPreviewColumn(key: 'type', kind: 'assetType'),
              ExportPreviewColumn(key: 'balance', kind: 'text'),
              ExportPreviewColumn(key: 'includedInTotal', kind: 'boolean'),
              ExportPreviewColumn(key: 'amountHidden', kind: 'boolean'),
            ],
            rows: [
              ['Card', 'CREDIT_CARD', '-5000', 'true', 'false'],
            ],
            totalCount: 1,
          ),
        ],
      );
      await _pump(
        tester,
        const ExportScreen(),
        locale: const Locale('en'),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, en.exportPreview));
      await tester.pumpAndSettle();
      final tabs = tester.widget<PTabs<String>>(
        find.byType(PTabs<String>).last,
      );
      final labels = [for (final t in tabs.items) t.label];
      expect(labels, [en.exportTypeExpense, en.exportTypeAsset]);
      expect(labels.join(' '), isNot(contains(hangul)));
      // 금액은 열 키(amount)로 찾는다 — 거래 줄 뒤 값
      final item = tester
          .widgetList<PListItem>(find.byType(PListItem))
          .firstWhere((i) => i.title == '2026-12-01 09:00');
      expect(item.suffix, isA<PListValue>());
      List<String> tagsOf(PListItem i) => [
        for (final t in (i.detailChild! as PTagGroup).items) plainOf(t.label),
      ];
      // 셀 — 유형 · 결제수단 · 예/아니오는 키를 번역(다른 화면과 같은 이름)
      expect(tagsOf(item), [en.expTypeExpense, en.expPayCard, 'Refunded No']);
      expect(tagsOf(item).join(' '), isNot(contains(hangul)));
      // 이체 줄 — 수수료 · 받는 금액은 이체 화면과 같은 이름을 붙인다(빈 칸은 태그 없음)
      final transfer = tester
          .widgetList<PListItem>(find.byType(PListItem))
          .firstWhere((i) => i.title == '2026-12-02 10:00');
      expect(tagsOf(transfer), [
        en.expTypeTransfer,
        '${en.transferFeePrefix} 500',
        en.transferReceivedTag('1000'),
      ]);
      expect(tagsOf(transfer).join(' '), isNot(contains(hangul)));
      // 자산 탭 — 금액 숨김(amountHidden) 열을 금액으로 잘못 잡지 않는다(머리 글에 '금액' 이 든 열)
      await tester.tap(
        find.descendant(
          of: find.byType(PTabs<String>).last,
          matching: _t(en.exportTypeAsset),
        ),
      );
      await tester.pumpAndSettle();
      final asset = tester
          .widgetList<PListItem>(find.byType(PListItem))
          .firstWhere((i) => i.title == 'Card');
      expect(asset.suffix, isA<PListValue>(), reason: '잔액은 줄 뒤 값');
      expect(tagsOf(asset), [
        en.assetTypeCreditCard,
        'Include in total assets Yes',
        'Amount hidden No',
      ]);
    });

    testWidgets('바닥 글 합계 — 고른 종류가 비면 0, 미리보기 표 건수가 아니다', (tester) async {
      final repo = _ExportRepo(
        tables: const [
          ExportPreviewTable(
            type: 'budget',
            columns: [ExportPreviewColumn(key: 'categoryName', kind: 'text')],
            rows: [
              ['식비'],
            ],
            totalCount: 99,
          ),
        ],
      );
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      // 거래 내역 · 자산을 풀어 건수가 없는 예산(빈 종류) 하나만 남긴다
      await tester.tap(_t(_l.exportTypeExpense));
      await tester.tap(_t(_l.exportTypeAsset));
      await tester.pump();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      expect(findText(_l.exportPreviewFooter(1, 1, 0)), findsOneWidget);
      expect(findText(_l.exportPreviewFooter(1, 1, 99)), findsNothing);
    });

    // QA 12-30 3 — 가리기를 켜면 미리보기도 파일과 똑같이 가린다(서버가 같은 표 경로로 가린다)
    List<ExportPreviewTable> amountTable(String v) => [
      ExportPreviewTable(
        type: 'expense',
        columns: const [
          ExportPreviewColumn(key: 'date', kind: 'text'),
          ExportPreviewColumn(key: 'amount', kind: 'text'),
        ],
        rows: [
          ['2026-12-01 09:00', v],
        ],
        totalCount: 1,
      ),
    ];

    testWidgets('미리보기 요청에 가리기 값을 함께 보낸다', (tester) async {
      final repo = _ExportRepo()..tablesFor = (m) => amountTable('1');
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      expect(repo.previewMasks.first, false);
      expect(repo.previewMasks.last, true);
    });

    testWidgets('미리보기가 떠 있을 때 가리기를 켜고 끄면 다시 받아 그 값으로 보인다', (tester) async {
      final repo = _ExportRepo()
        ..tablesFor = (m) => amountTable(m ? '****' : '12000');
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      // 미리보기를 안 띄웠으면 가리기만 바꾸고 요청하지 않는다
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      expect(repo.previews, 0);
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      expect(findText('****'), findsOneWidget);
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      expect(repo.previewMasks, [true, false]);
      expect(findText('****'), findsNothing);
      expect(findText('12000'), findsOneWidget);
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      expect(repo.previewMasks, [true, false, true]);
      expect(findText('****'), findsOneWidget);
    });

    testWidgets('가리기를 빨리 두 번 바꾸면 늦게 온 앞 응답이 뒤 응답을 덮지 않는다', (tester) async {
      final repo = _ExportRepo()
        ..tablesFor = (m) => amountTable(m ? '****' : '12000');
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      // 앞 요청(켬)은 붙잡아 두고, 뒤 요청(끔)이 먼저 끝난다
      final hold = Completer<void>();
      repo.previewGate = hold;
      await tester.tap(find.byType(PCheckbox));
      await tester.pump();
      repo.previewGate = null;
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      hold.complete();
      await tester.pumpAndSettle();
      expect(findText('12000'), findsOneWidget);
      expect(findText('****'), findsNothing);
    });

    // QA 12-30 3 이어 — 가리기를 바꾸는 순간 옛 값을 지우고 같은 자리에서 목록 줄 스켈레톤으로 기다린다(디자인시스템 판정 ·
    // skeleton.md "다른 내용을 받을 때"). 제목 · 탭 · 바닥 글은 그대로, 0 ~ 1초는 보이지 않게(높이 유지) → 1초부터 보인다
    group('가리기를 바꿔 다시 받는 동안', () {
      List<ExportPreviewTable> twoTables(String a, String b, String c) => [
        ExportPreviewTable(
          type: 'expense',
          columns: const [
            ExportPreviewColumn(key: 'date', kind: 'text'),
            ExportPreviewColumn(key: 'amount', kind: 'text'),
          ],
          rows: [
            ['2026-12-01 09:00', a],
            ['2026-12-02 09:00', b],
          ],
          totalCount: 2,
        ),
        ExportPreviewTable(
          type: 'asset',
          columns: const [
            ExportPreviewColumn(key: 'name', kind: 'text'),
            ExportPreviewColumn(key: 'balance', kind: 'text'),
          ],
          rows: [
            ['생활비 통장', c],
          ],
          totalCount: 1,
        ),
      ];
      final skeletonRow = find.byKey(
        const ValueKey('export-preview-skeleton-row'),
      );
      final oldValue = RegExp(r'12,?000|34,?000|5,?000,?000|2026-12-0|생활비');
      Visibility regionVisibility(WidgetTester tester) =>
          tester.widget<Visibility>(
            find
                .descendant(
                  of: find.byType(PLoadingRegion),
                  matching: find.byType(Visibility),
                )
                .first,
          );
      final assetTab = find.descendant(
        of: find.byWidgetPredicate((w) => w is PTabs),
        matching: findText(_l.exportTypeAsset),
      );

      Future<_ExportRepo> open(WidgetTester tester, {bool mask = false}) async {
        final repo = _ExportRepo()
          ..tablesFor = (m) => m
              ? twoTables('****', '****', '****')
              : twoTables('12000', '34000', '5000000');
        await _pump(
          tester,
          const ExportScreen(),
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
        if (mask) {
          await tester.tap(find.byType(PCheckbox));
          await tester.pumpAndSettle();
        }
        await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
        await tester.pumpAndSettle();
        return repo;
      }

      testWidgets('켠 직후 목록 · 숨은 탭 · 낭독 어디에도 옛 값이 없고, 제목 · 탭 · 바닥 글은 그대로다', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final repo = await open(tester);
        expect(findTextContaining('12000', findRichText: true), findsWidgets);
        final hold = Completer<void>();
        repo.previewGate = hold;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        expect(findTextContaining(oldValue, findRichText: true), findsNothing);
        expect(find.bySemanticsLabel(oldValue), findsNothing);
        expect(findText(_l.exportPreviewFooter(2, 3, 123459)), findsOneWidget);
        expect(assetTab, findsOneWidget);
        // 0 ~ 1초 — 지금 줄 수(2)만큼, 보이지 않게(높이는 지킨다)
        expect(skeletonRow, findsNWidgets(2));
        expect(regionVisibility(tester).visible, false);
        // 숨어 있던 탭도 옛 값 없이 그 줄 수(1)로 기다린다
        await tester.tap(assetTab);
        await tester.pump();
        expect(skeletonRow, findsOneWidget);
        expect(findTextContaining(oldValue, findRichText: true), findsNothing);
        expect(find.bySemanticsLabel(oldValue), findsNothing);
        hold.complete();
        await tester.pumpAndSettle();
        expect(skeletonRow, findsNothing);
        expect(findTextContaining('****', findRichText: true), findsWidgets);
        semantics.dispose();
      });

      testWidgets('1초부터 같은 줄 수의 스켈레톤이 보이고, 응답이 오면 새 값', (tester) async {
        final repo = await open(tester);
        final hold = Completer<void>();
        repo.previewGate = hold;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1100));
        expect(skeletonRow, findsNWidgets(2));
        expect(regionVisibility(tester).visible, true);
        hold.complete();
        await tester.pumpAndSettle();
        expect(skeletonRow, findsNothing);
        expect(findTextContaining('****', findRichText: true), findsWidgets);
        expect(
          findTextContaining(RegExp(r'12,?000'), findRichText: true),
          findsNothing,
        );
      });

      testWidgets('끌 때도 같다 — 가린 값도 그 순간 지운다', (tester) async {
        final repo = await open(tester, mask: true);
        expect(findTextContaining('****', findRichText: true), findsWidgets);
        final hold = Completer<void>();
        repo.previewGate = hold;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        expect(findTextContaining('****', findRichText: true), findsNothing);
        expect(skeletonRow, findsNWidgets(2));
        hold.complete();
        await tester.pumpAndSettle();
        expect(findTextContaining('12000', findRichText: true), findsWidgets);
      });

      testWidgets('다시 받다 실패하면 실패 글 + [다시 시도], 옛 값은 남지 않는다', (tester) async {
        final repo = await open(tester);
        final hold = Completer<void>();
        repo.previewGate = hold;
        repo.previewFail = true;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        hold.complete();
        await tester.pumpAndSettle();
        expect(_t(_l.exportPreviewFailed), findsOneWidget);
        expect(findTextContaining(oldValue, findRichText: true), findsNothing);
        expect(skeletonRow, findsNothing);
      });

      testWidgets('처음 받는 중에 가리기를 바꾸면 바뀐 값으로 다시 받는다', (tester) async {
        final repo = _ExportRepo()
          ..tablesFor = (m) => m
              ? twoTables('****', '****', '****')
              : twoTables('12000', '34000', '5000000');
        await _pump(
          tester,
          const ExportScreen(),
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
        final hold = Completer<void>();
        repo.previewGate = hold;
        await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
        await tester.pump();
        repo.previewGate = null;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        expect(repo.previewMasks, [false, true]);
        hold.complete();
        await tester.pumpAndSettle();
        expect(findTextContaining('****', findRichText: true), findsWidgets);
        expect(
          findTextContaining(
            RegExp(r'12,?000|34,?000|5,?000,?000'),
            findRichText: true,
          ),
          findsNothing,
        );
      });

      // 줄 높이 유지(디자인시스템 판정, skeleton.md 시간표 · "다른 내용을 받을 때") — 두 줄 설명 · 한 줄 설명 · 설명 없는 줄
      List<ExportPreviewTable> mixedRows(bool m) => [
        ExportPreviewTable(
          type: 'expense',
          columns: const [
            ExportPreviewColumn(key: 'date', kind: 'text'),
            ExportPreviewColumn(key: 'asset', kind: 'text'),
            ExportPreviewColumn(key: 'description', kind: 'text'),
            ExportPreviewColumn(key: 'amount', kind: 'text'),
          ],
          rows: [
            [
              '2026-12-01 09:00',
              '월급통장 → 달러통장',
              '연말 여행 준비로 미리 바꿔 둔 달러 환전',
              m ? '****' : '1300000',
            ],
            ['2026-12-02 09:00', '생활카드', '저녁', m ? '****' : '45000'],
            ['2026-12-03 09:00', '', '', m ? '****' : '3200000'],
          ],
          totalCount: 3,
        ),
      ];
      final footer = findText(_l.exportPreviewFooter(3, 3, 123459));

      Future<_ExportRepo> openMixed(
        WidgetTester tester, {
        double textScale = 1,
      }) async {
        final repo = _ExportRepo()..tablesFor = mixedRows;
        await _pump(
          tester,
          const ExportScreen(),
          textScale: textScale,
          height: 4000,
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
        await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
        await tester.pumpAndSettle();
        return repo;
      }

      for (final scale in [1.0, 1.5]) {
        testWidgets('두 줄 설명이 있어도 기다리는 동안 바닥 글이 움직이지 않는다 — 글자 $scale배', (
          tester,
        ) async {
          final repo = await openMixed(tester, textScale: scale);
          final rows = find.byWidgetPredicate(
            (w) => w is PListItem && w.title.startsWith('2026-12-0'),
          );
          expect(
            tester.getSize(rows.at(0)).height,
            greaterThan(tester.getSize(rows.at(1)).height),
            reason: '첫 줄은 설명이 두 줄로 접힌다',
          );
          final before = tester.getTopLeft(footer).dy;
          final hold = Completer<void>();
          repo.previewGate = hold;
          await tester.tap(find.byType(PCheckbox));
          await tester.pump();
          expect(skeletonRow, findsNWidgets(3));
          expect(tester.getTopLeft(footer).dy, moreOrLessEquals(before));
          await tester.pump(const Duration(milliseconds: 1100));
          expect(regionVisibility(tester).visible, true);
          expect(tester.getTopLeft(footer).dy, moreOrLessEquals(before));
          // 기다리는 중에 한 번 더 바꿔도 잰 값을 지킨다
          await tester.tap(find.byType(PCheckbox));
          await tester.pump();
          expect(tester.getTopLeft(footer).dy, moreOrLessEquals(before));
          hold.complete();
          await tester.pumpAndSettle();
        });
      }

      testWidgets('기다리는 중에 화면 폭이 바뀌면 잰 높이를 버린다', (tester) async {
        final repo = await openMixed(tester);
        final hold = Completer<void>();
        repo.previewGate = hold;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        final measured = tester.getSize(skeletonRow.first).height;
        tester.view.physicalSize = const Size(420 * 3, 4000 * 3);
        await tester.pump();
        expect(tester.getSize(skeletonRow.first).height, lessThan(measured));
        hold.complete();
        await tester.pumpAndSettle();
      });
    });

    testWidgets('미리보기 줄의 설명은 t3(13/18) — list.md Detail', (tester) async {
      final repo = _ExportRepo()
        ..tablesFor = (_) => const [
          ExportPreviewTable(
            type: 'expense',
            columns: [
              ExportPreviewColumn(key: 'date', kind: 'text'),
              ExportPreviewColumn(key: 'asset', kind: 'text'),
            ],
            rows: [
              ['2026-12-01 09:00', '생활카드'],
            ],
            totalCount: 1,
          ),
        ];
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PTagGroup>(find.byType(PTagGroup)).size,
        PTagGroupSize.t3,
      );
    });

    testWidgets('미리보기 실패 — 고정 글 + [다시 시도] · 서버 글 없음', (tester) async {
      final repo = _ExportRepo(previewFail: true);
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      expect(_l.exportPreviewFailed, '미리보기를 불러오지 못했어요.');
      expect(_t(_l.exportPreviewFailed), findsOneWidget);
      expect(findTextContaining('server raw'), findsNothing);
      await tester.tap(_t(_l.actionRetry));
      await tester.pumpAndSettle();
      expect(repo.previews, 2);
    });

    for (final stall in [true, false]) {
      testWidgets('내보내기 ${stall ? "멈춤" : "실패"} — 오류 띠 + [다시 시도]', (
        tester,
      ) async {
        final repo = _ExportRepo(stall: stall);
        await _pump(
          tester,
          const ExportScreen(),
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
        await tester.tap(findWidgetWithText(PButton, _l.exportRun));
        await tester.pumpAndSettle();
        expect(repo.downloads, 1);
        expect(_t(stall ? _l.exportStalled : _l.exportFailed), findsOneWidget);
        // 서버 글은 그대로 내지 않는다
        expect(findText('server raw'), findsNothing);
        await tester.tap(_t(_l.actionRetry));
        await tester.pumpAndSettle();
        expect(repo.downloads, 2);
      });
    }

    testWidgets('개수 실패 — 값 자리 비우고 묶음 아래 오류 글 + 다시 시도', (tester) async {
      await _pump(
        tester,
        const ExportScreen(),
        overrides: [
          exportRepositoryProvider.overrideWith(
            (ref) async => _ExportRepo(fail: true),
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(findText(keepAll(_l.exportCountsFailed)), findsOneWidget);
      expect(findText(_l.actionRetry), findsOneWidget);
      expect(findText('…'), findsNothing);
    });

    testWidgets('글자 200% · 다크 — 오류 없이 그려진다', (tester) async {
      await _pump(
        tester,
        const ExportScreen(),
        dark: true,
        textScale: 2,
        overrides: [
          exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
        ],
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  // QA 5차 관찰(2026-12-20) · 웹 #777 대응 — 가져오기 탭을 볼 때도 상단 바 제목이 "데이터 내보내기" 였다.
  // 머리 제목(= 낭독 머리말)은 탭을 따라간다: 가져오기 탭이면 "데이터 가져오기", 내보내기 탭은 그대로.
  // QA 12-30 19 — 폰 높이에서 맨 위에 있을 때 [미리보기] 를 누르면 결과가 화면 아래 그대로였다. 목록이 아직 만들지 않은 자리라
  // 결과로 내려갈 곳을 못 찾았다. 받은 뒤 결과로 내려간다
  group('[미리보기] 를 누르면 결과로 내려간다', () {
    List<ExportPreviewTable> table(String v) => [
      ExportPreviewTable(
        type: 'expense',
        columns: const [
          ExportPreviewColumn(key: 'date', kind: 'text'),
          ExportPreviewColumn(key: 'amount', kind: 'text'),
        ],
        rows: [
          ['2026-12-01 09:00', v],
        ],
        totalCount: 1,
      ),
    ];
    // 금액은 천 단위 쉼표가 붙을 수 있다 — 숫자 사이에 쉼표를 허용한다
    Finder value(String v) => findTextContaining(
      RegExp(
        RegExp.escape(
          v,
        ).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},?'),
      ),
      findRichText: true,
    );
    ScrollableState list(WidgetTester tester) => tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ExportScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    void expectShown(WidgetTester tester, Finder f) {
      expect(f, findsWidgets);
      final view = tester.getRect(
        find
            .descendant(
              of: find.byType(ExportScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final r = tester.getRect(f.first);
      expect(r.top, greaterThanOrEqualTo(view.top - 0.5));
      expect(r.bottom, lessThanOrEqualTo(view.bottom + 0.5));
    }

    for (final scale in const [1.0, 2.0]) {
      testWidgets('폰 높이 · 글자 ${scale * 100}% — 맨 위에서 누르면 결과가 화면 안', (
        tester,
      ) async {
        final repo = _ExportRepo()..tablesFor = (m) => table('12000');
        await _pump(
          tester,
          const ExportScreen(),
          height: 800,
          textScale: scale,
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
        expect(list(tester).position.pixels, 0);
        await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
        await tester.pumpAndSettle();
        expect(list(tester).position.pixels, greaterThan(0));
        expectShown(tester, value('12000'));
      });
    }

    // QA fix30g — 실패 글도 목록 맨 아래에 선다. 맨 위에서 누르면 아무 일도 없는 것처럼 보였다
    group('실패도 그 자리를 보여 준다', () {
      Finder failText() => _t(_l.exportPreviewFailed);
      Finder retry() => findWidgetWithText(PButton, _l.actionRetry);
      Finder preview() => findWidgetWithText(PButton, _l.exportPreview);
      Future<void> pump(
        WidgetTester tester,
        _ExportRepo repo, {
        double scale = 1,
        double height = 800,
      }) async {
        await _pump(
          tester,
          const ExportScreen(),
          height: height,
          textScale: scale,
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.pumpAndSettle();
      }

      for (final (height, scale) in const [
        (800.0, 1.0),
        (800.0, 2.0),
        (568.0, 1.0),
        (568.0, 2.0),
      ]) {
        testWidgets(
          '높이 $height · 글자 ${scale * 100}% — 맨 위에서 누르면 실패 글과 [다시 시도] 가 화면 안',
          (tester) async {
            await pump(
              tester,
              _ExportRepo(previewFail: true),
              scale: scale,
              height: height,
            );
            expect(list(tester).position.pixels, 0);
            await tester.tap(preview());
            await tester.pumpAndSettle();
            expectShown(tester, failText());
            expectShown(tester, retry());
          },
        );
      }

      testWidgets('[다시 시도] · [미리보기] 로 또 실패해도 그 자리가 남고 한 프레임도 움직이지 않는다', (
        tester,
      ) async {
        final repo = _ExportRepo(previewFail: true);
        await pump(tester, repo);
        await tester.tap(preview());
        await tester.pumpAndSettle();
        final at = list(tester).position.pixels;
        final top = tester.getTopLeft(failText()).dy;
        for (final button in [retry, preview]) {
          final hold = repo.previewGate = Completer<void>();
          await tester.tap(button());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(list(tester).position.pixels, at, reason: '받는 동안');
          expect(tester.getTopLeft(failText()).dy, top, reason: '받는 동안');
          hold.complete();
          for (var i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(list(tester).position.pixels, at, reason: '답 뒤 $i');
            expect(tester.getTopLeft(failText()).dy, top, reason: '답 뒤 $i');
          }
        }
        expect(repo.previews, 3);
      });

      testWidgets('실패가 남은 채 맨 위로 올라가 다시 누르면 또 그 자리를 보여 준다', (tester) async {
        await pump(tester, _ExportRepo(previewFail: true));
        await tester.tap(preview());
        await tester.pumpAndSettle();
        list(tester).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.tap(preview());
        await tester.pumpAndSettle();
        expectShown(tester, retry());
      });

      testWidgets('실패가 있을 때 가리기만 바꾸면 보던 자리 그대로', (tester) async {
        final repo = _ExportRepo(previewFail: true);
        await pump(tester, repo);
        await tester.tap(preview());
        await tester.pumpAndSettle();
        final at = list(tester).position.pixels;
        await tester.tap(find.byType(PCheckbox));
        await tester.pump();
        expect(list(tester).position.pixels, at);
        await tester.pumpAndSettle();
        expect(repo.previewMasks, [false, true]);
        expect(list(tester).position.pixels, at);
      });

      for (final fail in [true, false]) {
        testWidgets('모션 줄이기 — ${fail ? '실패' : '결과'}가 미끄러지지 않고 바로 그 자리', (
          tester,
        ) async {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          await pump(
            tester,
            _ExportRepo(previewFail: fail)..tablesFor = (m) => table('12000'),
          );
          // 목록 끝 자리가 이미 그려진 높이에서 — 미끄러질 수 있는 경우
          list(tester).position.jumpTo(list(tester).position.maxScrollExtent);
          await tester.pumpAndSettle();
          await tester.tap(preview());
          final seen = <double>{};
          for (var i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            seen.add(list(tester).position.pixels);
          }
          await tester.pumpAndSettle();
          seen.add(list(tester).position.pixels);
          expect(seen.length, lessThanOrEqualTo(2), reason: '$seen');
          expectShown(tester, fail ? retry() : value('12000'));
        });
      }
    });

    testWidgets('처음 받는 중에 가리기를 바꿔 다시 받아도 받은 뒤 결과로 내려간다', (tester) async {
      final repo = _ExportRepo()
        ..tablesFor = (m) => table(m ? '****' : '12000');
      await _pump(
        tester,
        const ExportScreen(),
        height: 800,
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      final hold = Completer<void>();
      repo.previewGate = hold;
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pump();
      repo.previewGate = null;
      // 가리기 칸까지 손으로 조금 내린다(목록이 아직 만들지 않은 자리일 수 있다)
      await tester.scrollUntilVisible(
        find.byType(PCheckbox),
        120,
        scrollable: find
            .descendant(
              of: find.byType(ExportScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      // 내린 자리로 한 번 그린 뒤 누른다 — 안 그리면 기간 글 길이에 따라 옛 자리(바닥 단추 뒤)를 누른다
      await tester.pump();
      await tester.tap(find.byType(PCheckbox));
      await tester.pump();
      expect(repo.previewMasks, [false, true]);
      hold.complete();
      await tester.pumpAndSettle();
      expectShown(tester, value('****'));
    });

    testWidgets('결과가 있을 때 가리기만 바꾸면 보던 자리 그대로', (tester) async {
      final repo = _ExportRepo()
        ..tablesFor = (m) => table(m ? '****' : '12000');
      await _pump(
        tester,
        const ExportScreen(),
        height: 800,
        overrides: [exportRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.exportPreview));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      final before = list(tester).position.pixels;
      await tester.tap(find.byType(PCheckbox));
      await tester.pumpAndSettle();
      expect(repo.previewMasks, [false, true]);
      expect(list(tester).position.pixels, before);
    });
  });

  group('머리 제목이 탭을 따라간다', () {
    for (final (locale, exportTitle, importTitle) in [
      (const Locale('ko'), '데이터 내보내기', '데이터 가져오기'),
      (const Locale('en'), 'Data export', 'Data import'),
    ]) {
      testWidgets('${locale.languageCode} — 처음 내보내기 · 가져오기 탭 · 다시 내보내기', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final l = lookupAppLocalizations(locale);
        await _pump(
          tester,
          const ExportScreen(),
          locale: locale,
          overrides: [
            exportRepositoryProvider.overrideWith((ref) async => _ExportRepo()),
            importRepositoryProvider.overrideWith((ref) async => _ImportRepo()),
          ],
        );
        await tester.pumpAndSettle();
        String title() =>
            tester.widget<PTopNavigation>(find.byType(PTopNavigation)).title;
        Finder heading(String s) => find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.header == true &&
              w.child is Text &&
              plainOf((w.child! as Text).data ?? '') == s,
        );

        // 화면에 들어올 때 = 내보내기 탭
        expect(title(), exportTitle);
        expect(heading(exportTitle), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(PTabs<String>),
            matching: _t(l.importTab),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ImportView), findsOneWidget);
        expect(title(), importTitle);
        expect(heading(importTitle), findsOneWidget);
        expect(heading(exportTitle), findsNothing);

        await tester.tap(
          find.descendant(
            of: find.byType(PTabs<String>),
            matching: _t(l.exportTab),
          ),
        );
        await tester.pumpAndSettle();
        expect(title(), exportTitle);
        expect(heading(exportTitle), findsOneWidget);
        semantics.dispose();
      });
    }
  });

  group('받기 10초 멈춤(47)', () {
    Dio dioWith(HttpClientAdapter a) => Dio()..httpClientAdapter = a;

    test('조금씩 오면 끊기지 않는다', () async {
      final repo = ExportRepository(
        dioWith(_SlowAdapter(chunks: 4, gap: const Duration(milliseconds: 80))),
        stallTimeout: const Duration(milliseconds: 1500),
        tempDir: () async => Directory.systemTemp,
      );
      final f = await repo.download(body: {}, filename: 'ok-stall-test.csv');
      expect(await f.length(), 4);
      await f.delete();
    });

    test('바이트가 멈추면 타임아웃 뒤 ExportStalledException', () async {
      final repo = ExportRepository(
        dioWith(_SlowAdapter(chunks: 2, gap: const Duration(seconds: 5))),
        stallTimeout: const Duration(milliseconds: 150),
        tempDir: () async => Directory.systemTemp,
      );
      await expectLater(
        repo.download(body: {}, filename: 'stall-test.csv'),
        throwsA(isA<ExportStalledException>()),
      );
    });

    test('기본 멈춤 한도는 10초', () {
      expect(ExportRepository(Dio()).stallTimeout, const Duration(seconds: 10));
    });
  });

  group('가져오기', () {
    PAttachmentPickFiles pick(int size) =>
        (source, limit) async => [
          PAttachmentPicked(
            name: 'sample.csv',
            size: size,
            path: '${Directory.systemTemp.path}/sample.csv',
            type: 'text/csv',
          ),
        ];

    testWidgets('1단계 — "1 / 3단계" 머리 · 단계 원 없음 · 출처 Select Box 1열 · 드롭존', (
      tester,
    ) async {
      await _pump(
        tester,
        Scaffold(body: ImportView(pickFiles: pick(100))),
        overrides: [
          importRepositoryProvider.overrideWith((ref) async => _ImportRepo()),
        ],
      );
      expect(findText(_l.importStepMeta(1, 3)), findsOneWidget);
      expect(findText(_l.importStepUpload), findsWidgets);
      final src = tester.widget<PRadioSelectBoxGroup<String>>(
        find.byType(PRadioSelectBoxGroup<String>),
      );
      expect(src.columns, 1);
      expect(src.children, hasLength(5));
      // 출처 제목 · 설명(Q8 8C)
      expect(_t('그루 담다'), findsOneWidget);
      expect(_t('그루 담다에서 내보낸 파일'), findsOneWidget);
      final att = tester.widget<PAttachmentInput>(
        find.byType(PAttachmentInput),
      );
      expect(att.layout, PAttachmentLayout.dropzone);
      expect(att.maxFileSize, 10 * 1024 * 1024);
      expect(findText('✓'), findsNothing);
    });

    testWidgets('10MB 넘으면 고르는 순간 칸 아래 오류 글 · 서버로 안 보낸다', (tester) async {
      await _pump(
        tester,
        Scaffold(body: ImportView(pickFiles: pick(10 * 1024 * 1024 + 1))),
        overrides: [
          importRepositoryProvider.overrideWith((ref) async => _ImportRepo()),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('attachment-pick')));
      await tester.pumpAndSettle();
      expect(findText(keepAll(_l.importFileTooLarge)), findsOneWidget);
      expect(findText(_l.importStepMeta(2, 3)), findsNothing);
    });

    testWidgets(
      '이체 줄(error "transfer")은 빨간 "오류" 가 아니라 중립 "이체라 건너뜀" 하나 — 중복이어도 "중복" 을 달지 않는다',
      (tester) async {
        final repo = _ImportRepo()
          ..preview = const [
            ImportPreviewRow(
              lineNo: 2,
              date: '2026-12-03',
              amount: 300000,
              asset: '생활 통장',
              memo: '생활 통장 → 저축 통장',
              duplicate: false,
              error: 'transfer',
            ),
            ImportPreviewRow(
              lineNo: 3,
              date: '2026-12-05',
              amount: 50000,
              asset: '저축 통장',
              memo: '저축 통장 → 생활 통장',
              duplicate: true,
              error: 'transfer',
            ),
            ImportPreviewRow(
              lineNo: 4,
              date: '2026-12-04',
              type: 'EXPENSE',
              amount: 4500,
              category: '카페',
              memo: '커피',
              duplicate: true,
            ),
            ImportPreviewRow(
              lineNo: 5,
              memo: '날짜 없음',
              duplicate: false,
              error: 'date',
            ),
          ];
        await _pump(
          tester,
          Scaffold(body: ImportView(pickFiles: pick(2048))),
          overrides: [
            importRepositoryProvider.overrideWith((ref) async => repo),
          ],
        );
        await tester.tap(find.byKey(const ValueKey('attachment-pick')));
        await tester.pumpAndSettle();

        PBadge badge(String label) => tester.widget<PBadge>(
          find.byWidgetPredicate((w) => w is PBadge && w.label == label).first,
        );
        final badges = tester
            .widgetList<PBadge>(find.byType(PBadge))
            .map((b) => b.label)
            .toList();
        // 이체 둘 → 이체라 건너뜀 둘, 중복 줄 → 중복 하나, 날짜 오류 → 오류 하나
        expect(
          badges.where((x) => x == _l.importBadgeTransferSkip),
          hasLength(2),
        );
        expect(badges.where((x) => x == _l.importBadgeDup), hasLength(1));
        expect(badges.where((x) => x == _l.importBadgeError), hasLength(1));
        expect(badge(_l.importBadgeTransferSkip).tone, PBadgeTone.neutral);
        expect(badge(_l.importBadgeError).tone, PBadgeTone.critical);
      },
    );

    testWidgets('분석 → 2단계 머리 · 매핑 · 옵션 Checkbox · 확정 덮개 → 완료 CTA', (
      tester,
    ) async {
      final repo = _ImportRepo()..execGate = Completer();
      await _pump(
        tester,
        Scaffold(body: ImportView(pickFiles: pick(2048))),
        overrides: [importRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.tap(find.byKey(const ValueKey('attachment-pick')));
      await tester.pumpAndSettle();
      expect(findText(_l.importStepMeta(2, 3)), findsOneWidget);
      expect(findText(_l.importStepMapping), findsWidgets);
      // 오류 · 중복은 상태 Badge 로 가른다
      expect(findText(_l.importBadgeError), findsOneWidget);
      expect(findText(_l.importBadgeDup), findsOneWidget);
      // 줄 설명은 t3(13/18) — list.md Detail
      final tags = tester.widgetList<PTagGroup>(find.byType(PTagGroup));
      expect(tags, isNotEmpty);
      expect(tags.map((g) => g.size).toSet(), {PTagGroupSize.t3});
      // 옵션 둘 = ds Checkbox 줄
      expect(find.byType(PListCheckItem), findsNWidgets(2));

      await tester.tap(findWidgetWithText(PButton, _l.importDoImport(8)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump();
      final circle = tester.widget<PProgressCircle>(
        find.byKey(const ValueKey('busy-scrim-circle')),
      );
      expect(circle.semanticsLabel, _l.importBusy);

      repo.execGate!.complete(
        const ImportExecuteResult(imported: 9, skipped: 1, failed: 0),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PBusyScrimLayer), findsNothing);
      final section = tester.widget<PResultSection>(
        find.byType(PResultSection),
      );
      expect(section.kind, PResultKind.done);
      expect(section.size, PResultSize.large);
      final cta = tester.widget<PButton>(
        findWidgetWithText(PButton, _l.importGoExpense),
      );
      expect(cta.size, PButtonSize.large);
      expect(cta.variant, PButtonVariant.neutralSolid);
      final ctaRect = tester.getRect(
        findWidgetWithText(PButton, _l.importGoExpense),
      );
      expect(ctaRect.width, 360 - 48, reason: '바닥 CTA 는 좌우 24 로 폭 가득');
      await tester.tap(findText(_l.importGoExpense));
      await tester.pumpAndSettle();
      expect(findText('EXPENSE'), findsOneWidget);
    });

    testWidgets('띠가 떠 있어도 2단계 · 완료의 바닥 버튼을 덮지 않는다 — 버튼 위 8', (tester) async {
      final repo = _ImportRepo()
        ..result = const ImportExecuteResult(
          imported: 9,
          skipped: 1,
          failed: 0,
        );
      await _pump(
        tester,
        Scaffold(body: ImportView(pickFiles: pick(2048))),
        overrides: [importRepositoryProvider.overrideWith((ref) async => repo)],
      );
      final band = find.byKey(const ValueKey('snackbar-band'));
      Future<double> gapOver(String label) async {
        PSnackbar.of(
          tester.element(find.byType(ImportView)),
        ).show(message: '더치페이를 바꾸지 못했어요.');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final gap =
            tester.getRect(findWidgetWithText(PButton, label)).top -
            tester.getRect(band).bottom;
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        return gap;
      }

      await tester.tap(find.byKey(const ValueKey('attachment-pick')));
      await tester.pumpAndSettle();
      expect(await gapOver(_l.importDoImport(8)), 8);
      await tester.tap(findWidgetWithText(PButton, _l.importDoImport(8)));
      await tester.pumpAndSettle();
      expect(await gapOver(_l.importGoExpense), 8);
    });

    test('실행 응답 파싱 — 실패 줄 · 잘림 · 만든 카테고리, 옛 응답은 빈 값', () {
      final r = ImportExecuteResult.fromJson({
        'imported': 5,
        'skipped': 1,
        'failed': 120,
        'failures': [
          {'lineNo': 3, 'reason': 'date'},
          {'lineNo': 9, 'reason': 'fxRate'},
        ],
        'failuresTruncated': true,
        'createdCategories': ['식비', '식비 > 커피'],
        'createdCategoryCount': 4,
      });
      expect(r.failures.map((f) => f.lineNo), [3, 9]);
      expect(r.failures.last.reason, 'fxRate');
      expect(r.failuresTruncated, isTrue);
      expect(r.createdCategories, ['식비', '식비 > 커피']);
      expect(r.createdCategoryCount, 4);
      final old = ImportExecuteResult.fromJson({
        'imported': 1,
        'skipped': 0,
        'failed': 0,
      });
      expect(old.failures, isEmpty);
      expect(old.failuresTruncated, isFalse);
      expect(old.createdCategories, isEmpty);
    });

    test('모르는 사유 코드는 코드를 흘리지 않고 기본 글로', () {
      expect(importFailReasonText(_l, 'date'), _l.importFailReasonDate);
      expect(importFailReasonText(_l, 'fxRate'), _l.importFailReasonUnknown);
      expect(importFailReasonText(_l, 'fxRate'), isNot(contains('fxRate')));
    });

    testWidgets('완료 — 만든 카테고리 · 실패 줄 목록 · 잘렸다는 글', (tester) async {
      final repo = _ImportRepo()
        ..result = ImportExecuteResult(
          imported: 70,
          skipped: 0,
          failed: 120,
          failures: [
            const ImportFailureRow(lineNo: 3, reason: 'date'),
            const ImportFailureRow(lineNo: 9, reason: 'fxRate'),
          ],
          failuresTruncated: true,
          createdCategories: const ['식비', '식비 > 커피'],
          createdCategoryCount: 5,
        );
      await _pump(
        tester,
        Scaffold(body: ImportView(pickFiles: pick(2048))),
        overrides: [importRepositoryProvider.overrideWith((ref) async => repo)],
      );
      await tester.tap(find.byKey(const ValueKey('attachment-pick')));
      await tester.pumpAndSettle();
      await tester.tap(findWidgetWithText(PButton, _l.importDoImport(8)));
      await tester.pumpAndSettle();
      expect(_t(_l.importCreatedCatTitle(5)), findsOneWidget);
      // 만든 카테고리 = List 줄(배지 아님) + "외 3개"
      expect(_t('식비 > 커피'), findsOneWidget);
      expect(_t(_l.importNewCatMore(3)), findsOneWidget);
      expect(_t(_l.importFailuresTitle(120)), findsOneWidget);
      expect(_t(_l.importFailureLine(3)), findsOneWidget);
      expect(_t(_l.importFailReasonDate), findsOneWidget);
      expect(_t(_l.importFailReasonUnknown), findsOneWidget);
      expect(findTextContaining('fxRate'), findsNothing);
      expect(_t(_l.importFailuresCapped(120, 2)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// 조금씩(또는 멈췄다가) 바이트를 흘리는 가짜 서버.
class _SlowAdapter implements HttpClientAdapter {
  _SlowAdapter({required this.chunks, required this.gap});
  final int chunks;
  final Duration gap;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final controller = StreamController<Uint8List>();
    () async {
      for (var i = 0; i < chunks; i++) {
        await Future<void>.delayed(gap);
        if (controller.isClosed) return;
        controller.add(Uint8List.fromList([i]));
      }
      await controller.close();
    }();
    cancelFuture?.then((_) {
      if (!controller.isClosed) controller.close();
    });
    return ResponseBody(controller.stream, 200);
  }

  @override
  void close({bool force = false}) {}
}
