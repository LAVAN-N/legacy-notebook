import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';

class HeroOutstandingCard extends StatelessWidget {
  const HeroOutstandingCard({
    super.key,
    required this.placeCount,
    required this.areaCount,
    required this.routeCustomerCount,
    required this.visitedCustomersCount,
    required this.expectedAmount,
    required this.collectedAmount,
    required this.pendingVisits,
    required this.onTapStart,
    required this.weekday,
  });

  final int placeCount;
  final int areaCount;
  final int routeCustomerCount;
  final int visitedCustomersCount;
  final int expectedAmount;
  final int collectedAmount;
  final int pendingVisits;
  final VoidCallback onTapStart;
  final String weekday;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bool isToday =
        weekday.toLowerCase() == currentWeekdayName().toLowerCase();
    final bool hasClients = routeCustomerCount > 0;
    final double progress = hasClients
        ? (visitedCustomersCount / routeCustomerCount).clamp(0.0, 1.0)
        : 0.0;
    final int percent = (progress * 100).round();

    final String statusLabel = !hasClients
        ? 'No Clients'
        : (pendingVisits == 0 ? 'All Attended' : '$pendingVisits Pending');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.primary,
            colors.primary.withRed(30).withGreen(120),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(hasClients ? AppSpacing.xl : AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Single Weekday Header + Places/Areas Subtitle + Status Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          weekday,
                          style: (hasClients
                                  ? AppTypography.headlineLarge
                                  : AppTypography.headlineMedium)
                              .copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        if (isToday) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'TODAY',
                              style: AppTypography.labelSmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 9,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$placeCount ${placeCount == 1 ? 'Place' : 'Places'} · $areaCount ${areaCount == 1 ? 'Area' : 'Areas'}',
                      style: AppTypography.labelMedium.copyWith(
                        color: colors.primaryFg.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: (pendingVisits == 0 && hasClients
                          ? colors.success
                          : colors.accent)
                      .withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: Text(
                  statusLabel,
                  style: AppTypography.labelSmall.copyWith(
                    color: pendingVisits == 0 && hasClients
                        ? Colors.white
                        : colors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          if (hasClients) ...[
            const SizedBox(height: AppSpacing.lg),
            // Primary Achievement: Attended Customers
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attended Customers',
                      style: AppTypography.labelSmall.copyWith(
                        color: colors.primaryFg.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$visitedCustomersCount / $routeCustomerCount',
                      style: AppTypography.numericBase.copyWith(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                Text(
                  '$percent%',
                  style: AppTypography.numericBase.copyWith(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                color: pendingVisits == 0 ? colors.success : colors.accent,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Expected: ${rupees(expectedAmount)}  ·  Collected: ${rupees(collectedAmount)}',
              style: AppTypography.labelSmall.copyWith(
                color: colors.primaryFg.withValues(alpha: 0.85),
                fontWeight: FontWeight.w500,
              ),
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No clients scheduled on this route.',
              style: AppTypography.bodySmall.copyWith(
                color: colors.primaryFg.withValues(alpha: 0.82),
              ),
            ),
          ],

          SizedBox(height: hasClients ? AppSpacing.lg : AppSpacing.md),
          ElevatedButton.icon(
            onPressed: onTapStart,
            icon: const Icon(Icons.route_outlined, color: Colors.white),
            label: Text(
              !hasClients
                  ? 'VIEW ROUTE'
                  : (visitedCustomersCount > 0 && pendingVisits > 0
                      ? 'CONTINUE ROUTE'
                      : 'START COLLECTION'),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              foregroundColor: Colors.white,
              minimumSize: Size.fromHeight(hasClients ? 50 : 44),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
