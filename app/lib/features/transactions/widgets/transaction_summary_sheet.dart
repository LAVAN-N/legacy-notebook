import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/amount_text.dart';
import '../../../data/models/collection.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/sale.dart';
import '../../../data/providers.dart';
import '../models/transaction_item.dart';

/// Opens the final financial summary bottom sheet mirroring the exact fields
/// from New Sale (`Financial Calculations`) or Collection (`Outstanding Preview`).
Future<void> showTransactionSummarySheet(
  BuildContext context, {
  required TransactionItem item,
  Sale? sale,
  Collection? collection,
  Customer? customer,
  String source = 'transactions',
  bool showBackButton = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TransactionSummarySheet(
      item: item,
      initialSale: sale,
      initialCollection: collection,
      initialCustomer: customer ?? item.customer,
      source: source,
      showBackButton: showBackButton,
    ),
  );
}

class _TransactionSummarySheet extends ConsumerWidget {
  const _TransactionSummarySheet({
    required this.item,
    this.initialSale,
    this.initialCollection,
    this.initialCustomer,
    required this.source,
    required this.showBackButton,
  });

  final TransactionItem item;
  final Sale? initialSale;
  final Collection? initialCollection;
  final Customer? initialCustomer;
  final String source;
  final bool showBackButton;

  bool _isStrictlyBefore(
    DateTime aDate,
    String aId,
    DateTime bDate,
    String bId,
  ) {
    final cmp = aDate.compareTo(bDate);
    if (cmp != 0) return cmp < 0;
    return aId.compareTo(bId) < 0;
  }

