// 목록 끝 [다시 시도] 와 줄 하나가 실패 자리인 곳(표시 설정)의 초점 — 단추가 남는 동안(로딩 · 또 실패)은 그 단추, 받으면 새로 받은 첫 줄,
// 새 줄 없이 끝났으면 받아 둔 마지막 줄, 줄이 초점을 받지 않는 목록이면 목록의 제목. 줄 하나가 실패 자리면 되살아난 그 줄(다른 줄이
// 함께 돌아와도 누른 줄, 누른 줄이 사라졌을 때만 돌아온 앞의 줄).
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/device_connectivity.dart';
import 'package:groo_damda_app/features/assistant/application/assistant_chat_providers.dart';
import 'package:groo_damda_app/features/assistant/data/assistant_chat_repository.dart';
import 'package:groo_damda_app/features/assistant/domain/assistant_chat.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_history_view.dart';
import 'package:groo_damda_app/features/card/application/card_providers.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog.dart';
import 'package:groo_damda_app/features/card/domain/card_catalog_page.dart';
import 'package:groo_damda_app/features/card/presentation/card_benefits_screen.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/infinite_list/p_infinite_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/list/p_list_header.dart';
import 'package:groo_damda_app/shared/ds/overlay/p_focus_return.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';

import '../support/plain_text.dart';
import '../support/tab_to.dart';

class _Net implements Connectivity {
  final _changes = StreamController<List<ConnectivityResult>>.broadcast();

  void back() => _changes.add([ConnectivityResult.wifi]);

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _changes.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.none,
  ];
}

/// 다시 받기의 끝 — 새 줄이 붙고 더 있다 · 새 줄이 붙고 끝 · 새 줄 없이 끝(끝 글) · 새 줄 없이 자리째 사라짐 · 또 실패.
enum _Then { more, last, none, gone, fail }

/// 지어낸 긴 목록 — 앞 단추 · 머리 · 줄 셋 · 목록 끝 · 그 아래 다른 목록.
class _Long extends StatefulWidget {
  const _Long({this.rowsFocusable = true, this.rows = 3});
  final bool rowsFocusable;
  final int rows;

  @override
  State<_Long> createState() => _LongState();
}

class _LongState extends State<_Long> {
  late var rows = [for (var i = 0; i < widget.rows; i++) '줄 $i'];
  PInfiniteListStatus? status = PInfiniteListStatus.error;
  bool retrying = false;
  int asked = 0;

  void finish(_Then then) => setState(() {
    retrying = false;
    if (then == _Then.fail) return;
    if (then == _Then.more || then == _Then.last) {
      rows = [...rows, '새 줄 0', '새 줄 1'];
    }
    status = switch (then) {
      _Then.more => PInfiniteListStatus.loading,
      _Then.gone => null,
      _ => PInfiniteListStatus.end,
    };
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      children: [
        TextButton(onPressed: () {}, child: const Text('앞 단추')),
        const PListHeader(title: '지어낸 목록'),
        PList(
          children: [
            for (final r in rows)
              widget.rowsFocusable
                  ? PListButtonItem(title: r, onTap: () {})
                  : PListItem(title: r),
          ],
        ),
        if (status != null)
          PInfiniteListEnd(
            status: status!,
            retrying: retrying,
            onRetry: () => setState(() {
              asked++;
              retrying = true;
            }),
          ),
        const PListHeader(title: '다른 목록'),
        PList(
          children: [PListButtonItem(title: '다른 줄', onTap: () {})],
        ),
      ],
    ),
  );
}

/// 줄마다 따로 실패하는 지어낸 목록.
class _Rows extends StatefulWidget {
  const _Rows(this.failed);
  final Set<int> failed;

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  late var failed = widget.failed;

  /// 한 줄을 눌렀을 때 함께 돌아오는 줄들.
  Set<int> back = {};

  /// 그때 목록에서 사라지는 줄들.
  Set<int> leave = {};
  Set<int> gone = {};

