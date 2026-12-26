import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class NavCartIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int count;
  final double iconSize;
  final TextScaler? textScaler;

  const NavCartIcon({
    super.key,
    required this.icon,
    required this.color,
    required this.count,
    this.iconSize = 21.0,
    this.textScaler,
  });

  @override
  Widget build(BuildContext context) {
    final badgeMin = (iconSize * 0.72).clamp(15.0, 18.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, size: iconSize, color: color),
        if (count > 0)
          PositionedDirectional(
            top: -4.0,
            end: -8.0,
            child: Container(
              constraints: BoxConstraints(
                minWidth: badgeMin,
                minHeight: badgeMin,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 4.0,
                vertical: 1.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFD93829),
                borderRadius: BorderRadius.circular(badgeMin),
              ),
              alignment: Alignment.center,
              child: Text(
                count > 99 ? '99+' : '$count',
                maxLines: 1,
                softWrap: false,
                textScaler: textScaler,
                style: const TextStyle(
                  fontFamily: AppTheme.primaryFontFamily,
                  color: Colors.white,
                  fontSize: 9.0,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
