import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: colors.muted,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}

class SkeletonList extends StatefulWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 6,
    this.itemHeight = 72,
  });

  final int itemCount;
  final double itemHeight;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _box(double width, double height, {double borderRadius = 8}) {
    final colors = context.colors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return FadeTransition(
      opacity: _animation,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.itemCount,
        separatorBuilder: (_, __) => const Divider(),
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Row(
              children: [
                _box(44, 44, borderRadius: AppRadius.full),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _box(screenWidth * 0.4, 16),
                      const SizedBox(height: 8),
                      _box(screenWidth * 0.25, 12),
                    ],
                  ),
                ),
                _box(60, 20),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Shared page-level skeleton layout replacing duplicate screen `_LoadingState`
/// widgets across dashboard and route screens.
class PageLoadingSkeleton extends StatelessWidget {
  const PageLoadingSkeleton({
    super.key,
    this.showHeader = false,
    this.showHero = false,
    this.showStatRow = false,
    this.listItemCount = 3,
    this.scrollable = false,
  });

  final bool showHeader;
  final bool showHero;
  final bool showStatRow;
  final int listItemCount;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          if (showHeader) ...[
            const LoadingSkeleton(width: double.infinity, height: 48),
            const SizedBox(height: 16),
          ],
          if (showHero) ...[
            const LoadingSkeleton(
              width: double.infinity,
              height: 260,
              borderRadius: 24,
            ),
            const SizedBox(height: 16),
          ],
          if (showStatRow) ...[
            const Row(
              children: [
                Expanded(
                  child: LoadingSkeleton(width: double.infinity, height: 100),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: LoadingSkeleton(width: double.infinity, height: 100),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          SkeletonList(itemCount: listItemCount),
          if (scrollable) const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );

    return scrollable ? SingleChildScrollView(child: content) : content;
  }
}
