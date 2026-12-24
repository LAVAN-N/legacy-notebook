import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// Preview screen to include or reject captured place photos before saving.
class PlacePhotoPreviewScreen extends StatefulWidget {
  const PlacePhotoPreviewScreen({
    super.key,
    required this.photoPaths,
    required this.maxPhotos,
  });

  final List<String> photoPaths;
  final int maxPhotos;

  @override
  State<PlacePhotoPreviewScreen> createState() =>
      _PlacePhotoPreviewScreenState();
}

class _PlacePhotoPreviewScreenState extends State<PlacePhotoPreviewScreen> {
  late List<bool> _included;

  @override
  void initState() {
    super.initState();
    _included = List<bool>.filled(widget.photoPaths.length, true);
  }

  int get _includedCount => _included.where((v) => v).length;

  void _confirm() {
    final result = <String>[
      for (int i = 0; i < widget.photoPaths.length; i++)
        if (_included[i]) widget.photoPaths[i],
    ];
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          'Review Place Photos ($_includedCount/${widget.photoPaths.length})',
          style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      body: widget.photoPaths.isEmpty
          ? Center(
              child: Text(
                'No photos captured.',
                style: AppTypography.bodyMedium.copyWith(color: colors.mutedFg),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(AppSpacing.lg),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.78,
              ),
              itemCount: widget.photoPaths.length,
              itemBuilder: (context, index) {
                final path = widget.photoPaths[index];
                final isIncluded = _included[index];

                return Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isIncluded
                          ? colors.primary
                          : colors.danger.withValues(alpha: 0.5),
                      width: isIncluded ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadius.md - 1),
                              ),
                              child: Opacity(
                                opacity: isIncluded ? 1.0 : 0.35,
                                child: path.startsWith('http')
                                    ? CachedNetworkImage(
                                        imageUrl: path,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 500,
                                        maxWidthDiskCache: 800,
                                      )
                                    : Image.file(
                                        File(path),
                                        fit: BoxFit.cover,
                                        cacheWidth: 500,
                                      ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '#${index + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  setState(() => _included[index] = !isIncluded);
                                },
                                icon: Icon(
                                  isIncluded ? Icons.close : Icons.check,
                                  size: 14,
                                ),
                                label: Text(
                                  isIncluded ? 'Reject' : 'Include',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      isIncluded ? colors.danger : colors.success,
                                  side: BorderSide(
                                    color: isIncluded
                                        ? colors.danger.withValues(alpha: 0.5)
                                        : colors.success.withValues(alpha: 0.5),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FilledButton.icon(
            onPressed: _confirm,
            icon: const Icon(Icons.check_circle),
            label: Text('Use $_includedCount Photo${_includedCount == 1 ? '' : 's'}'),
          ),
        ),
      ),
    );
  }
}
