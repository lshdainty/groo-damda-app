// 가져오기 분석 실패 — 칸 아래 안내 글 세 갈래(웹 DataImportSection 과 같은 글).
//
// - 기기 오프라인: "인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요."
// - 온라인인데 서버에 닿지 못함: "서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요."
// - 서버가 답한 실패(400 등): "파일을 읽지 못했어요."
//
// 그림: `OFFLINE_SHOT_OUT=<폴더> OFFLINE_SHOT_TAG=<before|after> flutter test <이 파일>`.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/import/data/import_repository.dart';
import 'package:groo_damda_app/features/import/presentation/import_view.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/attachment_input/p_attachment_input.dart';
import 'package:groo_damda_app/shared/ds/field/p_field.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/offline_shot.dart';
import '../../support/plain_text.dart';

final _ko = lookupAppLocalizations(const Locale('ko'));
final _en = lookupAppLocalizations(const Locale('en'));

class _FailRepo extends ImportRepository {
  _FailRepo(this.error) : super(Dio());
  final ApiException error;
  int calls = 0;

  @override
  Future<ImportAnalyzeResult> analyze(File file, String source) async {
    calls++;
    throw error;
  }
}

Future<List<PAttachmentPicked>> _pick(PAttachmentSource s, int limit) async => [
  PAttachmentPicked(
    name: 'ledger.csv',
    size: 2048,
    path: '${Directory.systemTemp.path}/ledger.csv',
    type: 'text/csv',
  ),
];

Future<void> _pumpAndFail(WidgetTester tester, ApiException error) async {
  tester.view.physicalSize = const Size(360 * 3, 1000 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        importRepositoryProvider.overrideWith((ref) async => _FailRepo(error)),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => PSnackbarHost(
          closeLabel: '닫기',
          child: RepaintBoundary(key: offlineShotKey, child: child!),
        ),
        home: const Scaffold(body: ImportView(pickFiles: _pick)),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('attachment-pick')));
  await tester.pumpAndSettle();
  // 칸이 화면 아래에 있다 — 그림에 칸과 글이 함께 들게 내린다
  await tester.ensureVisible(find.byType(PAttachmentInput));
  await tester.pumpAndSettle();
}

String? _fieldError(WidgetTester tester) =>
    tester.widget<PField>(find.byType(PField).first).errorMessage;

void main() {
  setUpAll(loadOfflineShotFonts);
  tearDown(() => DeviceConnectivity.debugOffline = false);

  test('글은 웹 export:import.analyze* 와 같다(ko · en)', () {
    expect(_ko.importAnalyzeOffline, '인터넷에 연결돼 있지 않아요. 연결을 확인하고 다시 시도해주세요.');
    expect(
      _en.importAnalyzeOffline,
      "You're offline. Check your connection and try again.",
    );
    expect(_ko.importAnalyzeNetwork, '서버에 연결하지 못했어요. 잠시 뒤 다시 시도해주세요.');
    expect(
      _en.importAnalyzeNetwork,
      "Couldn't connect to the server. Please try again in a moment.",
    );
    expect(_ko.importAnalyzeFailed, '파일을 읽지 못했어요.');
    expect(_en.importAnalyzeFailed, "Couldn't read the file.");
  });

  testWidgets('기기 오프라인 — 연결을 확인하라는 글', (tester) async {
    DeviceConnectivity.debugOffline = true;
    await _pumpAndFail(
      tester,
      ApiException(code: 'NETWORK', message: 'network'),
    );
    await offlineShot(tester, 'import_analyze_offline');
    expect(_fieldError(tester), _ko.importAnalyzeOffline);
    expect(findTextContaining(_ko.importAnalyzeOffline), findsOneWidget);
  });

  testWidgets('온라인인데 서버에 닿지 못함 — 서버 연결 글', (tester) async {
    await _pumpAndFail(
      tester,
      ApiException(code: 'NETWORK', message: 'network'),
    );
    await offlineShot(tester, 'import_analyze_connect');
    expect(_fieldError(tester), _ko.importAnalyzeNetwork);
    expect(findTextContaining(_ko.importAnalyzeNetwork), findsOneWidget);
  });

  testWidgets('서버가 답한 실패(400) — 파일을 읽지 못했다는 글', (tester) async {
    await _pumpAndFail(
      tester,
      ApiException(
        code: 'IMPORT_001',
        message: '서버 글은 내지 않는다',
        statusCode: 400,
      ),
    );
    await offlineShot(tester, 'import_analyze_server');
    expect(_fieldError(tester), _ko.importAnalyzeFailed);
    expect(findTextContaining('서버 글은 내지 않는다'), findsNothing);
  });

  testWidgets('다시 시도 · 지우기 — 옛 안내 글을 걷는다', (tester) async {
    await _pumpAndFail(
      tester,
      ApiException(code: 'NETWORK', message: 'network'),
    );
    expect(_fieldError(tester), isNotNull);
    final input = tester.widget<PAttachmentInput>(
      find.byType(PAttachmentInput),
    );
    input.onRemove(input.entries.first.id);
    await tester.pumpAndSettle();
    expect(_fieldError(tester), isNull);
  });
}
