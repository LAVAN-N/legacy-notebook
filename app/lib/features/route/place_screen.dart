import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/loading_skeleton.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/stat_card.dart';
import '../../core/widgets/app_pull_to_refresh.dart';
import '../../core/utils/formatters.dart';
import '../../core/router/routes.dart';
import '../../core/router/navigation_shell.dart';
import '../../data/providers.dart';
import 'controllers/route_controller.dart';
import 'widgets/route_roadmap_step.dart';


class PlaceScreen extends ConsumerWidget {
  const PlaceScreen({
    super.key,
    required this.placeId,
    this.weekday = 'Monday',
  });

  final String placeId;
  final String weekday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final areasState = ref.watch(placeAreasProvider(placeId));

    final placesAsync = ref.watch(placesStreamProvider);
    final places = placesAsync.value ?? [];
    String title = 'Place';
    try {
      title = places.firstWhere((p) => p.id == placeId).name;
    } catch (_) {}

    return AppScaffold(
      blendHeader: true,
      title: Text(
        title,
        style: AppTypography.headlineMedium.copyWith(color: colors.foreground),
      ),
      body: AppPullToRefresh(
        onRefresh: () => ref.refresh(placeAreasProvider(placeId).future),
        color: colors.primary,
        child: areasState.when(
              loading: () => const PageLoadingSkeleton(
        showStatRow: true,
        listItemCount: 3,
      ),
              error: (err, stack) => ErrorState(
                message: err.toString(),
                onRetry: () => ref.refresh(placeAreasProvider(placeId)),
              ),
              data: (areas) {
                if (areas.isEmpty) {
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Container(
                      alignment: Alignment.center,
                      height: MediaQuery.of(context).size.height * 0.7,
                      child: EmptyState(
                        title: 'No Areas',
                        message: 'No collection areas configured for this location.',
                        action: OutlinedButton(
                          onPressed: () {
                            final target =
                                context.getBackTarget() ?? Routes.dashboard;
                            context.go(target);
                          },
                          child: const Text('Back to Weekday'),
                        ),
                      ),
                    ),
                  );
                }

                final totalExpected =
                    areas.fold<int>(0, (sum, a) => sum + a.expectedAmount);
                final totalCollected =
                    areas.fold<int>(0, (sum, a) => sum + a.collectedAmount);
                final totalCustomers =
                    areas.fold<int>(0, (sum, a) => sum + a.customerCount);

                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      // Place summary strip
                      Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              label: 'Areas Total',
                              value: areas.length.toString(),
                              subValue: '$totalCustomers Clients total',
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: StatCard(
                              label: 'Actual Collection',
                              value: totalCollected,
                              subValue: 'Expected: ${rupees(totalExpected)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      Text(
                        'Area Roadmap',
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      Builder(
                        builder: (context) {
                          final nextIndex = areas.indexWhere(
                            (a) =>
                                a.customerCount > 0 &&
                                a.expectedAmount > 0 &&
                                a.collectedAmount < a.expectedAmount,
                          );

                          return Column(
                            children: List.generate(areas.length, (index) {
                              final item = areas[index];
                              final isCompleted = item.customerCount > 0 &&
                                  (item.expectedAmount == 0 ||
                                      item.collectedAmount >=
                                          item.expectedAmount);
                              final isNext = index == nextIndex;

                              return RouteRoadmapStep(
                                stopNumber: index + 1,
                                isFirst: index == 0,
                                isLast: index == areas.length - 1,
                                isCompleted: isCompleted,
                                isNext: isNext,
                                child: RouteStopCard(
                                  title: item.area.name,
                                  customerCount: item.customerCount,
                                  expectedAmount: item.expectedAmount,
                                  collectedAmount: item.collectedAmount,
                                  isCompleted: isCompleted,
                                  isNext: isNext,
                                  onTap: () => context.go(Routes.area(
                                      weekday, placeId, item.area.id)),
                                ),
                              );
                            }),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ));
  }
}
