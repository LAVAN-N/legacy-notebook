import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/custom_visual_loader.dart';
import '../../core/widgets/directional_slide_switcher.dart';
import '../../core/router/routes.dart';
import '../../data/providers.dart';
import '../../data/models/customer.dart';
import 'widgets/client_id_proofs_section.dart';
import 'widgets/client_location_section.dart';
import 'widgets/client_nominees_section.dart';
import 'widgets/client_route_section.dart';
import 'widgets/route_name_sheet.dart';
import 'controllers/client_form_controller.dart';
import 'widgets/client_residence_section.dart';

class NewClientScreen extends ConsumerStatefulWidget {
  const NewClientScreen({super.key, this.customer});

  final Customer? customer;

  @override
  ConsumerState<NewClientScreen> createState() => _NewClientScreenState();
}

class _NewClientScreenState extends ConsumerState<NewClientScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _alternatePhoneController;
  late TextEditingController _yearsAtAddressController;
  late TextEditingController _addressController;
  late TextEditingController _landmarkController;
  late TextEditingController _notesController;
  late TextEditingController _placeNameController;
  late TextEditingController _areaNameController;
  final ScrollController _scrollController = ScrollController();
  bool _isSubmitting = false;
  int _currentStep = 0; // 0: Route & Identity, 1: Location & Residence, 2: Nominees & Proofs

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.customer?.name ?? '');
    _phoneController =
        TextEditingController(text: widget.customer?.phone ?? '');
    _alternatePhoneController =
        TextEditingController(text: widget.customer?.alternatePhone ?? '');
    _yearsAtAddressController = TextEditingController(
      text: widget.customer?.yearsAtAddress?.toString() ?? '',
    );
    _addressController =
        TextEditingController(text: widget.customer?.address ?? '');
    _landmarkController =
        TextEditingController(text: widget.customer?.landmark ?? '');
    _notesController =
        TextEditingController(text: widget.customer?.notes ?? '');
    _placeNameController = TextEditingController();
    _areaNameController = TextEditingController();

    if (widget.customer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(newClientControllerProvider.notifier)
              .prepopulateForm(widget.customer!);
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(newClientControllerProvider.notifier).resetForm();
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _alternatePhoneController.dispose();
    _yearsAtAddressController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _notesController.dispose();
    _placeNameController.dispose();
    _areaNameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _showAddPlaceSheet() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => RouteNameSheet(title: 'Add new place', hintText: 'Place name', actionLabel: 'Add place', controller: _placeNameController),
      isScrollControlled: true,
    );
    if (result != null && result.trim().isNotEmpty && mounted) {
      final newPlace = await ref
          .read(newClientControllerProvider.notifier)
          .addNewPlace(result.trim());
      if (newPlace != null) {
        await ref
            .read(newClientControllerProvider.notifier)
            .setPlace(newPlace.id);
      }
    }
  }

  void _showAddAreaSheet() async {
    final placeId = ref.read(newClientControllerProvider).placeId;
    if (placeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a place before adding an area'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => RouteNameSheet(title: 'Add new area', hintText: 'Area name', actionLabel: 'Add area', controller: _areaNameController),
      isScrollControlled: true,
    );
    if (result != null && result.trim().isNotEmpty && mounted) {
      final newArea = await ref
          .read(newClientControllerProvider.notifier)
          .addNewArea(result.trim());
      if (newArea != null) {
        ref.read(newClientControllerProvider.notifier).setArea(newArea.id);
      }
    }
  }

  void _showEditPlaceDialog(String placeId) async {
    final places = ref.read(newClientControllerProvider).places;
    final place = places.firstWhere((p) => p.id == placeId);
    final editCtrl = TextEditingController(text: place.name);
    final colors = context.colors;
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Edit Place', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Place Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, editCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    
    if (result != null && result.isNotEmpty && mounted) {
      await ref.read(newClientControllerProvider.notifier).editPlace(placeId, result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place updated successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showDeletePlaceDialog(String placeId) async {
    final places = ref.read(newClientControllerProvider).places;
    final place = places.firstWhere((p) => p.id == placeId);
    final colors = context.colors;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Delete Place', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete place "${place.name}" and all its areas?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.destructive),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    
    if (confirm == true && mounted) {
      await ref.read(newClientControllerProvider.notifier).deletePlace(placeId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Place deleted successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showEditAreaDialog(String areaId) async {
    final areas = ref.read(newClientControllerProvider).areas;
    final area = areas.firstWhere((a) => a.id == areaId);
    final editCtrl = TextEditingController(text: area.name);
    final colors = context.colors;
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Edit Area', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Area Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, editCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    
    if (result != null && result.isNotEmpty && mounted) {
      await ref.read(newClientControllerProvider.notifier).editArea(areaId, result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Area updated successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showDeleteAreaDialog(String areaId) async {
    final areas = ref.read(newClientControllerProvider).areas;
    final area = areas.firstWhere((a) => a.id == areaId);
    final colors = context.colors;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Delete Area', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete area "${area.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.destructive),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    
    if (confirm == true && mounted) {
      await ref.read(newClientControllerProvider.notifier).deleteArea(areaId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Area deleted successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _handleBack() async {
    final isDirty = ref.read(newClientControllerProvider.notifier).isDirty;
    if (isDirty) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard Changes'),
          content: Text(widget.customer != null
              ? 'Are you sure you want to discard your changes?'
              : 'Are you sure you want to discard this customer?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes'),
            ),
          ],
        ),
      );

      if (shouldDiscard == true) {
        _exitScreen();
      }
    } else {
      _exitScreen();
    }
  }

  void _exitScreen() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      context.go(Routes.dashboard);
    }
  }

  bool _stepHasError(int step, Map<String, String> errors) {
    if (step == 0) {
      return const ['weekday', 'place', 'area', 'name', 'phone']
          .any(errors.containsKey);
    }
    if (step == 1) {
      return errors.containsKey('address');
    }
    return false;
  }

  void _syncInputs(NewClientController controller) {
    controller.syncFromInputs(
      name: _nameController.text,
      phone: _phoneController.text,
      alternatePhone: _alternatePhoneController.text,
      address: _addressController.text,
      landmark: _landmarkController.text,
      notes: _notesController.text,
    );
    controller.setYearsAtAddress(
      int.tryParse(_yearsAtAddressController.text.trim()),
    );
  }

  void _handleValidationFailure(
    Map<String, String> formErrors,
    AppColors colors,
  ) {
    int? targetStep;
    if (_stepHasError(0, formErrors)) {
      targetStep = 0;
    } else if (_stepHasError(1, formErrors)) {
      targetStep = 1;
    }

    if (targetStep != null && targetStep != _currentStep) {
      setState(() => _currentStep = targetStep!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });

    final message = formErrors['submit'] ??
        (formErrors.values.isNotEmpty
            ? formErrors.values.first
            : 'Please fill all required fields correctly');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: colors.destructive,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _nextStep(
    NewClientController controller,
    NewClientFormState formState,
    AppColors colors,
  ) {
    _syncInputs(controller);
    if (_currentStep < 2) {
      setState(() => _currentStep++);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final formState = ref.watch(newClientControllerProvider);
    final controller = ref.read(newClientControllerProvider.notifier);
    const stepTitles = [
      'Route & Identity',
      'Location & Residence',
      'Nominees & Proofs',
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentStep > 0) {
          setState(() => _currentStep--);
          return;
        }
        _handleBack();
      },
      child: AppScaffold(
        blendHeader: true,
        showSyncIndicator: false,
        appBarLeading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              _handleBack();
            }
          },
        ),
        title: Text(widget.customer != null ? 'Edit Client' : 'New Client'),
        body: Column(
          children: [
            // Stepper Progress Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Step ${_currentStep + 1} of 3 · ${stepTitles[_currentStep]}',
                        style: AppTypography.labelMedium.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          for (int i = 0; i < 3; i++)
                            GestureDetector(
                              onTap: () {
                                _syncInputs(controller);
                                setState(() => _currentStep = i);
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (mounted && _scrollController.hasClients) {
                                    _scrollController.jumpTo(0);
                                  }
                                });
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 4, horizontal: 2),
                                child: AnimatedContainer(
                                  duration: AppMotion.resolve(
                                      context, AppMotion.standard),
                                  curve: AppMotion.enter,
                                  width: i == _currentStep ? 20 : 8,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _stepHasError(i, formState.errors)
                                        ? colors.destructive
                                        : (i <= _currentStep
                                            ? colors.primary
                                            : colors.muted),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const ClampingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DirectionalSlideSwitcher(
                        index: _currentStep,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_currentStep == 0) ...[
                              ClientRouteSection(
                                state: formState,
                                controller: controller,
                                onAddPlace: _showAddPlaceSheet,
                                onAddArea: _showAddAreaSheet,
                                onEditPlace: _showEditPlaceDialog,
                                onDeletePlace: _showDeletePlaceDialog,
                                onEditArea: _showEditAreaDialog,
                                onDeleteArea: _showDeleteAreaDialog,
                                colors: colors,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                            ],
                            _CustomerDetailsSection(
                              currentStep: _currentStep,
                              state: formState,
                              nameController: _nameController,
                              phoneController: _phoneController,
                              alternatePhoneController:
                                  _alternatePhoneController,
                              yearsAtAddressController:
                                  _yearsAtAddressController,
                              addressController: _addressController,
                              landmarkController: _landmarkController,
                              notesController: _notesController,
                              controller: controller,
                              colors: colors,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      if (_currentStep < 2)
                        Row(
                          children: [
                            if (_currentStep > 0) ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _currentStep--),
                                  child: const Text('Back'),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                            ],
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                onPressed: () =>
                                    _nextStep(controller, formState, colors),
                                child: const Text('Next Step'),
                              ),
                            ),
                          ],
                        )
                      else
                        // Action Buttons on Step 3
                _ActionButtons(
                  isLoading: formState.isLoading || _isSubmitting,
                  isEditing: widget.customer != null,
                  onCreateAndSale: () async {
                    if (_isSubmitting) return;
                    setState(() => _isSubmitting = true);
                    try {
                      controller.syncFromInputs(
                        name: _nameController.text,
                        phone: _phoneController.text,
                        alternatePhone: _alternatePhoneController.text,
                        address: _addressController.text,
                        landmark: _landmarkController.text,
                        notes: _notesController.text,
                      );
                      controller.setYearsAtAddress(
                        int.tryParse(_yearsAtAddressController.text.trim()),
                      );
                      final customer = await controller.createAndSale();
                      if (customer == null) {
                        if (!context.mounted) return;
                        final formErrors =
                            ref.read(newClientControllerProvider).errors;
                        _handleValidationFailure(formErrors, colors);
                        return;
                      }
                      if (!context.mounted) return;

                      // Capture ref dependencies before showing snackbar
                      final repository = ref.read(customerRepositoryProvider);
                      final notifier =
                          ref.read(newClientControllerProvider.notifier);

                      // Show snackbar
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Customer added · UNDO'),
                          action: SnackBarAction(
                            label: 'UNDO',
                            onPressed: () async {
                              await repository.undoCustomer(customer.id);
                              notifier.resetForm();
                            },
                          ),
                          duration: const Duration(seconds: 3),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      // Navigate to sale screen
                      context.go('${Routes.sale(
                        formState.selectedWeekday,
                        formState.placeId,
                        formState.areaId,
                        customer.id,
                      )}?source=create');
                    } finally {
                      if (mounted) {
                        setState(() => _isSubmitting = false);
                      }
                    }
                  },
                  onCreateOnly: () async {
                    if (_isSubmitting) return;
                    setState(() => _isSubmitting = true);
                    try {
                      controller.syncFromInputs(
                        name: _nameController.text,
                        phone: _phoneController.text,
                        alternatePhone: _alternatePhoneController.text,
                        address: _addressController.text,
                        landmark: _landmarkController.text,
                        notes: _notesController.text,
                      );
                      controller.setYearsAtAddress(
                        int.tryParse(_yearsAtAddressController.text.trim()),
                      );
                      final customer = await controller.createOnly();
                      if (customer == null) {
                        if (!context.mounted) return;
                        final formErrors =
                            ref.read(newClientControllerProvider).errors;
                        _handleValidationFailure(formErrors, colors);
                        return;
                      }
                      if (!context.mounted) return;

                      if (widget.customer != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Customer details updated successfully'),
                            duration: Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                        return;
                      }

                      // Capture ref dependencies before showing snackbar
                      final repository = ref.read(customerRepositoryProvider);
                      final notifier =
                          ref.read(newClientControllerProvider.notifier);

                      // Show snackbar
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Customer added · UNDO'),
                          action: SnackBarAction(
                            label: 'UNDO',
                            onPressed: () async {
                              await repository.undoCustomer(customer.id);
                              notifier.resetForm();
                            },
                          ),
                          duration: const Duration(seconds: 3),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      // Navigate to customer detail
                      context.go(Routes.customer(
                        formState.selectedWeekday,
                        formState.placeId,
                        formState.areaId,
                        customer.id,
                      ));
                    } finally {
                      if (mounted) {
                        setState(() => _isSubmitting = false);
                      }
                    }
                  },
                  colors: colors,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
      ],
      ),
    ),
  );
  }
}

