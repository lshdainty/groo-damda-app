// 날이 바뀌면 오늘의 별자리 · 밤하늘 · 도감을 다시 받는다(QA 12-25 안드 A4) — 앱을 켜 둔 채 자정을 넘기면 어제의
// "수집 완료" 별자리가 오늘 것으로 남아 있었다. 화면을 다시 열거나 백그라운드에서 돌아와도 그대로였다.
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/core/clock/clock.dart';
import 'package:groo_damda_app/core/clock/current_day.dart';
import 'package:groo_damda_app/features/constellation/application/constellation_providers.dart';
import 'package:groo_damda_app/features/constellation/data/constellation_repository.dart';
import 'package:groo_damda_app/features/constellation/domain/constellation.dart';

import '../todo/todo_test_support.dart';

/// 받은 횟수를 센다 — 첫 번째는 어제(수집 완료), 그 뒤는 새 날(0점).
class _CountingRepository extends ConstellationRepository {
  _CountingRepository() : super(Dio());

  int todayCalls = 0;
  int skyCalls = 0;
  int collectionCalls = 0;

  @override
  Future<ConstellationToday> today() async {
    todayCalls++;
    return todayCalls == 1
        ? constToday(collected: true, points: 5)
        : constToday(points: 0);
  }

  @override
  Future<List<SkyDay>> sky({int days = 14}) async {
    skyCalls++;
    return const [];
  }

  @override
  Future<ConstellationCollectionData> collection() async {
    collectionCalls++;
    throw UnimplementedError('도감 값은 이 시험에서 읽지 않는다 — 다시 받는지만 센다');
  }
}

/// 백그라운드로 갔다가 돌아온다 — 엔진이 보내는 차례 그대로(AppLifecycleListener 는 건너뛴 차례를 받지 않는다).
void _background(WidgetTester tester) {
  for (final s in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

void main() {
  late DateTime now;
  late _CountingRepository repo;

  Future<void> pump(WidgetTester tester) async {
    repo = _CountingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          constellationRepositoryProvider.overrideWith((ref) async => repo),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final today = ref.watch(constellationTodayProvider).value;
            ref.watch(constellationSkyProvider);
            ref.watch(constellationCollectionProvider);
            return Text(
              today == null ? '…' : (today.collected ? '수집 완료' : '진행 중'),
              textDirection: TextDirection.ltr,
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  test('dayOf — 그날 0시', () {
    expect(dayOf(DateTime(2026, 12, 25, 23, 59, 59)), DateTime(2026, 12, 25));
  });

  testWidgets('켜 둔 채 자정을 넘기면 새 날 것을 받는다 — 어제 "수집 완료" 가 남지 않는다', (tester) async {
    now = DateTime(2026, 12, 25, 23, 59, 58);
    await pump(tester);
    expect(find.text('수집 완료'), findsOneWidget);
    expect((repo.todayCalls, repo.skyCalls, repo.collectionCalls), (1, 1, 1));

    // 아직 같은 날
    now = DateTime(2026, 12, 25, 23, 59, 59);
    await tester.pump(const Duration(seconds: 1));
    expect(repo.todayCalls, 1);

    // 자정 + 1초 — 타이머가 새 날로 넘긴다
    now = DateTime(2026, 12, 26, 0, 0, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump();
    expect((repo.todayCalls, repo.skyCalls, repo.collectionCalls), (2, 2, 2));
    expect(find.text('진행 중'), findsOneWidget);
  });

  testWidgets('백그라운드에서 다음 날 돌아오면 다시 받고, 같은 날이면 받지 않는다', (tester) async {
    now = DateTime(2026, 12, 25, 10);
    await pump(tester);
    expect(repo.todayCalls, 1);

    // 같은 날 돌아옴 — 그대로
    now = DateTime(2026, 12, 25, 18);
    _background(tester);
    await tester.pump();
    expect(repo.todayCalls, 1);

    // 백그라운드 동안 타이머가 서 있다가 다음 날 돌아옴
    now = DateTime(2026, 12, 26, 9);
    _background(tester);
    await tester.pump();
    await tester.pump();
    expect(repo.todayCalls, 2);
    expect(find.text('진행 중'), findsOneWidget);
  });
}
