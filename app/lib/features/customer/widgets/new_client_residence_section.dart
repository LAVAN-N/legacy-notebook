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
        // Own vs Rented + Years at Address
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
                    style: AppTypography.labelMedium.copyWith(
                      color: colors.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Own'),
                          selected: state.residenceType == 'OWN',
                          onSelected: (selected) {
                            controller.setResidenceType(selected ? 'OWN' : null);
                          },
                          selectedColor: colors.primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: state.residenceType == 'OWN'
                                ? colors.primary
                                : colors.foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Rented'),
                          selected: state.residenceType == 'RENTED',
                          onSelected: (selected) {
                            controller.setResidenceType(selected ? 'RENTED' : null);
                          },
                          selectedColor: colors.primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: state.residenceType == 'RENTED'
                                ? colors.primary
                                : colors.foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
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
                    style: AppTypography.labelMedium.copyWith(
                      color: colors.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                      fillColor: colors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Place Photos (up to 5)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.home_work_outlined,
                          size: 18, color: colors.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Place Photos ($photoCount/5)',
                        style: AppTypography.labelLarge.copyWith(
                          color: colors.foreground,
                          fontWeight: FontWeight.bold,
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
          ),
        ),
      ],
    );
  }
}
