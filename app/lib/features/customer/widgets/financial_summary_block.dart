import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/amount_text.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/outstanding.dart';
import '../../transactions/models/transaction_item.dart';
import '../../transactions/widgets/transaction_summary_sheet.dart';
import 'purchase_summary_calendar.dart';

class GroupedSales {
  const GroupedSales({
    required this.date,
    required this.saleType,
    required this.sales,
  });

  final DateTime date;
  final String saleType;
  final List<SaleActivity> sales;
}

class FinancialSummaryBlock extends StatefulWidget {
  const FinancialSummaryBlock({
    super.key,
    required this.outstanding,
    required this.groupedSales,
    required this.customer,
  });

  final Outstanding outstanding;
  final List<GroupedSales> groupedSales;
  final Customer customer;

  @override
  State<FinancialSummaryBlock> createState() => _FinancialSummaryBlockState();
}

class _FinancialSummaryBlockState extends State<FinancialSummaryBlock> {
  bool _showPurchaseSummary = false;

  void _openSaleSummary(
    BuildContext context,
    SaleActivity s, {
    required bool showBackButton,
  }) {
    final isLend = s.note?.startsWith('LEND_DETAILS:') ?? false;
    showTransactionSummarySheet(
      context,
      item: TransactionItem(
        id: s.id,
        customerId: widget.customer.id,
        customerName: widget.customer.name,
        customer: widget.customer,
        date: s.at,
        type: 'SALE',
        status: isLend ? 'LEND' : s.saleType,
        amount: s.total,
        subtitle: s.saleType == 'READY' ? 'Ready Sale' : 'Credit Sale',
        remarks: s.note ?? '',
      ),
      customer: widget.customer,
      source: 'client_profile',
      showBackButton: showBackButton,
    );
  }

