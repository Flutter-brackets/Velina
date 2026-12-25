import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/widgets/privacy_policy_sheet.dart';

class OnboardingHeader extends StatelessWidget {
  final VoidCallback onSkip;

  const OnboardingHeader({super.key, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final compactScaler = context.compactTextScaler;
    final logoSize = r.icon(32.0, min: 28.0, max: 38.0);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: r.isTablet ? 900.0 : double.infinity,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: r.horizontalPadding,
            vertical: r.isCompactPhone ? 4.0 : 8.0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/app_icon.png',
                    width: logoSize,
                    height: logoSize,
                    color: const Color(0xFF1E1916),
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 8.0),
                  IconButton(
                    icon: Icon(
                      Icons.privacy_tip_outlined,
                      size: r.icon(21.0, min: 19.0, max: 24.0),
                      color: const Color(0xFF8B725A),
                    ),
                    tooltip: 'سياسة الخصوصية',
                    padding: const EdgeInsets.all(6.0),
                    constraints: const BoxConstraints(
                      minWidth: 40.0,
                      minHeight: 40.0,
                    ),
                    onPressed: () => PrivacyPolicySheet.show(context),
                  ),
                ],
              ),
              Flexible(
                child: TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF8B725A),
                    padding: EdgeInsets.symmetric(
                      horizontal: r.s(14.0, min: 10.0, max: 18.0),
                      vertical: 6.0,
                    ),
                  ),
                  child: Text(
                    AppStrings.skip,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textScaler: compactScaler,
                    style: TextStyle(
                      fontSize: r.sp(14.0, min: 12.5, max: 16.0),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
