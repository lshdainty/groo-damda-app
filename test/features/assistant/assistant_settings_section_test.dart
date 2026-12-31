// 설정 > 담다 챗봇 구획 — 상태별: 쓸 수 없음 · 불러오기 실패 · 꺼짐 · 다시 동의 필요 · 켜짐/키 없음 · 켜짐/키 있음 ·
// 키 거절 · 키 모양 · 상한 범위 밖 · 상한 저장 · 키가 상태에 남지 않음. 진짜 요청 없음(가짜 저장소).
//
// 그림: `ASSIST_SHOT_OUT` 환경 변수 폴더에 상태별 PNG 를 쓴다(없으면 건너뜀). 실제 글꼴(Pretendard)로 그린다.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_settings_section.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';

const _fakeKey = 'sk-ant-TESTONLY_not_a_real_key_0000';

AssistantStatus _status({
  bool available = true,
  bool enabled = false,
  String? consentAt,
  bool consentRequired = true,
  String limit = '0.30',
  bool custom = false,
  bool key = false,
}) => AssistantStatus(
  available: available,
  enabled: enabled,
  consentAt: consentAt,
  consentRequired: consentRequired,
  dailyCostLimit: limit,
  dailyCostCustom: custom,
  dailyCostMax: '1.00',
  keyRegistered: key,
  keyRegisteredAt: key ? '2026-11-30T05:03:00' : null,
);

class _Repo extends AssistantSettingsRepository {
  _Repo(this.status, {this.keyError, this.loadError = false, this.updateError})
    : super(Dio());
  AssistantStatus status;
  ApiException? updateError;
  String? keyError;
  final bool loadError;
  final settings = <Map<String, Object?>>[];
  final keys = <String>[];
  var deletes = 0;
  var reads = 0;

  /// 있으면 쓰기가 이 약속이 풀릴 때까지 답하지 않는다
  Completer<void>? gate;
  ApiException? deleteError;

  @override
  Future<AssistantStatus> getStatus() async {
    reads++;
    if (loadError) throw ApiException(code: 'NETWORK', message: '');
    return status;
  }

  @override
  Future<AssistantStatus> updateSettings({
    bool? enabled,
    bool? consent,
    String? dailyCostLimit,
    bool resetDailyCostLimit = false,
  }) async {
    settings.add({
      'enabled': ?enabled,
      'consent': ?consent,
      'dailyCostLimit': ?dailyCostLimit,
      if (resetDailyCostLimit) 'resetDailyCostLimit': true,
    });
    await gate?.future;
    if (updateError != null) throw updateError!;
    if (dailyCostLimit == '0.99') {
      throw ApiException(code: 'ASSIST_008', message: '', statusCode: 400);
    }
    return status;
  }

  @override
  Future<AssistantStatus> registerKey(String apiKey) async {
    keys.add(apiKey);
    await gate?.future;
    if (keyError == 'NO_RESPONSE') {
      throw ApiException(code: 'NO_RESPONSE', message: '', statusCode: 504);
    }
    if (keyError != null) {
      throw ApiException(code: keyError!, message: '', statusCode: 400);
    }
    return status;
  }

  @override
  Future<AssistantStatus> deleteKey() async {
    deletes++;
    await gate?.future;
    if (deleteError != null) throw deleteError!;
    return status;
  }
}

final _shotKey = GlobalKey();

final _keyInput = find.descendant(
  of: find.byKey(const ValueKey('assistant-key-field')),
  matching: find.byType(TextField),
);