  void _showFinancialsSheet(
    BuildContext context,
    GroupedSales grouped,
    AppColors colors,
  ) {
    // Single-sale dates open the full financial summary directly (1 hop).
    if (grouped.sales.length == 1) {
      _openSaleSummary(context, grouped.sales.first, showBackButton: false);
      return;
    }

    final totalDaySales = grouped.sales.fold<int>(
      0,
      (sum, s) => sum + s.total,
    );
    final totalDayAdvance = grouped.sales.fold<int>(
      0,
      (sum, s) => sum + s.advance,
    );

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Material(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.8,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: colors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          DateFormat('dd MMM yyyy').format(grouped.date),
                          style: AppTypography.titleLarge.copyWith(
                            color: colors.foreground,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            grouped.saleType,
                            style: AppTypography.labelSmall.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: _StatBox(
                            label: 'Day Total',
                            value: rupees(totalDaySales),
                            colors: colors,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _StatBox(
                            label: 'Advance Paid',
                            value: rupees(totalDayAdvance),
                            valueColor: colors.success,
                            colors: colors,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ...grouped.sales.map(
                      (s) {
                        final isLend =
                            s.note?.startsWith('LEND_DETAILS:') ?? false;
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          onTap: () => _openSaleSummary(
                            sheetContext,
                            s,
                            showBackButton: true,
                          ),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                colors.primary.withValues(alpha: 0.1),
                            child: Icon(Icons.shopping_bag_outlined,
                                size: 16, color: colors.primary),
                          ),
                          title: Text(
                            isLend
                                ? 'Cash Loan / Lend'
                                : (s.saleType == 'READY'
                                    ? 'Ready Sale'
                                    : 'Credit Sale'),
                            style: AppTypography.bodyMedium
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                          subtitle: s.note != null && s.note!.isNotEmpty
                              ? Text(
                                  isLend
                                      ? LendDetails.parse(s.note!).toSimpleInfo()
                                      : s.note!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : Text(
                                  'Tap to view financial summary',
                                  style: AppTypography.labelSmall
                                      .copyWith(color: colors.mutedFg),
                                ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                rupees(s.total),
                                style: AppTypography.currencySmall.copyWith(
                                  color: colors.foreground,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right_rounded,
                                  size: 16, color: colors.mutedFg),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModeToggle(AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.muted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleChip(
            label: 'Balance',
            selected: !_showPurchaseSummary,
            onTap: () => setState(() => _showPurchaseSummary = false),
            colors: colors,
          ),
          _ToggleChip(
            label: 'Purchases',
            selected: _showPurchaseSummary,
            onTap: () => setState(() => _showPurchaseSummary = true),
            colors: colors,
          ),
        ],
      ),
    );
  }

  Widget _buildRunningBalanceView(AppColors colors) {
    final o = widget.outstanding;
    final hasDue = o.outstandingAmount > 0;
    final double progress = o.totalFinanced > 0
        ? (o.totalCollected / o.totalFinanced).clamp(0.0, 1.0)
        : 1.0;
    final int paidPercent = (progress * 100).round();
    final Color statusColor = hasDue ? colors.danger : colors.success;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Balance Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: statusColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'RUNNING BALANCE',
                          style: AppTypography.labelSmall.copyWith(
                            color: colors.mutedFg,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            hasDue ? 'DUE' : 'SETTLED',
                            style: AppTypography.labelSmall.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AmountText(
                      amount: o.outstandingAmount,
                      style: AppTypography.currencyLarge.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.customer.credit > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                        color: colors.success.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'CREDIT',
                        style: AppTypography.labelSmall.copyWith(
                          color: colors.success,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        rupees(widget.customer.credit),
                        style: AppTypography.labelMedium.copyWith(
                          color: colors.success,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Labeled Collection Progress
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Collection Progress',
              style: AppTypography.labelSmall.copyWith(
                color: colors.mutedFg,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$paidPercent% paid',
              style: AppTypography.labelSmall.copyWith(
                color: hasDue ? colors.primary : colors.success,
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
            minHeight: 7,
            backgroundColor: colors.muted.withValues(alpha: 0.4),
            valueColor: AlwaysStoppedAnimation<Color>(
              hasDue ? colors.primary : colors.success,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3-Column Hairline-Divided Metric Strip
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: colors.border.withValues(alpha: 0.4)),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _MetricCell(
                    label: 'Financed',
                    value: rupees(o.totalFinanced),
                    colors: colors,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.border.withValues(alpha: 0.4),
                ),
                Expanded(
                  child: _MetricCell(
                    label: 'Collected',
                    value: rupees(o.totalCollected),
                    valueColor: colors.success,
                    colors: colors,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.border.withValues(alpha: 0.4),
                ),
                Expanded(
                  child: _MetricCell(
                    label: 'Credit',
                    value: rupees(widget.customer.credit),
                    valueColor: widget.customer.credit > 0
                        ? colors.success
                        : colors.mutedFg,
                    colors: colors,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPurchaseSummaryView(AppColors colors) {
    return PurchaseSummaryCalendar(
      groupedSales: widget.groupedSales,
      onDayTap: (grouped) => _showFinancialsSheet(context, grouped, colors),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colors.border.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _showPurchaseSummary ? 'Purchase Summary' : 'Account Summary',
                  style: AppTypography.titleSmall.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                _buildModeToggle(colors),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(
                key: ValueKey(_showPurchaseSummary),
                child: _showPurchaseSummary
                    ? _buildPurchaseSummaryView(colors)
                    : _buildRunningBalanceView(colors),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.colors,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: selected ? colors.primary : colors.mutedFg,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.colors,
    this.valueColor,
  });

  final String label;
  final String value;
  final AppColors colors;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: colors.mutedFg,
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTypography.labelLarge.copyWith(
                color: valueColor ?? colors.foreground,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.colors,
    this.valueColor,
  });

  final String label;
  final String value;
  final AppColors colors;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: colors.mutedFg,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.labelLarge.copyWith(
              color: valueColor ?? colors.foreground,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
