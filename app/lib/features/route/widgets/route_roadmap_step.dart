import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';

/// Vertical roadmap stop wrapper with a continuous connector spine,
/// numbered/check node, and highlighted active stop.
class RouteRoadmapStep extends StatelessWidget {
  const RouteRoadmapStep({
    super.key,
    required this.stopNumber,
    required this.isFirst,
    required this.isLast,
    required this.isCompleted,
    required this.isNext,
    required this.child,
  });

  final int stopNumber;
  final bool isFirst;
  final bool isLast;
  final bool isCompleted;
  final bool isNext;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final Color lineColor = isCompleted
        ? colors.success.withValues(alpha: 0.55)
        : colors.border.withValues(alpha: 0.75);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Stack(
        children: [
          if (!isFirst || !isLast)
            Positioned(
              left: 14,
              top: isFirst ? 28 : 0,
              bottom: isLast ? null : 0,
              height: isLast ? 28 : null,
              child: Container(
                width: 2,
                color: lineColor,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 30,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(child: _buildNode(colors)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.sm),
                  child: child,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNode(AppColors colors) {
    if (isCompleted) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: colors.success,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.check_rounded,
          size: 14,
          color: colors.primaryFg,
        ),
      );
    }

    if (isNext) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: colors.primary,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            '$stopNumber',
            style: AppTypography.labelSmall.copyWith(
              color: colors.primaryFg,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
      );
    }

    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: colors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: colors.border,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        '$stopNumber',
        style: AppTypography.labelSmall.copyWith(
          color: colors.mutedFg,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

/// Shared roadmap stop card for Places (`WeekdayScreen`) and Areas (`PlaceScreen`).
class RouteStopCard extends StatelessWidget {
  const RouteStopCard({
    super.key,
    required this.title,
    required this.customerCount,
    required this.expectedAmount,
    required this.collectedAmount,
    required this.isCompleted,
    required this.isNext,
    required this.onTap,
    this.isExpanded,
  });

  final String title;
  final int customerCount;
  final int expectedAmount;
  final int collectedAmount;
  final bool isCompleted;
  final bool isNext;
  final VoidCallback onTap;
  final bool? isExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final progress = expectedAmount > 0
        ? (collectedAmount / expectedAmount).clamp(0.0, 1.0)
        : (isCompleted ? 1.0 : 0.0);
    final percent = (progress * 100).toInt();
    final progressColor = isCompleted ? colors.success : colors.primary;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: isNext
              ? colors.primary.withValues(alpha: 0.45)
              : colors.border.withValues(alpha: 0.7),
          width: isNext ? 1.4 : 1.0,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: AppTypography.titleSmall.copyWith(
                              color: colors.foreground,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isNext) ...[
                          const SizedBox(width: 8),
                          _StopStatusPill(
                            label: 'NEXT STOP',
                            color: colors.primary,
                          ),
                        ] else if (isCompleted) ...[
                          const SizedBox(width: 8),
                          _StopStatusPill(
                            label: 'DONE',
                            color: colors.success,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$customerCount ${customerCount == 1 ? 'Client' : 'Clients'}',
                    style: AppTypography.labelSmall.copyWith(
                      color: colors.mutedFg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  if (isExpanded != null)
                    AnimatedRotation(
                      turns: isExpanded! ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: colors.mutedFg,
                      ),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.mutedFg,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Collected: ${rupees(collectedAmount)} / ${rupees(expectedAmount)}',
                    style: AppTypography.labelSmall.copyWith(
                      color: colors.mutedFg,
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: AppTypography.labelSmall.copyWith(
                      color: progressColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: colors.muted.withValues(alpha: 0.6),
                  color: progressColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StopStatusPill extends StatelessWidget {
  const _StopStatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
