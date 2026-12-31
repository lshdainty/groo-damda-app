import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:groo_damda_app/shared/ds/screen_band/p_page_footer.dart';
import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/format/date.dart';
import 'package:groo_damda_app/core/format/format_locale.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_cell.dart';
import 'package:groo_damda_app/features/import/presentation/import_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/button/p_responsive_pair.dart';
import 'package:groo_damda_app/shared/ds/checkbox/p_checkbox.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/input_button/p_input_button.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_screen_band.dart';
import 'package:groo_damda_app/shared/ds/result_section/p_result_section.dart';
import 'package:groo_damda_app/shared/ds/select_box/p_select_box.dart';
import 'package:groo_damda_app/shared/ds/skeleton/p_skeleton.dart';
import 'package:groo_damda_app/shared/ds/tabs/p_tabs.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_range.dart';
import 'package:groo_damda_app/shared/ds/tag_group/p_tag_group.dart';
import 'package:groo_damda_app/shared/ds/text/p_text.dart';
import 'package:groo_damda_app/shared/ds/top_navigation/p_top_navigation.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/skeleton/loading_region.dart';

typedef _TypeMeta = ({String name, String slug, IconData icon});
typedef _FormatMeta = ({String value, String label, String ext, IconData icon});
typedef _PeriodMeta = ({String value});

const List<_TypeMeta> _types = [
  (name: 'EXPENSE', slug: 'expense', icon: LucideIcons.receipt),
  (name: 'ASSET', slug: 'asset', icon: LucideIcons.wallet),
  (name: 'BUDGET', slug: 'budget', icon: LucideIcons.target),
  (name: 'CATEGORY', slug: 'category', icon: LucideIcons.tag),
  (name: 'MEMO', slug: 'memo', icon: LucideIcons.fileText),
  (name: 'CALENDAR', slug: 'calendar', icon: LucideIcons.calendar),
  (name: 'TODO', slug: 'todo', icon: LucideIcons.squareCheckBig),
];

const List<_FormatMeta> _formats = [
  (value: 'CSV', label: 'CSV', ext: '.csv', icon: LucideIcons.fileText),
  (value: 'EXCEL', label: 'Excel', ext: '.xlsx', icon: LucideIcons.sheet),
  (value: 'JSON', label: 'JSON', ext: '.json', icon: LucideIcons.braces),
];

const List<_PeriodMeta> _periods = [
  (value: 'THIS_MONTH'),
  (value: 'LAST_MONTH'),
  (value: 'LAST_3_MONTHS'),
  (value: 'THIS_YEAR'),
  (value: 'CUSTOM'),
];

String _slugOf(String name) => _types.firstWhere((t) => t.name == name).slug;

String _typeLabel(AppLocalizations l, String name) => switch (name) {
  'EXPENSE' => l.exportTypeExpense,
  'ASSET' => l.exportTypeAsset,
  'BUDGET' => l.exportTypeBudget,
  'CATEGORY' => l.exportTypeCategory,
  'MEMO' => l.exportTypeMemo,
  'CALENDAR' => l.exportTypeCalendar,
  _ => l.exportTypeTodo,
};

/// 서버 미리보기 표의 type(slug) → 종류 이름 — 체크 목록과 같은 이름.
String _typeLabelOfSlug(AppLocalizations l, String slug) => _typeLabel(
  l,
  _types.firstWhere((t) => t.slug == slug, orElse: () => _types.last).name,
);

String _formatDesc(AppLocalizations l, String value) => switch (value) {
  'EXCEL' => l.exportFormatExcelDesc,
  'JSON' => l.exportFormatJsonDesc,
  _ => l.exportFormatCsvDesc,
};

String _periodLabel(AppLocalizations l, String value) => switch (value) {
  'LAST_MONTH' => l.exportPeriodLastMonth,
  'LAST_3_MONTHS' => l.exportPeriodLast3Months,
  'THIS_YEAR' => l.exportPeriodThisYear,
  'CUSTOM' => l.exportPeriodCustom,
  _ => l.exportPeriodThisMonth,
};

