import 'package:flutter/widgets.dart';

import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/date_picker/p_date_picker.dart';

/// 날짜 하나 시트 — 한 달 달력(‹ › 로 달을 넘긴다) + "완료". 닫으면 null.
///
/// 폼의 날짜 칸(거래 · 일정 · 반복 시작 · 끝 · 할 일 마감 · 저축 기한 · 정산일 · 환불일)은 하루를 고르므로 한 달을 보인다 —
/// 이어지는 달은 시트에서 기간을 고를 때만 쓴다(date-picker.md Visible Range · "놓는 자리"). 고르는 동안 칸 값은 그대로이고
/// "완료" 에 들어간다. [value] 가 없으면 오늘이 든 달을 열고, 하루를 고르기 전에는 "완료" 를 누를 수 없다.
/// [min] · [max] 밖의 날은 막힌 날(흐린 취소선)이라 누르지 못한다. [today] 는 시계를 맞출 때만 준다(기본 지금).
Future<DateTime?> showDaySheet(
  BuildContext context, {
  required String title,
  DateTime? value,
  DateTime? today,
  DateTime? min,
  DateTime? max,
}) => PBottomSheet.show<DateTime>(
  context,
  dismissible: false,
  builder: (ctx) {
    DateTime? draft = value;
    return StatefulBuilder(
      builder: (ctx, setSheet) {
        final l = AppLocalizations.of(ctx);
        return PBottomSheetContent(
          title: title,
          closeLabel: l.actionClose,
          flushBody: true,
          body: PDatePicker.single(
            labels: PDatePickerLabels.of(ctx),
            semanticLabel: title,
            value: draft,
            today: today,
            min: min,
            max: max,
            onChanged: (v) => setSheet(() => draft = v),
          ),
          footer: [
            PButton(
              label: l.actionDone,
              size: PButtonSize.large,
              onPressed: draft == null
                  ? null
                  : () => PBottomSheet.of(ctx).close(draft),
            ),
          ],
        );
      },
    );
  },
);
