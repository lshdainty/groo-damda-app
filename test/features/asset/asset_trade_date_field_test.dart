// 매매 시트 — 거래 일시 날짜 칸 + 시각 칸 짝 · 결제 계좌 Select (groo-design #333 time-picker.md "날짜와 함께 — 고르는 칸이
// 상자인 폼", 사용자 결정: 상자 폼은 짝, 목록 줄 폼은 그대로).
//
// 잠그는 것
//   ① 짝 모양 — 넓으면 한 줄(아래 맞춤, 시각 칸 ≥ 144), 좁으면(320 · 글자 200%) 시각 칸이 날짜 칸 아래 다음 줄
//   ② 오류 글 자리 — AST_046 은 화면이 쓴 글(하한 시각)이 짝 아래 한 줄 · 서버 글은 안 쓴다. 시각 칸이 오류 글 때문에 내려오지
//      않는다 · 맨 위 Callout 은 없다
//   ②-c 거래 일시를 바꾸면 앞의 날짜 오류를 답을 기다리지 않고 걷는다
//   ③ 하한 · 상한 — 날짜 시트는 내일 이후를 막는다(QA 12-25 결정 6 — 오늘까지만). 폼을 열면 하한만 묻는 미리보기(거래일시 · 금액 없이), 날짜 시트는 하한 날보다 이른 날을 막고, 하한 날의 이른 시각은
//      하한 시각으로 오른다(날짜를 고를 때 · 시각을 고를 때)
//   ③-b 지금 뒤 — 오늘 지금보다 늦은 시각을 고르면(시각 시트 · 날짜 시트 모두) 지금으로 내리고, 저장 직전에도 지금을 넘으면
//      지금으로 보낸다(QA 12-30 1번 — 매매 일시는 지금까지만, 서버도 지금 뒤를 거절)
//   ③-c 고르지 않은 동안 칸의 시각은 지금을 따라간다 — 미리보기는 다시 묻지 않는다
//   ④ 미리보기와 저장이 같은 거래 일시를 싣는다 — 날짜를 바꾸면 미리보기를 새 날짜로 다시 묻는다(낡은 답 판정 키)
//   ④-b 새로 묻는 순간 앞의 금액을 비운다("—") — 커서만 옮기면 그대로
//   ⑤ 결제 계좌 · 받을 곳은 ds Select — 웹 Select 와 같은 묶음 · 순서 · 첫 항목, 고르면 같은 값 · 안내 글
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/features/asset/application/asset_providers.dart';
import 'package:groo_damda_app/features/asset/data/asset_repository.dart';
import 'package:groo_damda_app/features/asset/domain/asset.dart';
import 'package:groo_damda_app/features/asset/domain/asset_trade.dart';
import 'package:groo_damda_app/features/asset/presentation/asset_trade_sheet.dart';
import 'package:groo_damda_app/features/calendar/domain/calendar_clock.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';
import 'package:groo_damda_app/shared/ds/select/p_select.dart';
import 'package:groo_damda_app/shared/ds/time_picker/p_time_picker.dart';
import 'package:groo_damda_app/shared/forms/date_time_fields.dart';
import 'package:groo_damda_app/shared/forms/form_error_callout.dart';

import 'package:groo_damda_app/shared/ds/text/meta_separator.dart';

import '../../support/plain_text.dart';
import '../../support/real_fonts.dart';
import '../../support/trade_form_sheet.dart';

const _invest = Asset(
  rowId: 12,
  assetName: 'IBKR',
  assetType: 'INVESTMENT',
  balance: 5000000,
  institution: '키움증권',
  isIncludedInTotal: 'Y',
);

const _bank = Asset(
  rowId: 8,
  assetName: '주거래',
  assetType: 'BANK_ACCOUNT',
  balance: 1200000,
  institution: '국민은행',
  isIncludedInTotal: 'Y',
);

const _holding = AssetHolding(
  rowId: 3,
  holdingType: AssetHoldingType.crypto,
  holdingName: '도지',
  quantity: '10',
);

/// 서버 글 — 시각이 "2026-12-02 19:13" 꼴이다. 화면에 나오면 안 된다
const _serverMsg =
    '이 자산은 2026-12-02 19:13에 만들었어요. 그보다 이른 매매는 적을 수 없으니 거래 일시를 2026-12-02 19:13 이후로 골라주세요';