String _two(int n) => n.toString().padLeft(2, '0');
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// 기간 이름 → 시작 · 끝(ISO). 서버 `PeriodResolver` 와 **같은 값**이다 — 특히 THIS_YEAR 는
/// 1월 1일 ~ 12월 31일(끝이 이번 달 말일이 아니다, 2026-11-07 결정 4A). 안내 글과 파일명이 이 값을 쓴다.
({String start, String end}) resolveExportRange(
  String period,
  DateTime now, {
  DateTime? customFrom,
  DateTime? customTo,
}) {
  DateTime firstOf(int y, int m) => DateTime(y, m, 1);
  DateTime lastOf(int y, int m) => DateTime(y, m + 1, 0);
  switch (period) {
    case 'THIS_MONTH':
      return (
        start: _iso(firstOf(now.year, now.month)),
        end: _iso(lastOf(now.year, now.month)),
      );
    case 'LAST_MONTH':
      final d = DateTime(now.year, now.month - 1, 1);
      return (
        start: _iso(firstOf(d.year, d.month)),
        end: _iso(lastOf(d.year, d.month)),
      );
    case 'LAST_3_MONTHS':
      final d = DateTime(now.year, now.month - 2, 1);
      return (
        start: _iso(firstOf(d.year, d.month)),
        end: _iso(lastOf(now.year, now.month)),
      );
    case 'THIS_YEAR':
      return (start: '${now.year}-01-01', end: '${now.year}-12-31');
    default:
      return (
        start: customFrom != null ? _iso(customFrom) : '',
        end: customTo != null ? _iso(customTo) : '',
      );
  }
}

@visibleForTesting
String buildExportFilename(
  String format,
  List<String> types,
  ({String start, String end}) r,
) {
  final ext = format == 'EXCEL'
      ? 'xlsx'
      : format == 'JSON'
      ? 'json'
      : 'csv';
  final rangePart = '${r.start}_${r.end}';
  if (format != 'EXCEL' && types.length > 1) {
    return 'groo-export-$rangePart.zip';
  }
  final namePart = types.length == 1 ? _slugOf(types.first) : 'export';
  return 'porest-$namePart-$rangePart.$ext';
}

