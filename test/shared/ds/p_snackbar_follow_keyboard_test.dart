// 띠가 떠 있는 채 키보드가 오르내려도 입력 칸 · 바닥 버튼 위 8 이다(snackbar.md 자리).
// 안드로이드는 키보드 높이를 약 0.3초 동안 프레임마다 넘긴다. 띠가 프레임마다 200ms 모션을 처음부터 다시 시작해, 키보드가 다
// 올라온 뒤에야 움직여 그동안 입력 칸을 덮었다(QA 2026-12-31).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:groo_damda_app/app/theme/theme_data.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/screen_band/p_page_footer.dart';
import 'package:groo_damda_app/shared/ds/snackbar/p_snackbar.dart';
import 'package:groo_damda_app/shared/ds/textarea/p_textarea.dart';
import '../../support/offline_shot.dart';

final _band = find.byKey(const ValueKey('snackbar-band'));
const _anchor = ValueKey('anchor');
final _target = find.byKey(_anchor);

void main() {
  setUpAll(loadOfflineShotFonts);

  final text = TextEditingController();
  tearDownAll(text.dispose);
  final input = PTextarea(key: _anchor, controller: text, maxHeight: 200);
  PButton button(String label, [Key? key]) => PButton(
    key: key,
    label: label,
    size: PButtonSize.large,
    onPressed: () {},
  );

  for (final (name, open) in <(String, void Function(BuildContext))>[
    (
      '바닥이 입력 칸인 시트',
      (c) => PBottomSheet.show<void>(
        c,
        builder: (_) => PBottomSheetContent(
          title: '담다 챗봇',
          closeLabel: '닫기',
          body: const SizedBox(height: 700),
          footerRow: input,
        ),
      ),
    ),
    (
      '바닥이 버튼인 시트',
      (c) => PBottomSheet.show<void>(
        c,
        builder: (_) => PBottomSheetContent(
          title: '내역 수정',
          closeLabel: '닫기',
          body: const SizedBox(height: 700),
          footer: [button('삭제'), button('저장', _anchor)],
        ),
      ),
    ),
    (
      '바닥이 버튼인 화면',
      (c) => Navigator.of(c).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Column(
              children: [
                const Spacer(),
                PPageFooter(child: button('저장', _anchor)),
              ],
            ),
          ),
        ),
      ),
    ),
  ]) {
    for (final reduceMotion in [false, true]) {
      testWidgets(
        '$name${reduceMotion ? ' · 모션 줄이기' : ''} — 키보드가 여러 프레임에 걸쳐 · 한 번에 오르내리는 동안 내내 위 8',
        (t) async {
          t.view.physicalSize = const Size(1080, 2400);
          t.view.devicePixelRatio = 2.625;
          void keyboard(double height) {
            t.view.viewPadding = const FakeViewPadding(top: 136, bottom: 63);
            t.view.padding = FakeViewPadding(
              top: 136,
              bottom: (63 - height).clamp(0, 63),
            );
            t.view.viewInsets = FakeViewPadding(bottom: height);
          }

          keyboard(0);
          addTearDown(t.view.reset);
          text.clear();
          late BuildContext page;
          await t.pumpWidget(
            RepaintBoundary(
              key: offlineShotKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: GrooTheme.light(),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('ko'),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(disableAnimations: reduceMotion),
                  child: Material(
                    type: MaterialType.transparency,
                    child: PSnackbarHost(closeLabel: '닫기', child: child!),
                  ),
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (c) {
                      page = c;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          );
          open(page);
          await t.pumpAndSettle();

          double gap() => t.getRect(_target).top - t.getRect(_band).bottom;
          Future<List<double>> frames(int n, [void Function(int)? each]) async {
            final gaps = <double>[];
            for (var i = 1; i <= n; i++) {
              each?.call(i);
              await t.pump(const Duration(milliseconds: 16));
              gaps.add(gap());
            }
            return gaps;
          }

          Future<List<double>> move(double from, double to, int steps) =>
              frames(
                steps + 14,
                (i) => keyboard(
                  from +
                      (to - from) *
                          Curves.fastOutSlowIn.transform(
                            (i / steps).clamp(0, 1),
                          ),
                ),
              );
          final always8 = everyElement(moreOrLessEquals(8, epsilon: 0.5));

          PSnackbar.of(page).show(
            message: '대화를 지우지 못했어요.',
            tone: PSnackbarTone.critical,
            action: PSnackbarAction(label: '다시 시도', onPressed: () {}),
          );
          await t.pump(const Duration(milliseconds: 16));
          await frames(30);
          expect(gap(), moreOrLessEquals(8, epsilon: 0.5));

          if (offlineShotOut != null &&
              !reduceMotion &&
              name == '바닥이 입력 칸인 시트') {
            await frames(24, (i) => keyboard((883 * i / 18).clamp(0, 883)));
            await offlineShot(t, 'keyboard_up');
            await move(883, 0, 1);
          }
          expect(await move(0, 883, 18), always8, reason: '올라오는 동안');
          if (_target.evaluate().single.widget is PTextarea) {
            text.text = '한 줄\n두 줄\n세 줄\n네 줄\n다섯 줄\n여섯 줄';
            final grown = await frames(16);
            expect(
              grown.last,
              moreOrLessEquals(8, epsilon: 0.5),
              reason: '커진 뒤',
            );
            // 커지며 옮겨 가는 중에 키보드가 내려가도 끝 자리는 같다
            text.clear();
            await frames(3);
            expect(
              (await move(883, 0, 18)).last,
              moreOrLessEquals(8, epsilon: .5),
            );
          } else {
            expect(await move(883, 0, 18), always8, reason: '내려가는 동안');
          }
          PSnackbar.of(page).dismiss();
          await t.pumpAndSettle();
          PSnackbar.of(page).show(message: '저장했어요.');
          await t.pump(const Duration(milliseconds: 16));
          await frames(30);
          expect(await move(0, 883, 1), always8, reason: '한 번에 올라올 때');
          expect(await move(883, 0, 1), always8, reason: '한 번에 내려갈 때');
          await t.pump(const Duration(seconds: 8));
          await t.pumpAndSettle();
          expect(_band, findsNothing);
        },
      );
    }
  }
}
