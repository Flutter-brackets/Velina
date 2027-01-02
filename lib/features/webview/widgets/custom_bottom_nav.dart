import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/responsive/responsive.dart';
import '../../../core/theme/app_theme.dart';
import 'glass_navbar_decoration.dart';
import 'liquid_glass_pill.dart';
import 'nav_cart_icon.dart';

/// Floating Liquid Glass Bottom Navigation Bar with Tap + Horizontal Drag physics.
///
/// Tabs: `0` Home, `1` Categories, `2` Cart (with badge), `3` Account.
///
/// Reads responsive layout metrics (`MediaQuery.sizeOf`, `MediaQuery.paddingOf`,
/// `MediaQuery.textScalerOf`) internally so surrounding screens and
/// `InAppWebView` never rebuild when screen metrics or safe insets change.
class CustomBottomNav extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final String barLanguage;
  final int cartCount;
  final bool showBack;
  final VoidCallback? onBack;

  const CustomBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    this.barLanguage = 'ar',
    this.cartCount = 0,
    this.showBack = false,
    this.onBack,
  });

  bool get isArabic => barLanguage != 'en';

  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  double? _dragX;
  bool _isDragging = false;

  static const _tabsAr = [
    ('الرئيسية', Icons.home_outlined),
    ('الأقسام', Icons.grid_view_rounded),
    ('السلة', Icons.shopping_bag_outlined),
    ('حسابي', Icons.person_outline_rounded),
  ];
  static const _tabsEn = [
    ('Home', Icons.home_outlined),
    ('Categories', Icons.grid_view_rounded),
    ('Cart', Icons.shopping_bag_outlined),
    ('Account', Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final r = context.responsive;
    final viewPadding = MediaQuery.paddingOf(context);
    final compactScaler = context.compactTextScaler;
    final isArabic = widget.isArabic;
    final tabs = isArabic ? _tabsAr : _tabsEn;

    final barHeight = r.bottomNavHeight;
    final pillInset = r.isTablet ? 6.0 : 5.0;
    final innerHeight = (barHeight - 2.0).clamp(48.0, 80.0);
    final pillHeight = (innerHeight - pillInset * 2).clamp(40.0, 64.0);
    final iconSize = r.icon(21.0, min: 19.0, max: 24.0);
    final labelFontSize = r.sp(10.5, min: 9.5, max: 12.0);
    final backSlotWidth = r.isTablet ? 56.0 : (r.isCompactPhone ? 48.0 : 50.0);
    final hMargin = r.bottomNavHorizontalMargin;
    final leftMargin = math.max(hMargin, viewPadding.left + 8.0);
    final rightMargin = math.max(hMargin, viewPadding.right + 8.0);
    final baseBottomGap = r.isTablet ? 18.0 : r.s(12.0, min: 10.0, max: 16.0);
    final bottomMargin = viewPadding.bottom + baseBottomGap;

    return GlassNavbarDecoration(
      height: barHeight,
      borderRadius: (barHeight / 2) + 3.0,
      maxWidth: r.bottomNavMaxWidth,
      margin: EdgeInsets.fromLTRB(leftMargin, 0.0, rightMargin, bottomMargin),
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Row(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: widget.showBack
                  ? _NavBackSlot(
                      isArabic: isArabic,
                      width: backSlotWidth,
                      iconSize: r.icon(18.5, min: 17.0, max: 21.0),
                      labelFontSize: labelFontSize,
                      textScaler: compactScaler,
                      onTap: widget.onBack,
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final tabW = w / 4;
                  final target =
                      (isArabic
                          ? (3 - widget.selectedIndex)
                          : widget.selectedIndex) *
                      tabW;
                  final maxLeft = (w - tabW).clamp(0.0, w);
                  final pillLeft = (_dragX ?? target).clamp(0.0, maxLeft);
                  final pillW = (tabW - 8.0).clamp(0.0, w);

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      if (tabW <= 0) return;
                      final raw = (d.localPosition.dx / tabW).floor().clamp(
                        0,
                        3,
                      );
                      widget.onTabSelected(isArabic ? (3 - raw) : raw);
                    },
                    onHorizontalDragStart: (d) => setState(() {
                      _isDragging = true;
                      _dragX = d.localPosition.dx - (tabW / 2);
                    }),
                    onHorizontalDragUpdate: (d) => setState(
                      () => _dragX = d.localPosition.dx - (tabW / 2),
                    ),
                    onHorizontalDragEnd: (_) {
                      final raw =
                          (tabW > 0
                                  ? (((_dragX ?? target) + (tabW / 2)) / tabW)
                                      .floor()
                                  : widget.selectedIndex)
                              .clamp(0, 3);
                      setState(() {
                        _isDragging = false;
                        _dragX = null;
                      });
                      widget.onTabSelected(isArabic ? (3 - raw) : raw);
                    },
                    child: Stack(
                      children: [
                        LiquidGlassPill(
                          left: pillLeft + 4.0,
                          width: pillW,
                          top: pillInset,
                          height: pillHeight,
                          isDragging: _isDragging,
                        ),
                        Row(
                          children: List.generate(tabs.length, (i) {
                            final sel = widget.selectedIndex == i;
                            final col = sel
                                ? Colors.white
                                : AppColors.navbarCreamInk.withValues(
                                    alpha: 0.78,
                                  );
                            return Expanded(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2.0,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      i == 2
                                          ? NavCartIcon(
                                              icon: tabs[i].$2,
                                              color: col,
                                              count: widget.cartCount,
                                              iconSize: iconSize,
                                              textScaler: compactScaler,
                                            )
                                          : Icon(
                                              tabs[i].$2,
                                              size: iconSize,
                                              color: col,
                                            ),
                                      SizedBox(height: r.isTablet ? 3.5 : 2.5),
                                      Text(
                                        tabs[i].$1,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        textScaler: compactScaler,
                                        textHeightBehavior:
                                            const TextHeightBehavior(
                                              applyHeightToFirstAscent: false,
                                              applyHeightToLastDescent: false,
                                            ),
                                        style: TextStyle(
                                          fontFamily:
                                              AppTheme.primaryFontFamily,
                                          fontSize: labelFontSize,
                                          height: 1.2,
                                          letterSpacing: isArabic ? 0.0 : 0.15,
                                          color: col,
                                          fontWeight: sel
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavBackSlot extends StatelessWidget {
  final bool isArabic;
  final double width;
  final double iconSize;
  final double labelFontSize;
  final TextScaler textScaler;
  final VoidCallback? onTap;

  const _NavBackSlot({
    required this.isArabic,
    required this.width,
    required this.iconSize,
    required this.labelFontSize,
    required this.textScaler,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final col = AppColors.navbarCreamInk.withValues(alpha: 0.92);
    return Semantics(
      button: true,
      label: isArabic ? 'رجوع' : 'Back',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: iconSize,
                        color: col,
                      ),
                      const SizedBox(height: 2.5),
                      Text(
                        isArabic ? 'رجوع' : 'Back',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textScaler: textScaler,
                        textHeightBehavior: const TextHeightBehavior(
                          applyHeightToFirstAscent: false,
                          applyHeightToLastDescent: false,
                        ),
                        style: TextStyle(
                          fontFamily: AppTheme.primaryFontFamily,
                          fontSize: labelFontSize,
                          height: 1.2,
                          letterSpacing: isArabic ? 0.0 : 0.15,
                          color: col,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: 1.0,
                height: 24.0,
                color: AppColors.navbarCreamInk.withValues(alpha: 0.24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
