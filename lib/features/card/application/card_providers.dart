import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/card/data/card_repository.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart'
    hide CardPerformance;
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/card/domain/card_performance.dart';

final cardRepositoryProvider = FutureProvider<CardRepository>((ref) async {
  final dio = await ref.watch(dioProvider.future);
  return CardRepository(dio);
});

/// 카드 검색 키 — front 4개 필터 + 페이지네이션 모두 지원.
typedef CardSearchKey = ({
  String? keyword,
  String? cardType, // CREDIT/CHECK
  String? benefitType,
  bool? includeDiscontinued,
  int page,
  int size,
});

CardSearchKey defaultCardSearchKey({
  String? keyword,
  String? cardType,
  String? benefitType,
  bool? includeDiscontinued,
  int page = 0,
  int size = 30,
}) => (
  keyword: keyword,
  cardType: cardType,
  benefitType: benefitType,
  includeDiscontinued: includeDiscontinued,
  page: page,
  size: size,
);

/// 한 페이지 검색 결과 (메타 포함).
///
/// autoDispose 다 — 보는 화면이 없으면 받은 값 · 실패를 버린다. 카드 상품 시트가 오프라인 때 받은 실패를 들고 있어, 망을
/// 되살린 뒤 시트를 다시 열어도 요청 없이 실패가 바로 뜨던 것을 막는다(데이터 신선도 — keep_alive_refresh 대상 아님).
/// 카드 혜택 화면은 쪽마다 `ref.read(..future)` 로 한 번 받아 제 목록에 쌓는다.
final cardCatalogPageProvider = FutureProvider.autoDispose
    .family<CardCatalogPage, CardSearchKey>((ref, key) async {
      final repo = await ref.watch(cardRepositoryProvider.future);
      return repo.searchPage(
        keyword: key.keyword,
        cardType: key.cardType,
        benefitType: key.benefitType,
        includeDiscontinued: key.includeDiscontinued,
        page: key.page,
        size: key.size,
      );
    });

final cardCatalogDetailProvider = FutureProvider.autoDispose
    .family<CardCatalogDetail, int>((ref, id) async {
      final repo = await ref.watch(cardRepositoryProvider.future);
      return repo.detail(id);
    });

/// 카드 월 실적 조회 (#371).
typedef CardPerformanceKey = ({int assetRowId, String yearMonth});

final cardPerformanceProvider =
    FutureProvider.family<CardPerformance, CardPerformanceKey>((
      ref,
      key,
    ) async {
      final repo = await ref.watch(cardRepositoryProvider.future);
      return repo.performance(
        assetRowId: key.assetRowId,
        yearMonth: key.yearMonth,
      );
    });
