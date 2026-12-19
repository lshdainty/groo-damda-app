// groo-design #307 Typography 긴 낱말 줄바꿈 — 폭이 정해진 부품의 글(메뉴 시트 · 페이지 배너 · 카드 · 아코디언 · 펼침 머리 ·
// 검색 목록 · 콜아웃 · 목록 줄 제목).
//
// 줄은 낱말 사이에서만 바꾸고, 한 줄보다 긴 낱말만 새 줄 맨 앞에서 시작한 뒤 칸 끝에서 끊는다(웹 overflow-wrap: break-word 와
// 같은 모양). 고치기 전에는 keepAll 만 거쳐 Flutter 가 앞 줄 남은 자리부터 채웠다(AX5 en "Move tra" / "nsactions").
// 하이픈(U+002D)이 든 긴 낱말은 하이픈 뒤가 먼저 꺾는 자리다(웹 UAX #14 — "already-" / "recorded", 규칙 ①). 기대 줄은 크로미움에서
// 같은 폭 · 글자 크기로 잰 웹 줄이다(아래 [_web]).
// 바뀌는 자리는 AX5 · 긴 영어 낱말뿐이다 — 글자 100% 와 ko 는 그리는 글이 keepAll 결과 그대로다(부품마다 지킨다).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/accordion/p_accordion.dart';
import 'package:groo_damda_app/shared/ds/accordion/p_disclosure_trigger.dart';
import 'package:groo_damda_app/shared/ds/callout/p_callout.dart';
import 'package:groo_damda_app/shared/ds/card/p_card_parts.dart';
import 'package:groo_damda_app/shared/ds/list/p_list.dart';
import 'package:groo_damda_app/shared/ds/menu_sheet/p_menu_sheet.dart';
import 'package:groo_damda_app/shared/ds/page_banner/p_page_banner.dart';
import 'package:groo_damda_app/shared/ds/searchable_list/p_searchable_list.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all_fit_text.dart';

import '../../support/real_fonts.dart';

const _ax5 = TextScaler.linear(53 / 17);

final _en = lookupAppLocalizations(const Locale('en'));
final _ko = lookupAppLocalizations(const Locale('ko'));

Widget _app(
  Widget body, {
  required TextScaler scaler,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  theme: GrooTheme.light(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: locale,
  builder: (c, child) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: scaler),
    child: child!,
  ),
  home: Scaffold(body: SingleChildScrollView(child: body)),
);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  TextScaler scaler = _ax5,
  Locale locale = const Locale('en'),
}) async {
  // iPhone 16 Pro 402 × 874
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(body, scaler: scaler, locale: locale));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

RenderParagraph _paragraph(WidgetTester tester, Key key) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byKey(key),
            matching: find.byType(RichText),
            matchRoot: true,
          )
          .first,
    );

String _plain(RenderParagraph p) =>
    p.text.toPlainText(includeSemanticsLabels: false);

/// 글을 실제 칸 폭으로 놓았을 때의 줄들(이음 문자는 걷는다).
List<String> _lines(RenderParagraph p) {
  final tp = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout(maxWidth: p.constraints.maxWidth);
  final text = _plain(p);
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < tp.computeLineMetrics().length; i++) {
    final r = tp.getLineBoundary(TextPosition(offset: start));
    out.add(
      text.substring(r.start, r.end).replaceAll(RegExp('[⁠​]'), '').trim(),
    );
    start = r.end;
    while (start < text.length && (text[start] == ' ' || text[start] == '\n')) {
      start++;
    }
  }
  tp.dispose();
  return out;
}

