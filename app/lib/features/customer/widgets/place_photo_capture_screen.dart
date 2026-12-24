import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import 'place_photo_preview_screen.dart';

/// Sequential camera screen to capture up to [maxPhotos] place photos in a row,
/// followed by [PlacePhotoPreviewScreen] to include or reject each photo.
class PlacePhotoCaptureScreen extends StatefulWidget {
  const PlacePhotoCaptureScreen({
    super.key,
    required this.cameras,
    this.initialPhotos = const [],
    this.maxPhotos = 5,
  });

  final List<CameraDescription> cameras;
  final List<String> initialPhotos;
  final int maxPhotos;

  @override
  State<PlacePhotoCaptureScreen> createState() =>
      _PlacePhotoCaptureScreenState();
}

class _PlacePhotoCaptureScreenState extends State<PlacePhotoCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _isCapturing = false;
  String? _errorMessage;
  late final List<String> _capturedPaths;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capturedPaths = List<String>.from(widget.initialPhotos);
    _initCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cameraController = _controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      cameraController.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() {
        _isInitializing = false;
        _errorMessage = 'No camera available on this device.';
      });
      return;
    }

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    final backIdx = widget.cameras.indexWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
    );
    final selected = widget.cameras[backIdx != -1 ? backIdx : 0];
    final controller = CameraController(
      selected,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isInitializing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = 'Could not start camera: $e';
        });
      }
    }
  }

  Future<void> _captureNext() async {
    final controller = _controller;
    if (_isCapturing ||
        controller == null ||
        !controller.value.isInitialized ||
        _capturedPaths.length >= widget.maxPhotos) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final file = await controller.takePicture();
      if (!mounted) return;
      setState(() {
        _capturedPaths.add(file.path);
      });
      if (_capturedPaths.length >= widget.maxPhotos) {
        await _openPreview();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Capture failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_capturedPaths.length >= widget.maxPhotos) return;
    final picker = ImagePicker();
    final remaining = widget.maxPhotos - _capturedPaths.length;
    final files = await picker.pickMultiImage(
      imageQuality: 75,
      maxWidth: 1280,
      limit: remaining,
    );
    if (!mounted || files.isEmpty) return;
    setState(() {
      for (final f in files) {
        if (_capturedPaths.length < widget.maxPhotos) {
          _capturedPaths.add(f.path);
        }
      }
    });
  }

  Future<void> _openPreview() async {
    final reviewed = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => PlacePhotoPreviewScreen(
          photoPaths: List<String>.from(_capturedPaths),
          maxPhotos: widget.maxPhotos,
        ),
      ),
    );
    if (reviewed != null && mounted) {
      Navigator.of(context).pop(reviewed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final canCaptureMore = _capturedPaths.length < widget.maxPhotos;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          'Place Photos (${_capturedPaths.length}/${widget.maxPhotos})',
          style: AppTypography.titleMedium.copyWith(color: Colors.white),
        ),
        actions: [
          if (_capturedPaths.isNotEmpty)
            TextButton(
              onPressed: _openPreview,
              child: Text(
                'Review (${_capturedPaths.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isInitializing
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null || _controller == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Text(
                            _errorMessage ?? 'Camera unavailable',
                            style: const TextStyle(color: Colors.white70),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : Center(child: CameraPreview(_controller!)),
          ),
          if (_capturedPaths.isNotEmpty)
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 8),
                itemCount: _capturedPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final p = _capturedPaths[idx];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: p.startsWith('http')
                        ? CachedNetworkImage(
                            imageUrl: p,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            memCacheWidth: 150,
                            maxWidthDiskCache: 300,
                          )
                        : Image.file(File(p), width: 52, height: 52, fit: BoxFit.cover, cacheWidth: 150),
                  );
                },
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: canCaptureMore ? _pickFromGallery : null,
                    icon: const Icon(Icons.photo_library,
                        color: Colors.white, size: 28),
                    tooltip: 'Pick from gallery',
                  ),
                  GestureDetector(
                    onTap: canCaptureMore && !_isCapturing ? _captureNext : null,
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        color: canCaptureMore
                            ? colors.primary
                            : Colors.grey.shade700,
                      ),
                      child: _isCapturing
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.camera_alt,
                              color: Colors.white, size: 28),
                    ),
                  ),
                  TextButton(
                    onPressed: _capturedPaths.isNotEmpty ? _openPreview : null,
                    child: const Text(
                      'Next',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