/// 데이터 내보내기 풀스크린 — 설정 > 데이터 내보내기.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  String _mode = 'export'; // export | import
  String _format = 'CSV';
  String _period = 'THIS_MONTH';
  late DateTime? _customFrom = DateTime(
    ref.read(clockProvider)().year,
    ref.read(clockProvider)().month,
    1,
  );
  late DateTime? _customTo = ref.read(clockProvider)();
  List<String> _selected = ['EXPENSE', 'ASSET', 'BUDGET'];
  bool _mask = false;

  Map<String, int> _counts = {};
  bool _countsLoading = true;
  bool _countsFailed = false;
  final ScrollController _scroll = ScrollController();

  /// 미리보기 본문, 실패면 실패 글 묶음 — 누른 뒤 보여 줄 자리
  final GlobalKey _previewKey = GlobalKey();
  bool _downloading = false;
  bool _previewing = false;
  bool _previewFailed = false;
  List<ExportPreviewTable>? _preview;
  String? _previewTab;

  /// 마지막으로 보낸 미리보기 요청 번호 — 가리기를 빨리 바꿔 응답이 거꾸로 와도 마지막 것만 그린다
  int _previewSeq = 0;

  /// 가리기를 바꿔 다시 받는 중 — 옛 값은 지웠고 줄 수만 남았다(skeleton.md "다른 내용을 받을 때")
  bool _previewCleared = false;

  /// 미리보기 줄마다의 자리 — 지우는 순간 높이를 잰다
  final List<GlobalKey> _rowKeys = [];

  /// 지우는 순간 잰 줄 높이 — 기다리는 동안 이 높이를 지켜 바닥 글이 움직이지 않는다(skeleton.md 시간표 "높이는 지킵니다")
  _MeasuredRows? _measuredRows;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  bool get _customInvalid =>
      _period == 'CUSTOM' &&
      (_customFrom == null ||
          _customTo == null ||
          _customFrom!.isAfter(_customTo!));

  ({String start, String end}) _resolveRange(String period) =>
      resolveExportRange(
        period,
        ref.read(clockProvider)(),
        customFrom: _customFrom,
        customTo: _customTo,
      );

  Map<String, dynamic> _queryBody(List<String> types) {
    final r = _resolveRange(_period);
    return {
      'period': _period,
      if (_period == 'CUSTOM') 'startDate': r.start,
      if (_period == 'CUSTOM') 'endDate': r.end,
      'types': types,
    };
  }

  String _mimeType(String format, List<String> types) {
    if (format != 'EXCEL' && types.length > 1) return 'application/zip';
    switch (format) {
      case 'EXCEL':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'JSON':
        return 'application/json';
      default:
        return 'text/csv';
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadCounts() async {
    if (_customInvalid) return;
    setState(() {
      _countsLoading = true;
      _countsFailed = false;
    });
    try {
      final repo = await ref.read(exportRepositoryProvider.future);
      final list = await repo.counts(
        _queryBody(_types.map((t) => t.name).toList()),
      );
      if (!mounted) return;
      setState(() {
        _counts = {for (final c in list) c.type: c.count};
        _countsLoading = false;
      });
    } catch (_) {
      // 자리에서 알린다 — 묶음 아래 오류 글 + [다시 시도](I-05 42)
      if (mounted) {
        setState(() {
          _countsLoading = false;
          _countsFailed = true;
        });
      }
    }
  }

  void _changePeriod(String p) {
    setState(() => _period = p);
    _loadCounts();
  }

  void _toggleType(String name) {
    setState(() {
      _selected = _selected.contains(name)
          ? (_selected.where((x) => x != name).toList())
          : [..._selected, name];
    });
  }

  Future<void> _runPreview() => _loadPreview(reveal: true);

  /// 미리보기 — 가리기는 파일과 같은 값으로 보낸다. 서버가 파일과 같은 표 경로로 가린다(QA 12-30 3).
  /// [reveal] 은 [미리보기] 를 눌렀을 때만 — 가리기만 바꿔 다시 받을 때는 보던 자리 · 탭을 지킨다.
  /// [clear] 는 다른 내용을 받을 때 — 그 순간 모든 표(숨은 탭 포함)의 칸 값을 지우고 줄 수만 남긴다. 목록 자리는 새 값이
  /// 올 때까지 같은 줄 수의 스켈레톤으로 기다린다.
  /// 실패 자리는 무엇으로 다시 받든([다시 시도] · [미리보기] · 가리기) 답이 올 때까지 남기고 단추에 진행 원을 건다 — 비우면 목록이
  /// 짧아져 화면이 올라갔다 내려온다. 성공하면 [다시 시도] 의 초점은 미리보기 제목으로 간다.
  Future<void> _loadPreview({required bool reveal, bool clear = false}) async {
    if (_selected.isEmpty || _customInvalid) return;
    final seq = ++_previewSeq;
    // 이미 지운 채로 또 바꾸면 처음 잰 값을 그대로 쓴다
    if (clear && !_previewCleared) _measuredRows = _measureRows();
    setState(() {
      _previewing = true;
      final shown = _preview;
      if (clear && shown != null) {
        _preview = [
          for (final t in shown)
            ExportPreviewTable(
              type: t.type,
              columns: t.columns,
              rows: [for (final _ in t.rows) const <String>[]],
              totalCount: t.totalCount,
            ),
        ];
        _previewCleared = true;
      }
    });
    try {
      final repo = await ref.read(exportRepositoryProvider.future);
      final tables = await repo.preview({
        ..._queryBody(_orderedSelected()),
        'mask': _mask,
      });
      if (!mounted || seq != _previewSeq) return;
      setState(() {
        _preview = tables;
        _previewFailed = false;
        _previewCleared = false;
        final keep = !reveal && tables.any((t) => t.type == _previewTab);
        if (!keep) _previewTab = tables.isNotEmpty ? tables.first.type : null;
      });
      if (reveal) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _revealPreview());
      }
    } on ApiException {
      // 서버 글은 내지 않는다(요청은 silent) — 미리보기 자리에 고정 글 + [다시 시도]
      if (mounted && seq == _previewSeq) {
        setState(() {
          _previewFailed = true;
          _previewCleared = false;
        });
        // 실패도 결과다 — 누른 자리가 맨 위여도 실패 글로 내려간다(QA fix30g)
        if (reveal) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _revealPreview());
        }
      }
    } finally {
      if (mounted && seq == _previewSeq) setState(() => _previewing = false);
    }
  }

  /// 지금 보이는 표의 줄 높이 — 그리지 않은 줄이 하나라도 있으면 null(스켈레톤이 제 높이로 선다).
  _MeasuredRows? _measureRows() {
    final tables = _preview;
    if (tables == null || tables.isEmpty) return null;
    final active = tables.firstWhere(
      (t) => t.type == _previewTab,
      orElse: () => tables.first,
    );
    if (active.rows.isEmpty || _rowKeys.length < active.rows.length) {
      return null;
    }
    final l = AppLocalizations.of(context);
    final rows = <({double height, bool detail})>[];
    var width = 0.0;
    for (final (i, row) in active.rows.indexed) {
      final size = _rowKeys[i].currentContext?.size;
      if (size == null) return null;
      width = size.width;
      rows.add((
        height: size.height,
        detail: _rowTags(l, active, row).isNotEmpty,
      ));
    }
    return _MeasuredRows(
      type: active.type,
      width: width,
      textScaler: MediaQuery.textScalerOf(context),
      rows: rows,
    );
  }

  /// 받은 미리보기(실패면 실패 글)로 내려간다. 목록(ListView)은 화면 가까이만 만들어 두므로 맨 위에서는 미리보기 자리가 아직 없다 — 그때는
  /// 목록 끝으로 옮겨 그 자리를 만들게 한 뒤 맞춘다(QA 12-30 19 — 폰 높이 맨 위에서 누르면 그대로였다).
  Future<void> _revealPreview() async {
    if (!mounted || !_scroll.hasClients) return;
    var ctx = _previewKey.currentContext;
    if (ctx == null) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
      ctx = _previewKey.currentContext;
    }
    if (ctx != null && ctx.mounted) {
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(ctx) ?? false;
      await Scrollable.ensureVisible(
        ctx,
        duration: reduceMotion ? Duration.zero : PDuration.d4,
        // 실패 자리는 목록 끝의 짧은 글이다 — 이미 다 보이면 움직이지 않는다
        alignmentPolicy: _previewFailed
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.explicit,
      );
    }
  }

  /// 미리보기가 떠 있거나 받는 중이면(실패 자리 포함) 가리기를 바꾸는 즉시 다시 받는다 — 보이는 값이 파일과 어긋나지 않게.
  /// 켤 때 · 끌 때 같다 — 떠 있던 값은 그 순간 지우고 새 값을 기다린다(디자인시스템 판정: 옛 값을 남기지 않는다).
  /// 처음 받는 중이면 [미리보기] 를 누른 그 받기이므로 받은 뒤 미리보기로 내려간다.
  void _changeMask(bool v) {
    setState(() => _mask = v);
    if (_preview != null || _previewFailed || _previewing) {
      _loadPreview(reveal: _preview == null && !_previewFailed, clear: true);
    }
  }

  Future<void> _runExport() async {
    if (_selected.isEmpty || _customInvalid) return;
    final l = AppLocalizations.of(context);
    setState(() => _downloading = true);
    try {
      final repo = await ref.read(exportRepositoryProvider.future);
      final r = _resolveRange(_period);
      final types = _orderedSelected();
      final body = {..._queryBody(types), 'format': _format, 'mask': _mask};
      final filename = buildExportFilename(_format, types, r);
      final file = await repo.download(body: body, filename: filename);
      try {
        await Share.shareXFiles([
          XFile(file.path, name: filename, mimeType: _mimeType(_format, types)),
        ], text: l.exportShareText(_shareRangeText(r)));
      } finally {
        // 금융 데이터 평문 임시파일 — 공유 완료 후 즉시 삭제(복구 방지).
        if (await file.exists()) await file.delete();
      }
      if (mounted) {
        PSnackbar.maybeOf(context)?.show(message: l.exportSuccess);
      }
    } on ExportStalledException {
      // 받은 바이트가 10초 동안 늘지 않으면 끊는다(I-05 47) — 옛 길의 오류 띠 + [다시 시도]
      if (mounted) _failBar(l.exportStalled);
    } on ApiException {
      // 서버가 준 글은 그대로 내지 않는다(Writing 오류) — 화면 글 + [다시 시도]
      if (mounted) _failBar(l.exportFailed);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _failBar(String message) {
    // 액션 있는 critical 띠 — 시간은 ds 규칙(6초), 8초 · replace 는 쓰지 않는다(D6).
    PSnackbar.maybeOf(context)?.show(
      message: message,
      tone: PSnackbarTone.critical,
      action: PSnackbarAction(
        label: AppLocalizations.of(context).actionRetry,
        onPressed: _runExport,
      ),
    );
  }

  /// 선언 순서 정렬 (백엔드와 일관).
  List<String> _orderedSelected() => _types
      .where((t) => _selected.contains(t.name))
      .map((t) => t.name)
      .toList();

  /// 고른 개수 — 부모 체크의 세 상태(true 모두 · null 일부 · false 없음).
  bool? get _parentChecked => _selected.length == _types.length
      ? true
      : _selected.isEmpty
      ? false
      : null;

  void _toggleAll(bool all) => setState(
    () => _selected = all ? _types.map((t) => t.name).toList() : <String>[],
  );

  Future<void> _pickRange() async {
    final picked = await showExportRangeSheet(
      context,
      current: PDateRange(start: _customFrom, end: _customTo),
      today: ref.read(clockProvider)(),
    );
    if (picked?.start == null || picked?.end == null || !mounted) return;
    setState(() {
      _customFrom = picked!.start;
      _customTo = picked.end;
    });
    _loadCounts();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: c.bgLayerBasement,
      // 머리 = ds 상단 바(← + 제목) — I-05 39. 제목(= 낭독 머리말)은 탭을 따라간다(웹 #777):
      // 가져오기 탭이면 "데이터 가져오기", 내보내기 탭은 "데이터 내보내기".
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(PTopNavigation.heightOf(context)),
        child: PTopNavigation(
          title: _mode == 'import' ? l.importTitle : l.exportTitle,
          leading: PTopNavigationIconButton.back(
            label: l.actionBack,
            onPressed: () => context.pop(),
          ),
        ),
      ),
      body: PScreenBandBody(
        child: Column(
          children: [
            // 내보내기 · 가져오기 전환 = ds Tabs Line fill(1차) — 상단 바 바로 아래(I-05 40)
            PTabs<String>(
              value: _mode,
              onChanged: (v) => setState(() => _mode = v),
              semanticLabel: l.exportTabsLabel,
              items: [
                PTab(value: 'export', label: l.exportTab),
                PTab(value: 'import', label: l.importTab),
              ],
            ),
            Expanded(
              child: _mode == 'import'
                  ? const ImportView()
                  : Column(
                      children: [
                        Expanded(child: _exportList(l)),
                        _actions(l),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  static const _gutter = EdgeInsets.symmetric(
    horizontal: PSpacing.globalGutter,
  );

  Widget _exportList(AppLocalizations l) {
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: PSpacing.x6),
      children: [
        // 탭 바로 아래 첫 구역도 구역 제목 + 위 24(웹과 같은 값)
        _section(l.exportPeriodTitle, _periodBody(l)),
        _section(
          l.exportTypesTitle(_selected.length),
          _typesBody(l),
          note: l.exportTypesDesc,
        ),
        _section(l.exportFormatTitle, _formatBody(l)),
        const SizedBox(height: PSpacing.x6),
        Padding(
          padding: _gutter,
          // 한 줄짜리 체크는 위아래 이웃이 없어 누르는 영역이 줄 높이(38)에서 멈춘다 — 놓인 자리를 44 로
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: PTouch.min),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              child: PCheckbox(
                label: l.exportMaskLabel,
                checked: _mask,
                onChanged: _changeMask,
              ),
            ),
          ),
        ),
        // 실패 · 미리보기가 바뀌는 한 구역 — 앞 구역(파일 형식)의 제목으로 가지 않고 새로 선 미리보기 제목으로 간다
        PFocusRegion(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_previewFailed) ...[
                const SizedBox(height: PSpacing.x6),
                Column(
                  key: _previewKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: _gutter,
                      child: PField(
                        invalid: true,
                        errorMessage: l.exportPreviewFailed,
                        child: const SizedBox.shrink(),
                      ),
                    ),
                    Padding(
                      padding: _gutter,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: PKeepFocusWhenGone(
                          child: PButton(
                            label: l.actionRetry,
                            variant: PButtonVariant.ghost,
                            size: PButtonSize.small,
                            loading: _previewing,
                            onPressed: () => _loadPreview(reveal: true),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (_preview != null) ...[
                const SizedBox(height: PSpacing.x6),
                KeyedSubtree(key: _previewKey, child: _previewBody(l)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 구역 — 구역 제목(List Header boldSolid) + 본문. 구역 사이는 위 24(DESIGN "화면을 나누는 법" ①).
  Widget _section(
    String title,
    Widget body, {
    String? note,
    bool first = false,
  }) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!first) const SizedBox(height: PSpacing.x6),
        PListHeader(title: title, variant: PListHeaderVariant.boldSolid),
        if (note != null)
          Padding(
            padding: _gutter,
            child: Text(
              keepAll(note),
              semanticsLabel: note,
              style: PTypography.t4.copyWith(color: c.fgNeutralSubtle),
            ),
          ),
        if (note != null) const SizedBox(height: PSpacing.x2),
        body,
      ],
    );
  }

  // ── 기간 ────────────────────────────────────────────────

  Widget _periodBody(AppLocalizations l) {
    final today = ref.read(clockProvider)();
    return Padding(
      padding: _gutter,
      child: PRadioSelectBoxGroup<String>(
        semanticLabel: l.exportPeriodTitle,
        value: _period,
        onChanged: _changePeriod,
        // 폰은 1열 가로형(Q5 5B) — 날짜 범위가 한 줄로 읽힌다
        columns: 1,
        children: [
          for (final p in _periods)
            PRadioSelectBox<String>(
              value: p.value,
              label: _periodLabel(l, p.value),
              description: p.value == 'CUSTOM'
                  ? l.expPeriodCustom
                  : _rangeText(_resolveRange(p.value)),
              descriptionShown: p.value == 'CUSTOM'
                  ? null
                  : _rangeText(_resolveRange(p.value), shown: true),
              footer: p.value == 'CUSTOM' ? _customBody(l, today) : null,
            ),
        ],
      ),
    );
  }

  String _shareRangeText(({String start, String end}) r) =>
      exportShareRange(r.start, r.end) ?? _rangeText(r);

  /// 기간 고르기의 날짜 글 — 공용 구간 글. 1월의 "최근 3개월" 처럼 해를 걸치면 양쪽에 모두 연도가 붙는다.
  /// [shown] 은 보이는 글 — 줄이 바뀌면 구간 기호 뒤에서 먼저 꺾인다. 읽는 이름은 [shown] 없이 부른 원래 글이다.
  String _rangeText(({String start, String end}) r, {bool shown = false}) {
    final a = DateTime.tryParse(r.start);
    final b = DateTime.tryParse(r.end);
    if (a == null || b == null) return '${r.start}${rangeSeparator()}${r.end}';
    return shown ? dateRangeShown(a, b) : dateRange(a, b);
  }

  Widget _customBody(AppLocalizations l, DateTime today) {
    return PField(
      invalid: _customInvalid,
      errorMessage: _customInvalid ? l.exportDateRangeError : null,
      child: PInputButton(
        semanticLabel: l.exportPeriodTitle,
        placeholder: l.exportRangePlaceholder,
        suffixIcon: LucideIcons.calendarDays,
        value: formatRangeValue(
          PDateRange(start: _customFrom, end: _customTo),
          today,
        ),
        onPressed: _pickRange,
      ),
    );
  }

  // ── 데이터 종류 ──────────────────────────────────────────

  Widget _typesBody(AppLocalizations l) {
    final group = PListCheckGroup(
      semanticLabel: l.exportTypesTitle(_selected.length),
      // 바로 위 머리말([_section])과 같은 글 — 그 제목이 이름
      labelledByTitle: true,
      children: [
        PListCheckItem(
          title: l.exportSelectAll,
          checked: _parentChecked,
          markPosition: PListMarkPosition.suffix,
          onChanged: _toggleAll,
        ),
        const PListDivider(),
        for (final t in _types)
          PListCheckItem(
            title: _typeLabel(l, t.name),
            // 앞 = 아이콘 22(list.yaml icon) — 줄이 22 · fg-neutral 로 입힌다
            prefix: Icon(t.icon),
            markPosition: PListMarkPosition.suffix,
            checked: _selected.contains(t.name),
            onChanged: (_) => _toggleType(t.name),
            // 뒤 값 = 개수 — 불러오는 중이면 글 자리 Skeleton, 실패하면 비운다
            suffixValue: _countsFailed
                ? null
                : _counts.containsKey(t.slug)
                ? Text(l.exportCount(_counts[t.slug]!))
                : _countsLoading
                ? loadingInline(
                    PSkeleton.text(PTypography.t5, width: PSpacing.x10),
                  )
                : null,
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group,
        if (_countsFailed) ...[
          Padding(
            padding: _gutter,
            child: PField(
              invalid: true,
              errorMessage: l.exportCountsFailed,
              child: const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: _gutter,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: PKeepFocusWhenGone(
                child: PButton(
                  label: l.actionRetry,
                  variant: PButtonVariant.ghost,
                  size: PButtonSize.small,
                  onPressed: _loadCounts,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── 파일 형식 ────────────────────────────────────────────

  Widget _formatBody(AppLocalizations l) {
    return Padding(
      padding: _gutter,
      child: PRadioSelectBoxGroup<String>(
        semanticLabel: l.exportFormatTitle,
        value: _format,
        onChanged: (v) => setState(() => _format = v),
        columns: 1,
        children: [
          for (final f in _formats)
            PRadioSelectBox<String>(
              value: f.value,
              prefix: Icon(f.icon),
              label: '${f.label} (${f.ext})',
              description: _formatDesc(l, f.value),
            ),
        ],
      ),
    );
  }

  // ── 바닥 버튼 ────────────────────────────────────────────

  /// 화면 바닥 짝 — 좌우 24 · 위 12 · 아래 24, 안전 영역(제스처 막대) 위(I-05 27 · 45).
  Widget _actions(AppLocalizations l) {
    final disabled = _selected.isEmpty || _customInvalid;
    return PPageFooter(
      bottom: PSpacing.x6,
      child: PResponsivePair(
        secondary: PButton(
          label: l.exportPreview,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.large,
          loading: _previewing,
          onPressed: disabled ? null : _runPreview,
        ),
        primary: PButton(
          label: l.exportRun,
          variant: PButtonVariant.neutralSolid,
          size: PButtonSize.large,
          loading: _downloading,
          onPressed: disabled ? null : _runExport,
        ),
      ),
    );
  }

  // ── 미리보기 — 폰이라 표가 아니라 List 줄(table.md "폰이라 List 줄로") ──

  /// 줄 뒤 값이 되는 열([exportValueColumns], R13 줄 금액으로 뒤에 둔다). 없으면 -1, 첫 열이면 제목이라 뒤에 두지 않는다.
  int _valueColumn(List<ExportPreviewColumn> columns) =>
      columns.indexWhere((c) => exportValueColumns.contains(c.key));

  /// 예산 표 — 첫 두 열이 연도 · 월이면 줄 제목은 둘을 합친 "2026-12"(내보낸 파일의 열은 그대로).
  bool _hasYearMonth(ExportPreviewTable t) =>
      t.columns.length > 1 &&
      t.columns[0].key == 'year' &&
      t.columns[1].key == 'month';

  /// 줄 제목 — 첫 칸(열의 셀 종류로 키를 번역한다, 글 칸은 그대로). 예산은 연-월.
  String _rowTitle(AppLocalizations l, ExportPreviewTable t, List<String> row) {
    if (row.isEmpty) return '';
    if (_hasYearMonth(t) && row.length > 1) {
      return '${row[0]}-${row[1].padLeft(2, '0')}';
    }
    return exportCellText(
      l,
      t.columns.isEmpty ? 'text' : t.columns.first.kind,
      row.first,
    );
  }

  /// 줄 아래 설명 — 제목 · 뒤 값으로 간 칸과 빈 칸은 뺀다. 이름을 붙인 값은 이름과 값을 한 덩어리로 묶어([joinBox]) 줄이
  /// 구분 뒤에서만 바뀐다.
  List<PTag> _rowTags(
    AppLocalizations l,
    ExportPreviewTable t,
    List<String> row,
  ) {
    final valueAt = _valueColumn(t.columns);
    final from = _hasYearMonth(t) ? 2 : 1;
    return [
      for (var i = from; i < row.length && i < t.columns.length; i++)
        if (i != valueAt && row[i].isNotEmpty)
          switch (exportTagText(
            l,
            t.columns[i].key,
            t.columns[i].kind,
            row[i],
          )) {
            (:final text, named: true) => PTag(joinBox(text), srLabel: text),
            (:final text, named: false) => PTag(text),
          },
    ];
  }

  GlobalKey _rowKey(int i) {
    while (_rowKeys.length <= i) {
      _rowKeys.add(GlobalKey());
    }
    return _rowKeys[i];
  }

  Widget _previewBody(AppLocalizations l) {
    final c = context.colors;
    final tables = _preview!;
    final active = tables.firstWhere(
      (x) => x.type == _previewTab,
      orElse: () => tables.isNotEmpty
          ? tables.first
          : const ExportPreviewTable(
              type: '',
              columns: [],
              rows: [],
              totalCount: 0,
            ),
    );
    final valueAt = _valueColumn(active.columns);
    // 합계 = 고른 종류의 건수 합(빈 종류는 0) — 미리보기 표 건수가 아니다. 웹과 같은 셈
    final total = _selected.fold<int>(
      0,
      (a, name) => a + (_counts[_slugOf(name)] ?? 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PListHeader(
          title: l.exportPreview,
          variant: PListHeaderVariant.boldSolid,
        ),
        if (tables.length > 1)
          PTabs<String>(
            value: active.type,
            layout: PTabsLayout.hug,
            semanticLabel: l.exportPreviewTabsLabel,
            onChanged: (v) => setState(() => _previewTab = v),
            items: [
              for (final tb in tables)
                PTab(value: tb.type, label: _typeLabelOfSlug(l, tb.type)),
            ],
          ),
        if (active.rows.isEmpty)
          PResultSection(
            kind: PResultKind.empty,
            size: PResultSize.medium,
            icon: LucideIcons.fileText,
            title: l.exportPreviewEmptyTitle,
            description: l.exportEmpty,
          )
        else
          // 가리기를 바꿔 다시 받는 동안 — 같은 자리에 지금 줄 수의 목록 줄 스켈레톤(0 ~ 1초는 보이지 않게, 높이 유지).
          // 영역이 보조 기술 알림(1초 "불러오는 중…")을 맡고, 새 값이 오면 투명도로 나타난다
          PLoadingRegion(
            pending: _previewCleared,
            fallback: _PreviewRowsSkeleton(
              rows: active.rows.length,
              amount: valueAt > 0,
              measured: _measuredRows?.type == active.type
                  ? _measuredRows
                  : null,
            ),
            child: _previewCleared
                ? const SizedBox.shrink()
                : PList(
                    children: [
                      for (final (i, row) in active.rows.indexed)
                        PListItem(
                          key: _rowKey(i),
                          title: _rowTitle(l, active, row),
                          detailChild: switch (_rowTags(l, active, row)) {
                            [] => null,
                            final tags => PTagGroup(
                              size: PTagGroupSize.t3,
                              items: tags,
                            ),
                          },
                          // 뒤 값(R13 줄 금액) — 핵심 숫자 열이 있을 때
                          suffix:
                              valueAt > 0 &&
                                  valueAt < row.length &&
                                  row[valueAt].isNotEmpty
                              ? PListValue.amount(row[valueAt])
                              : null,
                        ),
                    ],
                  ),
          ),
        Padding(
          padding: _gutter,
          child: PText(
            l.exportPreviewFooter(active.rows.length, _selected.length, total),
            style: PTypography.t4.copyWith(color: c.fgNeutralSubtle),
          ),
        ),
      ],
    );
  }
}

/// 지우는 순간 잰 줄 높이 — 잴 때의 폭 · 글자 크기에서만 맞는 값이다. [rows] 의 detail 은 설명이 있던 줄인지(값은 들지 않는다).
class _MeasuredRows {
  const _MeasuredRows({
    required this.type,
    required this.width,
    required this.textScaler,
    required this.rows,
  });

  final String type;
  final double width;
  final TextScaler textScaler;
  final List<({double height, bool detail})> rows;
}

/// 미리보기 목록 줄의 기다리는 모습 — 줄 껍데기는 미리보기 줄([PListItem])과 같은 자리: 첫 칸 제목(t5) · 아래 태그 줄(t3) ·
/// 금액 열이 있으면 뒤 값(t5). 줄 수는 지금 보이던 줄 수 그대로다.
///
/// [measured] 가 있으면 줄마다 그 높이를 지킨다 — 폭이나 글자 크기가 잴 때와 다르면 버리고 제 높이로 선다. 설명이 없던 줄은
/// 설명 자리를 그리지 않는다(그리면 그 줄보다 높아진다).
class _PreviewRowsSkeleton extends StatelessWidget {
  const _PreviewRowsSkeleton({
    required this.rows,
    required this.amount,
    this.measured,
  });

  final int rows;
  final bool amount;
  final _MeasuredRows? measured;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final m = measured;
        final kept =
            m != null &&
                m.width == constraints.maxWidth &&
                m.textScaler == scaler &&
                m.rows.length == rows
            ? m.rows
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (var i = 0; i < rows; i++) _row(kept?[i])],
        );
      },
    );
  }

  Widget _row(({double height, bool detail})? kept) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PSpacing.globalGutter,
        vertical: PSpacing.x3,
      ),
      // 줄마다 하나 — 형제가 아닌 자리(Padding 안)에 두어 키가 겹치지 않는다
      child: ConstrainedBox(
        key: const ValueKey('export-preview-skeleton-row'),
        constraints: BoxConstraints(
          minHeight: kept == null
              ? 0
              : math.max(0, kept.height - PSpacing.x3 * 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: PSpacing.x0_5,
                children: [
                  PSkeleton.text(PTypography.t5, width: 120),
                  if (kept?.detail ?? true)
                    PSkeleton.text(PTypography.t3, width: 160),
                ],
              ),
            ),
            if (amount) ...[
              const SizedBox(width: PSpacing.x2),
              PSkeleton.text(PTypography.t5, width: 56),
            ],
          ],
        ),
      ),
    );
  }
}

/// 밖으로 나가는 글(채팅 앱에 남는다)의 기간 — 연도를 늘 넣는다. 못 읽으면 null.
/// ko "2026년 10월 1일~10월 31일" · en 같은 달 "Oct 1–31, 2026" · 같은 해 다른 달 "Oct 1–Nov 4, 2026" · 다른 해 "Dec 29, 2025–Jan 4, 2026".
String? exportShareRange(String start, String end) {
  final a = DateTime.tryParse(start);
  final b = DateTime.tryParse(end);
  if (a == null || b == null) return null;
  final sep = rangeSeparator();
  if (localeIsEn()) {
    if (a.year != b.year) return '${fullDate(a)}$sep${fullDate(b)}';
    final tail = a.month == b.month ? '${b.day}' : monthDay(b);
    return '${monthDay(a)}$sep$tail, ${a.year}';
  }
  final endText = a.year == b.year ? monthDay(b) : fullDate(b);
  return '${fullDate(a)}$sep$endText';
}

/// 내보내기 직접 고른 기간 시트 — ds Date Picker 기간(이어지는 달 · 빠른 기간 칩 · 바닥 "초기화" + "완료"). "완료" 는 끝까지
/// 고르기 전에는 막힌다. 열 때는 [current] 에서 시작하고, ✕ · 뒤로 가기로 닫으면 null.
Future<PDateRange?> showExportRangeSheet(
  BuildContext context, {
  required PDateRange current,
  required DateTime today,
}) {
  final l = AppLocalizations.of(context);
  return PBottomSheet.show<PDateRange>(
    context,
    dismissible: false,
    builder: (_) => SheetDraft<PDateRange?>(
      initial: current,
      builder: (context, draft, update) => PBottomSheetContent(
        title: l.exportPeriodTitle,
        closeLabel: l.actionClose,
        flushBody: true,
        body: SizedBox(
          height: PDatePicker.sheetBodyHeight(context),
          child: PDatePicker.range(
            labels: PDatePickerLabels.of(context),
            semanticLabel: l.exportPeriodTitle,
            visibleRange: PDateVisibleRange.continuous,
            presets: const [
              PDatePreset.thisWeek,
              PDatePreset.thisMonth,
              PDatePreset.lastMonth,
              PDatePreset.last3Months,
              PDatePreset.thisYear,
            ],
            value: draft,
            today: today,
            onChanged: update,
          ),
        ),
        footer: [
          PButton(
            label: l.actionReset,
            size: PButtonSize.large,
            variant: PButtonVariant.neutralWeak,
            onPressed: () => update(null),
          ),
          PButton(
            label: l.actionDone,
            size: PButtonSize.large,
            onPressed: draft?.end == null
                ? null
                : () => PBottomSheet.of(context).close(draft),
          ),
        ],
      ),
    ),
  );
}
