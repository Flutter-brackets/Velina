import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// Specular liquid glass pill indicator with smooth stretch morphing and spring physics.
class LiquidGlassPill extends StatelessWidget {
  final double left;
  final double width;
  final double top;
  final double height;
  final bool isDragging;

  const LiquidGlassPill({
    super.key,
    required this.left,
    required this.width,
    this.top = 5.0,
    this.height = 46.0,
    this.isDragging = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: isDragging ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      left: left,
      top: top,
      width: width,
      height: height,
      child: Transform.scale(
        scaleX: isDragging ? 1.08 : 1.0,
        scaleY: isDragging ? 0.94 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.navbarCreamInk.withValues(alpha: 0.20),
            borderRadius: BorderRadius.circular((height / 2).clamp(18.0, 28.0)),
            border: Border.all(
              color: AppColors.navbarCreamInk.withValues(alpha: 0.56),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.storefrontPrimaryLight.withValues(alpha: 0.28),
                blurRadius: 8.0,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
