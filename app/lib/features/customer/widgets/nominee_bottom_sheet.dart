import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_dropdown_form_field.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/nominee.dart';
import '../../../data/providers.dart';
import '../new_client_controller.dart';

/// Finds an existing customer whose primary or alternate phone matches
/// [rawPhone] (comparing the last 10 digits), excluding [excludeCustomerId].
Customer? findLinkedCustomerByPhone(
  List<Customer> customers,
  String rawPhone, {
  String? excludeCustomerId,
}) {
  final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 10) return null;
  final target = digits.substring(digits.length - 10);

  String last10(String input) {
    final d = input.replaceAll(RegExp(r'\D'), '');
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  for (final c in customers) {
    if (excludeCustomerId != null && c.id == excludeCustomerId) continue;
    if (last10(c.phone) == target) return c;
    final alt = c.alternatePhone;
    if (alt != null && alt.isNotEmpty && last10(alt) == target) return c;
  }
  return null;
}

/// Opens the Add / Edit Nominee bottom sheet with a New vs Existing Customer
/// toggle, live customer search, and automatic phone duplicate detection.
Future<void> showNomineeBottomSheet({
  required BuildContext context,
  required NewClientController controller,
  required AppColors colors,
  Nominee? nominee,
  String currentPhone = '',
  String currentAlternatePhone = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NomineeBottomSheet(
      controller: controller,
      colors: colors,
      nominee: nominee,
      currentPhone: currentPhone,
      currentAlternatePhone: currentAlternatePhone,
    ),
  );
}

class NomineeBottomSheet extends ConsumerStatefulWidget {
  const NomineeBottomSheet({
    super.key,
    required this.controller,
    required this.colors,
    this.nominee,
    this.currentPhone = '',
    this.currentAlternatePhone = '',
  });

  final NewClientController controller;
  final AppColors colors;
  final Nominee? nominee;
  final String currentPhone;
  final String currentAlternatePhone;

  @override
  ConsumerState<NomineeBottomSheet> createState() => _NomineeBottomSheetState();
}

