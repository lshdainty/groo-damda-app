/// 담다 챗봇 설정 providers.
///
/// 상태는 autoDispose 다 — 설정 화면(push)이 열릴 때마다 새로 받고, 닫히면 버린다. keepAlive 가 아니므로
/// `keep_alive_refresh` 에 올리지 않는다. 켜기 · 키 · 상한을 바꾼 뒤에는 부르는 쪽이 [assistantStatusProvider] 를 비운다.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:groo_damda_app/core/network/dio_provider.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';

final assistantSettingsRepositoryProvider =
    FutureProvider<AssistantSettingsRepository>((ref) async {
      final dio = await ref.watch(dioProvider.future);
      return AssistantSettingsRepository(dio);
    });

/// 내 담다 챗봇 상태 — 실패는 실패로 던진다(설정 구획이 "불러오지 못했어요" 를 말한다).
final assistantStatusProvider = FutureProvider.autoDispose<AssistantStatus>((
  ref,
) async {
  final repo = await ref.watch(assistantSettingsRepositoryProvider.future);
  return repo.getStatus();
});
