import 'package:flutter/material.dart';

import '../../../core/responsive/responsive.dart';
import '../models/onboarding_item.dart';
import 'editorial_glass_card.dart';

class OnboardingPageContent extends StatelessWidget {
  final OnboardingItem item;

  const OnboardingPageContent({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final bodyScaler = context.bodyTextScaler;
    final titleFontSize = r.sp(24.0, min: 19.5, max: 30.0);
    final subtitleFontSize = r.sp(14.5, min: 13.0, max: 17.5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useSideBySide = r.isLandscape && constraints.maxWidth >= 680.0;

        if (useSideBySide) {
          final cardHeight = (constraints.maxHeight * 0.72)
              .clamp(140.0, r.isLargeTablet ? 290.0 : 250.0)
              .toDouble();
          final cardWidth = (cardHeight * 0.90)
              .clamp(130.0, r.isLargeTablet ? 260.0 : 225.0)
              .toDouble();
          final artworkSize = (cardWidth * 0.68).clamp(88.0, 180.0).toDouble();

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: r.isLargeTablet ? 900.0 : 780.0,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: r.horizontalPadding,
                      vertical: 12.0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        EditorialGlassCard(
                          artworkType: item.artworkType,
                          width: cardWidth,
                          height: cardHeight,
                          artworkSize: artworkSize,
                        ),
                        SizedBox(width: r.s(36.0, min: 24.0, max: 52.0)),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                textAlign: TextAlign.start,
                                textScaler: bodyScaler,
                                style: TextStyle(
                                  color: const Color(0xFF1E1916),
                                  fontSize: titleFontSize,
                                  fontWeight: FontWeight.w700,
                                  height: 1.35,
                                ),
                              ),
                              SizedBox(height: r.s(14.0, min: 10.0, max: 18.0)),
                              Text(
                                item.subtitle,
                                textAlign: TextAlign.start,
                                textScaler: bodyScaler,
                                style: TextStyle(
                                  color: const Color(0xFF6E5D4F),
                                  fontSize: subtitleFontSize,
                                  fontWeight: FontWeight.w400,
                                  height: 1.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final cardRatio = r.isCompactPhone ? 0.35 : 0.42;
        final cardHeight = (constraints.maxHeight * cardRatio)
            .clamp(112.0, r.isTablet ? 270.0 : 220.0)
            .toDouble();
        final cardWidth = (cardHeight * 0.91)
            .clamp(102.0, r.isTablet ? 245.0 : 200.0)
            .toDouble();
        final artworkSize = (cardWidth * 0.68).clamp(72.0, 170.0).toDouble();
        final gapAfterCard = (constraints.maxHeight * 0.055)
            .clamp(14.0, r.isTablet ? 44.0 : 36.0)
            .toDouble();
        final gapBetweenCopy = (constraints.maxHeight * 0.025)
            .clamp(8.0, 16.0)
            .toDouble();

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
                    vertical: 8.0,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      EditorialGlassCard(
                        artworkType: item.artworkType,
                        width: cardWidth,
                        height: cardHeight,
                        artworkSize: artworkSize,
                      ),
                      SizedBox(height: gapAfterCard),
                      Text(
                        item.title,
                        textAlign: TextAlign.center,
                        textScaler: bodyScaler,
                        style: TextStyle(
                          color: const Color(0xFF1E1916),
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.w700,
                          height: 1.38,
                        ),
                      ),
                      SizedBox(height: gapBetweenCopy),
                      Text(
                        item.subtitle,
                        textAlign: TextAlign.center,
                        textScaler: bodyScaler,
                        style: TextStyle(
                          color: const Color(0xFF6E5D4F),
                          fontSize: subtitleFontSize,
                          fontWeight: FontWeight.w400,
                          height: 1.6,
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
    );
  }
}
