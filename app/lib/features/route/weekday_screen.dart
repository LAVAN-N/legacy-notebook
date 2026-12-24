import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/loading_skeleton.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/tag_chip.dart';
import '../../core/widgets/app_pull_to_refresh.dart';
import '../../core/utils/formatters.dart';
import '../../core/router/routes.dart';
import '../../core/router/navigation_shell.dart';
import 'controllers/route_controller.dart';
import 'widgets/route_roadmap_step.dart';

class WeekdayScreen extends ConsumerStatefulWidget {
  const WeekdayScreen({super.key, required this.dayName});

  final String dayName;

  @override
  ConsumerState<WeekdayScreen> createState() => _WeekdayScreenState();
}

class _WeekdayScreenState extends ConsumerState<WeekdayScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _collapsedPlaceIds = {};
  final Set<String> _collapsedAreaIds = {};
  String _searchQuery = '';
  String _selectedStatus = 'All';

  void _togglePlace(String placeId) {
    setState(() {
      if (_collapsedPlaceIds.contains(placeId)) {
        _collapsedPlaceIds.remove(placeId);
      } else {
        _collapsedPlaceIds.add(placeId);
      }
    });
  }

  void _toggleArea(String areaId) {
    setState(() {
      if (_collapsedAreaIds.contains(areaId)) {
        _collapsedAreaIds.remove(areaId);
      } else {
        _collapsedAreaIds.add(areaId);
      }
    });
  }

  static const _statusFilters = [
    'All',
    'Pending',
    'Sales',
    'Payments',
    'Partial',
    'Carry-forward',
    'Sale Due',
    'Lend Due',
    'Settled',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(
    CustomerProgress cp,
    String placeName,
    String areaName,
  ) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      final c = cp.customer;
      final hit = c.name.toLowerCase().contains(q) ||
          c.customerCode.toLowerCase().contains(q) ||
          c.phone.contains(q) ||
          placeName.toLowerCase().contains(q) ||
          areaName.toLowerCase().contains(q);
      if (!hit) return false;
    }

    final out = cp.outstanding;
    switch (_selectedStatus) {
      case 'Pending':
        return !cp.isVisitedToday && out.outstandingAmount > 0;
      case 'Sales':
        return cp.hasSaleToday;
      case 'Payments':
        return cp.hasPaymentToday;
      case 'Partial':
        return cp.hasPartialToday;
      case 'Carry-forward':
        return cp.hasCarryForwardToday;
      case 'Sale Due':
        return out.saleOutstanding > 0;
      case 'Lend Due':
        return out.lendOutstanding > 0;
      case 'Settled':
        return out.outstandingAmount <= 0;
      default:
        return true;
    }
  }

  List<TagType> _tagsFor(CustomerProgress item) {
    final tags = <TagType>[];
    if (item.hasSaleToday) {
      tags.add(TagType.sale);
    }
    if (item.hasFullPaymentToday) {
      tags.add(TagType.done);
    }
    if (item.hasPartialToday) {
      tags.add(TagType.partial);
    }
    if (item.hasCarryForwardToday) {
      tags.add(TagType.carryForward);
    }
    if (tags.isEmpty) {
      tags.add(
        item.outstanding.outstandingAmount > 0
            ? TagType.pending
            : TagType.noOutstanding,
      );
    }
    return tags;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final placesState = ref.watch(weekdayPlacesProvider(widget.dayName));

    return AppScaffold(
      blendHeader: true,
      title: Text(
        '${widget.dayName} Route',
        style: AppTypography.headlineMedium.copyWith(color: colors.foreground),
      ),
      body: AppPullToRefresh(
        onRefresh: () =>
            ref.refresh(weekdayPlacesProvider(widget.dayName).future),
        color: colors.primary,
        child: placesState.when(
          loading: () => const PageLoadingSkeleton(
            showStatRow: true,
            listItemCount: 4,
          ),
          error: (err, stack) => ErrorState(
            message: err.toString(),
            onRetry: () => ref.refresh(weekdayPlacesProvider(widget.dayName)),
          ),
          data: (places) {
            if (places.isEmpty) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Container(
                  alignment: Alignment.center,
                  height: MediaQuery.of(context).size.height * 0.7,
                  child: EmptyState(
                    title: 'Rest Day',
                    message: 'No collections scheduled for ${widget.dayName}.',
                    icon: Icons.weekend,
                    action: OutlinedButton(
                      onPressed: () {
                        final target =
                            context.getBackTarget() ?? Routes.dashboard;
                        context.go(target);
                      },
                      child: const Text('Back to Home'),
                    ),
                  ),
                ),
              );
            }

            final isFiltering =
                _searchQuery.trim().isNotEmpty || _selectedStatus != 'All';

            // Build filtered unified tree and live counts
            final visiblePlaces = <({
              PlaceProgress placeItem,
              List<({AreaRoadmapGroup group, List<CustomerProgress> customers})>
                  areas,
            })>[];

            int filteredAreaCount = 0;
            int filteredClientCount = 0;
            int filteredPendingCount = 0;
            int totalExpected = 0;
            int totalCollected = 0;

            for (final p in places) {
              totalExpected += p.expectedAmount;
              totalCollected += p.collectedAmount;

              final matchedAreas =
                  <({AreaRoadmapGroup group, List<CustomerProgress> customers})>[];

              for (final group in p.areas) {
                final matchedCusts = group.customers
                    .where((cp) => _matchesFilter(
                          cp,
                          p.place.name,
                          group.areaProgress.area.name,
                        ))
                    .toList();

                if (!isFiltering || matchedCusts.isNotEmpty) {
                  matchedAreas.add((group: group, customers: matchedCusts));
                  filteredAreaCount++;
                  filteredClientCount += matchedCusts.length;
                  filteredPendingCount += matchedCusts
                      .where((cp) =>
                          !cp.isVisitedToday &&
                          cp.outstanding.outstandingAmount > 0)
                      .length;
                }
              }

              if (!isFiltering || matchedAreas.isNotEmpty) {
                visiblePlaces.add((placeItem: p, areas: matchedAreas));
              }
            }

            final nextPlaceIdx = visiblePlaces.indexWhere(
              (vp) =>
                  vp.placeItem.customerCount > 0 &&
                  vp.placeItem.expectedAmount > 0 &&
                  vp.placeItem.collectedAmount < vp.placeItem.expectedAmount,
            );

            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg + 104.0 + MediaQuery.of(context).padding.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Single unified route summary card
                    _RouteSummaryListCard(
                      placesCount: visiblePlaces.length,
                      areasCount: filteredAreaCount,
                      clientsCount: filteredClientCount,
                      pendingCount: filteredPendingCount,
                      collectedToday: totalCollected,
                      totalDue: totalExpected,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 2. Search input
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Search client, code, phone, place, area...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: colors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(color: colors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(
                            color: colors.border.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // 3. Status filter chips
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _statusFilters.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (context, idx) {
                          final label = _statusFilters[idx];
                          final selected = _selectedStatus == label;
                          return ChoiceChip(
                            label: Text(label),
                            selected: selected,
                            onSelected: (_) =>
                                setState(() => _selectedStatus = label),
                            selectedColor: colors.primary,
                            backgroundColor: colors.surface,
                            labelStyle: AppTypography.labelSmall.copyWith(
                              color: selected
                                  ? colors.primaryFg
                                  : colors.foreground,
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? colors.primary
                                  : colors.border.withValues(alpha: 0.7),
                            ),
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 4. Unified expanded Route Roadmap
                    if (visiblePlaces.isEmpty)
                      EmptyState(
                        title: 'No Matching Clients',
                        message:
                            'Try clearing your search or changing the status filter.',
                        icon: Icons.search_off_rounded,
                        action: OutlinedButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _selectedStatus = 'All';
                            });
                          },
                          child: const Text('Clear Filters'),
                        ),
                      )
                    else
                      Column(
                        children: List.generate(visiblePlaces.length, (index) {
                          final entry = visiblePlaces[index];
                          final item = entry.placeItem;
                          final isCompleted = item.customerCount > 0 &&
                              (item.expectedAmount == 0 ||
                                  item.collectedAmount >= item.expectedAmount);
                          final isNext = index == nextPlaceIdx;

                          final isPlaceExpanded =
                              !_collapsedPlaceIds.contains(item.place.id);

                          return RouteRoadmapStep(
                            stopNumber: index + 1,
                            isFirst: index == 0,
                            isLast: index == visiblePlaces.length - 1,
                            isCompleted: isCompleted,
                            isNext: isNext,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                RouteStopCard(
                                  title: item.place.name,
                                  customerCount: item.customerCount,
                                  expectedAmount: item.expectedAmount,
                                  collectedAmount: item.collectedAmount,
                                  isCompleted: isCompleted,
                                  isNext: isNext,
                                  isExpanded: isPlaceExpanded,
                                  onTap: () => _togglePlace(item.place.id),
                                ),
                                ClipRect(
                                  child: AnimatedSize(
                                    duration: AppMotion.medium,
                                    curve: AppMotion.enter,
                                    alignment: Alignment.topCenter,
                                    child: (isPlaceExpanded &&
                                            entry.areas.isNotEmpty)
                                        ? SingleChildScrollView(
                                            physics:
                                                const NeverScrollableScrollPhysics(),
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                  top: AppSpacing.sm),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  for (final areaEntry
                                                      in entry.areas) ...[
                                                    _buildAreaSection(
                                                      context,
                                                      item.place.id,
                                                      areaEntry.group
                                                          .areaProgress.area.id,
                                                      areaEntry
                                                          .group
                                                          .areaProgress
                                                          .area
                                                          .name,
                                                      areaEntry.customers,
                                                      colors,
                                                    ),
                                                    const SizedBox(
                                                        height: AppSpacing.sm),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          )
                                        : const SizedBox(
                                            width: double.infinity, height: 0),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAreaSection(
    BuildContext context,
    String placeId,
    String areaId,
    String areaName,
    List<CustomerProgress> customers,
    AppColors colors,
  ) {
    final nextCustomerIdx = customers.indexWhere(
      (cp) => !cp.isVisitedToday && cp.outstanding.outstandingAmount > 0,
    );
    final isAreaExpanded = !_collapsedAreaIds.contains(areaId);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _toggleArea(areaId),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 4,
              ),
              child: Row(
                children: [
                  Icon(Icons.signpost_rounded, size: 14, color: colors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      areaName,
                      style: AppTypography.labelLarge.copyWith(
                        color: colors.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${customers.length} ${customers.length == 1 ? 'Client' : 'Clients'}',
                    style: AppTypography.labelSmall.copyWith(
                      color: colors.mutedFg,
                    ),
                  ),
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: isAreaExpanded ? 0.5 : 0.0,
                    duration: AppMotion.medium,
                    curve: AppMotion.enter,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: colors.mutedFg,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ClipRect(
            child: AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.enter,
              alignment: Alignment.topCenter,
              child: !isAreaExpanded
                  ? const SizedBox(width: double.infinity, height: 0)
                  : SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: customers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 4,
                              ),
                              child: Text(
                                'No clients in this area.',
                                style: AppTypography.labelSmall
                                    .copyWith(color: colors.mutedFg),
                              ),
                            )
                          : Column(
                              children: [
                                const SizedBox(height: AppSpacing.xs),
                                for (var i = 0; i < customers.length; i++)
                                  RouteRoadmapStep(
                                    stopNumber: i + 1,
                                    isFirst: i == 0,
                                    isLast: i == customers.length - 1,
                                    isCompleted: customers[i]
                                            .lastCollectionStatus ==
                                        'PAYMENT',
                                    isNext: i == nextCustomerIdx,
                                    child: _buildClientTile(
                                      context,
                                      placeId,
                                      areaId,
                                      customers[i],
                                      colors,
                                      isNext: i == nextCustomerIdx,
                                    ),
                                  ),
                              ],
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClientTile(
    BuildContext context,
    String placeId,
    String areaId,
    CustomerProgress item,
    AppColors colors, {
    required bool isNext,
  }) {
    final c = item.customer;
    final outstanding = item.outstanding.outstandingAmount;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: isNext
              ? colors.primary.withValues(alpha: 0.45)
              : colors.border.withValues(alpha: 0.55),
          width: isNext ? 1.3 : 1.0,
        ),
      ),
      child: InkWell(
        onTap: () => context.go(
          Routes.customer(widget.dayName, placeId, areaId, c.id),
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.sm,
          ),
          child: Builder(
            builder: (context) {
              final tags = _tagsFor(item);
              final isCompact = tags.length > 1;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Avatar(name: c.name, profileUrl: c.profileUrl, size: 38),
                  const SizedBox(width: AppSpacing.sm + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    style: AppTypography.labelLarge.copyWith(
                                      color: colors.foreground,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.customerCode,
                                    style: AppTypography.labelSmall.copyWith(
                                      color: colors.mutedFg,
                                      fontSize: 10.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              rupees(outstanding),
                              style: AppTypography.labelLarge.copyWith(
                                color: outstanding > 0
                                    ? colors.danger
                                    : colors.success,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final tag in tags)
                              TagChip(type: tag, compact: isCompact),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RouteSummaryListCard extends StatelessWidget {
  const _RouteSummaryListCard({
    required this.placesCount,
    required this.areasCount,
    required this.clientsCount,
    required this.pendingCount,
    required this.collectedToday,
    required this.totalDue,
  });

  final int placesCount;
  final int areasCount;
  final int clientsCount;
  final int pendingCount;
  final int collectedToday;
  final int totalDue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    Widget row(String label, int count, {Color? valueColor}) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: colors.mutedFg,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '$count',
            style: AppTypography.labelMedium.copyWith(
              color: valueColor ?? colors.foreground,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Collected Today',
                      style: AppTypography.labelSmall.copyWith(
                        color: colors.mutedFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rupees(collectedToday),
                      style: AppTypography.currencyMedium.copyWith(
                        color: colors.success,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        text: 'Total Due: ',
                        style: AppTypography.labelSmall.copyWith(
                          color: colors.mutedFg,
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          TextSpan(
                            text: rupees(totalDue),
                            style: AppTypography.labelSmall.copyWith(
                              color: totalDue > 0
                                  ? colors.danger
                                  : colors.success,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              VerticalDivider(
                width: AppSpacing.lg,
                thickness: 1,
                color: colors.border.withValues(alpha: 0.45),
              ),
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    row('Places', placesCount),
                    const SizedBox(height: 4),
                    row('Areas', areasCount),
                    const SizedBox(height: 4),
                    row('Clients', clientsCount),
                    const SizedBox(height: 4),
                    row(
                      'Pending',
                      pendingCount,
                      valueColor:
                          pendingCount > 0 ? colors.danger : colors.success,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
