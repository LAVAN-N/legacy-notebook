import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Resolves a product image path/URL into a memory-bounded [ImageProvider].
/// Returns `null` when [imageUrl] is empty or points to a missing local file.
ImageProvider? resolveProductImageProvider(
  String? imageUrl, {
  int cacheWidth = 400,
}) {
  if (imageUrl == null || imageUrl.isEmpty) return null;

  final ImageProvider base;
  if (imageUrl.startsWith('assets/')) {
    base = AssetImage(imageUrl);
  } else if (imageUrl.startsWith('http')) {
    base = CachedNetworkImageProvider(imageUrl);
  } else {
    final file = File(imageUrl);
    if (!file.existsSync()) return null;
    base = FileImage(file);
  }

  return ResizeImage.resizeIfNeeded(cacheWidth, null, base);
}

/// Resolves a product image into a [DecorationImage] with safe error handling.
DecorationImage? resolveProductDecorationImage(
  String? imageUrl, {
  int cacheWidth = 400,
  BoxFit fit = BoxFit.cover,
}) {
  final provider = resolveProductImageProvider(imageUrl, cacheWidth: cacheWidth);
  if (provider == null) return null;
  return DecorationImage(
    image: provider,
    fit: fit,
    onError: (_, __) {},
  );
}
