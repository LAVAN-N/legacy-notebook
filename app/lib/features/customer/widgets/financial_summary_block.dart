import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/amount_text.dart';
import '../../../core/widgets/directional_slide_switcher.dart';
import '../../../core/widgets/sliding_segmented_control.dart';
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
    return SlidingSegmentedControl(
      fixedWidth: 148,
      height: 32,
      padding: 3,
      options: const [
        SlidingSegmentOption(label: 'Balance'),
        SlidingSegmentOption(label: 'Purchases'),
      ],
      selectedIndex: _showPurchaseSummary ? 1 : 0,
      onChanged: (idx) => setState(() => _showPurchaseSummary = idx == 1),
      trackColor: colors.muted.withValues(alpha: 0.55),
      pillColor: colors.surface,
      activeFgColor: colors.primary,
      inactiveFgColor: colors.mutedFg,
      outerRadius: AppRadius.sm,
      innerRadius: 6,
      showShadow: true,
      labelStyle: AppTypography.labelSmall,
    );
  }

  Widget _buildRunningBalanceView(AppColors colors) {
    final o = widget.outstanding;
    final hasDue = o.outstandingAmount > 0;
    final double progress = o.totalFinanced > 0
        ? (o.totalCollected / o.totalFinanced).clamp(0.0, 1.0)
        : 1.0;
    final int paidPercent = (progress * 100).round();
    final Color ringColor = hasDue ? colors.accent : colors.success;
    final Color onHero = colors.primaryFg;
    final hasCredit = widget.customer.credit > 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colors.primary,
            colors.primary.withRed(30).withGreen(120),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.24),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Zone 1: Hero balance + circular repayment ring
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasDue ? 'Amount Due' : 'Account Settled',
                      style: AppTypography.labelSmall.copyWith(
                        color: onHero.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AmountText(
                      amount: o.outstandingAmount,
                      style: AppTypography.currencyLarge.copyWith(
                        fontSize: 34,
                        height: 1.05,
                        letterSpacing: -0.8,
                        color: onHero,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        backgroundColor: onHero.withValues(alpha: 0.16),
                        valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$paidPercent%',
                          style: AppTypography.labelLarge.copyWith(
                            color: onHero,
                            fontWeight: FontWeight.w800,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'PAID',
                          style: AppTypography.labelSmall.copyWith(
                            color: onHero.withValues(alpha: 0.75),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
            child: Divider(
              height: 1,
              thickness: 1,
              color: onHero.withValues(alpha: 0.16),
            ),
          ),
          // Zone 2: Financed / Collected breakdown + optional Credit coupon
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Financed',
                          style: AppTypography.labelSmall.copyWith(
                            color: onHero.withValues(alpha: 0.75),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AmountText(
                          amount: o.totalFinanced,
                          style: AppTypography.labelMedium.copyWith(
                            color: onHero,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Collected',
                          style: AppTypography.labelSmall.copyWith(
                            color: onHero.withValues(alpha: 0.75),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AmountText(
                          amount: o.totalCollected,
                          style: AppTypography.labelMedium.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (hasCredit) ...[
                const SizedBox(width: AppSpacing.sm),
                _CreditCouponBadge(
                  amount: widget.customer.credit,
                  foregroundColor: onHero,
                ),
              ],
            ],
          ),
        ],
      ),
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
            DirectionalSlideSwitcher(
              index: _showPurchaseSummary ? 1 : 0,
              backgroundColor: colors.surface,
              child: _showPurchaseSummary
                  ? _buildPurchaseSummaryView(colors)
                  : _buildRunningBalanceView(colors),
            ),
          ],
        ),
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

class _CreditCouponBadge extends StatelessWidget {
  const _CreditCouponBadge({
    required this.amount,
    required this.foregroundColor,
  });

  final int amount;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CouponPainter(
        fillColor: foregroundColor.withValues(alpha: 0.14),
        borderColor: foregroundColor.withValues(alpha: 0.42),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.confirmation_number_outlined,
              size: 13,
              color: foregroundColor,
            ),
            const SizedBox(width: 5),
            Text(
              'Credit',
              style: AppTypography.labelSmall.copyWith(
                color: foregroundColor.withValues(alpha: 0.88),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              rupees(amount),
              style: AppTypography.labelMedium.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CouponPainter extends CustomPainter {
  const _CouponPainter({
    required this.fillColor,
    required this.borderColor,
  });

  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 7.0;
    const nr = 4.0;
    final w = size.width;
    final h = size.height;
    final cy = h / 2;

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, cy - nr)
      ..arcToPoint(
        Offset(w, cy + nr),
        radius: const Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, cy + nr)
      ..arcToPoint(
        Offset(0, cy - nr),
        radius: const Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    const dashWidth = 3.5;
    const dashSpace = 2.5;
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), borderPaint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CouponPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