  /// 누른 뒤 늦게 온 응답.
  void settle(Set<int> rows) =>
      setState(() => failed = failed.difference(rows));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      children: [
        TextButton(onPressed: () {}, child: const Text('앞 단추')),
        PList(
          children: [
            for (var i = 0; i < 4; i++)
              if (!gone.contains(i))
                PFocusRow(
                  child: failed.contains(i)
                      ? PListItem(
                          title: '줄 $i',
                          suffix: PListAction(
                            child: PKeepFocusWhenGone(
                              to: PFocusGoneTo.ownRow,
                              child: PButton(
                                key: ValueKey('retry-$i'),
                                label: '다시 시도',
                                onPressed: () => setState(() {
                                  failed = failed.difference(back);
                                  gone = leave;
                                }),
                              ),
                            ),
                          ),
                        )
                      : PListButtonItem(title: '줄 $i', onTap: () {}),
                ),
          ],
        ),
      ],
    ),
  );
}

class _ChatRepo extends AssistantChatRepository {
  _ChatRepo() : super(Dio());

  bool fail = true;

  /// 둘째 쪽이 앞 쪽과 같은 대화뿐인가 — 새 줄 없이 끝난다.
  bool nothingNew = false;

  @override
  Future<AssistantConversationPage> listConversations({
    int page = 0,
    int size = 20,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (page > 0 && fail) throw StateError('x');
    final from = nothingNew ? 0 : page * 20;
    return AssistantConversationPage(
      items: [
        for (var i = from; i < from + 20; i++)
          AssistantConversationSummary(
            id: 'C$i',
            title: '지어낸 대화 $i',
            turnCount: 2,
            closed: false,
          ),
      ],
      page: page,
      totalPages: 2,
    );
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        builder: (context, child) => Material(
          type: MaterialType.transparency,
          child: PSnackbarHost(closeLabel: '닫기', child: child!),
        ),
        home: home,
      ),
    ),
  );
  await _settle(tester);
}

final _retry = find.byKey(const ValueKey('infinite-list-retry'));

/// 초점이 든 줄이 화면 안에 다 보인다.
void _expectSeen(WidgetTester tester) {
  final rect = FocusManager.instance.primaryFocus!.rect;
  expect(rect.top, greaterThanOrEqualTo(-0.5));
  expect(rect.bottom, lessThanOrEqualTo(tester.view.physicalSize.height + 0.5));
}