// ─── Route Section ───────────────────────────────────────
class _CustomerDetailsSection extends StatelessWidget {
  const _CustomerDetailsSection({
    required this.currentStep,
    required this.state,
    required this.nameController,
    required this.phoneController,
    required this.alternatePhoneController,
    required this.yearsAtAddressController,
    required this.addressController,
    required this.landmarkController,
    required this.notesController,
    required this.controller,
    required this.colors,
  });

  final int currentStep;

  final NewClientFormState state;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController alternatePhoneController;
  final TextEditingController yearsAtAddressController;
  final TextEditingController addressController;
  final TextEditingController landmarkController;
  final TextEditingController notesController;
  final NewClientController controller;
  final AppColors colors;

  void _showPhotoPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      builder: (BuildContext bc) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.photo_camera, color: colors.primary),
                title: const Text('Take Photo'),
                onTap: () async {
                  Navigator.pop(bc);
                  final picker = ImagePicker();
                  final XFile? image = await picker.pickImage(
                    source: ImageSource.camera,
                    imageQuality: 85,
                  );
                  if (image != null) {
                    controller.setProfileUrl(image.path);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library, color: colors.primary),
                title: const Text('Choose from Gallery'),
                onTap: () async {
                  Navigator.pop(bc);
                  final picker = ImagePicker();
                  final XFile? image = await picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 85,
                  );
                  if (image != null) {
                    controller.setProfileUrl(image.path);
                  }
                },
              ),
              if (state.profileUrl != null && state.profileUrl!.isNotEmpty)
                ListTile(
                  leading: Icon(Icons.delete, color: colors.danger),
                  title: Text('Remove Photo', style: TextStyle(color: colors.danger)),
                  onTap: () {
                    Navigator.pop(bc);
                    controller.setProfileUrl(null);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (currentStep == 0) ...[
              Text(
                'Customer Details',
                style: AppTypography.labelLarge.copyWith(
                  color: colors.foreground,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

            // Profile Photo Uploader
            Center(
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () => _showPhotoPicker(context),
                    child: CircleAvatar(
                      radius: 50,
                      // ignore: deprecated_member_use
                      backgroundColor: colors.primary.withOpacity(0.1),
                      backgroundImage: state.profileUrl != null && state.profileUrl!.isNotEmpty
                          ? (state.profileUrl!.startsWith('http')
                              ? NetworkImage(state.profileUrl!)
                              : FileImage(File(state.profileUrl!)) as ImageProvider)
                          : null,
                      child: state.profileUrl == null || state.profileUrl!.isEmpty
                          ? Icon(Icons.person, size: 50, color: colors.primary)
                          : null,
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => _showPhotoPicker(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Full Name
            _buildTextField(
              label: 'Full name *',
              controller: nameController,
              onChanged: controller.setName,
              errorText: state.errors['name'],
              hintText: 'e.g., Lakshmi Priya',
              maxLength: 80,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.md),

            // Phone | Alternate Phone in row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTextField(
                    label: 'Phone *',
                    controller: phoneController,
                    onChanged: controller.setPhone,
                    errorText: state.errors['phone'],
                    hintText: 'e.g., 98765 43210',
                    keyboardType: TextInputType.phone,
                    maxLength: 14,
                    colors: colors,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _buildTextField(
                    label: 'Alternate phone',
                    controller: alternatePhoneController,
                    onChanged: controller.setAlternatePhone,
                    hintText: '(optional)',
                    keyboardType: TextInputType.phone,
                    maxLength: 14,
                    colors: colors,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ],
            if (currentStep == 1) ...[
            // Location block
            ClientLocationSection(
              location: state.location,
              controller: controller,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.md),

            // Address (with Autofill check button in header)
            _buildTextField(
              label: 'Address *',
              controller: addressController,
              onChanged: controller.setAddress,
              errorText: state.errors['address'],
              hintText: 'Full address (≤240 chars)',
              maxLines: 3,
              maxLength: 240,
              colors: colors,
              trailingLabelAction: (state.location != null &&
                      state.location!.label != null &&
                      state.location!.label!.isNotEmpty)
                  ? TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(Icons.autorenew,
                          size: 14, color: colors.primary),
                      label: Text(
                        'Autofill from Map',
                        style: AppTypography.bodySmall.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      onPressed: () {
                        addressController.text = state.location!.label ?? '';
                        controller.setAddress(state.location!.label ?? '');
                      },
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),

            // Landmark
            _buildTextField(
              label: 'Landmark',
              controller: landmarkController,
              onChanged: controller.setLandmark,
              hintText: 'e.g., Near Ganesha Temple',
              maxLength: 120,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.md),

            NewClientResidenceSection(
              state: state,
              yearsController: yearsAtAddressController,
              controller: controller,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.md),
            ],
            if (currentStep == 2) ...[
            // Nominees block
            ClientNomineesSection(
              nominees: state.nominees,
              controller: controller,
              colors: colors,
              currentPhone: phoneController.text,
              currentAlternatePhone: alternatePhoneController.text,
            ),
            const SizedBox(height: AppSpacing.md),

            // ID Proofs block
            ClientIdProofsSection(
              idProofs: state.idProofs,
              controller: controller,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.md),

            // Remarks/Notes at the end
            _buildTextField(
              label: 'Remarks',
              controller: notesController,
              onChanged: controller.setNotes,
              hintText: 'Enter any remarks...',
              maxLines: 3,
              maxLength: 500,
              colors: colors,
            ),
            const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required Function(String) onChanged,
    String? errorText,
    String? hintText,
    int maxLength = 1024,
    int maxLines = 1,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    required AppColors colors,
    Widget? trailingLabelAction,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style:
                    AppTypography.labelSmall.copyWith(color: colors.mutedFg)),
            if (trailingLabelAction != null) trailingLabelAction,
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: controller,
          onChanged: onChanged,
          maxLength: maxLength,
          maxLines: maxLines,
          obscureText: obscureText,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hintText,
            errorText: errorText,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
        ),
      ],
    );
  }
}

// ─── Action Buttons ─────────────────────────────────────
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.isLoading,
    required this.onCreateAndSale,
    required this.onCreateOnly,
    required this.colors,
    this.isEditing = false,
  });

  final bool isLoading;
  final VoidCallback onCreateAndSale;
  final VoidCallback onCreateOnly;
  final AppColors colors;
  final bool isEditing;

  @override
  Widget build(BuildContext context) {
    if (isEditing) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: isLoading ? null : onCreateOnly,
          child: isLoading
              ? const WaveDotLoader(color: Colors.white, dotSize: 6, spacing: 4)
              : const Text('Save changes'),
        ),
      );
    }
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isLoading ? null : onCreateAndSale,
            child: isLoading
                ? const WaveDotLoader(color: Colors.white, dotSize: 6, spacing: 4)
                : const Text('Create & start sale'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: isLoading ? null : onCreateOnly,
            child: const Text('Create only'),
          ),
        ),
      ],
    );
  }
}

// ─── Add Place Sheet ─────────────────────────────────────
