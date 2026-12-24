import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Solid, zero-fade directional horizontal slide switcher for in-screen tabs,
/// steppers, and view toggles. Automatically slides left when [index] increases
/// and right when [index] decreases.
class DirectionalSlideSwitcher extends StatefulWidget {
  const DirectionalSlideSwitcher({
    super.key,
    required this.index,
    required this.child,
    this.duration = AppMotion.medium,
    this.backgroundColor,
  });

  final int index;
  final Widget child;
  final Duration duration;
  final Color? backgroundColor;

  @override
  State<DirectionalSlideSwitcher> createState() =>
      _DirectionalSlideSwitcherState();
}

class _DirectionalSlideSwitcherState extends State<DirectionalSlideSwitcher> {
  late int _previousIndex;

  @override
  void initState() {
    super.initState();
    _previousIndex = widget.index;
  }

  @override
  void didUpdateWidget(covariant DirectionalSlideSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _previousIndex = oldWidget.index;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.backgroundColor ?? context.colors.background;
    final forward = widget.index >= _previousIndex;
    final effectiveDuration = AppMotion.resolve(context, widget.duration);

    if (effectiveDuration == Duration.zero) {
      return widget.child;
    }

    return ClipRect(
      child: AnimatedSwitcher(
        duration: effectiveDuration,
        switchInCurve: AppMotion.enter,
        switchOutCurve: AppMotion.exit,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: Alignment.topLeft,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey(widget.index);
          final begin = isIncoming
              ? Offset(forward ? 1.0 : -1.0, 0)
              : Offset(forward ? -0.3 : 0.3, 0);

          final offsetAnim = Tween<Offset>(
            begin: begin,
            end: Offset.zero,
          ).animate(animation);

          // Opaque background prevents ghosting/bleed-through while sliding.
          return SlideTransition(
            position: offsetAnim,
            child: ColoredBox(
              color: bg,
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(widget.index),
          child: widget.child,
        ),
      ),
    );
  }
}
