import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';
import 'package:groo_damda_app/features/export/presentation/export_cell.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';

void main() {
  test('미리보기 표 — 서버의 키(type · columns 의 key · kind)를 읽는다', () {
    final t = ExportPreviewTable.fromJson({
      'type': 'expense',
      'columns': [
        {'key': 'date', 'kind': 'text'},
        {'key': 'amount', 'kind': 'text'},
      ],
      'rows': [
        ['2026-12-01 09:00', '12000'],
      ],
      'totalCount': 3,
    });
    expect(t.type, 'expense');
    expect(t.columns.map((c) => c.key), ['date', 'amount']);
    expect(t.columns.map((c) => c.kind), ['text', 'text']);
    expect(t.rows.single, ['2026-12-01 09:00', '12000']);
    expect(t.totalCount, 3);
  });

  test('종류별 건수 — type(slug) · count 만 읽는다', () {
    final c = ExportTypeCount.fromJson({'type': 'todo', 'count': 5});
    expect(c.type, 'todo');
    expect(c.count, 5);
  });

  test(
    '셀 키 — 서버 enum 값 전부 · true · false 가 en · ko 이름으로 바뀐다(모르는 값 · 글은 그대로)',
    () {
      const values = {
        'boolean': ['true', 'false'],
        'expenseType': ['INCOME', 'EXPENSE', 'TRANSFER'],
        'assetType': [
          'BANK_ACCOUNT',
          'CREDIT_CARD',
          'CHECK_CARD',
          'CASH',
          'SAVINGS',
          'LOAN',
          'INVESTMENT',
        ],
        'paymentMethod': ['CARD', 'CASH', 'TRANSFER', 'OTHER'],
        'eventType': ['PERSONAL', 'WORK', 'BIRTHDAY', 'HOLIDAY'],
        'todoType': ['TASK', 'NOTE'],
        'todoStatus': ['PENDING', 'IN_PROGRESS', 'COMPLETED'],
        'todoPriority': ['HIGH', 'MEDIUM', 'LOW'],
      };
      final hangul = RegExp('[ㄱ-ㆎ가-힣]');
      final en = lookupAppLocalizations(const Locale('en'));
      final ko = lookupAppLocalizations(const Locale('ko'));
      for (final MapEntry(key: kind, value: vs) in values.entries) {
        for (final v in vs) {
          expect(exportCellText(en, kind, v), isNot(v), reason: '$kind.$v en');
          expect(exportCellText(en, kind, v), isNot(contains(hangul)));
          expect(
            exportCellText(ko, kind, v),
            contains(hangul),
            reason: '$kind.$v ko',
          );
        }
      }
      expect(exportCellText(en, 'text', 'Lunch'), 'Lunch');
      expect(exportCellText(en, 'paymentMethod', 'KAKAO'), 'KAKAO');
      expect(
        exportCellText(ko, 'todoPriority', 'HIGH'),
        ko.todoPriorityImportant,
      );
      expect(exportCellText(ko, 'boolean', 'false'), '아니오');
    },
  );
}