Future<(_Repo, ProviderContainer)> _pump(
  WidgetTester tester,
  _Repo repo, {
  Brightness brightness = Brightness.light,
  String locale = 'ko',
  bool snackbar = false,
}) async {
  final container = ProviderContainer(
    // 앱과 같이 자동 다시 받기는 끈다(session_scope appProviderRetry)
    retry: (_, _) => null,
    overrides: [
      assistantSettingsRepositoryProvider.overrideWith((ref) async => repo),
    ],
  );
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(375 * 2, 1100 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? GrooTheme.dark()
            : GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        // 시트 · 확인창(루트 길잡이)까지 담는다
        builder: (context, child) => RepaintBoundary(
          key: _shotKey,
          child: snackbar
              ? Material(
                  type: MaterialType.transparency,
                  child: PSnackbarHost(closeLabel: '닫기', child: child!),
                )
              : child,
        ),
        home: Scaffold(
          body: ListView(children: const [AssistantSettingsSection()]),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (repo, container);
}

Future<void> _shot(WidgetTester tester, String name) async {
  final out = Platform.environment['ASSIST_SHOT_OUT'];
  if (out == null) return;
  await tester.runAsync(() async {
    final r =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await r.toImage(pixelRatio: 2);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    await loadRealFonts();
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });

  testWidgets('쓸 수 없음(available=false) — 구획째 없다', (tester) async {
    await _pump(tester, _Repo(_status(available: false)));
    expect(find.byKey(const ValueKey('assistant-settings')), findsNothing);
    expect(findTextContaining('담다 챗봇'), findsNothing);
  });

  testWidgets('불러오기 실패 — 오류 글 + 다시 시도', (tester) async {
    await _pump(tester, _Repo(_status(), loadError: true));
    expect(
      find.byKey(const ValueKey('assistant-settings-failed')),
      findsOneWidget,
    );
    expect(findPlain(l.assistantSettingsLoadError), findsOneWidget);
    await _shot(tester, '01-load-failed');
  });

  testWidgets('꺼짐 — 켜면 동의 알림 한 장, 동의해야 {enabled, consent}', (tester) async {
    final (repo, _) = await _pump(tester, _Repo(_status()));
    expect(findPlain(l.assistantSettingsSwitchOff), findsOneWidget);
    expect(findPlain(l.assistantSettingsMaskNote), findsNothing);
    expect(findPlain(l.assistantKeyNone), findsOneWidget);
    await _shot(tester, '02-off');

    // 취소하면 아무것도 보내지 않는다
    await tester.tap(find.byKey(const ValueKey('assistant-switch')));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantConsentTitle), findsOneWidget);
    expect(findPlain(l.assistantConsentB1), findsOneWidget);
    expect(findPlain(l.assistantConsentB2(r'$0.30')), findsOneWidget);
    expect(findPlain(l.assistantConsentB3), findsOneWidget);
    await _shot(tester, '03-consent-sheet');
    await tester.tap(findText(l.assistantConsentCancel));
    await tester.pumpAndSettle();
    expect(repo.settings, isEmpty);

    await tester.tap(find.byKey(const ValueKey('assistant-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('assistant-consent-agree')));
    await tester.pumpAndSettle();
    expect(repo.settings, [
      {'enabled': true, 'consent': true},
    ]);
  });

  testWidgets('켜 둔 채 판이 낮다(consentRequired) — Callout → 다시 동의 {consent}', (
    tester,
  ) async {
    final (repo, _) = await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-01T01:05:00',
          consentRequired: true,
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('assistant-consent-again')),
      findsOneWidget,
    );
    await _shot(tester, '04-consent-again');
    await tester.tap(findText(l.assistantConsentReview));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantConsentAgain), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('assistant-consent-agree')));
    await tester.pumpAndSettle();
    expect(repo.settings, [
      {'consent': true},
    ]);
  });

  testWidgets('켜짐 · 키 없음 — 키 넣기 단추 · 금액 가리기 안내 · 끄기는 바로', (tester) async {
    final (repo, _) = await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
        ),
      ),
    );
    expect(findPlain(l.assistantKeyNone), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-key-add')), findsOneWidget);
    expect(findPlain(l.assistantSettingsMaskNote), findsOneWidget);
    expect(findTextContaining('에 켰어요'), findsOneWidget);
    await _shot(tester, '05-on-no-key');

    await tester.tap(find.byKey(const ValueKey('assistant-switch')));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantConsentTitle), findsNothing);
    expect(repo.settings, [
      {'enabled': false},
    ]);
  });

  group('켜고 끄기가 망 오류로 실패 — [다시 시도] 띠는 한 문장(snackbar.md 글)', () {
    tearDown(() => DeviceConnectivity.debugOffline = false);

    Future<void> toggleFails(WidgetTester tester) async {
      await _pump(
        tester,
        _Repo(
          _status(
            enabled: true,
            consentAt: '2026-11-30T05:02:00',
            consentRequired: false,
          ),
          updateError: ApiException(code: 'NETWORK', message: ''),
        ),
        snackbar: true,
      );
      await tester.tap(find.byKey(const ValueKey('assistant-switch')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('온라인 — "서버에 연결하지 못했어요." 앞 문장만 + [다시 시도]', (tester) async {
      await toggleFails(tester);
      expect(findPlain('서버에 연결하지 못했어요.'), findsOneWidget);
      expect(findTextContaining('잠시 뒤 다시 시도'), findsNothing);
      expect(findText(l.actionRetry), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets('오프라인 — "인터넷에 연결돼 있지 않아요." 앞 문장만 + [다시 시도]', (tester) async {
      DeviceConnectivity.debugOffline = true;
      await toggleFails(tester);
      expect(findPlain('인터넷에 연결돼 있지 않아요.'), findsOneWidget);
      expect(findTextContaining('연결을 확인하고'), findsNothing);
      expect(findText(l.actionRetry), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });
  });

  // QA 5차 8 — 줄 끝에 [바꾸기] [지우기] 둘을 두면 AX5 en 에서 본문이 한 글자 폭으로 눌리고 넘쳤다. 판정 B(list.md "줄의 동작은
  // 들어간 화면에"): 키가 있으면 줄 전체가 수정 시트를 열고, 바꾸기는 그 시트의 본 일 · 지우기는 바닥 왼쪽 [지우기] 다.
  testWidgets('켜짐 · 키 있음 — 줄을 누르면 수정 시트, 바닥 왼쪽 [지우기] → 확인창 → 지움', (
    tester,
  ) async {
    final on = _status(
      enabled: true,
      consentAt: '2026-11-30T05:02:00',
      consentRequired: false,
      key: true,
    );
    final (repo, _) = await _pump(tester, _Repo(on), snackbar: true);
    expect(findTextContaining('등록됨 · '), findsOneWidget);
    // 줄 끝 글 단추가 없다 — 줄이 버튼이다
    expect(find.byKey(const ValueKey('assistant-key-replace')), findsNothing);
    expect(find.byKey(const ValueKey('assistant-key-delete')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-key-row')),
        matching: find.byType(PButton),
      ),
      findsNothing,
    );
    await _shot(tester, '06-on-key');

    await tester.tap(find.byKey(const ValueKey('assistant-key-row')));
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantKeyReplaceTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-key-field')), findsOneWidget);
    // 바닥 — 왼쪽 [지우기](ghost critical) + 오른쪽 [바꾸기], [취소] 는 없다(위 닫기 버튼)
    final delete = find.widgetWithText(PButton, l.assistantKeyDelete);
    expect(delete, findsOneWidget);
    final deleteButton = tester.widget<PButton>(delete);
    expect(deleteButton.variant, PButtonVariant.ghost);
    expect(deleteButton.ghostColor, PButtonGhostColor.critical);
    expect(
      find.widgetWithText(PButton, l.assistantConsentCancel),
      findsNothing,
    );
    expect(
      tester.getCenter(delete).dx,
      lessThan(
        tester.getCenter(find.byKey(const ValueKey('assistant-key-submit'))).dx,
      ),
    );
    await _shot(tester, '07-key-edit-sheet');

    // 확인창에서 취소하면 지우지 않고 시트는 그대로다
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(findPlain(l.assistantKeyDeleteTitle), findsOneWidget);
    expect(findPlain(l.assistantKeyDeleteDesc), findsOneWidget);
    await tester.tap(findText(l.actionCancel).last);
    await tester.pumpAndSettle();
    expect(repo.deletes, 0);
    expect(find.byKey(const ValueKey('assistant-key-field')), findsOneWidget);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await _shot(tester, '07b-key-delete-confirm');
    // 지운 뒤 서버 상태는 키 없음이다 — 줄이 다시 받아 [키 넣기] 로 돌아간다
    repo.status = _status(
      enabled: true,
      consentAt: '2026-11-30T05:02:00',
      consentRequired: false,
    );
    await tester.tap(findText(l.assistantKeyDelete).last);
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);
    expect(find.byKey(const ValueKey('assistant-key-field')), findsNothing);
    expect(findPlain(l.assistantKeyDeleted), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-key-add')), findsOneWidget);
    expect(findPlain(l.assistantKeyNone), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('켜짐 · 키 있음 — 수정 시트에서 바꾸기(새 키) → 시트가 닫히고 알림', (tester) async {
    final (repo, _) = await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
          key: true,
        ),
      ),
      snackbar: true,
    );
    await tester.tap(find.byKey(const ValueKey('assistant-key-row')));
    await tester.pumpAndSettle();
    // 모양이 틀리면 보내지 않는다 — 바꾸기 흐름의 검증 그대로
    await tester.enterText(_keyInput, 'sk-proj-abcdefghijk');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, isEmpty);
    expect(findPlain(l.assistantKeyInvalidFormat), findsOneWidget);

    await tester.enterText(_keyInput, _fakeKey);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, [_fakeKey]);
    expect(repo.deletes, 0);
    expect(find.byKey(const ValueKey('assistant-key-field')), findsNothing);
    expect(findPlain(l.assistantKeyReplaced), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  // 제목 · 제출 단추 · 저장 알림은 늘 같은 동사다(button.md 206 "라벨은 사용자가 할 행동") — 키 없음은 넣기, 키 있음은 바꾸기.
  // 두 경우 × ko · en 의 세 자리를 글 그대로 고정한다.
  for (final (locale, hasKey, title, submit, snack) in [
    ('ko', false, 'Anthropic 키 넣기', '넣기', '키를 넣었어요.'),
    ('en', false, 'Add Anthropic key', 'Add', 'Key added.'),
    ('ko', true, 'Anthropic 키 바꾸기', '바꾸기', '키를 바꿨어요.'),
    ('en', true, 'Replace Anthropic key', 'Replace', 'Key replaced.'),
  ]) {
    testWidgets(
      '$locale · ${hasKey ? '키 있음' : '키 없음'} — 제목 "$title" · 단추 "$submit" · 알림 "$snack"',
      (tester) async {
        final status = _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
          key: hasKey,
        );
        final (repo, _) = await _pump(
          tester,
          _Repo(status),
          locale: locale,
          snackbar: true,
        );
        await tester.tap(
          find.byKey(
            ValueKey(hasKey ? 'assistant-key-row' : 'assistant-key-add'),
          ),
        );
        await tester.pumpAndSettle();
        expect(findPlain(title), findsOneWidget);
        final submitButton = tester.widget<PButton>(
          find.byKey(const ValueKey('assistant-key-submit')),
        );
        expect(submitButton.label, submit);
        await _shot(
          tester,
          '10-key-verb-$locale-${hasKey ? 'replace' : 'add'}',
        );
        await tester.enterText(_keyInput, _fakeKey);
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
        await tester.pumpAndSettle();
        expect(repo.keys, [_fakeKey]);
        expect(findPlain(snack), findsOneWidget);
        await _shot(
          tester,
          '11-key-verb-snack-$locale-${hasKey ? 'replace' : 'add'}',
        );
        await tester.pump(const Duration(seconds: 7));
      },
    );
  }

  testWidgets('키 모양 — 보내지 않고 칸 아래 오류 · 값은 남긴다', (tester) async {
    final (repo, _) = await _pump(tester, _Repo(_status()));
    await tester.tap(find.byKey(const ValueKey('assistant-key-add')));
    await tester.pumpAndSettle();
    await tester.enterText(_keyInput, 'sk-proj-abcdefghijk');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, isEmpty);
    expect(findPlain(l.assistantKeyInvalidFormat), findsOneWidget);
    expect(
      tester.widget<TextField>(_keyInput).controller!.text,
      'sk-proj-abcdefghijk',
    );

    await tester.enterText(_keyInput, 'sk-ant-short');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, isEmpty);
    expect(findPlain(l.assistantKeyInvalidLength), findsOneWidget);
  });

  testWidgets('키 거절(ASSIST_006) — 문장 · 보낸 뒤 칸은 비었다', (tester) async {
    final (repo, _) = await _pump(
      tester,
      _Repo(_status(), keyError: 'ASSIST_006'),
    );
    await tester.tap(find.byKey(const ValueKey('assistant-key-add')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(_keyInput);
    // 가린 칸 · 사전 · 추천 · 자동 고침 · 자동 완성 끔
    expect(field.obscureText, isTrue);
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    expect(field.autofillHints ?? const <String>[], isEmpty);
    await tester.enterText(_keyInput, _fakeKey);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, [_fakeKey]);
    expect(findPlain(l.assistantErrAssist006), findsOneWidget);
    expect(tester.widget<TextField>(_keyInput).controller!.text, isEmpty);
    await _shot(tester, '08-key-rejected');
  });

  testWidgets('키 등록 성공 — 시트가 닫히고 키는 화면 · 상태 어디에도 없다', (tester) async {
    final (repo, container) = await _pump(tester, _Repo(_status()));
    await tester.tap(find.byKey(const ValueKey('assistant-key-add')));
    await tester.pumpAndSettle();
    await _shot(tester, '09-key-sheet');
    await tester.enterText(_keyInput, _fakeKey);
    await tester.pump();
    final ctrl = tester.widget<TextField>(_keyInput).controller!;
    await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
    await tester.pumpAndSettle();
    expect(repo.keys, [_fakeKey]);
    expect(ctrl.text, isEmpty, reason: '보낸 뒤 컨트롤러를 비운다');
    expect(find.byKey(const ValueKey('assistant-key-field')), findsNothing);
    // 화면의 어떤 글에도 키 조각이 없다
    expect(findTextContaining('sk-ant-TESTONLY'), findsNothing);
    expect(findTextContaining('0000'), findsNothing);
    // 상태(provider)에는 키를 담는 칸이 없다 — 받은 값을 글로 펴도 키가 없다
    final s = container.read(assistantStatusProvider).value!;
    final dump = [
      s.available,
      s.enabled,
      s.consentAt,
      s.consentRequired,
      s.dailyCostLimit,
      s.dailyCostCustom,
      s.dailyCostMax,
      s.keyRegistered,
      s.keyRegisteredAt,
    ].join('|');
    expect(dump.contains('sk-ant'), isFalse);
  });

  testWidgets('상한 — 범위 밖 · 저장(글자) · 서버 거절(ASSIST_008)', (tester) async {
    final (repo, _) = await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
          key: true,
          custom: true,
          limit: '0.50',
        ),
      ),
    );
    final input = find.descendant(
      of: find.byKey(const ValueKey('assistant-limit-field')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(input).controller!.text, '0.50');
    expect(findPlain(r'$0.01~$1.00 · 기본 $0.30'), findsOneWidget);
    expect(find.byKey(const ValueKey('assistant-limit-reset')), findsOneWidget);

    await tester.enterText(input, '1.5');
    await tester.pump();
    expect(
      findPlain(l.assistantLimitOutOfRange(r'$0.01', r'$1.00')),
      findsOneWidget,
    );
    await _shot(tester, '10-limit-out-of-range');
    await tester.tap(find.byKey(const ValueKey('assistant-limit-save')));
    await tester.pump();
    expect(repo.settings, isEmpty, reason: '범위 밖은 보내지 않는다');

    await tester.enterText(input, '0');
    await tester.pump();
    expect(
      findPlain(l.assistantLimitOutOfRange(r'$0.01', r'$1.00')),
      findsOneWidget,
    );

    await tester.enterText(input, '0.4');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-limit-save')));
    await tester.pumpAndSettle();
    expect(repo.settings.last, {'dailyCostLimit': '0.40'});

    await tester.enterText(input, '0.99');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('assistant-limit-save')));
    await tester.pumpAndSettle();
    expect(
      findPlain(l.assistantErrAssist008(r'$0.01', r'$1.00')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('assistant-limit-reset')));
    await tester.pumpAndSettle();
    expect(repo.settings.last, {'resetDailyCostLimit': true});
  });

  group('바꾸다 실패하면 무엇이 안 됐는지 말한다', () {
    AssistantStatus on({
      bool enabled = true,
      bool again = false,
      bool key = false,
      bool custom = false,
    }) => _status(
      enabled: enabled,
      consentAt: '2026-11-30T05:02:00',
      consentRequired: again,
      key: key,
      custom: custom,
      limit: custom ? '0.50' : '0.30',
    );
    Future<void> tap(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    Future<void> enterKey(WidgetTester tester) async {
      await tester.enterText(_keyInput, _fakeKey);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('assistant-key-submit')));
      await tester.pump();
    }

    const later = '잠시 뒤 다시 시도해주세요.';
    const unconfirmed = '담다 챗봇 설정이 바뀌었는지 확인하지 못했어요.';
    // 이름 · 상태 · 한 일 · 첫 문장 · 화면에 있을 때 [다시 시도] 가 붙는가(붙으면 한 문장)
    final cases =
        <
          (
            String,
            AssistantStatus,
            Future<void> Function(WidgetTester),
            String,
            bool,
          )
        >[
          (
            '켜기',
            on(enabled: false),
            (t) async {
              await t.tap(find.byKey(const ValueKey('assistant-switch')));
              await t.pump();
            },
            '담다 챗봇을 켜지 못했어요.',
            true,
          ),
          (
            '동의하고 켜기',
            _status(),
            (t) async {
              await tap(t, 'assistant-switch');
              await t.tap(
                find.byKey(const ValueKey('assistant-consent-agree')),
              );
              await t.pump();
              await t.pump(const Duration(milliseconds: 400));
            },
            '담다 챗봇을 켜지 못했어요.',
            true,
          ),
          (
            '끄기',
            on(),
            (t) async {
              await t.tap(find.byKey(const ValueKey('assistant-switch')));
              await t.pump();
            },
            '담다 챗봇을 끄지 못했어요.',
            true,
          ),
          (
            '다시 동의',
            on(again: true),
            (t) async {
              await t.tap(findText(l.assistantConsentReview));
              await t.pumpAndSettle();
              await t.tap(
                find.byKey(const ValueKey('assistant-consent-agree')),
              );
              await t.pump();
              await t.pump(const Duration(milliseconds: 400));
            },
            '담다 챗봇 동의를 저장하지 못했어요.',
            true,
          ),
          (
            '상한 저장',
            on(),
            (t) async {
              await t.enterText(
                find.descendant(
                  of: find.byKey(const ValueKey('assistant-limit-field')),
                  matching: find.byType(TextField),
                ),
                '0.40',
              );
              await t.pump();
              await t.tap(find.byKey(const ValueKey('assistant-limit-save')));
              await t.pump();
            },
            '담다 챗봇의 하루 요금 상한을 바꾸지 못했어요.',
            false,
          ),
          (
            '상한 기본으로',
            on(custom: true),
            (t) async {
              await t.tap(find.byKey(const ValueKey('assistant-limit-reset')));
              await t.pump();
            },
            '담다 챗봇의 하루 요금 상한을 바꾸지 못했어요.',
            true,
          ),
          (
            '키 넣기',
            on(),
            (t) async {
              await tap(t, 'assistant-key-add');
              await enterKey(t);
            },
            'Anthropic 키를 넣지 못했어요.',
            false,
          ),
          (
            '키 바꾸기',
            on(key: true),
            (t) async {
              await tap(t, 'assistant-key-row');
              await enterKey(t);
            },
            'Anthropic 키를 바꾸지 못했어요.',
            false,
          ),
          (
            '키 지우기',
            on(key: true),
            (t) async {
              await tap(t, 'assistant-key-row');
              await t.tap(find.widgetWithText(PButton, l.assistantKeyDelete));
              await t.pumpAndSettle();
              await t.tap(findText(l.assistantKeyDelete).last);
              await t.pump();
            },
            'Anthropic 키를 지우지 못했어요.',
            true,
          ),
        ];
    void failWith(_Repo repo, String code) {
      final e = ApiException(code: code, message: '');
      repo
        ..updateError = e
        ..deleteError = e
        ..keyError = code;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    /// 화면을 떠난다 — 시트 · 확인창 · 설정이 모두 사라진다
    void leave(WidgetTester tester) => unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const Scaffold()),
            (_) => false,
          ),
    );

    for (final (i, name) in const [
      '켜기',
      '동의하고 켜기',
      '끄기',
      '다시 동의',
      '상한 저장',
      '상한 기본으로',
      '키 넣기',
      '키 바꾸기',
      '키 지우기',
    ].indexed) {
      testWidgets('$name — 까닭을 모르는 실패', (tester) async {
        final (_, status, act, first, retry) = cases[i];
        final (repo, _) = await _pump(tester, _Repo(status), snackbar: true);
        failWith(repo, 'HTTP_500');
        await act(tester);
        await settle(tester);
        expect(findPlain(retry ? first : '$first $later'), findsOneWidget);
        expect(findText(l.actionRetry), retry ? findsOneWidget : findsNothing);
        expect(findTextContaining('문제가 생겼어요'), findsNothing);
        await _shot(tester, '20-fail-$i');
        await tester.pump(const Duration(seconds: 7));
      });

      testWidgets('$name — 502 · 504 는 바뀌었는지 모른다고 말하고 다시 받는다', (tester) async {
        final (_, status, act, first, _) = cases[i];
        final (repo, _) = await _pump(tester, _Repo(status), snackbar: true);
        failWith(repo, 'NO_RESPONSE');
        final reads = repo.reads;
        await act(tester);
        await settle(tester);
        expect(findPlain(unconfirmed), findsOneWidget);
        expect(findTextContaining(first), findsNothing);
        expect(repo.reads, greaterThan(reads));
        await tester.pump(const Duration(seconds: 7));
      });

      // 지우는 동안은 확인창이 막아 떠날 수 없다 — 띠의 [다시 시도] 로 본다(아래)
      if (name != '키 지우기') {
        for (final code in ['ASSIST_004', 'NETWORK']) {
          testWidgets('$name — 떠난 뒤 $code 는 무엇이 안 됐는지, [다시 시도] 없이', (
            tester,
          ) async {
            final (_, status, act, first, _) = cases[i];
            final (repo, _) = await _pump(
              tester,
              _Repo(status),
              snackbar: true,
            );
            failWith(repo, code);
            repo.gate = Completer();
            await act(tester);
            leave(tester);
            await settle(tester);
            repo.gate!.complete();
            await settle(tester);
            expect(findPlain('$first $later'), findsOneWidget);
            expect(findText(l.actionRetry), findsNothing);
            await tester.pump(const Duration(seconds: 7));
          });
        }
      }
    }

    for (final i in [2, 8]) {
      testWidgets(
        '띠가 떠 있는 채 떠나 [다시 시도] 가 또 실패하면 [다시 시도] 없이(${i == 2 ? '끄기' : '키 지우기'})',
        (tester) async {
          final (_, status, act, first, _) = cases[i];
          final (repo, _) = await _pump(tester, _Repo(status), snackbar: true);
          failWith(repo, 'NETWORK');
          await act(tester);
          await settle(tester);
          leave(tester);
          await settle(tester);
          await tester.tap(findText(l.actionRetry));
          await settle(tester);
          expect(repo.settings.length + repo.deletes, 2);
          expect(findPlain('$first $later'), findsOneWidget);
          expect(findText(l.actionRetry), findsNothing);
          expect(findPlain(l.assistantKeyDeleted), findsNothing);
          await tester.pump(const Duration(seconds: 7));
        },
      );
    }
  });

  testWidgets('그림 — 다크 · 영어 켜짐/키 있음', (tester) async {
    await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
          key: true,
        ),
      ),
      brightness: Brightness.dark,
    );
    expect(tester.takeException(), isNull);
    await _shot(tester, '11-on-key-dark');
  });

  testWidgets('그림 — 영어 켜짐/키 있음 · 넘침 없음', (tester) async {
    await _pump(
      tester,
      _Repo(
        _status(
          enabled: true,
          consentAt: '2026-11-30T05:02:00',
          consentRequired: false,
          key: true,
        ),
      ),
      locale: 'en',
    );
    expect(tester.takeException(), isNull);
    await _shot(tester, '12-on-key-en');
  });
}
