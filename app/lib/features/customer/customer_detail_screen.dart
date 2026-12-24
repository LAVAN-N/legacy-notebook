import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/idempotency.dart';
import '../../core/widgets/app_pull_to_refresh.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/directional_slide_switcher.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/loading_skeleton.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/sliding_segmented_control.dart';
import '../../data/models/activity.dart';
import '../../data/models/outstanding.dart';
import '../dashboard/controllers/dashboard_controller.dart';
import '../route/controllers/route_controller.dart';
import '../transactions/models/transaction_item.dart';
import '../transactions/widgets/transaction_summary_sheet.dart';
import 'controllers/customer_controller.dart';
import 'widgets/custom_calendar_view.dart';
import 'widgets/customer_context_card.dart';
import 'widgets/financial_summary_block.dart';
import 'widgets/purchased_product_group_card.dart';
import 'widgets/timeline_entry_tile.dart';

class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({
    super.key,
    required this.customerId,
    this.weekday = 'Monday',
    this.placeId = '',
    this.areaId = '',
  });

  final String customerId;
  final String weekday;
  final String placeId;
  final String areaId;

  @override
  ConsumerState<CustomerDetailScreen> createState() =>
      _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  final _navDebouncer =
      TapDebouncer(interval: const Duration(milliseconds: 700));
  int _selectedTab = 0; // 0: Overview, 1: Products, 2: History
  bool _isCalendarView = false;
  int _productLimit = 5;
  int _activityLimit = 5;
  double _maxSafeAreaBottom = 0.0;

  void _openActivitySummary(
    BuildContext context,
    Activity activity, {
    bool showBackButton = false,
  }) {
    final customer =
        ref.read(customerDetailControllerProvider(widget.customerId)).asData?.value.customer;
    if (customer == null) return;

    late final TransactionItem item;
    activity.when(
      payment: (id, at, amount, note, collectorName) {
        final col = CollectionDetails.parse(note);
        final isLend = col.target == 'LEND';
        item = TransactionItem(
          id: id,
          customerId: customer.id,
          customerName: customer.name,
          customer: customer,
          date: at,
          type: 'COLLECTION',
          status: isLend ? 'LEND_COLLECTION' : 'PAYMENT',
          amount: amount,
          subtitle: isLend ? 'Loan Repayment' : 'Full Payment',
          remarks: col.note,
        );
      },
      partialPayment: (id, at, amount, note, collectorName) {
        final col = CollectionDetails.parse(note);
        final isLend = col.target == 'LEND';
        item = TransactionItem(
          id: id,
          customerId: customer.id,
          customerName: customer.name,
          customer: customer,
          date: at,
          type: 'COLLECTION',
          status: isLend ? 'LEND_COLLECTION' : 'PARTIAL_PAYMENT',
          amount: amount,
          subtitle: isLend ? 'Loan Partial Repayment' : 'Partial Payment',
          remarks: col.note,
        );
      },
      carryForward: (id, at, note, collectorName) {
        final col = CollectionDetails.parse(note);
        final isLend = col.target == 'LEND';
        item = TransactionItem(
          id: id,
          customerId: customer.id,
          customerName: customer.name,
          customer: customer,
          date: at,
          type: 'COLLECTION',
          status: isLend ? 'LEND_COLLECTION' : 'CARRY_FORWARD',
          amount: 0,
          subtitle: isLend ? 'Loan Carry Forward' : 'Carry Forward',
          remarks: col.note,
        );
      },
      sale: (id, at, items, total, advance, creditAdded, saleType, collectorName, note) {
        final isLend = saleType == 'LEND' || (note?.startsWith('LEND_DETAILS:') ?? false);
        final formattedRemarks = isLend
            ? LendDetails.parse(note ?? '').toSimpleInfo()
            : CreditChargeDetails.parse(note).cleanNote;
        item = TransactionItem(
          id: id,
          customerId: customer.id,
          customerName: customer.name,
          customer: customer,
          date: at,
          type: 'SALE',
          status: isLend ? 'LEND' : saleType,
          amount: total,
          subtitle: isLend
              ? 'Cash Loan / Lend'
              : (creditAdded > 0
                  ? 'Credit Sale · Financed ${rupees(creditAdded)}'
                  : 'Ready Sale'),
          remarks: formattedRemarks,
        );
      },
    );

    showTransactionSummarySheet(
      context,
      item: item,
      customer: customer,
      source: 'client_profile',
      showBackButton: showBackButton,
    );
  }

  void _showActivityDetailsPopUp(DateTime date, List<Activity> activities) {
    final colors = context.colors;
    final dateStr = DateFormat('EEEE, dd MMMM yyyy').format(date);

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          elevation: 8,
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxHeight: 500),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.border.withValues(alpha: 0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Activities',
                              style: AppTypography.titleLarge.copyWith(
                                color: colors.foreground,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateStr,
                              style: AppTypography.labelSmall
                                  .copyWith(color: colors.mutedFg),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                        color: colors.mutedFg,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: activities.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Center(
                            child: Text(
                              'No activities on this date.',
                              style: AppTypography.bodyMedium
                                  .copyWith(color: colors.mutedFg),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: activities.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            return Card(
                              elevation: 2,
                              margin: EdgeInsets.zero,
                              child: TimelineEntryTile(
                                activity: activities[index],
                                onTap: () => _openActivitySummary(
                                  context,
                                  activities[index],
                                  showBackButton: true,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPurchasedProducts(
    BuildContext context,
    CustomerDetailData data,
    Outstanding outstanding,
  ) {
    final colors = context.colors;
    if (data.purchasedProducts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Center(
            child: Text(
              'No purchased products found.',
              style: AppTypography.bodyMedium.copyWith(color: colors.mutedFg),
            ),
          ),
        ),
      );
    }

    final groupedProductsMap = <String, List<PurchasedProductItem>>{};
    for (final item in data.purchasedProducts) {
      groupedProductsMap.putIfAbsent(item.productId, () => []).add(item);
    }
    final productGroups = groupedProductsMap.values.toList();
    final visibleGroups = productGroups.take(_productLimit).toList();
    final hasMoreProducts = productGroups.length > _productLimit;
    final remainingProducts = productGroups.length - visibleGroups.length;

    return Column(
      children: [
        for (int i = 0; i < visibleGroups.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          PurchasedProductGroupCard(
            groupItems: visibleGroups[i],
            outstanding: outstanding,
            allPurchasedProducts: data.purchasedProducts,
            customerId: widget.customerId,
            initiallyExpanded: i == 0,
          ),
        ],
        if (hasMoreProducts) ...[
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _productLimit += 5;
                });
              },
              icon: const Icon(Icons.add),
              label: Text('LOAD MORE ($remainingProducts left)'),
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    CustomerDetailData data,
  ) {
    final colors = context.colors;
    final timeline = data.timeline;
    final activitiesByDate =
        _isCalendarView ? data.activitiesByDate : const <DateTime, List<Activity>>{};
    final visibleTimeline = timeline.take(_activityLimit).toList();
    final hasMore = timeline.length > _activityLimit;
    final remainingCount = timeline.length - visibleTimeline.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SectionHeader(title: 'Activity History'),
            SlidingSegmentedControl(
              fixedWidth: 80,
              height: 32,
              padding: 2,
              options: const [
                SlidingSegmentOption(icon: Icons.list),
                SlidingSegmentOption(icon: Icons.calendar_today),
              ],
              selectedIndex: _isCalendarView ? 1 : 0,
              onChanged: (idx) => setState(() => _isCalendarView = idx == 1),
              trackColor: colors.muted.withValues(alpha: 0.3),
              pillColor: colors.primary,
              activeFgColor: colors.primaryFg,
              inactiveFgColor: colors.mutedFg,
              iconSize: 16,
              outerRadius: AppRadius.md,
              innerRadius: AppRadius.sm,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        DirectionalSlideSwitcher(
          index: _isCalendarView ? 1 : 0,
          child: _isCalendarView
              ? Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: CustomCalendarView(
                      activitiesByDate: activitiesByDate,
                      onDateTapped: _showActivityDetailsPopUp,
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (timeline.isEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        alignment: Alignment.center,
                        child: Text(
                          'No activities recorded yet.',
                          style: AppTypography.bodyMedium
                              .copyWith(color: colors.mutedFg),
                        ),
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Column(
                            children: [
                              for (int i = 0; i < visibleTimeline.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                TimelineEntryTile(
                                  activity: visibleTimeline[i],
                                  onTap: () => _openActivitySummary(
                                    context,
                                    visibleTimeline[i],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (hasMore) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Center(
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _activityLimit += 10;
                            });
                          },
                          icon: const Icon(Icons.add),
                          label: Text('LOAD MORE ($remainingCount left)'),
                          style: TextButton.styleFrom(
                            foregroundColor: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildSegmentedTabs(
    BuildContext context,
    CustomerDetailData data,
  ) {
    final colors = context.colors;
    final tabs = [
      (label: 'Profile', count: null),
      (label: 'Products', count: data.purchasedProducts.length),
      (label: 'History', count: data.timeline.length),
    ];

    return SlidingSegmentedControl(
      options: [
        for (final t in tabs)
          SlidingSegmentOption(
            label: t.count != null ? '${t.label} (${t.count})' : t.label,
          ),
      ],
      selectedIndex: _selectedTab,
      onChanged: (idx) => setState(() => _selectedTab = idx),
      trackColor: colors.muted.withValues(alpha: 0.5),
      pillColor: colors.surface,
      activeFgColor: colors.primary,
      inactiveFgColor: colors.mutedFg,
      height: 44,
      showShadow: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final currentBottom =
        MediaQueryData.fromView(View.of(context)).padding.bottom;
    if (currentBottom > _maxSafeAreaBottom) {
      _maxSafeAreaBottom = currentBottom;
    }
    final rawSafeAreaBottom =
        _maxSafeAreaBottom > 0 ? _maxSafeAreaBottom : currentBottom;
    final detailState =
        ref.watch(customerDetailControllerProvider(widget.customerId));

    return detailState.when(
      loading: () => const AppScaffold(
        blendHeader: true,
        title: Text('Loading...'),
        body: SkeletonList(),
      ),
      error: (err, stack) => AppScaffold(
        blendHeader: true,
        title: const Text('Error'),
        body: ErrorState(
          message: err.toString(),
          onRetry: () =>
              ref.refresh(customerDetailControllerProvider(widget.customerId)),
        ),
      ),
      data: (data) {
        final customer = data.customer;
        final outstanding = data.outstanding;

        return AppScaffold(
          extendBody: true,
          blendHeader: true,
          title: Text(
            customer.name,
            style: AppTypography.headlineMedium
                .copyWith(color: colors.foreground),
          ),
          body: AppPullToRefresh(
            onRefresh: () => ref.refresh(
                customerDetailControllerProvider(widget.customerId).future),
            color: colors.primary,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FinancialSummaryBlock(
                      outstanding: outstanding,
                      groupedSales: data.groupedSales,
                      customer: customer,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Opaque inline Quick Action Row (no stacked floating bars)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              if (!_navDebouncer.allowTap()) return;
                              final source = GoRouterState.of(context)
                                  .uri
                                  .queryParameters['source'];
                              final suffix =
                                  source != null ? '?source=$source' : '';
                              await context.push(
                                  '${Routes.sale(widget.weekday, widget.placeId, widget.areaId, widget.customerId)}$suffix');
                              if (mounted) {
                                ref.invalidate(customerDetailControllerProvider(
                                    widget.customerId));
                                ref.invalidate(dashboardControllerProvider);
                                ref.invalidate(
                                    areaCustomersProvider(customer.areaId));
                                ref.invalidate(
                                    placeAreasProvider(customer.placeId));
                                ref.invalidate(
                                    weekdayPlacesProvider(customer.weekdayId));
                              }
                            },
                            icon: const Icon(Icons.shopping_bag,
                                size: 18),
                            label: const Text('New Sale'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: colors.surface,
                              foregroundColor: colors.primary,
                              side: BorderSide(
                                color: colors.primary.withValues(alpha: 0.45),
                                width: 1.2,
                              ),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                              textStyle: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: outstanding.outstandingAmount <= 0
                                ? null
                                : () async {
                                    if (!_navDebouncer.allowTap()) return;
                                    final source = GoRouterState.of(context)
                                        .uri
                                        .queryParameters['source'];
                                    final suffix =
                                        source != null ? '?source=$source' : '';
                                    await context.push(
                                        '${Routes.collect(widget.weekday, widget.placeId, widget.areaId, widget.customerId)}$suffix');
                                    if (mounted) {
                                      ref.invalidate(
                                          customerDetailControllerProvider(
                                              widget.customerId));
                                      ref.invalidate(
                                          dashboardControllerProvider);
                                      ref.invalidate(areaCustomersProvider(
                                          customer.areaId));
                                      ref.invalidate(
                                          placeAreasProvider(customer.placeId));
                                      ref.invalidate(weekdayPlacesProvider(
                                          customer.weekdayId));
                                    }
                                  },
                            icon:
                                const Icon(Icons.payments, size: 18),
                            label: const Text('Collect'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.primaryFg,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                              textStyle: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Segmented 3-Tab Switcher
                    _buildSegmentedTabs(context, data),
                    const SizedBox(height: AppSpacing.md),

                    DirectionalSlideSwitcher(
                      index: _selectedTab,
                      child: _selectedTab == 0
                          ? CustomerContextCard(
                              customer: customer,
                              createdDate: data.createdDate,
                            )
                          : (_selectedTab == 1
                              ? _buildPurchasedProducts(
                                  context, data, outstanding)
                              : _buildHistorySection(context, data)),
                    ),

                    SizedBox(height: 104 + rawSafeAreaBottom),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