/// 화면이 쓰는 글 — 하한(2026-12-02 19:13)을 요일 · 시각 표기로
String _floorText(AppLocalizations l) =>
    tradeFloorErrorText(l, DateTime(2026, 12, 2, 19, 13));

typedef _Call = ({String quantity, int amount, String? tradeDate});

class _Repo extends AssetRepository {
  _Repo() : super(Dio());

  String? earliest = '2026-12-02T19:13:00';

  /// 거래일시를 실은 미리보기를 AST_046 으로 거절한다
  bool previewFloorError = false;

  /// 거래일시를 실은 미리보기를 거절할 코드(AST_047)
  String? previewErrorCode;
  String? saveErrorCode;

  /// 저장 답이 걸리는 시간
  Duration saveDelay = Duration.zero;

  /// 거래일시마다 거절할 코드 — 없으면 받는다
  final rejects = <String, String>{};

  /// 미리보기 답이 걸리는 시간
  Duration previewDelay = Duration.zero;

  /// 매도 미리보기의 실현손익
  int? realizedPl;

  final previews = <_Call>[];
  String? createdTradeDate;
  int? createdSettlement;
  bool created = false;

  @override
  Future<AssetTrade> createTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    String? description,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
    bool silent = false,
  }) async {
    if (saveDelay > Duration.zero) await Future<void>.delayed(saveDelay);
    if (saveErrorCode != null) {
      throw ApiException(
        code: saveErrorCode!,
        message: _serverMsg,
        statusCode: 400,
      );
    }
    created = true;
    createdTradeDate = tradeDate;
    createdSettlement = settlementAssetRowId;
    return AssetTrade(
      rowId: 1,
      assetRowId: assetRowId,
      tradeType: tradeType,
      holdingType: holdingType,
      holdingKey: holdingKey,
      quantity: quantity,
      amount: amount,
    );
  }

  @override
  Future<AssetTradePreview> previewTrade({
    required int assetRowId,
    required String tradeType,
    required String holdingType,
    required String holdingKey,
    required bool linked,
    required String quantity,
    required int amount,
    int? fee,
    String? tradeDate,
    int? settlementAssetRowId,
    TradeFxSettlement? fx,
  }) async {
    previews.add((quantity: quantity, amount: amount, tradeDate: tradeDate));
    if (previewDelay > Duration.zero) await Future<void>.delayed(previewDelay);
    final reject = rejects[tradeDate];
    if (reject != null) {
      throw ApiException(code: reject, message: _serverMsg, statusCode: 400);
    }
    if ((previewFloorError || previewErrorCode != null) && tradeDate != null) {
      throw ApiException(
        code: previewErrorCode ?? kTradeBeforeInitCode,
        message: _serverMsg,
        statusCode: 400,
      );
    }
    return AssetTradePreview(
      cashDelta: -amount,
      cashAfter: 5000000 - amount,
      realizedPl: tradeType == 'SELL' ? realizedPl : null,
      earliestTradeAt: earliest,
    );
  }

  @override
  Future<List<AssetTrade>> getTrades(int assetRowId) async => const [];
}

Future<void> _open(
  WidgetTester tester,
  _Repo repo, {
  double width = 390,
  double textScale = 1,
  String type = 'BUY',
}) async {
  tester.view.physicalSize = Size(width, 4000);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        assetsProvider.overrideWith((ref) async => [_invest, _bank]),
        assetRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: GrooTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showTradeFormSheet(
                ctx,
                asset: _invest,
                holding: _holding,
                defaultType: type,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(findText('open'));
  await tester.pumpAndSettle();
}

final _date = find.byKey(const ValueKey('date-time-fields-date'));
final _time = find.byKey(const ValueKey('date-time-fields-time'));

Future<void> _fill(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), '3');
  await tester.enterText(find.byType(TextField).at(1), '150000');
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

