import 'package:flutter/material.dart';

/// Warm Mocha/Taupe Brown (#8B725A) floating luxury capsule without blur filter for 60/120fps.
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
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16.0,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: const Color(0xFF8B725A).withValues(alpha: 0.20),
            blurRadius: 10.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          color: const Color(0xFF8B725A).withValues(alpha: 0.94),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.24),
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
