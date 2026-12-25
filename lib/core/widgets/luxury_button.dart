import 'package:flutter/material.dart';

import '../responsive/responsive.dart';

/// Reusable luxury boutique button with rounded pill geometry and subtle shadow.
class LuxuryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final double width;
  final double? height;
  final IconData? icon;
  final Color backgroundColor;
  final Color textColor;
  final double borderRadius;

  const LuxuryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.width = double.infinity,
    this.height,
    this.icon,
    this.backgroundColor = const Color(0xFF8B725A),
    this.textColor = Colors.white,
    this.borderRadius = 30.0,
  });

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final compactScaler = context.compactTextScaler;
    final effectiveHeight =
        height ?? (r.isTablet ? 56.0 : (r.isCompactPhone ? 48.0 : 52.0));
    final fontSize = r.sp(15.5, min: 14.0, max: 17.5);
    final iconSize = r.icon(20.0, min: 18.0, max: 22.0);

    return SizedBox(
      width: width,
      height: effectiveHeight,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: textColor,
          elevation: 3.0,
          padding: EdgeInsets.symmetric(
            horizontal: r.s(16.0, min: 12.0, max: 22.0),
          ),
          shadowColor: backgroundColor.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textScaler: compactScaler,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: textColor,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8.0),
              Icon(icon, size: iconSize, color: textColor),
            ],
          ],
        ),
      ),
    );
  }
}