/// 날짜 시트를 열어 [day] 를 고르고 "완료".
Future<void> _pickDay(WidgetTester tester, DateTime day) async {
  await tester.ensureVisible(_date);
  await tester.tap(_date);
  await tester.pumpAndSettle();
  tester.widget<PDatePicker>(find.byType(PDatePicker)).onSingle!(day);
  await tester.pumpAndSettle();
  await tester.tap(_done().last);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

/// 시각 시트를 열어 [t] 를 고르고 "완료".
Future<void> _pickTime(WidgetTester tester, PTimeValue t) async {
  await tester.ensureVisible(_time);
  await tester.tap(_time);
  await tester.pumpAndSettle();
  tester.widget<PTimePicker>(find.byType(PTimePicker)).onChanged!(t);
  await tester.pumpAndSettle();
  await tester.tap(_done().last);
  await tester.pumpAndSettle(const Duration(milliseconds: 500));
}

Finder _done() =>
    find.ancestor(of: findText('완료'), matching: find.byType(PButton));

String _timeValue(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _time, matching: find.byType(Text)).first)
    .data!;

String _dateValue(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _date, matching: find.byType(Text)).first)
    .data!;

void main() {
  late AppLocalizations l;
  setUpAll(() async {
    // 짝이 한 줄에 드나는 실제 글 폭으로 잰다(시험 기본 글꼴은 글자마다 1em 네모라 넓다)
    await loadRealFonts();
    l = await AppLocalizations.delegate.load(const Locale('ko'));
  });
  setUp(() => calendarNow = () => DateTime(2026, 12, 3, 10, 0));
  tearDown(() => calendarNow = DateTime.now);

  group('① 짝 모양', () {
    testWidgets('390 · 글자 100% — 날짜 칸 옆 시각 칸 한 줄, 아래 맞춤, 시각 칸 ≥ 144', (
      tester,
    ) async {
      await _open(tester, _Repo());
      expect(find.byType(DateTimeFields), findsOneWidget);
      final d = tester.getRect(_date);
      final t = tester.getRect(_time);
      expect(t.bottom, d.bottom);
      expect(t.left, greaterThan(d.right));
      expect(t.width, greaterThanOrEqualTo(DateTimeFields.minTimeWidth));
      // 라벨은 짝마다 하나 — 보이는 "거래 일시" 는 날짜 칸 위
      expect(findText(l.tradeDateTime), findsOneWidget);
      expect(tester.getRect(findText(l.tradeDateTime)).bottom, lessThan(d.top));
      expect(_dateValue(tester), '12월 3일 (목)');
      expect(_timeValue(tester), '오전 10:00');
    });

    testWidgets('320 · 글자 200% — 시각 칸이 날짜 칸 아래 다음 줄, 글은 자르지 않는다', (
      tester,
    ) async {
      await _open(tester, _Repo(), width: 320, textScale: 2);
      final d = tester.getRect(_date);
      final t = tester.getRect(_time);
      expect(t.top, greaterThanOrEqualTo(d.bottom));
      expect(t.left, d.left);
      expect(t.width, greaterThanOrEqualTo(DateTimeFields.minTimeWidth));
      expect(tester.takeException(), isNull, reason: '넘침 없음');
    });

    testWidgets('읽는 이름 — 묶음은 "거래 일시", 칸은 "날짜" · "시각" + 값(#336 짝 하나)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _Repo());
      SemanticsData button(Finder of) => tester
          .getSemantics(
            find
                .descendant(
                  of: of,
                  matching: find.byWidgetPredicate(
                    (w) => w is Semantics && w.properties.button == true,
                  ),
                )
                .first,
          )
          .getSemanticsData();
      final date = button(_date);
      final time = button(_time);
      expect((date.label, date.value), ('날짜', '12월 3일 (목)'));
      expect((time.label, time.value), ('시각', '오전 10:00'));
      // 보이는 라벨은 두 칸을 감싼 묶음의 이름 — 칸의 이름이 아니다
      expect(find.bySemanticsLabel(l.tradeDateTime), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('시간')), findsNothing);
      handle.dispose();
    });
  });

  group('② 오류 글 자리', () {
    testWidgets('미리보기 AST_046 — 하한 시각을 실은 글이 짝 아래 한 줄, 시각 칸은 내려오지 않는다', (
      tester,
    ) async {
      final repo = _Repo()..previewFloorError = true;
      await _open(tester, repo);
      final before = tester.getRect(_time);
      await _fill(tester);
      await _pickTime(
        tester,
        const PTimeValue(11, 0),
      ); // 고르면 거래일시를 싣고 → AST_046
      expect(findPlain(_floorText(l)), findsOneWidget);
      final err = tester.getRect(findPlain(_floorText(l)));
      final d = tester.getRect(_date);
      final t = tester.getRect(_time);
      expect(err.top, greaterThan(d.bottom));
      expect(err.top, greaterThan(t.bottom));
      expect(t.bottom, d.bottom, reason: '오류 글 때문에 시각 칸이 내려오지 않는다');
      expect(t.height, before.height);
      expect(find.byType(FormErrorCallout), findsNothing);
      expect(findTextContaining('2026-12-02 19:13'), findsNothing);
    });

    testWidgets('저장 AST_046 — 맨 위 Callout 이 아니라 짝 아래, 날짜를 바꾸면 걷힌다', (
      tester,
    ) async {
      final repo = _Repo()..saveErrorCode = kTradeBeforeInitCode;
      await _open(tester, repo);
      await _fill(tester);
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(findPlain(_floorText(l)), findsOneWidget);
      expect(find.byType(FormErrorCallout), findsNothing);
      expect(
        find.descendant(
          of: find.byType(DateTimeFields),
          matching: findPlain(_floorText(l)),
        ),
        findsOneWidget,
      );
      await _pickDay(tester, DateTime(2026, 12, 3));
      expect(findPlain(_floorText(l)), findsNothing);
      expect(
        find.byType(FormErrorCallout),
        findsNothing,
        reason: '걷은 뒤 우리 실패 글이 대신 서지 않는다',
      );
    });
  });

  // 기기 시계가 5분 넘게 빠르면 폼의 "지금" 을 서버가 나중 시각으로 거절한다 — 046 과 같은 자리(디자인시스템 판정 2026-12-30)
  group('②-b AST_047 — 지금보다 늦은 매매', () {
    testWidgets('미리보기 — 화면이 쓴 글이 짝 아래 한 줄, 서버 글 · Callout 은 없다', (
      tester,
    ) async {
      await _open(tester, _Repo()..previewErrorCode = 'AST_047');
      await _fill(tester);
      await _pickTime(tester, const PTimeValue(9, 50));
      expect(
        find.descendant(
          of: find.byType(DateTimeFields),
          matching: findPlain(l.tradeFutureError),
        ),
        findsOneWidget,
      );
      expect(find.byType(FormErrorCallout), findsNothing);
      expect(findTextContaining('2026-12-02 19:13'), findsNothing);
    });

    testWidgets('저장 — 맨 위 Callout 이 아니라 짝 아래, 시각을 바꾸면 걷힌다', (tester) async {
      await _open(tester, _Repo()..saveErrorCode = 'AST_047');
      await _fill(tester);
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(DateTimeFields),
          matching: findPlain(l.tradeFutureError),
        ),
        findsOneWidget,
      );
      expect(find.byType(FormErrorCallout), findsNothing);
      expect(findPlain(l.tradeSaveFailed), findsNothing);
      await _pickTime(tester, const PTimeValue(9, 50));
      expect(findPlain(l.tradeFutureError), findsNothing);
      expect(find.byType(FormErrorCallout), findsNothing);
    });
  });

  group('②-c 고른 뒤 초점 — 연 칸으로 돌아가고 바뀐 값으로 읽는다', () {
    bool focused(WidgetTester tester, Finder box) {
      final node = FocusManager.instance.primaryFocus?.context;
      if (node == null) return false;
      return find
          .descendant(
            of: box,
            matching: find.byElementPredicate((e) => e == node),
          )
          .evaluate()
          .isNotEmpty;
    }

    testWidgets('시각 — 지금 뒤를 골라 지금으로 바뀌어도', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _Repo());
      await _pickTime(tester, const PTimeValue(9, 50));
      expect(focused(tester, _time), isTrue);
      expect(focused(tester, _date), isFalse);
      await _pickTime(tester, const PTimeValue(23, 6)); // 지금(오전 10:00) 뒤
      expect(focused(tester, _time), isTrue);
      expect(
        tester.getSemantics(find.bySemanticsLabel(l.tradeTimeFieldName)).value,
        '오전 10:00',
      );
      handle.dispose();
    });

    testWidgets('날짜', (tester) async {
      await _open(tester, _Repo());
      await _pickDay(tester, DateTime(2026, 12, 3));
      expect(focused(tester, _date), isTrue);
    });
  });

  group('②-c 거래 일시를 바꾸면 앞의 날짜 오류를 바로 걷는다 — 답이 6초 걸려도', () {
    const slow = Duration(seconds: 6);

    /// 날짜 오류가 선 폼 — [slow] 는 오류가 선 뒤부터다
    Future<_Repo> openWithError(WidgetTester tester, String code) async {
      final repo = _Repo()..rejects['2026-12-03T09:50:00'] = code;
      await _open(tester, repo);
      await _fill(tester);
      await _pickTime(tester, const PTimeValue(9, 50));
      repo.previewDelay = slow;
      return repo;
    }

    String textOf(String code) =>
        code == kTradeBeforeInitCode ? _floorText(l) : l.tradeFutureError;

    for (final code in [kTradeBeforeInitCode, 'AST_047']) {
      testWidgets('$code — 시각을 고치면 바로 사라지고, 답이 와도 다시 서지 않는다', (tester) async {
        await openWithError(tester, code);
        expect(findPlain(textOf(code)), findsOneWidget);
        await _pickTime(tester, const PTimeValue(9, 40));
        expect(findPlain(textOf(code)), findsNothing, reason: '답이 오기 전');
        await tester.pump(slow);
        await tester.pumpAndSettle();
        expect(findPlain(textOf(code)), findsNothing);
      });

      testWidgets('$code — 날짜를 고쳐도 바로 사라진다', (tester) async {
        await openWithError(tester, code);
        await _pickDay(tester, DateTime(2026, 12, 2));
        expect(findPlain(textOf(code)), findsNothing, reason: '답이 오기 전');
        await tester.pump(slow);
        await tester.pumpAndSettle();
      });

      testWidgets('$code — 새 값도 잘못이면 답이 온 뒤 다시 선다', (tester) async {
        final repo = await openWithError(tester, code);
        repo.rejects['2026-12-03T09:40:00'] = code;
        await _pickTime(tester, const PTimeValue(9, 40));
        expect(findPlain(textOf(code)), findsNothing, reason: '답이 오기 전');
        await tester.pump(slow);
        await tester.pumpAndSettle();
        expect(findPlain(textOf(code)), findsOneWidget);
      });
    }

    testWidgets('같은 시각을 다시 고르면 오류는 그대로다 — 값이 안 바뀌었다', (tester) async {
      await openWithError(tester, 'AST_047');
      await _pickTime(tester, const PTimeValue(9, 50));
      expect(findPlain(l.tradeFutureError), findsOneWidget);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain(l.tradeFutureError), findsOneWidget);
    });

    testWidgets('저장 때 받은 오류도 답이 오기 전에 걷힌다', (tester) async {
      final repo = _Repo()..saveErrorCode = 'AST_047';
      await _open(tester, repo);
      await _fill(tester);
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(findPlain(l.tradeFutureError), findsOneWidget);
      repo.previewDelay = slow;
      await _pickTime(tester, const PTimeValue(9, 40));
      expect(findPlain(l.tradeFutureError), findsNothing);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain(l.tradeFutureError), findsNothing);
    });
  });

  group('③ 하한', () {
    testWidgets('폼을 열면 하한만 묻는다 — 수량 0 · 금액 0 · 거래일시 없음', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      expect(repo.previews, isNotEmpty);
      expect(repo.previews.first, (quantity: '0', amount: 0, tradeDate: null));
    });

    testWidgets('날짜 시트는 하한 날보다 이른 날을 막는다(그날은 된다)', (tester) async {
      await _open(tester, _Repo());
      await tester.tap(_date);
      await tester.pumpAndSettle();
      expect(
        tester.widget<PDatePicker>(find.byType(PDatePicker)).min,
        DateTime(2026, 12, 2),
      );
    });

    testWidgets('날짜 시트는 내일 이후를 막는다(오늘은 된다) — 매매 일시는 오늘까지만(QA 12-25 결정 6)', (
      tester,
    ) async {
      await _open(tester, _Repo()..earliest = null);
      await tester.tap(_date);
      await tester.pumpAndSettle();
      expect(
        tester.widget<PDatePicker>(find.byType(PDatePicker)).max,
        DateTime(2026, 12, 3),
      );
    });

    testWidgets('하한이 없으면 막지 않는다', (tester) async {
      await _open(tester, _Repo()..earliest = null);
      await tester.tap(_date);
      await tester.pumpAndSettle();
      expect(tester.widget<PDatePicker>(find.byType(PDatePicker)).min, isNull);
    });

    testWidgets('하한 날을 고르면 이른 시각은 하한 시각으로 · 그날 이른 시각을 골라도 하한으로, 뒤는 그대로', (
      tester,
    ) async {
      await _open(tester, _Repo());
      expect(_timeValue(tester), '오전 10:00');
      await _pickDay(tester, DateTime(2026, 12, 2));
      expect(_dateValue(tester), '12월 2일 (수)');
      expect(_timeValue(tester), '오후 7:13');
      await _pickTime(tester, const PTimeValue(8, 0));
      expect(_timeValue(tester), '오후 7:13');
      await _pickTime(tester, const PTimeValue(19, 14));
      expect(_timeValue(tester), '오후 7:14');
    });
  });

  group('③-b 지금 뒤 막기 — 매매 일시는 지금까지만(QA 12-30 1번)', () {
    Future<void> save(WidgetTester tester) async {
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('오늘 시각 시트에서 지금(오전 10:00) 뒤를 고르면 지금으로 내린다 — 이른 시각은 그대로', (
      tester,
    ) async {
      await _open(tester, _Repo()..earliest = null);
      await _pickTime(tester, const PTimeValue(23, 6));
      expect(_timeValue(tester), '오전 10:00');
      await _pickTime(tester, const PTimeValue(9, 0));
      expect(_timeValue(tester), '오전 9:00');
    });

    testWidgets('지난날에 지금보다 늦은 시각을 둔 채 오늘을 고르면 지금으로 내린다', (tester) async {
      await _open(tester, _Repo()..earliest = null);
      await _pickDay(tester, DateTime(2026, 12, 2));
      await _pickTime(tester, const PTimeValue(23, 0));
      expect(_timeValue(tester), '오후 11:00', reason: '지난날이라 그대로');
      await _pickDay(tester, DateTime(2026, 12, 3));
      expect(_timeValue(tester), '오전 10:00');
    });

    testWidgets('저장 직전에 지금을 넘으면(기기 시계가 뒤로 감) 지금으로 바꿔 보낸다', (tester) async {
      final repo = _Repo()..earliest = null;
      await _open(tester, repo);
      await _pickTime(tester, const PTimeValue(10, 0));
      await _fill(tester);
      calendarNow = () => DateTime(2026, 12, 3, 9, 55);
      await save(tester);
      expect(repo.created, isTrue);
      expect(repo.createdTradeDate, '2026-12-03T09:55:00');
    });

    testWidgets('고른 적이 없으면 시계가 뒤로 가도 싣지 않는다(서버의 지금)', (tester) async {
      final repo = _Repo()..earliest = null;
      await _open(tester, repo);
      await _fill(tester);
      calendarNow = () => DateTime(2026, 12, 3, 9, 55);
      await save(tester);
      expect(repo.created, isTrue);
      expect(repo.createdTradeDate, isNull);
    });
  });

  // 칸에 보이는 시각이 저장될 때와 맞도록, 고르지 않은 동안 지금을 따라간다(디자인시스템 판정 2026-12-31, 웹과 같다)
  group('③-c 고르지 않은 거래 일시는 지금을 따라간다', () {
    void clock(int d, int h, int m, [int s = 0]) =>
        calendarNow = () => DateTime(2026, 12, d, h, m, s);
    Future<void> resume(WidgetTester tester) async {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
    }

    Future<void> closeSheet(WidgetTester tester) async {
      await tester.tap(find.bySemanticsLabel(l.actionClose).last);
      await tester.pumpAndSettle();
    }

    testWidgets('분이 바뀌면 칸도 바뀐다 — 미리보기는 다시 묻지 않는다', (tester) async {
      clock(3, 10, 0, 40);
      final repo = _Repo();
      await _open(tester, repo);
      await _fill(tester);
      final asked = repo.previews.length;
      expect(repo.previews.last.tradeDate, isNull);
      clock(3, 10, 1);
      await tester.pump(
        const Duration(seconds: 20),
      ); // 10:00:40 에서 20초 뒤 = 다음 분
      expect(_timeValue(tester), '오전 10:01');
      for (var m = 2; m <= 5; m++) {
        clock(3, 10, m);
        await tester.pump(const Duration(minutes: 1));
        expect(_timeValue(tester), '오전 10:0$m');
      }
      await tester.pump(const Duration(seconds: 2));
      expect(repo.previews.length, asked, reason: '분마다 미리보기를 다시 물으면 안 된다');
      await tester.tap(
        find.ancestor(
          of: findText(l.tradeRecordBuy),
          matching: find.byType(PButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.created, isTrue);
      expect(repo.createdTradeDate, isNull);
    });

    testWidgets('앱으로 돌아오면 바로 맞춘다 — 자정을 넘겼으면 날짜 칸도', (tester) async {
      clock(3, 23, 59);
      await _open(tester, _Repo());
      clock(4, 0, 7);
      await resume(tester);
      expect(_dateValue(tester), '12월 4일 (금)');
      expect(_timeValue(tester), '오전 12:07');
    });

    testWidgets('바꾸지 않고 "완료" 를 눌러도 고른 값이라 멈춘다', (tester) async {
      await _open(tester, _Repo());
      await _pickTime(tester, const PTimeValue(10, 0));
      clock(3, 10, 5);
      await resume(tester);
      expect(_timeValue(tester), '오전 10:00');
    });

    testWidgets('고르는 시트를 연 동안 멈추고, 닫기만 하면 다시 따라간다', (tester) async {
      await _open(tester, _Repo());
      for (final field in [_time, _date]) {
        clock(3, 10, 0);
        await resume(tester);
        await tester.tap(field);
        await tester.pumpAndSettle();
        clock(3, 10, 5);
        await resume(tester);
        expect(_timeValue(tester), '오전 10:00');
        await closeSheet(tester);
        expect(_timeValue(tester), '오전 10:05');
      }
    });

    testWidgets('저장하는 동안 멈추고, 실패해 폼이 남으면 다시 따라간다', (tester) async {
      final repo = _Repo()
        ..saveErrorCode = 'ASSET_012'
        ..saveDelay = const Duration(seconds: 3);
      await _open(tester, repo);
      await _fill(tester);
      await tester.tap(
        find.ancestor(
          of: findText(l.tradeRecordBuy),
          matching: find.byType(PButton),
        ),
      );
      await tester.pump();
      clock(3, 10, 5);
      await resume(tester);
      expect(_timeValue(tester), '오전 10:00');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(_timeValue(tester), '오전 10:05');
    });

    testWidgets('바뀔 때 저절로 읽지 않는다 — live 영역이 아니다', (tester) async {
      await _open(tester, _Repo());
      expect(
        find.descendant(
          of: find.byType(DateTimeFields),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.liveRegion == true,
          ),
        ),
        findsNothing,
      );
    });
  });

  group('④ 미리보기 · 저장 같은 거래 일시', () {
    testWidgets('고르면 미리보기 · 저장 둘 다 같은 값, 날짜를 바꾸면 새 날짜로 다시 묻는다', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      await _fill(tester);
      expect(repo.previews.last.tradeDate, isNull, reason: '안 건드리면 싣지 않는다');
      await _pickDay(tester, DateTime(2026, 12, 2)); // 10:00 → 하한 19:13
      expect(repo.previews.last.tradeDate, '2026-12-02T19:13:00');
      // 오늘을 고르면 19:13 은 지금(10:00) 뒤라 지금으로 내린다
      await _pickDay(tester, DateTime(2026, 12, 3));
      expect(repo.previews.last.tradeDate, '2026-12-03T10:00:00');
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(repo.created, isTrue);
      expect(repo.createdTradeDate, '2026-12-03T10:00:00');
      expect(repo.createdTradeDate, repo.previews.last.tradeDate);
    });
  });

  group('④-b 새로 묻는 순간 앞의 금액을 비운다 — 앞 입력의 금액이 새 입력의 결과처럼 보이지 않게', () {
    const slow = Duration(seconds: 6);
    Finder amount() => find.byType(TextField).at(1);

    testWidgets('느린 답 — 0.35초까지는 그대로, 묻는 순간 "—", 답이 오면 새 금액', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      await _fill(tester);
      expect(findPlain('4,850,000원'), findsOneWidget);
      repo.previewDelay = slow;
      await tester.enterText(amount(), '200000');
      await tester.pump(const Duration(milliseconds: 300));
      expect(findPlain('4,850,000원'), findsOneWidget, reason: '아직 묻지 않았다');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(findPlain('4,850,000원'), findsNothing);
      expect(findPlain('—'), findsOneWidget);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain('4,800,000원'), findsOneWidget);
      expect(findPlain('—'), findsNothing);
    });

    testWidgets('거래 일시를 바꿔도 묻는 순간 비운다', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      await _fill(tester);
      repo.previewDelay = slow;
      await _pickTime(tester, const PTimeValue(9, 40));
      expect(findPlain('4,850,000원'), findsNothing);
      expect(findPlain('—'), findsOneWidget);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain('4,850,000원'), findsOneWidget);
    });

    testWidgets('매도 — 실현손익 줄도 답이 올 때까지 없다', (tester) async {
      final repo = _Repo()..realizedPl = 30000;
      await _open(tester, repo, type: 'SELL');
      await _fill(tester);
      expect(findPlain(l.tradeRealizedPreview), findsOneWidget);
      repo.previewDelay = slow;
      await tester.enterText(amount(), '200000');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(findPlain(l.tradeRealizedPreview), findsNothing);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain(l.tradeRealizedPreview), findsOneWidget);
    });

    testWidgets('기다리는 동안 예수금 부족 글은 없고 저장은 된다', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      await tester.enterText(find.byType(TextField).at(0), '3');
      await tester.enterText(amount(), '6000000');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(findPlain(l.tradeInsufficientCash), findsOneWidget);
      repo.previewDelay = slow;
      await tester.enterText(amount(), '7000000');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(findPlain('—'), findsOneWidget);
      expect(findPlain(l.tradeInsufficientCash), findsNothing);
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(repo.created, isTrue);
      await tester.pump(slow);
    });

    testWidgets('커서만 옮기면 입력이 같아 금액을 비우지 않는다', (tester) async {
      final repo = _Repo();
      await _open(tester, repo);
      await _fill(tester);
      repo.previewDelay = slow;
      tester.widget<TextField>(amount()).controller!.selection =
          const TextSelection.collapsed(offset: 0);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(findPlain('4,850,000원'), findsOneWidget);
      await tester.pump(slow);
      await tester.pumpAndSettle();
      expect(findPlain('4,850,000원'), findsOneWidget);
    });
  });

  group('⑤ 결제 계좌 · 받을 곳 Select', () {
    testWidgets('매수 — PSelect, 원화 예수금 · 달러 예수금 | 결제 계좌, 고르면 안내 글 · 저장 값', (
      tester,
    ) async {
      final repo = _Repo();
      await _open(tester, repo);
      final select = tester.widget<PSelect<int>>(find.byType(PSelect<int>));
      expect(select.groups.map((g) => g.items.map((i) => i.label).toList()), [
        [l.tradeSettlementCash, '달러 예수금'],
        ['국민은행$metaSeparator주거래'],
      ]);
      expect(
        select.value,
        select.groups.first.items.first.value,
        reason: '첫 항목 = 원화 예수금',
      );
      expect(findText(l.tradeSettlement), findsOneWidget);
      expect(findText(l.tradeSettlementCashHelp), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('trade-settlement')));
      await tester.pumpAndSettle();
      await tester.tap(findText('국민은행$metaSeparator주거래').last);
      await tester.pumpAndSettle();
      expect(findText(l.tradeSettlementAccountHelp), findsOneWidget);
      expect(tester.widget<PSelect<int>>(find.byType(PSelect<int>)).value, 8);

      await _fill(tester);
      await tester.tap(
        find
            .ancestor(
              of: findText(l.tradeRecordBuy),
              matching: find.byType(PButton),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(repo.createdSettlement, 8);
    });

    testWidgets('매도 — 받을 곳 PSelect 는 원화 예수금 · 달러 예수금 한 묶음', (tester) async {
      await _open(tester, _Repo(), type: 'SELL');
      final select = tester.widget<PSelect<int>>(find.byType(PSelect<int>));
      expect(select.groups.map((g) => g.items.map((i) => i.label).toList()), [
        [l.tradeSettlementCash, '달러 예수금'],
      ]);
      expect(findText(l.tradeReceiveTo), findsOneWidget);
      expect(findText(l.tradeReceiveCashHelp), findsOneWidget);
    });
  });
}
