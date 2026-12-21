// QA 5차 8 — 설정 › 담다 챗봇 › Anthropic 키 줄, 아주 큰 글자(AX5 53/17) · en · 폭 320 · 402.
//
// 고치기 전: 키가 있으면 줄 끝에 [Replace] [Delete] 글 단추 둘이 섰다. 좁은 줄(16em 미만)에서도 조작 요소는 줄 끝에 남으므로
// (list.md "큰 글자에서 값을 본문 아래로"), 두 단추 묶음(~357)이 줄 안 폭(272 · 354)보다 넓어 본문이 0 폭 — 제목이 한 글자씩
// 세로로 쌓이고 줄이 넘쳤다(320 85px · 402 2.9px). 판정 B(list.md "줄의 동작은 들어간 화면에"): 키가 있으면 줄 전체가 수정
// 시트를 여는 누르는 줄(끝 꺾쇠)이고, 바꾸기 · 지우기는 그 시트에 둔다. 키가 없으면 [Add key] 하나라 줄 끝 단추 그대로다.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_settings_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_status.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_settings_section.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);

AssistantStatus _status({required bool key}) => AssistantStatus(
  available: true,
  enabled: true,
  consentAt: '2026-11-30T05:02:00',
  consentRequired: false,
  dailyCostLimit: '0.30',
  dailyCostCustom: false,
  dailyCostMax: '1.00',
  keyRegistered: key,
  keyRegisteredAt: key ? '2026-12-01T07:40:00' : null,
);

class _Repo extends AssistantSettingsRepository {
  _Repo(this.status) : super(Dio());
  final AssistantStatus status;

  @override
  Future<AssistantStatus> getStatus() async => status;
}

/// 줄을 띄우고 넘침 글을 모은다.
Future<List<String>> _pump(
  WidgetTester tester, {
  required double width,
  required bool key,
}) async {
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      assistantSettingsRepositoryProvider.overrideWith(
        (ref) async => _Repo(_status(key: key)),
      ),
    ],
  );
  addTearDown(container.dispose);
  tester.view.physicalSize = Size(width * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final errors = <String>[];
  final old = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(d.exceptionAsString());
  try {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: GrooTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: _ax5),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(children: const [AssistantSettingsSection()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  } finally {
    FlutterError.onError = old;
  }
  return errors;
}

Finder get _row => find.byKey(const ValueKey('assistant-key-row'));

double _bodyWidth(WidgetTester tester) => tester
    .getSize(
      find.descendant(
        of: _row,
        matching: find.byKey(const ValueKey('plist-body')),
      ),
    )
    .width;

void main() {
  setUpAll(loadRealFonts);

  testWidgets('키 있음 — 줄 하나가 한 노드(제목 · 설명, 버튼)로 읽히고 꺾쇠는 읽지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, width: 402, key: true);
    final node = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^Anthropic key\nAdded · ')),
    );
    expect(
      node,
      matchesSemantics(
        label: node.label,
        isButton: true,
        hasTapAction: true,
        isEnabled: true,
        hasEnabledState: true,
      ),
    );
    handle.dispose();
  });

  for (final width in [320.0, 402.0]) {
    testWidgets('키 있음 · AX5 en · 폭 $width — 넘침 0, 본문이 줄 안 폭을 쓴다', (
      tester,
    ) async {
      final errors = await _pump(tester, width: width, key: true);
      expect(errors.where((e) => e.contains('overflowed')), isEmpty);
      expect(
        find.descendant(of: _row, matching: find.byType(PButton)),
        findsNothing,
      );
      // 줄 안 폭(폭 − 좌우 24) − 꺾쇠(18) − 뒤 여백 — 한 글자 폭(53)이 아니라 줄 대부분을 쓴다
      expect(_bodyWidth(tester), greaterThan((width - 48) * 0.8));
      // 제목이 한 글자씩 쌓이지 않는다 — 줄 높이가 제목 · 설명 몇 줄 남짓
      expect(tester.getSize(_row).height, lessThan(700));
    });

    testWidgets('키 있음 · AX5 en · 폭 $width — 수정 시트(바닥 [Delete] + [Add])도 넘침 0', (
      tester,
    ) async {
      await _pump(tester, width: width, key: true);
      final errors = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.exceptionAsString());
      try {
        await tester.tap(_row);
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = old;
      }
      expect(errors.where((e) => e.contains('overflowed')), isEmpty);
      expect(find.byKey(const ValueKey('assistant-key-field')), findsOneWidget);
      expect(find.widgetWithText(PButton, 'Delete'), findsOneWidget);
    });

    testWidgets('키 없음 · AX5 en · 폭 $width — [Add key] 는 줄 끝 단추 그대로', (
      tester,
    ) async {
      final errors = await _pump(tester, width: width, key: false);
      expect(errors.where((e) => e.contains('overflowed')), isEmpty);
      expect(find.byKey(const ValueKey('assistant-key-add')), findsOneWidget);
      // 줄 끝 — 단추가 본문 오른쪽에 선다
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('assistant-key-add'))).dx,
        greaterThan(
          tester
              .getTopLeft(
                find.descendant(
                  of: _row,
                  matching: find.byKey(const ValueKey('plist-body')),
                ),
              )
              .dx,
        ),
      );
    });
  }
}
