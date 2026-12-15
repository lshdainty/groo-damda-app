// 파일 첨부 섹션의 크기 글 — Attachment Input 과 같은 formatFileSize 꼴. ko "9.8MB"(붙여 쓴다) · en "9.8 MB"(U+00A0).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/file/application/file_providers.dart';
import 'package:groo_damda_app/features/file/data/file_repository.dart';
import 'package:groo_damda_app/features/file/domain/file_attachment.dart';
import 'package:groo_damda_app/features/file/presentation/file_attachment_section.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

const _file = FileAttachment(
  rowId: 5,
  originalName: 'receipt.pdf',
  fileSize: 9 * 1024 * 1024 + 800 * 1024,
);

class _Repo extends FileRepository {
  _Repo() : super(Dio());

  @override
  Future<List<FileAttachment>> listByReference({
    required String referenceType,
    required int referenceRowId,
  }) async => const [_file];
}

Future<void> _pump(WidgetTester tester, Locale locale) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [fileRepositoryProvider.overrideWith((ref) async => _Repo())],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: const Scaffold(
          body: FileAttachmentSection(
            referenceType: 'EXPENSE',
            referenceRowId: 1,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ko 는 크기를 붙여 쓴다 — 9.8MB', (tester) async {
    await _pump(tester, const Locale('ko'));
    expect(find.text('9.8MB'), findsOneWidget);
  });

  testWidgets('en 은 숫자와 단위를 U+00A0 으로 띄운다 — 9.8 MB', (tester) async {
    await _pump(tester, const Locale('en'));
    expect(find.text('9.8 MB'), findsOneWidget);
  });
}
