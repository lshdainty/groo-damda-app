import 'package:flutter_test/flutter_test.dart';
import 'package:groo_damda_app/features/export/data/export_repository.dart';

void main() {
  test('미리보기 표 — 서버의 키(type · columns)를 읽는다', () {
    final t = ExportPreviewTable.fromJson({
      'type': 'expense',
      'columns': ['date', 'amount'],
      'rows': [
        ['2026-12-01 09:00', '12000'],
      ],
      'totalCount': 3,
    });
    expect(t.type, 'expense');
    expect(t.columns, ['date', 'amount']);
    expect(t.rows.single, ['2026-12-01 09:00', '12000']);
    expect(t.totalCount, 3);
  });

  test('종류별 건수 — type(slug) · count 만 읽는다', () {
    final c = ExportTypeCount.fromJson({'type': 'todo', 'count': 5});
    expect(c.type, 'todo');
    expect(c.count, 5);
  });
}