class _NomineeBottomSheetState extends ConsumerState<NomineeBottomSheet> {
  static const List<String> _standardRelations = [
    'Spouse',
    'Parent',
    'Child',
    'Sibling',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _customRelCtrl;
  late final TextEditingController _searchCtrl;

  late String _rel;
  bool _isExistingMode = false;
  Customer? _selectedCustomer;
  String? _dismissedMatchId;

  bool get _isEditing => widget.nominee != null;

  @override
  void initState() {
    super.initState();
    final nominee = widget.nominee;
    _nameCtrl = TextEditingController(text: nominee?.name ?? '');
    _phoneCtrl = TextEditingController(text: nominee?.phone ?? '');
    _customRelCtrl = TextEditingController();
    _searchCtrl = TextEditingController();

    if (nominee != null) {
      final relationVal = nominee.relation ?? 'Spouse';
      if (_standardRelations.contains(relationVal)) {
        _rel = relationVal;
      } else {
        _rel = 'Other';
        _customRelCtrl.text = relationVal;
      }
    } else {
      _rel = 'Spouse';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _customRelCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

  String _last10(String input) {
    final d = _digitsOnly(input);
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  Customer? _findPhoneMatch(List<Customer> customers, String rawPhone) {
    final normalized = _digitsOnly(rawPhone);
    if (normalized.length < 10) return null;
    final target = _last10(normalized);

    for (final c in customers) {
      if (_last10(c.phone) == target) return c;
      final alt = c.alternatePhone;
      if (alt != null && alt.isNotEmpty && _last10(alt) == target) return c;
    }
    return null;
  }

  void _applyCustomer(Customer c) {
    setState(() {
      _selectedCustomer = c;
      _nameCtrl.text = c.name;
      _phoneCtrl.text = c.phone;
      _dismissedMatchId = null;
    });
  }

  List<Customer> _filterCustomers(List<Customer> customers, String query) {
    final q = query.trim().toLowerCase();
    final qDigits = _digitsOnly(query);
    if (q.isEmpty) return customers.take(8).toList();

    return customers
        .where((c) {
          if (c.name.toLowerCase().contains(q)) return true;
          if (c.id.toLowerCase().contains(q)) return true;
          if (c.customerCode.toLowerCase().contains(q)) return true;
          if (qDigits.isNotEmpty) {
            if (_digitsOnly(c.phone).contains(qDigits)) return true;
            if (c.alternatePhone != null &&
                _digitsOnly(c.alternatePhone!).contains(qDigits)) {
              return true;
            }
          }
          return false;
        })
        .take(10)
        .toList();
  }

  bool _isSelfPhone(String rawPhone, Set<String> ownPhonesLast10) {
    final normalized = _digitsOnly(rawPhone);
    if (normalized.length < 10) return false;
    return ownPhonesLast10.contains(_last10(normalized));
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final formState = ref.watch(newClientControllerProvider);
    final editingCustomerId = formState.editingCustomerId;
    final ownPhonesLast10 = <String>{
      for (final raw in [
        widget.currentPhone,
        widget.currentAlternatePhone,
        formState.phone,
        formState.alternatePhone,
      ])
        if (_digitsOnly(raw).length >= 10) _last10(raw),
    };

    final customersAsync = ref.watch(customersStreamProvider);
    final allCustomers = (customersAsync.value ?? const <Customer>[])
        .where((c) {
          if (c.id == editingCustomerId) return false;
          if (_isSelfPhone(c.phone, ownPhonesLast10)) return false;
          if (c.alternatePhone != null &&
              _isSelfPhone(c.alternatePhone!, ownPhonesLast10)) {
            return false;
          }
          return true;
        })
        .toList();

    final isSelfNominee = _isSelfPhone(_phoneCtrl.text, ownPhonesLast10) ||
        (_selectedCustomer != null &&
            _selectedCustomer!.id == editingCustomerId);

    final phoneMatch = !isSelfNominee &&
            !_isExistingMode &&
            _selectedCustomer == null
        ? _findPhoneMatch(allCustomers, _phoneCtrl.text)
        : null;
    final showPhoneMatchBanner =
        phoneMatch != null && phoneMatch.id != _dismissedMatchId;

    final canSave = !isSelfNominee &&
        _nameCtrl.text.trim().isNotEmpty &&
        _phoneCtrl.text.trim().isNotEmpty &&
        (_rel != 'Other' || _customRelCtrl.text.trim().isNotEmpty);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Nominee' : 'Add Nominee',
                    style: AppTypography.titleMedium
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),

              // New vs Existing segmented toggle
              if (!_isEditing) ...[
                _ModeToggle(
                  isExisting: _isExistingMode,
                  colors: colors,
                  onChanged: (existing) {
                    setState(() {
                      _isExistingMode = existing;
                      if (!existing) {
                        _selectedCustomer = null;
                      }
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Existing Customer Search & Picker
              if (_isExistingMode) ...[
                if (_selectedCustomer != null)
                  _LinkedCustomerCard(
                    customer: _selectedCustomer!,
                    colors: colors,
                    onChange: () => setState(() => _selectedCustomer = null),
                  )
                else ...[
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded,
                          size: 20, color: colors.mutedFg),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () =>
                                  setState(() => _searchCtrl.clear()),
                            )
                          : null,
                      hintText: 'Search by name, phone, or ID',
                      isDense: true,
                      filled: true,
                      fillColor: colors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _buildSearchResults(customersAsync, allCustomers, colors),
                ],
                const SizedBox(height: AppSpacing.md),
              ],

              // Name & Phone fields (editable in New mode; shown pre-filled when Existing selected)
              if (!_isExistingMode || _selectedCustomer != null) ...[
                if (!_isExistingMode) ...[
                  Text('Name *',
                      style: AppTypography.labelSmall
                          .copyWith(color: colors.mutedFg)),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: _nameCtrl,
                    maxLength: 60,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      hintText: 'Enter nominee name',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Phone *',
                      style: AppTypography.labelSmall
                          .copyWith(color: colors.mutedFg)),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 14,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      hintText: 'Enter phone number',
                      errorText: isSelfNominee
                          ? 'Customer cannot be their own nominee'
                          : null,
                    ),
                    onChanged: (_) => setState(() {
                      if (_selectedCustomer != null) {
                        _selectedCustomer = null;
                      }
                    }),
                  ),
                  if (showPhoneMatchBanner) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _PhoneMatchBanner(
                      customer: phoneMatch,
                      colors: colors,
                      onUse: () => _applyCustomer(phoneMatch),
                      onDismiss: () =>
                          setState(() => _dismissedMatchId = phoneMatch.id),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                ],

                // Relation
                Text('Relation *',
                    style: AppTypography.labelSmall
                        .copyWith(color: colors.mutedFg)),
                const SizedBox(height: AppSpacing.xs),
                CompactDropdownFormField(
                  prefixIcon: Icons.people_outline,
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  value: _rel,
                  colors: colors,
                  items: const [
                    CompactDropdownItem(value: 'Spouse', label: 'Spouse'),
                    CompactDropdownItem(value: 'Parent', label: 'Parent'),
                    CompactDropdownItem(value: 'Child', label: 'Child'),
                    CompactDropdownItem(value: 'Sibling', label: 'Sibling'),
                    CompactDropdownItem(value: 'Other', label: 'Other'),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _rel = val);
                  },
                ),
                if (_rel == 'Other') ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Specify Relationship *',
                      style: AppTypography.labelSmall
                          .copyWith(color: colors.mutedFg)),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: _customRelCtrl,
                    maxLength: 30,
                    decoration: InputDecoration(
                      hintText: 'e.g., Grandparent',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
              ],

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(80, 44),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  ElevatedButton(
                    onPressed: canSave
                        ? () {
                            final chosenRelation = _rel == 'Other'
                                ? (_customRelCtrl.text.trim().isEmpty
                                    ? 'Other'
                                    : _customRelCtrl.text.trim())
                                : _rel;
                            final n = Nominee(
                              id: widget.nominee?.id ??
                                  DateTime.now()
                                      .millisecondsSinceEpoch
                                      .toString(),
                              name: _nameCtrl.text.trim(),
                              phone: _phoneCtrl.text.trim(),
                              relation: chosenRelation,
                              dob: null,
                            );
                            if (widget.nominee != null) {
                              widget.controller
                                  .updateNominee(widget.nominee!.id, n);
                            } else {
                              widget.controller.addNominee(n);
                            }
                            Navigator.pop(context);
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.primaryFg,
                      minimumSize: const Size(100, 44),
                    ),
                    child: Text(_isEditing ? 'Update' : 'Add'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults(
    AsyncValue<List<Customer>> customersAsync,
    List<Customer> allCustomers,
    AppColors colors,
  ) {
    if (customersAsync.isLoading && allCustomers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (customersAsync.hasError && allCustomers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'Could not load customers.',
          style: AppTypography.bodySmall.copyWith(color: colors.destructive),
        ),
      );
    }

    final results = _filterCustomers(allCustomers, _searchCtrl.text);
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: Text(
            'No matching customers found.',
            style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
        ),
        child: ListView.separated(
        shrinkWrap: true,
        itemCount: results.length,
        separatorBuilder: (_, __) =>
            Divider(height: 1, color: colors.border.withValues(alpha: 0.4)),
        itemBuilder: (_, idx) {
          final c = results[idx];
          return ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: colors.primary.withValues(alpha: 0.12),
              child: Text(
                c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                style: AppTypography.labelSmall.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(
              c.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                color: colors.foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${c.customerCode} · ${c.phone}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall.copyWith(color: colors.mutedFg),
            ),
            trailing: Text(
              'Select',
              style: AppTypography.labelSmall.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: () => _applyCustomer(c),
          );
        },
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({
    required this.isExisting,
    required this.colors,
    required this.onChanged,
  });

  final bool isExisting;
  final AppColors colors;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget buildOption({
      required String label,
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.surface : colors.surface.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: selected
                    ? colors.primary.withValues(alpha: 0.35)
                    : colors.surface.withValues(alpha: 0),
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: colors.foreground.withValues(alpha: 0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.primary : colors.mutedFg,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMedium.copyWith(
                      color: selected ? colors.primary : colors.mutedFg,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          buildOption(
            label: 'New',
            icon: Icons.person_add_outlined,
            selected: !isExisting,
            onTap: () => onChanged(false),
          ),
          const SizedBox(width: 4),
          buildOption(
            label: 'Existing',
            icon: Icons.person_search_rounded,
            selected: isExisting,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _LinkedCustomerCard extends StatelessWidget {
  const _LinkedCustomerCard({
    required this.customer,
    required this.colors,
    required this.onChange,
  });

  final Customer customer;
  final AppColors colors;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colors.primary.withValues(alpha: 0.15),
            child: Icon(Icons.verified_user_outlined,
                size: 18, color: colors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.name,
                  style: AppTypography.bodyMedium.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${customer.customerCode} · ${customer.phone}',
                  style:
                      AppTypography.labelSmall.copyWith(color: colors.mutedFg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

class _PhoneMatchBanner extends StatelessWidget {
  const _PhoneMatchBanner({
    required this.customer,
    required this.colors,
    required this.onUse,
    required this.onDismiss,
  });

  final Customer customer;
  final AppColors colors;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded,
                  size: 16, color: colors.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Number belongs to ${customer.name} (${customer.customerCode})',
                  style: AppTypography.labelSmall.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                onPressed: onDismiss,
                icon: Icon(Icons.close, size: 16, color: colors.mutedFg),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onUse,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
              label: const Text(
                'Use this customer as nominee',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