/// 웹(크로미움)에서 잰 줄 — 같은 글 · 칸 폭 · 글자 크기(글자 크기 × 53/17) · 굵기, Pretendard Variable(앱에 묶인 같은 파일),
/// `word-break: keep-all; overflow-wrap: break-word`. Google Chrome 159.0.8154.112 headless, 배율 1, 글자마다 Range.getClientRects
/// 의 top 으로 줄을 갈랐다(2026-12-19).
const _web = <String, (double, List<String>)>{
  'menu-title': (354, ['All already-', 'recorded', 'transactions']),
  'menu-item': (286, ['All already-', 'recorded', 'transactions']),
  'callout': (
    306,
    [
      'Delete the',
      '"Rent"',
      'recurring',
      'setting?',
      'Already-',
      'recorded',
      'transactions',
      'remain. This',
      "can't be",
      'undone.',
    ],
  ),
  'banner': (
    330,
    [
      'Delete the',
      '"Rent" recurring',
      'setting?',
      'Already-',
      'recorded',
      'transactions',
      'remain. This',
      "can't be undone.",
    ],
  ),
  'card-title': (362, ['All already-', 'recorded', 'transactions']),
  'accordion-header': (402, ['All already-', 'recorded', 'transactions']),
  'accordion-item': (354, ['All already-', 'recorded', 'transactions']),
  'disclosure': (322, ['All already-', 'recorded', 'transactions']),
  'searchable': (320, ['All already-', 'recorded', 'transactions']),
  'list-title': (354, ['All already-', 'recorded', 'transactions']),
};

/// 웹과 같은 줄 — 칸 폭이 웹을 잰 폭과 같고, 줄 목록이 웹 줄과 같다.
void _expectWeb(RenderParagraph p, String name) {
  final (width, lines) = _web[name]!;
  expect(p.constraints.maxWidth, width, reason: '$name 칸 폭');
  expect(_lines(p), lines, reason: '$name 줄(웹)');
}

/// 그리는 글이 keepAll 결과 그대로 — 줄바꿈 문자를 넣지 않았다(전과 같다).
void _expectUnchanged(RenderParagraph p, String expected) {
  expect(_plain(p), expected);
  expect(_plain(p).contains('\n'), isFalse);
}

// ── 부품 ──

// 시험 글 — 부품 칸(AX5 · 402 기준 286 ~ 362)보다 긴 낱말이 든 en 글.
// 본문: 반복 삭제 확인 글의 "Already-recorded"(t4 · 344) / 제목: 같은 낱말(t5 · 393 · 700 은 418)
String _notice(AppLocalizations l) => l.recurringDeleteConfirm('Rent');
const _longTitle = 'All already-recorded transactions';
// 붙임표 없는 긴 낱말 — keepAll 과 맞춘 글이 다른 자리(새 줄 맨 앞)
const _longPlain = 'Your internationalization settings';

Widget _menuSheetHost(AppLocalizations l, {String? title, String? extra}) =>
    Builder(
      builder: (context) => TextButton(
        onPressed: () => PMenuSheet.show(
          context,
          title: title ?? l.expCategory,
          groups: [
            PMenuSheetGroup([
              PMenuSheetItem(
                label: l.categoryAddSub,
                icon: Icons.add,
                onSelect: () {},
              ),
              PMenuSheetItem(
                label: l.categoryMoveTxEntry,
                icon: Icons.swap_horiz,
                onSelect: () {},
              ),
              if (extra != null)
                PMenuSheetItem(
                  label: extra,
                  icon: Icons.label_outline,
                  onSelect: () {},
                ),
            ]),
          ],
        ),
        child: const Text('open'),
      ),
    );

Future<void> _openMenu(
  WidgetTester tester,
  AppLocalizations l, {
  TextScaler scaler = _ax5,
  Locale locale = const Locale('en'),
  String? title,
  String? extra,
}) async {
  await _pump(
    tester,
    _menuSheetHost(l, title: title, extra: extra),
    scaler: scaler,
    locale: locale,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

RenderParagraph _menuLabel(WidgetTester tester, String label) {
  final labels = find.byKey(const ValueKey('p-menu-sheet-item-label'));
  for (var i = 0; i < labels.evaluate().length; i++) {
    final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: labels.at(i), matching: find.byType(RichText)),
    );
    if (withoutJoiners(_plain(p)).replaceAll('\n', ' ') == label) return p;
  }
  throw StateError('메뉴 줄 "$label" 이 없다');
}

Widget _callout(AppLocalizations l) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 20),
  child: PCallout(tone: PCalloutTone.informative, description: _notice(l)),
);

Widget _banner(AppLocalizations l) =>
    PPageBanner(tone: PPageBannerTone.informative, description: _notice(l));

Widget _card(String title) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 20),
  child: PCardHeader(title: title),
);

