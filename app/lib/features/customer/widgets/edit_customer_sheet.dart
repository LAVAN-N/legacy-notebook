import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/confirm_snackbar.dart';
import '../../../data/models/customer.dart';
import '../../../data/providers.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../route/controllers/route_controller.dart';
import '../controllers/customer_controller.dart';

class EditCustomerSheet extends ConsumerStatefulWidget {
  const EditCustomerSheet({super.key, required this.customer});

  final Customer customer;

  @override
  ConsumerState<EditCustomerSheet> createState() => _EditCustomerSheetState();
}

class _EditCustomerSheetState extends ConsumerState<EditCustomerSheet> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _altPhoneController;
  late TextEditingController _addressController;
  late TextEditingController _landmarkController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.customer.name);
    _phoneController = TextEditingController(text: widget.customer.phone);
    _altPhoneController = TextEditingController(text: widget.customer.alternatePhone ?? '');
    _addressController = TextEditingController(text: widget.customer.address);
    _landmarkController = TextEditingController(text: widget.customer.landmark ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _altPhoneController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  bool _isSaving = false;

  Future<void> _save() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final altPhone = _altPhoneController.text.trim();
    final address = _addressController.text.trim();
    final landmark = _landmarkController.text.trim();

    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name and phone are required')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = widget.customer.copyWith(
        name: name,
        phone: phone,
        alternatePhone: altPhone.isEmpty ? null : altPhone,
        address: address,
        landmark: landmark.isEmpty ? null : landmark,
      );

      await ref.read(customerRepositoryProvider).updateCustomer(updated);
      ref.invalidate(customerDetailControllerProvider(widget.customer.id));
      ref.invalidate(dashboardControllerProvider);
      ref.invalidate(areaCustomersProvider(widget.customer.areaId));
      ref.invalidate(placeAreasProvider(widget.customer.placeId));
      ref.invalidate(weekdayPlacesProvider(widget.customer.weekdayId));

      if (!mounted) return;
      final original = widget.customer;
      final messenger = ScaffoldMessenger.of(context);
      final container = ProviderScope.containerOf(context, listen: false);
      final customerRepo = container.read(customerRepositoryProvider);

      ConfirmSnackbar.show(
        context,
        message: 'Customer updated',
        onUndo: () async {
          try {
            await customerRepo.updateCustomer(original);
            container.invalidate(customerDetailControllerProvider(original.id));
            container.invalidate(dashboardControllerProvider);
            container.invalidate(areaCustomersProvider(original.areaId));
            container.invalidate(placeAreasProvider(original.placeId));
            container.invalidate(weekdayPlacesProvider(original.weekdayId));
            messenger.showSnackBar(
              const SnackBar(content: Text('Customer changes reverted.')),
            );
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(content: Text('Failed to undo customer edit: $e')),
            );
          }
        },
      );
      Navigator.pop(context, updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update customer: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24, right: 24, top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Edit Customer', style: AppTypography.headlineMedium),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _altPhoneController,
              decoration: const InputDecoration(labelText: 'Alternate Phone', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressController,
              decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder()),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _landmarkController,
              decoration: const InputDecoration(labelText: 'Landmark', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            Text(
              'Location, nominees, and ID proofs can be managed from the customer profile.',
              style: AppTypography.bodySmall.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
