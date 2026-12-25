import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/widgets/luxury_button.dart';

class OfflineScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const OfflineScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final bodyScaler = context.bodyTextScaler;
    final badgeSize = r.s(88.0, min: 72.0, max: 108.0);
    final iconSize = r.icon(40.0, min: 34.0, max: 50.0);
    final buttonMaxWidth = r.isTablet ? 280.0 : 240.0;

    return ColoredBox(
      color: AppColors.primaryBackground,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: r.horizontalPadding,
                        vertical: r.s(24.0, min: 16.0, max: 36.0),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: badgeSize,
                            height: badgeSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.darkCharcoal,
                              border: Border.all(
                                color: AppColors.luxuryGold,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.wifi_off_rounded,
                              size: iconSize,
                              color: AppColors.luxuryGold,
                            ),
                          ),
                          SizedBox(height: r.s(28.0, min: 18.0, max: 36.0)),
                          Text(
                            AppStrings.offlineMessage,
                            textAlign: TextAlign.center,
                            textScaler: bodyScaler,
                            style: TextStyle(
                              color: AppColors.pureWhite,
                              fontSize: r.sp(20.0, min: 17.5, max: 25.0),
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                          SizedBox(height: r.s(12.0, min: 8.0, max: 16.0)),
                          Text(
                            'يرجى التأكد من اتصالك بالشبكة للمتابعة',
                            textAlign: TextAlign.center,
                            textScaler: bodyScaler,
                            style: TextStyle(
                              color: AppColors.pureWhite.withAlpha(178),
                              fontSize: r.sp(14.0, min: 13.0, max: 16.5),
                              height: 1.5,
                            ),
                          ),
                          SizedBox(height: r.s(32.0, min: 20.0, max: 40.0)),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: buttonMaxWidth,
                            ),
                            child: LuxuryButton(
                              label: AppStrings.retry,
                              icon: Icons.refresh_rounded,
                              onPressed: onRetry,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