void main() {
  setUp(() {
    PFocusReturn.ensureInstalled();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    PFocusReturn.debugReset();
    DeviceConnectivity.debugReset();
  });

  group('목록 끝', () {
    for (final (name, focusable, then, want) in [
      ('새 줄이 붙고 더 있다 — 새로 받은 첫 줄', true, _Then.more, '새 줄 0'),
      ('새 줄이 붙고 끝 — 새로 받은 첫 줄', true, _Then.last, '새 줄 0'),
      ('새 줄 없이 끝(끝 글) — 받아 둔 마지막 줄', true, _Then.none, '줄 2'),
      ('새 줄 없이 끝 자리째 사라짐 — 받아 둔 마지막 줄', true, _Then.gone, '줄 2'),
      ('줄이 초점을 받지 않는 목록, 새 줄 있음 — 목록의 제목', false, _Then.more, '지어낸 목록'),
      ('줄이 초점을 받지 않는 목록, 새 줄 없음 — 목록의 제목', false, _Then.none, '지어낸 목록'),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, _Long(rowsFocusable: focusable));
        await tabAndPress(tester, _retry, settle: () => _settle(tester));
        tester.state<_LongState>(find.byType(_Long)).finish(then);
        await _settle(tester);
        expect(_retry, findsNothing);
        expect(focusedText(), want);
      });
    }

    testWidgets('다시 받는 동안 · 또 실패 — 단추에 그대로, 그 뒤 받으면 새 줄', (tester) async {
      await _pump(tester, const _Long());
      final state = tester.state<_LongState>(find.byType(_Long));
      await tabAndPress(tester, _retry, settle: () => _settle(tester));
      final node = FocusManager.instance.primaryFocus;
      expect(tester.widget<PButton>(_retry).loading, isTrue);
      expect(focusedText(), '다시 시도');
      state.finish(_Then.fail);
      await _settle(tester);
      expect(tester.widget<PButton>(_retry).loading, isFalse);
      expect(FocusManager.instance.primaryFocus, same(node));
      expect(focusedText(), '다시 시도');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _settle(tester);
      expect(state.asked, 2, reason: '초점이 남아 이어 누른 Enter 가 다시 받는다');
      state.finish(_Then.more);
      await _settle(tester);
      expect(focusedText(), '새 줄 0');
    });

    for (final inside in [true, false]) {
      testWidgets(
        '망이 돌아와 저절로 받음 — ${inside ? '초점이 단추에 있었으면 새 줄' : '초점이 다른 곳이면 그대로'}',
        (tester) async {
          final net = _Net();
          DeviceConnectivity.start(net);
          await tester.pump();
          await _pump(tester, const _Long());
          final state = tester.state<_LongState>(find.byType(_Long));
          final at = inside ? '다시 시도' : '줄 1';
          await tabTo(tester, () => focusedText() == at);
          net.back();
          await _settle(tester);
          expect(state.asked, 1);
          expect(focusedText(), at);
          state.finish(_Then.more);
          await _settle(tester);
          expect(focusedText(), inside ? '새 줄 0' : '줄 1');
        },
      );
    }

    testWidgets('긴 목록 — 옮긴 줄이 화면에 다 보인다', (tester) async {
      await _pump(tester, const _Long(rows: 24));
      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await _settle(tester);
      await tabAndPress(tester, _retry, settle: () => _settle(tester));
      tester.state<_LongState>(find.byType(_Long)).finish(_Then.more);
      await _settle(tester);
      expect(focusedText(), '새 줄 0');
      _expectSeen(tester);
    });

    testWidgets('다시 받는 동안 멀리 스크롤해도 — 초점은 단추에 그대로, 받으면 새 줄', (tester) async {
      await _pump(tester, const _Long(rows: 34));
      await tester.drag(find.byType(ListView), const Offset(0, -9000));
      await _settle(tester);
      await tabAndPress(tester, _retry, settle: () => _settle(tester));
      final node = FocusManager.instance.primaryFocus;
      await tester.drag(find.byType(ListView), const Offset(0, 1600));
      await _settle(tester);
      expect(FocusManager.instance.primaryFocus, same(node));
      tester.state<_LongState>(find.byType(_Long)).finish(_Then.more);
      await _settle(tester);
      expect(focusedText(), '새 줄 0');
      _expectSeen(tester);
    });

    for (final nothingNew in [false, true]) {
      testWidgets(
        '담다 챗봇 대화 목록 — ${nothingNew ? '새 대화가 없으면 마지막 줄' : '새로 받은 첫 줄'}',
        (tester) async {
          final repo = _ChatRepo()..nothingNew = nothingNew;
          await _pump(
            tester,
            Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    TextButton(onPressed: () {}, child: const Text('앞 단추')),
                    AssistantHistoryView(onOpen: (_) {}),
                  ],
                ),
              ),
            ),
            size: const Size(390, 3000),
            overrides: [
              assistantChatRepositoryProvider.overrideWith((ref) async => repo),
            ],
          );
          expect(_retry, findsOneWidget);
          repo.fail = false;
          await tabAndPress(tester, _retry, settle: () => _settle(tester));
          expect(_retry, findsNothing);
          expect(focusedText(), nothingNew ? '지어낸 대화 19' : '지어낸 대화 20');
        },
      );
    }

    for (final count in [5, 0]) {
      testWidgets('카드 혜택 — ${count == 0 ? '새 카드가 없으면 마지막 줄' : '새로 받은 첫 줄'}', (
        tester,
      ) async {
        var fail = true;
        await _pump(
          tester,
          const CardBenefitsScreen(),
          overrides: [
            cardCatalogPageProvider.overrideWith((ref, key) async {
              await Future<void>.delayed(const Duration(milliseconds: 250));
              final n = key.page;
              if (n > 0 && fail) throw StateError('x');
              final size = n == 0 ? 20 : count;
              return CardCatalogPage(
                content: [
                  for (var i = n * 20; i < n * 20 + size; i++)
                    CardCatalogSummary(rowId: i, cardName: '지어낸 카드 $i'),
                ],
                totalElements: 20 + count,
                totalPages: 2,
                number: n,
                size: 20,
                first: n == 0,
                last: n == 1,
                empty: size == 0,
              );
            }),
          ],
        );
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -4000),
        );
        await _settle(tester);
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -4000),
        );
        await _settle(tester);
        expect(_retry, findsOneWidget);
        fail = false;
        await tabAndPress(tester, _retry, settle: () => _settle(tester));
        expect(_retry, findsNothing);
        final node = FocusManager.instance.primaryFocus!;
        expect(node.debugLabel, 'PListRow');
        expect(
          find.descendant(
            of: find.byElementPredicate((e) => identical(e, node.context)),
            matching: findTextContaining('지어낸 카드 ${count == 0 ? 19 : 20}'),
          ),
          findsOneWidget,
        );
        _expectSeen(tester);
      });
    }
  });

  group('줄 하나가 실패 자리', () {
    for (final (name, failed, press, back, want) in [
      ('한 줄 실패 — 되살아난 그 줄', {2}, 2, {2}, '줄 2'),
      ('두 줄이 한 번에 돌아옴 — 누른 줄(뒤)', {1, 3}, 3, {1, 3}, '줄 3'),
      ('두 줄이 한 번에 돌아옴 — 누른 줄(앞)', {1, 3}, 1, {1, 3}, '줄 1'),
      ('두 줄 중 누른 줄만 돌아옴 — 그 줄', {1, 3}, 3, {3}, '줄 3'),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, _Rows(failed));
        tester.state<_RowsState>(find.byType(_Rows)).back = back;
        await tabAndPress(tester, find.byKey(ValueKey('retry-$press')));
        expect(focusedText(), want);
      });
    }

    testWidgets('누른 줄이 또 실패하고 다른 줄만 돌아옴 — 초점은 누른 단추에 그대로', (tester) async {
      await _pump(tester, const _Rows({1, 3}));
      tester.state<_RowsState>(find.byType(_Rows)).back = {1};
      final retry = find.byKey(const ValueKey('retry-3'));
      await tabAndPress(tester, retry);
      expect(find.byKey(const ValueKey('retry-1')), findsNothing);
      expect(PFocusReturn.focusedIn(tester.element(retry)), isNotNull);
    });

    testWidgets('누른 줄이 사라짐 — 돌아온 줄 가운데 앞의 줄', (tester) async {
      await _pump(tester, const _Rows({1, 2, 3}));
      tester.state<_RowsState>(find.byType(_Rows))
        ..back = {1, 2}
        ..leave = {3};
      await tabAndPress(tester, find.byKey(const ValueKey('retry-3')));
      expect(focusedText(), '줄 1');
    });

    testWidgets('그사이 초점이 다른 곳으로 갔으면 옮기지 않는다', (tester) async {
      await _pump(tester, const _Rows({1, 3}));
      final state = tester.state<_RowsState>(find.byType(_Rows));
      await tabAndPress(tester, find.byKey(const ValueKey('retry-3')));
      Focus.of(tester.element(findText('줄 0'))).requestFocus();
      await tester.pumpAndSettle();
      state.settle({1, 3});
      await tester.pumpAndSettle();
      expect(findText('다시 시도'), findsNothing);
      expect(focusedText(), '줄 0');
    });
  });
}