Widget _accordion(String title, {String? description}) => PAccordion(
  children: [
    const PAccordionHeader(title: _longTitle),
    PAccordionPlainItem(title: title, description: description),
  ],
);

Widget _searchable(String title) => SizedBox(
  height: 600,
  child: PSearchableList(
    children: [
      const PSearchableListInput(semanticLabel: 'Search'),
      PSearchableListResults(
        semanticLabel: 'Results',
        children: [PSearchableListItem(value: 'a', title: title)],
      ),
    ],
  ),
);

void main() {
  setUpAll(loadRealFonts);

  group(
    'AX5 en — 긴 낱말은 하이픈 뒤에서 먼저 꺾고, 웹(크로미움)과 같은 줄이다(고치기 전: 앞 줄 남은 자리부터 채웠다)',
    () {
      testWidgets('메뉴 시트 — 제목 · 줄 이름', (tester) async {
        await _openMenu(tester, _en, title: _longTitle, extra: _longTitle);
        _expectWeb(
          _paragraph(tester, const ValueKey('p-menu-sheet-title')),
          'menu-title',
        );
        _expectWeb(_menuLabel(tester, _longTitle), 'menu-item');
      });

      testWidgets('콜아웃 본문', (tester) async {
        await _pump(tester, _callout(_en));
        _expectWeb(
          _paragraph(tester, const ValueKey('callout-text')),
          'callout',
        );
      });

      testWidgets('페이지 배너 본문', (tester) async {
        await _pump(tester, _banner(_en));
        _expectWeb(
          _paragraph(tester, const ValueKey('page-banner-text')),
          'banner',
        );
      });

      testWidgets('카드 머리 제목', (tester) async {
        await _pump(tester, _card(_longTitle));
        _expectWeb(
          _paragraph(tester, const ValueKey('card-title')),
          'card-title',
        );
      });

      testWidgets('아코디언 — 목록 머리 · 줄 제목', (tester) async {
        await _pump(tester, _accordion(_longTitle));
        _expectWeb(
          _paragraph(tester, const ValueKey('paccordion-header-title')),
          'accordion-header',
        );
        _expectWeb(
          _paragraph(tester, const ValueKey('pdisc-title')),
          'accordion-item',
        );
      });

      testWidgets('펼침 머리', (tester) async {
        await _pump(
          tester,
          PDisclosureTrigger(title: _longTitle, open: false, onToggle: () {}),
        );
        _expectWeb(
          _paragraph(tester, const ValueKey('pdisc-title')),
          'disclosure',
        );
      });

      testWidgets('검색 목록 줄 제목', (tester) async {
        await _pump(tester, _searchable(_longTitle));
        _expectWeb(
          _paragraph(tester, const ValueKey('searchable-list-title')),
          'searchable',
        );
      });

      testWidgets('목록 줄 제목', (tester) async {
        await _pump(
          tester,
          const PList(children: [PListItem(title: _longTitle)]),
        );
        _expectWeb(
          _paragraph(tester, const ValueKey('plist-title')),
          'list-title',
        );
      });
    },
  );

  group('글자 100% en · AX5 ko 는 전과 같다(그리는 글 = keepAll 결과, 줄바꿈 문자 없음)', () {
    for (final (name, scaler, l) in [
      ('100% en', TextScaler.noScaling, _en),
      ('AX5 ko', _ax5, _ko),
    ]) {
      final locale = Locale(l.localeName);
      testWidgets('$name 메뉴 시트', (tester) async {
        await _openMenu(tester, l, scaler: scaler, locale: locale);
        _expectUnchanged(
          _paragraph(tester, const ValueKey('p-menu-sheet-title')),
          keepAll(l.expCategory),
        );
        for (final label in [l.categoryAddSub, l.categoryMoveTxEntry]) {
          _expectUnchanged(_menuLabel(tester, label), keepAll(label));
        }
      });

      testWidgets('$name 콜아웃', (tester) async {
        await _pump(tester, _callout(l), scaler: scaler, locale: locale);
        _expectUnchanged(
          _paragraph(tester, const ValueKey('callout-text')),
          keepAll(_notice(l)),
        );
      });

      testWidgets('$name 페이지 배너', (tester) async {
        await _pump(tester, _banner(l), scaler: scaler, locale: locale);
        _expectUnchanged(
          _paragraph(tester, const ValueKey('page-banner-text')),
          keepAll(_notice(l)),
        );
      });

      testWidgets('$name 카드 머리 제목', (tester) async {
        await _pump(
          tester,
          _card(l.dashUpcoming),
          scaler: scaler,
          locale: locale,
        );
        _expectUnchanged(
          _paragraph(tester, const ValueKey('card-title')),
          keepAll(l.dashUpcoming),
        );
      });

      testWidgets('$name 아코디언 · 펼침 머리 · 검색 목록 · 목록 줄', (tester) async {
        final title = l.categoryMoveTxEntry;
        await _pump(
          tester,
          Column(
            children: [
              _accordion(title, description: l.categoryAddSub),
              PList(children: [PListItem(title: title)]),
              _searchable(title),
            ],
          ),
          scaler: scaler,
          locale: locale,
        );
        for (final key in [
          'pdisc-title',
          'plist-title',
          'searchable-list-title',
        ]) {
          _expectUnchanged(_paragraph(tester, ValueKey(key)), keepAll(title));
        }
        _expectUnchanged(
          _paragraph(tester, const ValueKey('pdisc-description')),
          keepAll(l.categoryAddSub),
        );
      });
    }
  });

  // 읽는 이름은 원래 글 그대로 — 맞춘 글(줄바꿈 자리 · 이음 문자 U+2060 · 끊는 자리 U+200B)이 semantics label 에 섞이지 않는다
  // (#712). AX5 en 긴 낱말 자리(맞춘 글)의 의미 트리 이름이 글자 100%(맞추지 않은 글)의 이름과 같아야 한다.
  group('읽는 이름은 맞추기 전후 같다(AX5 en 긴 낱말 자리 = 글자 100%)', () {
    Future<List<String>> labels(
      WidgetTester tester,
      Widget body,
      List<Key> keys,
      TextScaler scaler, {
      bool menu = false,
    }) async {
      // 앞 트리(열린 시트 등)를 비우고 새로 그린다
      await tester.pumpWidget(const SizedBox.shrink());
      if (menu) {
        await _openMenu(tester, _en, scaler: scaler, extra: _longTitle);
      } else {
        await _pump(tester, body, scaler: scaler);
      }
      // 메뉴 시트 줄 이름은 여러 줄 — 긴 낱말 줄(마지막)을 읽는다
      return [
        for (final k in keys) tester.getSemantics(find.byKey(k).last).label,
      ];
    }

    final cases = <String, (Widget, List<Key>, bool, String)>{
      '메뉴 시트 줄 이름': (
        const SizedBox.shrink(),
        const [ValueKey('p-menu-sheet-item-label')],
        true,
        _longTitle,
      ),
      '콜아웃 본문': (
        _callout(_en),
        const [ValueKey('callout-text')],
        false,
        _notice(_en),
      ),
      '페이지 배너 본문': (
        _banner(_en),
        const [ValueKey('page-banner-text')],
        false,
        _notice(_en),
      ),
      '카드 머리 제목': (
        _card(_longTitle),
        const [ValueKey('card-title')],
        false,
        _longTitle,
      ),
      '아코디언 · 목록 머리': (
        _accordion(_longTitle),
        const [ValueKey('paccordion-header-title'), ValueKey('pdisc-title')],
        false,
        _longTitle,
      ),
      '펼침 머리': (
        PDisclosureTrigger(title: _longTitle, open: false, onToggle: () {}),
        const [ValueKey('pdisc-title')],
        false,
        _longTitle,
      ),
      '검색 목록 줄 제목': (
        _searchable(_longTitle),
        const [ValueKey('searchable-list-title')],
        false,
        _longTitle,
      ),
      '목록 줄 제목': (
        const PList(children: [PListItem(title: _longTitle)]),
        const [ValueKey('plist-title')],
        false,
        _longTitle,
      ),
    };
    for (final e in cases.entries) {
      testWidgets(e.key, (tester) async {
        final handle = tester.ensureSemantics();
        final (body, keys, menu, text) = e.value;
        final fitted = await labels(tester, body, keys, _ax5, menu: menu);
        final plain = await labels(
          tester,
          body,
          keys,
          TextScaler.noScaling,
          menu: menu,
        );
        expect(fitted, plain);
        for (final l in fitted) {
          expect(l.contains(RegExp('[⁠​]')), isFalse, reason: l);
          expect(l, contains(text));
        }
        handle.dispose();
      });
    }
  });

  group('고유 크기 질의(IntrinsicHeight · IntrinsicWidth · 머리 판정)가 그대로 선다', () {
    // 머리 판정(PHeaderRow — 제목의 가장 긴 낱말이 동작 옆에 드는가)은 제목의 min-content(getMinIntrinsicWidth)를 잰다.
    // 레이아웃이 그리는 글을 맞춘 글(끊는 자리가 든 글)로 바꿔 두어도, 감싼 뒤의 min-content 는 원래 글(keepAll)의 가장 긴
    // 낱말 폭이어야 한다 — 맞춘 글로 재면 끊는 자리마다 쪼개져 거의 0 이 되고 판정이 늘 "한 줄" 이 된다.
    for (final (name, body, key, style) in [
      (
        '카드 머리',
        _card(_longPlain),
        const ValueKey('card-title'),
        PTypography.t5.copyWith(fontWeight: FontWeight.w700),
      ),
      (
        '아코디언 목록 머리',
        const PAccordion(children: [PAccordionHeader(title: _longPlain)]),
        const ValueKey('paccordion-header-title'),
        PTypography.t5.copyWith(fontWeight: FontWeight.w700),
      ),
    ]) {
      testWidgets('$name 제목 — 맞춘 뒤에도 min-content 는 원래 글의 가장 긴 낱말', (
        tester,
      ) async {
        await _pump(tester, body);
        final p = _paragraph(tester, key);
        // 맞춘 글이 실제로 들어가 있다(긴 낱말을 새 줄로 보냈다)
        expect(_plain(p), isNot(keepAll(_longPlain)));
        final fit = tester.renderObject<RenderKeepAllFit>(
          find.ancestor(of: find.byKey(key), matching: find.byType(KeepAllFit)),
        );
        final tp = TextPainter(
          text: TextSpan(text: keepAll(_longPlain), style: style),
          textDirection: TextDirection.ltr,
          textScaler: _ax5,
        )..layout();
        expect(fit.getMinIntrinsicWidth(double.infinity), tp.minIntrinsicWidth);
        expect(fit.getMaxIntrinsicWidth(double.infinity), tp.maxIntrinsicWidth);
        tp.dispose();
      });
    }

    testWidgets(
      'KeepAllFitText 를 IntrinsicHeight · IntrinsicWidth 안에 둬도 레이아웃이 된다',
      (tester) async {
        await _pump(
          tester,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: KeepAllFitText(_notice(_en))),
                IntrinsicWidth(child: KeepAllFitText(_en.categoryAddSub)),
              ],
            ),
          ),
        );
      },
    );

    testWidgets('고유 높이는 실제로 놓인 높이와 같고, 폭 질의는 폭 제한 없는 글(keepAll)로 잰다', (
      tester,
    ) async {
      const text =
          'Review your internationalization settings first. Changes apply to every device.';
      await _pump(
        tester,
        Center(
          child: SizedBox(
            width: 306,
            child: IntrinsicHeight(
              child: KeepAllFitText(
                text,
                key: const ValueKey('fit'),
                style: PTypography.t4,
              ),
            ),
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('fit')),
      );
      // 긴 낱말을 새 줄로 보낸 맞춘 글이다
      final p = _paragraph(tester, const ValueKey('fit'));
      expect(_plain(p), isNot(keepAll(text)));
      expect(box.getMaxIntrinsicHeight(306), box.size.height);
      expect(box.getMinIntrinsicHeight(306), box.size.height);
      expect(box.getDryLayout(const BoxConstraints(maxWidth: 306)), box.size);
      final tp = TextPainter(
        text: TextSpan(text: keepAll(text), style: PTypography.t4),
        textDirection: TextDirection.ltr,
        textScaler: _ax5,
      )..layout();
      expect(box.getMaxIntrinsicWidth(double.infinity), tp.maxIntrinsicWidth);
      expect(box.getMinIntrinsicWidth(double.infinity), tp.minIntrinsicWidth);
      tp.dispose();
    });
  });
}
