import 'package:flutter/material.dart';

import 'package:groo_damda_app/app/theme/groo_tokens.g.dart';
import 'package:groo_damda_app/features/assistant/presentation/assistant_error_text.dart';
import 'package:groo_damda_app/l10n/generated/app_localizations.dart';
import 'package:groo_damda_app/shared/ds/bottom_sheet/p_bottom_sheet.dart';
import 'package:groo_damda_app/shared/ds/button/p_button.dart';
import 'package:groo_damda_app/shared/ds/text/keep_all.dart';

/// 처음 켤 때 · 동의의 판이 바뀌었을 때 한 장(디자인 "첫 켜기 알림" 1280 미만 — Bottom Sheet, 글머리 셋 + [취소] [동의하고 켜기]).
///
/// 동의하면 true, 닫거나 취소하면 false. 요청은 부르는 쪽이 한다(`{enabled: true, consent: true}` · 다시 동의면 `{consent: true}`).
/// [again] 이면 이미 켠 사람이 새 판에 다시 동의하는 것이라 단추가 "동의하기" 다.
Future<bool> showAssistantConsentSheet(
  BuildContext context, {
  required String dailyLimit,
  bool again = false,
}) async {
  final ok = await PBottomSheet.show<bool>(
    context,
    builder: (_) => _ConsentSheet(dailyLimit: dailyLimit, again: again),
  );
  return ok ?? false;
}

class _ConsentSheet extends StatelessWidget {
  const _ConsentSheet({required this.dailyLimit, required this.again});

  final String dailyLimit;
  final bool again;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sheet = PBottomSheet.of(context);
    final bullets = [
      l.assistantConsentB1,
      l.assistantConsentB2(assistantDollars(dailyLimit)),
      l.assistantConsentB3,
    ];
    return PBottomSheetContent(
      title: l.assistantConsentTitle,
      description: again ? l.assistantConsentAgain : null,
      closeLabel: l.actionClose,
      body: Column(
        key: const ValueKey('assistant-consent-body'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PSpacing.x2,
        children: [for (final b in bullets) _Bullet(text: b)],
      ),
      footer: [
        PButton(
          label: l.assistantConsentCancel,
          variant: PButtonVariant.neutralWeak,
          size: PButtonSize.large,
          onPressed: () => sheet.close(false),
        ),
        PButton(
          key: const ValueKey('assistant-consent-agree'),
          label: again ? l.assistantConsentAgreeAgain : l.assistantConsentAgree,
          size: PButtonSize.large,
          onPressed: () => sheet.close(true),
        ),
      ],
    );
  }
}

/// 글머리 한 줄 — 점은 장식이라 읽지 않는다. 글은 본문 t5(시트 본문 16 / 22).
class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = PTypography.t5.copyWith(color: context.colors.fgNeutral);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: PSpacing.x2,
      children: [
        ExcludeSemantics(child: Text('•', style: style)),
        Expanded(
          child: Text(keepAll(text), semanticsLabel: text, style: style),
        ),
      ],
    );
  }
}
