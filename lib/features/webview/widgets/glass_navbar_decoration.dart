import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// Warm Bronze/Olive-Brown (#60563D, matching live storefront `--color-primary`)
/// floating luxury capsule without blur filter for 60/120fps.
class GlassNavbarDecoration extends StatelessWidget {
  final Widget child;
  final double height;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final double? maxWidth;

  const GlassNavbarDecoration({
    super.key,
    required this.child,
    this.height = 58.0,
    this.margin = const EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 14.0),
    this.borderRadius = 32.0,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final capsule = Container(
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.storefrontPrimaryDark.withValues(alpha: 0.30),
            blurRadius: 18.0,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          color: AppColors.storefrontPrimary.withValues(alpha: 0.96),
          border: Border.all(
            color: AppColors.navbarCreamInk.withValues(alpha: 0.22),
            width: 1.0,
          ),
        ),
        child: child,
      ),
    );

    return RepaintBoundary(
      child: maxWidth != null && maxWidth!.isFinite
          ? Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth!),
                child: capsule,
              ),
            )
          : capsule,
    );
  }
}
