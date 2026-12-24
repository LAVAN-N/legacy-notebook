import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/contact_actions.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/nominee.dart';
import '../../../data/providers.dart';
import '../controllers/client_form_controller.dart';
import 'nominee_bottom_sheet.dart';

class ClientNomineesSection extends ConsumerStatefulWidget {
  const ClientNomineesSection({
    super.key,
    required this.nominees,
    required this.controller,
    required this.colors,
    required this.currentPhone,
    required this.currentAlternatePhone,
  });

  final List<Nominee> nominees;
  final NewClientController controller;
  final AppColors colors;
  final String currentPhone;
  final String currentAlternatePhone;

  @override
  ConsumerState<ClientNomineesSection> createState() => ClientNomineesSectionState();
}

class ClientNomineesSectionState extends ConsumerState<ClientNomineesSection> {
  void _openNomineeBottomSheet([Nominee? nominee]) {
    showNomineeBottomSheet(
      context: context,
      controller: widget.controller,
      colors: widget.colors,
      nominee: nominee,
      currentPhone: widget.currentPhone,
      currentAlternatePhone: widget.currentAlternatePhone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final nominees = widget.nominees;
    final editingCustomerId =
        ref.watch(newClientControllerProvider).editingCustomerId;
    final allCustomers =
        ref.watch(customersStreamProvider).value ?? const <Customer>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Nominees',
                style: AppTypography.labelLarge
                    .copyWith(fontWeight: FontWeight.bold)),
            Text(
              nominees.isEmpty
                  ? 'No nominees added.'
                  : '${nominees.length} of 3 added.',
              style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // List of chips/cards
        if (nominees.isNotEmpty) ...[
          ...nominees.map((n) {
            final linked = findLinkedCustomerByPhone(
              allCustomers,
              n.phone,
              excludeCustomerId: editingCustomerId,
            );
            return Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: linked != null
                      ? colors.primary.withValues(alpha: 0.4)
                      : colors.border,
                ),
              ),
              child: ListTile(
                title: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      n.name,
                      style: AppTypography.bodyMedium
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (linked != null)
                      StatusBadge(
                        label: 'Client · ${linked.customerCode}',
                        color: colors.primary,
                        fontSize: 9,
                        borderRadius: 4,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                      ),
                  ],
                ),
                subtitle: Text(
                  '${n.relation ?? ''}${n.phone.isNotEmpty ? ' · ${n.phone}' : ''}',
                  style:
                      AppTypography.bodySmall.copyWith(color: colors.mutedFg),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(Icons.edit, size: 20, color: colors.primary),
                      onPressed: () => _openNomineeBottomSheet(n),
                      tooltip: 'Edit Nominee',
                    ),
                    IconButton(
                      icon: Icon(Icons.delete,
                          size: 20, color: colors.destructive),
                      onPressed: () => widget.controller.removeNominee(n.id),
                      tooltip: 'Remove Nominee',
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.sm),
        ],

        if (nominees.length < 3)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _openNomineeBottomSheet(),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.primary,
                side: BorderSide(color: colors.primary),
              ),
              child: const Text('+ Add Nominee'),
            ),
          )
        else
          Text('Maximum 3 nominees.',
              style: AppTypography.bodySmall.copyWith(color: colors.mutedFg)),
      ],
    );
  }
}

// ─── Location Block ─────────────────────────────────────