  /// Computes historical running balance immediately BEFORE [item], following
  /// the non-negotiable formula:
  /// SUM(sales.financedAmount) - SUM(collections.amount WHERE PAYMENT/PARTIAL_PAYMENT).
  int _computeBalanceBefore({
    required List<Sale> sales,
    required List<Collection> collections,
  }) {
    final custSales = sales.where((s) => s.customerId == item.customerId);
    final custCols = collections.where((c) => c.customerId == item.customerId);

    int financedBefore = 0;
    for (final s in custSales) {
      if (_isStrictlyBefore(s.saleDatetime, s.id, item.date, item.id)) {
        financedBefore += s.financedAmount;
      }
    }

    int collectedBefore = 0;
    for (final c in custCols) {
      if ((c.status == 'PAYMENT' || c.status == 'PARTIAL_PAYMENT') &&
          _isStrictlyBefore(c.visitDatetime, c.id, item.date, item.id)) {
        collectedBefore += c.amount.round();
      }
    }

    return financedBefore - collectedBefore;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final sales = ref.watch(salesStreamProvider).value ?? const <Sale>[];
    final collections =
        ref.watch(collectionsStreamProvider).value ?? const <Collection>[];
    final customers =
        ref.watch(customersStreamProvider).value ?? const <Customer>[];

    final customer = initialCustomer ??
        customers.where((c) => c.id == item.customerId).firstOrNull;
    final isSale = item.type == 'SALE';

    final sale = isSale
        ? (initialSale ?? sales.where((s) => s.id == item.id).firstOrNull)
        : null;
    final collection = !isSale
        ? (initialCollection ??
            collections.where((c) => c.id == item.id).firstOrNull)
        : null;

    final balanceBefore = _computeBalanceBefore(
      sales: sales,
      collections: collections,
    );

    final bool isCarry = item.status == 'CARRY_FORWARD';
    final bool isLendSale = item.status == 'LEND' ||
        (sale?.remarks?.startsWith('LEND_DETAILS:') ?? false);

    final lendDetails = isLendSale
        ? LendDetails.parse(sale?.remarks ?? item.remarks)
        : null;
    final CreditChargeDetails? creditChargeDetails;
    if (!isLendSale && isSale) {
      if ((sale?.creditChargeAmount ?? 0) > 0) {
        creditChargeDetails = CreditChargeDetails(
          amount: sale!.creditChargeAmount,
          cleanNote: CreditChargeDetails.parse(sale.remarks ?? item.remarks).cleanNote,
          chargeType: sale.creditChargeType,
          chargeVal: sale.creditChargeValue,
        );
      } else {
        creditChargeDetails =
            CreditChargeDetails.parse(sale?.remarks ?? item.remarks);
      }
    } else {
      creditChargeDetails = null;
    }

    final int totalAmount = sale?.totalAmount ?? item.amount;
    final int advanceAmount = sale?.advanceAmount ?? 0;
    final int financedAmount =
        sale?.financedAmount ?? (isSale ? item.amount : 0);
    final int collectedAmount =
        isCarry ? 0 : (collection?.amount.round() ?? item.amount);

    final int balanceAfter = isSale
        ? balanceBefore + financedAmount
        : (isCarry ? balanceBefore : balanceBefore - collectedAmount);

    final String classificationLabel = isLendSale
        ? 'LEND'
        : (isSale
            ? (sale?.saleType ?? item.status)
            : item.status.replaceAll('_', ' '));
    final Color badgeColor = isSale
        ? ((isLendSale || (sale?.saleType ?? item.status) == 'CREDIT')
            ? colors.warning
            : colors.success)
        : (isCarry
            ? colors.danger
            : (item.status == 'PARTIAL_PAYMENT'
                ? colors.warning
                : colors.success));

    final String rawNote = isSale
        ? (isLendSale
            ? (lendDetails?.note ?? '')
            : (creditChargeDetails?.cleanNote ?? sale?.remarks ?? item.remarks))
        : CollectionDetails.parse(collection?.reason ?? item.remarks).note;

    final String actor = isSale
        ? (sale?.soldBy ?? '')
        : (collection?.collectedBy ?? '');

    return Container(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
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
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showBackButton) ...[
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded, size: 22),
                        color: colors.foreground,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Back to day summary',
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSale ? 'Sale Summary' : 'Collection Summary',
                            style: AppTypography.titleLarge.copyWith(
                              color: colors.foreground,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${customer?.name ?? item.customerName} · ${DateFormat('dd MMM yyyy, hh:mm a').format(item.date)}',
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.mutedFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        classificationLabel,
                        style: AppTypography.labelSmall.copyWith(
                          color: badgeColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Exact Final Financial Summary Card
                Card(
                  margin: EdgeInsets.zero,
                  color: colors.muted.withValues(alpha: 0.4),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    side: BorderSide(color: colors.border.withValues(alpha: 0.4)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: isSale
                        ? _buildSaleBreakdown(
                            colors: colors,
                            isLendSale: isLendSale,
                            lendDetails: lendDetails,
                            creditChargeDetails: creditChargeDetails,
                            totalAmount: totalAmount,
                            advanceAmount: advanceAmount,
                            financedAmount: financedAmount,
                            balanceBefore: balanceBefore,
                            balanceAfter: balanceAfter,
                            classificationLabel: classificationLabel,
                            badgeColor: badgeColor,
                          )
                        : _buildCollectionBreakdown(
                            colors: colors,
                            isCarry: isCarry,
                            balanceBefore: balanceBefore,
                            collectedAmount: collectedAmount,
                            balanceAfter: balanceAfter,
                          ),
                  ),
                ),

                if (rawNote.trim().isNotEmpty || actor.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  if (rawNote.trim().isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                            color: colors.border.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSale ? 'Remarks / Note' : 'Reason / Note',
                            style: AppTypography.labelSmall.copyWith(
                              color: colors.mutedFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            rawNote.trim(),
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (actor.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      '${isSale ? 'Recorded by' : 'Collected by'}: $actor',
                      style: AppTypography.labelSmall.copyWith(
                        color: colors.mutedFg,
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final nav = Navigator.of(context);
                          nav.pop();
                          if (showBackButton && nav.canPop()) {
                            nav.pop();
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                    if (customer != null && source != 'client_profile') ...[
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push(
                              '${Routes.customer(
                                customer.weekdayId,
                                customer.placeId,
                                customer.areaId,
                                customer.id,
                              )}?source=$source',
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                          ),
                          icon: const Icon(Icons.person, size: 18),
                          label: const Text('View Client'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSaleBreakdown({
    required AppColors colors,
    required bool isLendSale,
    required LendDetails? lendDetails,
    required CreditChargeDetails? creditChargeDetails,
    required int totalAmount,
    required int advanceAmount,
    required int financedAmount,
    required int balanceBefore,
    required int balanceAfter,
    required String classificationLabel,
    required Color badgeColor,
  }) {
    final int productCreditCharge = creditChargeDetails?.amount ?? 0;
    final int itemsSubtotal =
        (!isLendSale && productCreditCharge > 0 && totalAmount > productCreditCharge)
            ? totalAmount - productCreditCharge
            : totalAmount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Financial Calculations',
          style: AppTypography.labelMedium.copyWith(
            color: colors.foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SummaryRow(
          label: isLendSale
              ? 'Principal Lent Amount'
              : (productCreditCharge > 0
                  ? 'Items Subtotal'
                  : 'Total Purchase Value'),
          valueWidget: AmountText(
            amount: isLendSale && (lendDetails?.principal ?? 0) > 0
                ? lendDetails!.principal
                : itemsSubtotal,
            style: AppTypography.currencySmall,
          ),
        ),
        if (isLendSale && (lendDetails?.charge ?? 0) > 0) ...[
          const SizedBox(height: 8),
          _SummaryRow(
            label: lendDetails!.chargeLabel,
            labelColor: colors.warning,
            valueWidget: Text(
              '+ ${rupees(lendDetails.charge)}',
              style: AppTypography.currencySmall.copyWith(color: colors.warning),
            ),
          ),
        ],
        if (!isLendSale && productCreditCharge > 0) ...[
          const SizedBox(height: 8),
          _SummaryRow(
            label: creditChargeDetails!.label,
            labelColor: colors.warning,
            valueWidget: Text(
              '+ ${rupees(productCreditCharge)}',
              style: AppTypography.currencySmall.copyWith(color: colors.warning),
            ),
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'Total Purchase Value',
            isBold: true,
            valueWidget: AmountText(
              amount: totalAmount,
              style: AppTypography.currencySmall.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        if (advanceAmount > 0) ...[
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'Down Payment (Cash)',
            labelColor: colors.success,
            valueWidget: Text(
              '- ${rupees(advanceAmount)}',
              style: AppTypography.currencySmall.copyWith(color: colors.success),
            ),
          ),
        ],
        const Divider(height: 24),
        _SummaryRow(
          label: isLendSale ? 'Credit Added' : 'Credit Added (Financed)',
          labelColor: colors.danger,
          valueWidget: Text(
            '+ ${rupees(financedAmount)}',
            style: AppTypography.currencySmall.copyWith(color: colors.danger),
          ),
        ),
        const SizedBox(height: 8),
        _SummaryRow(
          label: isLendSale ? 'Classification' : 'Sale Type Classification',
          valueWidget: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              classificationLabel,
              style: AppTypography.labelSmall.copyWith(
                color: badgeColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const Divider(height: 24),
        _SummaryRow(
          label: 'Previous Running Balance',
          labelColor: colors.mutedFg,
          valueWidget: AmountText(
            amount: balanceBefore,
            style: AppTypography.currencySmall.copyWith(color: colors.mutedFg),
          ),
        ),
        const SizedBox(height: 8),
        _SummaryRow(
          label: 'New Running Balance Outstanding',
          isBold: true,
          valueWidget: AmountText(
            amount: balanceAfter,
            style: AppTypography.currencySmall.copyWith(
              color: balanceAfter > 0 ? colors.danger : colors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCollectionBreakdown({
    required AppColors colors,
    required bool isCarry,
    required int balanceBefore,
    required int collectedAmount,
    required int balanceAfter,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Outstanding Preview',
          style: AppTypography.labelMedium.copyWith(
            color: colors.foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SummaryRow(
          label: 'Current Outstanding',
          valueWidget: AmountText(
            amount: balanceBefore,
            style: AppTypography.currencySmall,
          ),
        ),
        const SizedBox(height: 8),
        _SummaryRow(
          label: isCarry ? 'Collected Cash (Carry Forward)' : 'Collected Cash',
          labelColor: isCarry ? colors.danger : colors.success,
          valueWidget: Text(
            isCarry ? rupees(0) : '- ${rupees(collectedAmount)}',
            style: AppTypography.currencySmall.copyWith(
              color: isCarry ? colors.danger : colors.success,
            ),
          ),
        ),
        const Divider(height: 24),
        _SummaryRow(
          label: 'New Running Balance',
          isBold: true,
          valueWidget: AmountText(
            amount: balanceAfter,
            style: AppTypography.currencySmall.copyWith(
              color: balanceAfter > 0 ? colors.danger : colors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.valueWidget,
    this.labelColor,
    this.isBold = false,
  });

  final String label;
  final Widget valueWidget;
  final Color? labelColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: (isBold ? AppTypography.labelMedium : AppTypography.bodyMedium)
                .copyWith(
              color: labelColor,
              fontWeight: isBold ? FontWeight.w700 : null,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        valueWidget,
      ],
    );
  }
}
