import 'package:flutter/material.dart';

import '../constants/app_strings.dart';
import '../responsive/responsive.dart';

/// Pinned footer badge: "Powered by Hout" with luxury Warm Mocha typography.
class PoweredByHout extends StatelessWidget {
  final double bottomPadding;
  final Color? color;

  const PoweredByHout({
    super.key,
    this.bottomPadding = 20.0,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final compactScaler = context.compactTextScaler;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Text(
        AppStrings.poweredBy,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textScaler: compactScaler,
        style: TextStyle(
          color: color ?? const Color(0xFF8B725A).withValues(alpha: 0.75),
          fontSize: r.sp(11.5, min: 10.5, max: 13.0),
          fontWeight: FontWeight.w400,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
