import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

class PhotoCropDialog extends StatefulWidget {
  final String imagePath;
  final double cropAspectRatio;

  const PhotoCropDialog({
    super.key,
    required this.imagePath,
    this.cropAspectRatio = 16 / 9,
  });

  @override
  State<PhotoCropDialog> createState() => _PhotoCropDialogState();
}

class _PhotoCropDialogState extends State<PhotoCropDialog> {
  final TransformationController _transformationController = TransformationController();
  bool _isCropping = false;
  int? _imageWidth;
  int? _imageHeight;
  Size? _viewportSize;
  Offset? _viewportOffset;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_handleTransformationChanged);
    _loadImageDimensions();
  }

  @override
  void dispose() {
    _transformationController.removeListener(_handleTransformationChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _loadImageDimensions() async {
    try {
      String cleanPath = widget.imagePath;
      if (cleanPath.startsWith('file://')) {
        cleanPath = Uri.parse(cleanPath).toFilePath();
      }
      final bytes = await File(cleanPath).readAsBytes();
      final ui.Codec codec = await ui.instantiateImageCodec(bytes);
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _imageWidth = frameInfo.image.width;
          _imageHeight = frameInfo.image.height;
        });
        _handleTransformationChanged();
      }
    } catch (e) {
      debugPrint('Error loading image dimensions: $e');
    }
  }

  void _handleTransformationChanged() {
    if (_imageWidth == null || _imageHeight == null) return;

    final matrix = _transformationController.value;
    final double scale = matrix.getMaxScaleOnAxis();
    double tx = matrix.entry(0, 3);
    double ty = matrix.entry(1, 3);

    final size = _viewportSize ?? MediaQuery.of(context).size;
    final double r = _imageWidth! / _imageHeight!;
    final double R = size.width / size.height;

    double wImg, hImg;
    if (r > R) {
      wImg = size.width;
      hImg = size.width / r;
    } else {
      hImg = size.height;
      wImg = size.height * r;
    }

    final double leftImg = (size.width - wImg) / 2;
    final double topImg = (size.height - hImg) / 2;

    final double cropWidth;
    final double cropHeight;
    if (widget.cropAspectRatio >= 1.0) {
      cropWidth = (size.width - 32).clamp(240.0, 360.0);
      cropHeight = cropWidth / widget.cropAspectRatio;
    } else {
      cropHeight = (size.height * 0.55).clamp(280.0, 480.0);
      cropWidth = cropHeight * widget.cropAspectRatio;
    }
    final double leftCrop = (size.width - cropWidth) / 2;
    final double topCrop = (size.height - cropHeight) / 2;
    final double rightCrop = leftCrop + cropWidth;
    final double bottomCrop = topCrop + cropHeight;

    final double minScaleX = cropWidth / wImg;
    final double minScaleY = cropHeight / hImg;
    final double minScale = minScaleX > minScaleY ? minScaleX : minScaleY;

    double newScale = scale;
    if (scale < minScale) {
      newScale = minScale;
    }

    final double maxTx = leftCrop - leftImg * newScale;
    final double minTx = rightCrop - (leftImg + wImg) * newScale;

    final double maxTy = topCrop - topImg * newScale;
    final double minTy = bottomCrop - (topImg + hImg) * newScale;

    double newTx = tx;
    double newTy = ty;

    if (minTx <= maxTx) {
      newTx = tx.clamp(minTx, maxTx);
    } else {
      newTx = (minTx + maxTx) / 2;
    }

    if (minTy <= maxTy) {
      newTy = ty.clamp(minTy, maxTy);
    } else {
      newTy = (minTy + maxTy) / 2;
    }

    if (newScale != scale || newTx != tx || newTy != ty) {
      final newMatrix = Matrix4.identity()
        ..setEntry(0, 0, newScale)
        ..setEntry(1, 1, newScale)
        ..setEntry(0, 3, newTx)
        ..setEntry(1, 3, newTy);

      _transformationController.removeListener(_handleTransformationChanged);
      _transformationController.value = newMatrix;
      _transformationController.addListener(_handleTransformationChanged);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Crop Product Photo', style: AppTypography.titleMedium.copyWith(color: Colors.white)),
        actions: [
          IconButton(
            icon: Icon(Icons.check, color: context.colors.success),
            onPressed: _isCropping
                ? null
                : () async {
                    setState(() {
                      _isCropping = true;
                    });
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final size = _viewportSize ?? MediaQuery.of(context).size;
                      final double cropWidth;
                      final double cropHeight;
                      if (widget.cropAspectRatio >= 1.0) {
                        cropWidth = (size.width - 32).clamp(240.0, 360.0);
                        cropHeight = cropWidth / widget.cropAspectRatio;
                      } else {
                        cropHeight = (size.height * 0.55).clamp(280.0, 480.0);
                        cropWidth = cropHeight * widget.cropAspectRatio;
                      }
                      final currentCropSize = Size(cropWidth, cropHeight);
                      final offset = _viewportOffset ?? Offset(
                        (size.width - cropWidth) / 2,
                        (size.height - cropHeight) / 2,
                      );
                      final croppedPath = await cropImage(
                        imagePath: widget.imagePath,
                        transform: _transformationController.value,
                        imageSize: size,
                        viewportSize: currentCropSize,
                        viewportOffset: offset,
                      );
                      if (mounted) {
                        navigator.pop(croppedPath);
                      }
                    } catch (e) {
                      if (mounted) {
                        setState(() {
                          _isCropping = false;
                        });
                        messenger.showSnackBar(
                          SnackBar(content: Text('Error cropping image: $e')),
                        );
                      }
                    }
                  },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportWidth = constraints.maxWidth;
          final viewportHeight = constraints.maxHeight;
          final double currentCropWidth;
          final double currentCropHeight;
          if (widget.cropAspectRatio >= 1.0) {
            currentCropWidth = (viewportWidth - 32).clamp(240.0, 360.0);
            currentCropHeight = currentCropWidth / widget.cropAspectRatio;
          } else {
            currentCropHeight = (viewportHeight * 0.55).clamp(280.0, 480.0);
            currentCropWidth = currentCropHeight * widget.cropAspectRatio;
          }
          final currentCropSize = Size(currentCropWidth, currentCropHeight);
          final currentViewportOffset = Offset(
            (viewportWidth - currentCropWidth) / 2,
            (viewportHeight - currentCropHeight) / 2,
          );

          _viewportSize = Size(viewportWidth, viewportHeight);
          _viewportOffset = currentViewportOffset;

          return Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: 0.5,
                  maxScale: 4.0,
                  boundaryMargin: const EdgeInsets.all(300),
                  child: SizedBox(
                    width: viewportWidth,
                    height: viewportHeight,
                    child: Image.file(
                      File(widget.imagePath.startsWith('file://')
                          ? Uri.parse(widget.imagePath).toFilePath()
                          : widget.imagePath),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: CutoutPainter(
                      cutoutRect: Rect.fromLTWH(
                        currentViewportOffset.dx,
                        currentViewportOffset.dy,
                        currentCropSize.width,
                        currentCropSize.height,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 40,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Pinch to zoom · Drag to pan',
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ),
              if (_isCropping)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(context.colors.success),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class CutoutPainter extends CustomPainter {
  final Rect cutoutRect;
  CutoutPainter({required this.cutoutRect});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.7);
    final backgroundPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutRRect = RRect.fromRectAndRadius(cutoutRect, const Radius.circular(12));
    final cutoutPath = Path()..addRRect(cutoutRRect);
    final finalPath = Path.combine(PathOperation.difference, backgroundPath, cutoutPath);
    canvas.drawPath(finalPath, paint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(cutoutRRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Future<String> cropImage({
  required String imagePath,
  required Matrix4 transform,
  required Size imageSize,
  required Size viewportSize,
  required Offset viewportOffset,
}) async {
  String cleanPath = imagePath;
  if (cleanPath.startsWith('file://')) {
    cleanPath = Uri.parse(cleanPath).toFilePath();
  }
  final bytes = await File(cleanPath).readAsBytes();
  final ui.Codec codec = await ui.instantiateImageCodec(bytes);
  final ui.FrameInfo frameInfo = await codec.getNextFrame();
  final ui.Image image = frameInfo.image;

  const double exportScale = 2.0;
  final outWidth = (viewportSize.width * exportScale).toInt();
  final outHeight = (viewportSize.height * exportScale).toInt();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, outWidth.toDouble(), outHeight.toDouble()),
  );

  canvas.scale(exportScale, exportScale);
  canvas.translate(-viewportOffset.dx, -viewportOffset.dy);
  canvas.transform(transform.storage);

  paintImage(
    canvas: canvas,
    rect: Rect.fromLTWH(0, 0, imageSize.width, imageSize.height),
    image: image,
    fit: BoxFit.contain,
  );

  final picture = recorder.endRecording();
  final croppedImage = await picture.toImage(outWidth, outHeight);

  final byteData = await croppedImage.toByteData(format: ui.ImageByteFormat.png);
  final croppedBytes = byteData!.buffer.asUint8List();

  final tempDir = Directory.systemTemp;
  final croppedPath =
      '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.png';
  await File(croppedPath).writeAsBytes(croppedBytes);

  return croppedPath;
}

