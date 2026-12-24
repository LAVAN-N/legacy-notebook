import 'package:flutter/material.dart';
import '../theme/app_motion.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';

/// Option displayed inside a [SlidingSegmentedControl].
class SlidingSegmentOption {
  const SlidingSegmentOption({
    this.label,
    this.icon,
    this.enabled = true,
  });

  final String? label;
  final IconData? icon;
  final bool enabled;
}

/// Segmented control with a single active highlight pill that physically
/// slides across the track instead of fading out and back in per segment.
class SlidingSegmentedControl extends StatelessWidget {
  const SlidingSegmentedControl({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
    required this.trackColor,
    required this.pillColor,
    required this.activeFgColor,
    required this.inactiveFgColor,
    this.pillBorderColor,
    this.trackBorderColor,
    this.height = 44,
    this.padding = 4,
    this.outerRadius = AppRadius.md,
    this.innerRadius = AppRadius.sm,
    this.showShadow = false,
    this.iconSize = 16,
    this.labelStyle,
    this.duration = AppMotion.standard,
    this.curve = AppMotion.enter,
    this.fixedWidth,
    this.onTapSelected,
    this.enableHaptics = true,
  });

  final List<SlidingSegmentOption> options;
  final int? selectedIndex;
  final ValueChanged<int> onChanged;
  final Color trackColor;
  final Color pillColor;
  final Color activeFgColor;
  final Color inactiveFgColor;
  final Color? pillBorderColor;
  final Color? trackBorderColor;
  final double height;
  final double padding;
  final double outerRadius;
  final double innerRadius;
  final bool showShadow;
  final double iconSize;
  final TextStyle? labelStyle;
  final Duration duration;
  final Curve curve;
  final double? fixedWidth;
  final ValueChanged<int>? onTapSelected;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final effectiveDuration = AppMotion.resolve(context, duration);
    final baseStyle = labelStyle ?? AppTypography.labelMedium;
    final hasSelection = selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < options.length;
    final effectiveIndex = hasSelection ? selectedIndex! : 0;

    final track = Container(
      width: fixedWidth,
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(outerRadius),
        border:
            trackBorderColor != null ? Border.all(color: trackBorderColor!) : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = options.length;
          if (count == 0) return const SizedBox.shrink();
          final segmentWidth = constraints.maxWidth / count;

          return Stack(
            children: [
              AnimatedPositioned(
                duration: effectiveDuration,
                curve: curve,
                left: effectiveIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: AnimatedOpacity(
                  duration: AppMotion.resolve(context, AppMotion.fast),
                  curve: curve,
                  opacity: hasSelection ? 1.0 : 0.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: pillColor,
                      borderRadius: BorderRadius.circular(innerRadius),
                      border: pillBorderColor != null
                          ? Border.all(color: pillBorderColor!)
                          : null,
                      boxShadow: showShadow
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: options[i].enabled
                            ? () {
                                if (enableHaptics) {
                                  AppHaptics.selectionClick();
                                }
                                onTapSelected?.call(i);
                                onChanged(i);
                              }
                            : null,
                        child: Center(
                          child: _buildOptionContent(
                            option: options[i],
                            selected: hasSelection && i == selectedIndex,
                            baseStyle: baseStyle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return track;
  }

  Widget _buildOptionContent({
    required SlidingSegmentOption option,
    required bool selected,
    required TextStyle baseStyle,
  }) {
    final fgColor = selected
        ? activeFgColor
        : (option.enabled
            ? inactiveFgColor
            : inactiveFgColor.withValues(alpha: 0.4));

    if (option.icon != null && option.label == null) {
      return Icon(option.icon, size: iconSize, color: fgColor);
    }

    final textWidget = AnimatedDefaultTextStyle(
      duration: duration,
      curve: curve,
      style: baseStyle.copyWith(
        color: fgColor,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      child: Text(
        option.label ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    if (option.icon == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: textWidget,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(option.icon, size: iconSize, color: fgColor),
          const SizedBox(width: 5),
          Flexible(child: textWidget),
        ],
      ),
    );
  }
}
