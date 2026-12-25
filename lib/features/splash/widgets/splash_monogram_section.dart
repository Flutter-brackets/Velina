import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/responsive/responsive.dart';

/// Animated luxury logo section for Velina splash screen.
class SplashMonogramSection extends StatelessWidget {
  final AnimationController controller;

  const SplashMonogramSection({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final dividerTarget = r.s(64.0, min: 48.0, max: 84.0);

    final scaleAnim = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
      ),
    );
    final fadeAnim = CurvedAnimation(
      parent: controller,
      curve: const Interval(0.0, 0.50, curve: Curves.easeIn),
    );
    final haloAnim = CurvedAnimation(
      parent: controller,
      curve: const Interval(0.0, 0.60, curve: Curves.easeOut),
    );
    final dividerAnim = Tween<double>(begin: 0.0, end: dividerTarget).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0.40, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHalo = r.isTablet ? 320.0 : 260.0;
        final availW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : r.width;
        final availH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : r.height;
        final haloSize = math
            .min(availW * 0.72, availH * 0.68)
            .clamp(140.0, maxHalo)
            .toDouble();
        final logoWidth = (haloSize * 0.88)
            .clamp(124.0, r.isTablet ? 280.0 : 230.0)
            .toDouble();
        final gap = (availH * 0.04).clamp(10.0, 24.0).toDouble();

        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) => Padding(
            padding: EdgeInsets.symmetric(horizontal: r.horizontalPadding),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity: haloAnim.value * 0.14,
                        child: Container(
                          width: haloSize,
                          height: haloSize,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [Color(0xFFC5A880), Colors.transparent],
                            ),
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: scaleAnim.value,
                        child: Opacity(
                          opacity: fadeAnim.value,
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Color(0xFFFAF6F0),
                              BlendMode.multiply,
                            ),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: logoWidth,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: gap),
                  Container(
                    width: dividerAnim.value,
                    height: 1.2,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B725A).withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(1.0),
                    ),
                  ),
                  SizedBox(height: gap),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
