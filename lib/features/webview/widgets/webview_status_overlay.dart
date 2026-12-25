import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/responsive/responsive.dart';
import '../cubit/webview_cubit.dart';
import '../cubit/webview_state.dart';
import 'offline_screen.dart';

/// Lightweight status overlay driven by [BlocSelector].
///
/// Renders ONLY:
/// - a clean branded initial backdrop until `hasLoadedOnce == true`
///   (becoming [IgnorePointer] once ready), and
/// - [OfflineScreen] whenever `isOffline == true`.
class WebviewStatusOverlay extends StatelessWidget {
  final VoidCallback onRetry;

  const WebviewStatusOverlay({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      WebViewCubit,
      WebViewState,
      ({bool hasLoadedOnce, bool isOffline})
    >(
      selector: (state) => (
        hasLoadedOnce: state.hasLoadedOnce,
        isOffline: state.isOffline,
      ),
      builder: (context, status) {
        if (status.isOffline) {
          return Positioned.fill(
            child: OfflineScreen(onRetry: onRetry),
          );
        }

        final showInitialBackdrop = !status.hasLoadedOnce;
        return Positioned.fill(
          child: IgnorePointer(
            ignoring: !showInitialBackdrop,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              opacity: showInitialBackdrop ? 1.0 : 0.0,
              child: const _BrandedInitialBackdrop(),
            ),
          ),
        );
      },
    );
  }
}

class _BrandedInitialBackdrop extends StatelessWidget {
  const _BrandedInitialBackdrop();

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final compactScaler = context.compactTextScaler;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF6EFE6)],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxLogoWidth = r.isTablet ? 270.0 : 215.0;
            final logoWidth = math
                .min(constraints.maxWidth * 0.62, constraints.maxHeight * 0.36)
                .clamp(136.0, maxLogoWidth)
                .toDouble();
            final dividerWidth = r.s(56.0, min: 44.0, max: 76.0);
            final gap = (constraints.maxHeight * 0.035).clamp(12.0, 24.0);

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: r.horizontalPadding,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            AppColors.creamBackground,
                            BlendMode.multiply,
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            width: logoWidth,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Text(
                              AppStrings.appTitle,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              textScaler: compactScaler,
                              style: TextStyle(
                                color: AppColors.deepEspresso,
                                fontSize: r.sp(30.0, min: 22.0, max: 38.0),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 5.0,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: gap),
                        Container(
                          width: dividerWidth,
                          height: 1.2,
                          decoration: BoxDecoration(
                            color: AppColors.warmMocha.withValues(alpha: 0.70),
                            borderRadius: BorderRadius.circular(1.0),
                          ),
                        ),
                      ],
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
