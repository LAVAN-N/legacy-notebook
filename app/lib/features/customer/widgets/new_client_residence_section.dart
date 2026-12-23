import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../new_client_controller.dart';
import 'place_photo_capture_screen.dart';
import 'place_photo_preview_screen.dart';

/// Residence stability (Own vs Rented + Years at address) and Place Photos (up to 5)
/// section rendered after Address/Landmark in the New Client form.
class NewClientResidenceSection extends StatelessWidget {
  const NewClientResidenceSection({
    super.key,
    required this.state,
    required this.yearsController,
    required this.controller,
    required this.colors,
  });

  final NewClientFormState state;
  final TextEditingController yearsController;
  final NewClientController controller;
  final AppColors colors;

  Future<void> _openCaptureFlow(BuildContext context) async {
    final cameras = await availableCameras();
    if (!context.mounted) return;
    final result = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => PlacePhotoCaptureScreen(
          cameras: cameras,
          initialPhotos: state.placePhotos,
          maxPhotos: 5,
        ),
      ),
    );
    if (result != null) {
      controller.setPlacePhotos(result);
    }
  }

  Future<void> _openPreview(BuildContext context) async {
    final result = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => PlacePhotoPreviewScreen(
          photoPaths: state.placePhotos,
          maxPhotos: 5,
        ),
      ),
    );
    if (result != null) {
      controller.setPlacePhotos(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoCount = state.placePhotos.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Own vs Rented + Years at Address (aligned row with matching input styling)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'House Type',
                    style: AppTypography.labelSmall.copyWith(
                      color: colors.mutedFg,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _ResidenceSegmentedControl(
                    value: state.residenceType,
                    onChanged: controller.setResidenceType,
                    colors: colors,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Years Here',
                    style: AppTypography.labelSmall.copyWith(
                      color: colors.mutedFg,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: yearsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    onChanged: (v) {
                      controller.setYearsAtAddress(int.tryParse(v));
                    },
                    decoration: InputDecoration(
                      hintText: 'e.g., 5',
                      isDense: true,
                      filled: true,
                      fillColor: colors.muted,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide(color: colors.primary, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const Divider(),
        const SizedBox(height: AppSpacing.md),

        // Place Photos (flat inside parent Card — no nested-box clutter)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.home_work_outlined, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  'Place Photos ($photoCount/5)',
                  style: AppTypography.titleSmall.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (photoCount > 0)
              TextButton(
                onPressed: () => _openPreview(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Review'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Capture house/shop front & street view to help locate client.',
          style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
        ),
        if (photoCount > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photoCount,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final p = state.placePhotos[idx];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: p.startsWith('http')
                          ? Image.network(p,
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                              cacheWidth: 200)
                          : Image.file(File(p),
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                              cacheWidth: 200),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () => controller.removePlacePhotoAt(idx),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: photoCount < 5 ? () => _openCaptureFlow(context) : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: Text(
              photoCount == 0
                  ? 'Capture Place Photos (up to 5)'
                  : (photoCount < 5
                      ? 'Add More Photos ($photoCount/5)'
                      : 'Maximum 5 Photos Added'),
            ),
          ),
        ),
      ],
    );
  }
}

class _ResidenceSegmentedControl extends StatelessWidget {
  const _ResidenceSegmentedControl({
    required this.value,
    required this.onChanged,
    required this.colors,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentOption(
              label: 'Own',
              icon: Icons.home_rounded,
              selected: value == 'OWN',
              onTap: () => onChanged(value == 'OWN' ? null : 'OWN'),
              colors: colors,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentOption(
              label: 'Rented',
              icon: Icons.apartment_rounded,
              selected: value == 'RENTED',
              onTap: () => onChanged(value == 'RENTED' ? null : 'RENTED'),
              colors: colors,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.colors,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
            color: selected
                ? colors.primary.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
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
            const SizedBox(width: 5),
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
    );
  }
}
