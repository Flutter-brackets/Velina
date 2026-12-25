import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/responsive/responsive.dart';
import '../../../core/widgets/privacy_policy_sheet.dart';

/// Discreet legal notice for the final onboarding slide.
class OnboardingLegalNotice extends StatelessWidget {
  const OnboardingLegalNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final bodyScaler = context.bodyTextScaler;
    final fontSize = r.sp(11.5, min: 10.5, max: 13.0);

    final linkStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF8B725A),
      decoration: TextDecoration.underline,
    );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: r.maxContentWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: r.horizontalPadding,
            vertical: 4.0,
          ),
          child: RichText(
            textAlign: TextAlign.center,
            textScaler: bodyScaler,
            text: TextSpan(
              style: TextStyle(
                fontSize: fontSize,
                color: const Color(0xFF8B725A),
                height: 1.4,
              ),
              children: [
                const TextSpan(text: 'بمتابعتك، فإنك توافق على '),
                TextSpan(
                  text: 'سياسة الخصوصية',
                  style: linkStyle,
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => PrivacyPolicySheet.show(context),
                ),
                const TextSpan(text: ' و '),
                TextSpan(
                  text: 'شروط الاستخدام',
                  style: linkStyle,
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => PrivacyPolicySheet.show(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
