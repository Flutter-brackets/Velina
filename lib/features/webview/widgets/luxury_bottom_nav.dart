import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/constants/app_strings.dart';

/// Floating oval luxury bottom navigation bar with frosted glass capsule.
class LuxuryBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final bool isArabic;
  final bool showBack;
  final VoidCallback? onBack;

  const LuxuryBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    this.isArabic = true,
    this.showBack = false,
    this.onBack,
  });

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      label: AppStrings.navHome,
    ),
    _NavItem(
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag,
      label: AppStrings.navCart,
    ),
    _NavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: AppStrings.navProfile,
    ),
    _NavItem(
      icon: Icons.search_rounded,
      activeIcon: Icons.search,
      label: AppStrings.navSearch,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58.0,
      margin: const EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 14.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 18.0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32.0),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            decoration: BoxDecoration(
              color: const Color(0xFF6B5B4D).withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(32.0),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1.0,
              ),
            ),
            child: Directionality(
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: Row(
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: showBack
                        ? Semantics(
                            button: true,
                            label: isArabic ? 'رجوع' : 'Back',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onBack,
                              child: SizedBox(
                                width: 46.0,
                                height: double.infinity,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            isArabic
                                                ? Icons
                                                      .arrow_forward_ios_rounded
                                                : Icons
                                                      .arrow_back_ios_new_rounded,
                                            size: 18.0,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(height: 2.0),
                                          Text(
                                            isArabic ? 'رجوع' : 'Back',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10.0,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      width: 1.0,
                                      height: 24.0,
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(_items.length, (index) {
                        final isSelected = index == selectedIndex;
                        final item = _items[index];
                        return Flexible(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTabSelected(index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10.0,
                                vertical: 5.0,
                              ),
                              decoration: isSelected
                                  ? BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(22.0),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.45,
                                        ),
                                        width: 1.0,
                                      ),
                                    )
                                  : null,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isSelected ? item.activeIcon : item.icon,
                                    size: 20.0,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.78),
                                  ),
                                  const SizedBox(height: 2.0),
                                  Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.0,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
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
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
