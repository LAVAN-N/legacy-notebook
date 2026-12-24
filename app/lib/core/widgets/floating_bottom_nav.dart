import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';

/// Floating pill-shaped bottom navigation bar with a sliding active highlight
/// and crisp haptic selection tick.
class FloatingBottomNav extends StatelessWidget {
  const FloatingBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onTap,
  });

  final int selectedIndex;
  final Function(int) onTap;

  static const _items = [
    (icon: Icons.dashboard_rounded, label: 'Dashboard'),
    (icon: Icons.inventory_2_rounded, label: 'Inventory'),
    (icon: Icons.receipt_long_rounded, label: 'Transactions'),
    (icon: Icons.people_rounded, label: 'Clients'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final mediaQuery = MediaQuery.of(context);
    final duration = AppMotion.resolve(context, AppMotion.standard);
    final clampedIndex = selectedIndex.clamp(0, _items.length - 1);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12 + mediaQuery.padding.bottom,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 64,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: colors.surface.withValues(alpha: 0.92),
              border: Border.all(color: colors.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / _items.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: duration,
                      curve: AppMotion.enter,
                      left: clampedIndex * itemWidth,
                      top: 0,
                      bottom: 0,
                      width: itemWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          Expanded(
                            child: _NavBarItem(
                              icon: _items[i].icon,
                              label: _items[i].label,
                              isActive: i == clampedIndex,
                              duration: duration,
                              colors: colors,
                              onTap: () {
                                if (i != clampedIndex) {
                                  AppHaptics.selectionClick();
                                }
                                onTap(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.duration,
    required this.onTap,
    required this.colors,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final Duration duration;
  final VoidCallback onTap;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final fg = isActive ? colors.primary : colors.mutedFg;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: fg),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: duration,
            curve: AppMotion.enter,
            style: AppTypography.labelSmall.copyWith(
              color: fg,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              fontSize: 10.5,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
