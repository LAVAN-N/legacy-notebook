import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/compact_dropdown_form_field.dart';
import '../../../data/mock/mock_data.dart';
import '../../../data/providers.dart';
import '../../../data/models/product.dart';
import '../../../data/models/category.dart';
import 'category_form_dialog.dart';
import 'photo_crop_dialog.dart';
import 'product_camera_screen.dart';
import 'segmented_sku_field.dart';

void showAddProductSheet(BuildContext context, {String? initialCategoryId}) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => ProductFormSheet(initialCategoryId: initialCategoryId),
  );
}

void showEditProductSheet(BuildContext context, Product product) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => ProductFormSheet(product: product),
  );
}

/// Unified Add / Edit Product form sheet (merges former `_AddProductSheet`
/// and `_EditProductSheet`).
class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({super.key, this.initialCategoryId, this.product});

  final String? initialCategoryId;
  final Product? product;

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  bool get _isEditing => widget.product != null;
  final _formKey = GlobalKey<FormState>();
  String? _selectedCategoryId;
  String? _imagePath;
  String? _imagePath2;
  String? _selectedBrand;
  List<String> _brands = [];
  
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  late final TextEditingController _skuController;
  late final TextEditingController _mrpController;
  late final TextEditingController _costPriceController;
  late final TextEditingController _sellingPriceController;
  late final TextEditingController _stockController;
  late final TextEditingController _minStockController;
  late final TextEditingController _mfgDateController;
  late final TextEditingController _warrantyController;
  late final TextEditingController _descriptionController;
  double _markupPercent = 25.0;
  bool _isSubmitting = false;

  bool get _isDirty {
    final p = widget.product;
    if (p != null) {
      return _nameController.text != p.name ||
          _brandController.text != p.brand ||
          _skuController.text != p.sku ||
          _mrpController.text != (p.mrp / 100).toString() ||
          _costPriceController.text != (p.costPrice / 100).toString() ||
          _sellingPriceController.text != (p.sellingPrice / 100).toString() ||
          _stockController.text != p.stock.toString() ||
          _minStockController.text != p.minimumStock.toString() ||
          _descriptionController.text != (p.description ?? '') ||
          _imagePath != p.imageUrl ||
          _imagePath2 != p.imageUrl2 ||
          _mfgDateController.text != p.mfgDate ||
          _warrantyController.text != p.warranty.toString() ||
          _selectedCategoryId != p.categoryId;
    }
    return _nameController.text.isNotEmpty ||
        _brandController.text.isNotEmpty ||
        _skuController.text.isNotEmpty ||
        _mrpController.text.isNotEmpty ||
        _costPriceController.text.isNotEmpty ||
        _sellingPriceController.text.isNotEmpty ||
        (_stockController.text != '0' && _stockController.text.isNotEmpty) ||
        _descriptionController.text.isNotEmpty ||
        _imagePath != null ||
        _imagePath2 != null ||
        _mfgDateController.text != 'JAN 2026' ||
        (_warrantyController.text != '0' && _warrantyController.text.isNotEmpty);
  }

  void _handleBack() async {
    if (_isDirty) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard Changes'),
          content: Text(_isEditing ? 'Are you sure you want to discard your edits?' : 'Are you sure you want to discard this product?'),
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

      if (shouldDiscard == true && mounted) {
        Navigator.pop(context);
      }
    } else {
      Navigator.pop(context);
    }
  }

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _selectedCategoryId = p?.categoryId ?? widget.initialCategoryId;
    _imagePath = p?.imageUrl;
    _imagePath2 = p?.imageUrl2;
    _nameController = TextEditingController(text: p?.name ?? '');
    _brandController = TextEditingController(text: p?.brand ?? '');
    _skuController = TextEditingController(text: p?.sku ?? '');
    _mrpController = TextEditingController(
      text: p != null ? (p.mrp / 100).toString() : '',
    );
    _costPriceController = TextEditingController(
      text: p != null ? (p.costPrice / 100).toString() : '',
    );
    _sellingPriceController = TextEditingController(
      text: p != null ? (p.sellingPrice / 100).toString() : '',
    );
    _stockController = TextEditingController(text: p?.stock.toString() ?? '0');
    _minStockController = TextEditingController(
      text: p?.minimumStock.toString() ?? '5',
    );
    _mfgDateController = TextEditingController(
      text: (p != null && p.mfgDate.isNotEmpty) ? p.mfgDate : 'JAN 2026',
    );
    _warrantyController = TextEditingController(
      text: (p != null && p.warranty > 0)
          ? (p.warranty % 1 == 0
              ? p.warranty.toInt().toString()
              : p.warranty.toString())
          : '0',
    );
    _descriptionController = TextEditingController(text: p?.description ?? '');
    _selectedBrand = p?.brand;

    if (p != null && p.costPrice > 0) {
      _markupPercent =
          (((p.sellingPrice - p.costPrice) / p.costPrice) * 100).clamp(5.0, 100.0);
    }

    _mrpController.addListener(_onMrpChanged);
    _costPriceController.addListener(_onCostPriceChanged);
    _sellingPriceController.addListener(_onSellingPriceChanged);

    Future.microtask(() async {
      final configRepo = ref.read(configRepositoryProvider);
      final uniqueBrands = await configRepo.getBrands();
      if (mounted) {
        setState(() {
          _brands = uniqueBrands;
          if (_selectedBrand != null && !_brands.contains(_selectedBrand!)) {
            _brands.add(_selectedBrand!);
            _brands.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
          }
        });
      }
    });
  }

  void _showAddBrandDialog(BuildContext context) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final addCtrl = TextEditingController();
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Add Brand', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: addCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Brand Name',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (val) {
            if (val.trim().isNotEmpty) {
              Navigator.pop(context, val.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            onPressed: () {
              if (addCtrl.text.trim().isNotEmpty) {
                Navigator.pop(context, addCtrl.text.trim());
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    
    if (result != null && result.trim().isNotEmpty && mounted) {
      final trimmed = result.trim();
      final configRepo = ref.read(configRepositoryProvider);
      final currentBrands = await configRepo.getBrands();
      final existing = currentBrands.cast<String?>().firstWhere(
        (b) => b?.toLowerCase() == trimmed.toLowerCase(),
        orElse: () => null,
      );
      final finalBrand = existing ?? trimmed;
      if (existing == null) {
        currentBrands.add(finalBrand);
        currentBrands.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        await configRepo.saveBrands(currentBrands);
      }
      setState(() {
        _selectedBrand = finalBrand;
        _brandController.text = finalBrand;
      });
    }
  }

  void _showEditBrandDialog(BuildContext context, String oldBrand) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final editCtrl = TextEditingController(text: oldBrand);
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Edit Brand', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Brand Name',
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
    
    if (result != null && result.isNotEmpty && result != oldBrand && mounted) {
      final configRepo = ref.read(configRepositoryProvider);
      final productRepo = ref.read(productRepositoryProvider);
      final currentBrands = await configRepo.getBrands();
      final idx = currentBrands.indexOf(oldBrand);
      if (idx != -1) {
        currentBrands[idx] = result;
      } else if (!currentBrands.contains(result)) {
        currentBrands.add(result);
      }
      currentBrands.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      await configRepo.saveBrands(currentBrands);
      await productRepo.renameBrand(oldBrand, result);
      if (mounted) {
        setState(() {
          _selectedBrand = result;
          _brandController.text = result;
        });
      }
    }
  }

  void _showDeleteBrandDialog(BuildContext context, String brand) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Delete Brand', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete brand "$brand"?'),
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
      final configRepo = ref.read(configRepositoryProvider);
      final productRepo = ref.read(productRepositoryProvider);
      final currentBrands = await configRepo.getBrands();
      currentBrands.remove(brand);
      await configRepo.saveBrands(currentBrands);
      await productRepo.renameBrand(brand, '');
      if (!context.mounted) return;
      setState(() {
        if (_selectedBrand == brand) {
          _selectedBrand = null;
          _brandController.clear();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Brand deleted successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showEditCategorySheet(BuildContext context, String categoryId) {
    final categoriesAsync = ref.read(categoriesStreamProvider);
    final categories = categoriesAsync.value ?? [];
    final category = categories.cast<Category?>().firstWhere(
      (c) => c?.id == categoryId,
      orElse: () => null,
    );
    if (category == null) return;
    final colors = Theme.of(context).extension<AppColors>()!;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: CategoryFormDialog(
            category: category,
            colors: colors,
            onSave: (updatedCategory) async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(context);
              final configRepo = ref.read(configRepositoryProvider);
              final currentCategories = await configRepo.getCategories();
              final idx = currentCategories.indexWhere((c) => c.id == categoryId);
              if (idx != -1) {
                currentCategories[idx] = updatedCategory;
                await configRepo.saveCategories(currentCategories);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Category "${updatedCategory.name}" updated successfully'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
        );
      },
    );
  }

  void _showDeleteCategoryDialog(BuildContext context, String categoryId) async {
    final categoriesAsync = ref.read(categoriesStreamProvider);
    final categories = categoriesAsync.value ?? [];
    final category = categories.cast<Category?>().firstWhere(
      (c) => c?.id == categoryId,
      orElse: () => null,
    );
    if (category == null) return;
    final colors = Theme.of(context).extension<AppColors>()!;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Delete Category', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete category "${category.name}"?'),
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
      final configRepo = ref.read(configRepositoryProvider);
      final currentCategories = await configRepo.getCategories();
      currentCategories.removeWhere((c) => c.id == categoryId);
      await configRepo.saveCategories(currentCategories);
      if (!context.mounted) return;
      setState(() {
        if (_selectedCategoryId == categoryId) {
          _selectedCategoryId = null;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Category deleted successfully'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  bool _isUpdatingPrice = false;

  void _onMrpChanged() {
    if (_isUpdatingPrice) return;
    _isUpdatingPrice = true;
    final mrp = double.tryParse(_mrpController.text) ?? 0.0;
    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    final selling = double.tryParse(_sellingPriceController.text) ?? 0.0;
    
    if (mrp > 0 && selling > mrp) {
      _sellingPriceController.text = mrp.toStringAsFixed(2);
      if (cost > 0) {
        _markupPercent = (((mrp - cost) / cost) * 100).clamp(5.0, 100.0);
      }
    }
    _isUpdatingPrice = false;
    setState(() {});
  }

  void _onCostPriceChanged() {
    if (_isUpdatingPrice) return;
    _isUpdatingPrice = true;
    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    final mrp = double.tryParse(_mrpController.text) ?? 0.0;
    double selling = cost * (1 + _markupPercent / 100);
    if (mrp > 0 && selling > mrp) {
      selling = mrp;
      if (cost > 0) {
        _markupPercent = (((selling - cost) / cost) * 100).clamp(5.0, 100.0);
      }
    }
    _sellingPriceController.text = selling == 0.0 ? '' : selling.toStringAsFixed(2);
    _isUpdatingPrice = false;
    setState(() {});
  }

  void _onSellingPriceChanged() {
    if (_isUpdatingPrice) return;
    _isUpdatingPrice = true;
    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    final selling = double.tryParse(_sellingPriceController.text) ?? 0.0;
    final mrp = double.tryParse(_mrpController.text) ?? 0.0;
    
    double finalSelling = selling;
    if (mrp > 0 && selling > mrp) {
      finalSelling = mrp;
      _sellingPriceController.text = mrp.toStringAsFixed(2);
    }
    
    if (cost > 0 && finalSelling >= cost) {
      _markupPercent = (((finalSelling - cost) / cost) * 100).clamp(5.0, 100.0);
    }
    _isUpdatingPrice = false;
    setState(() {});
  }

  void _onMarkupSliderChanged(double value) {
    final snapped = ((value / 5).round() * 5).toDouble();
    setState(() {
      _markupPercent = snapped;
      _isUpdatingPrice = true;
      final cost = double.tryParse(_costPriceController.text) ?? 0.0;
      final mrp = double.tryParse(_mrpController.text) ?? 0.0;
      
      double selling = cost * (1 + _markupPercent / 100);
      if (mrp > 0 && selling > mrp) {
        selling = mrp;
        _markupPercent = (((selling - cost) / cost) * 100).clamp(5.0, 100.0);
      }
      _sellingPriceController.text = selling == 0.0 ? '' : selling.toStringAsFixed(2);
      _isUpdatingPrice = false;
    });
  }

  double get _maxAllowedMarkup {
    final cost = double.tryParse(_costPriceController.text) ?? 0.0;
    final mrp = double.tryParse(_mrpController.text) ?? 0.0;
    if (cost > 0 && mrp > cost) {
      return (((mrp - cost) / cost) * 100).clamp(5.0, 100.0);
    }
    return 100.0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _skuController.dispose();
    _mrpController.dispose();
    _costPriceController.dispose();
    _sellingPriceController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _mfgDateController.dispose();
    _warrantyController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _openFilePicker({required int slot}) async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    Text(
                      'Choose Photo #$slot',
                      style: AppTypography.titleMedium
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.camera_alt, color: colors.primary),
                title: Text('Take Photo',
                    style: AppTypography.bodyLarge.copyWith(color: colors.foreground, fontWeight: FontWeight.w500)),
                onTap: () async {
                  navigator.pop();
                  try {
                    final double targetRatio = slot == 2 ? (9 / 16) : (16 / 9);
                    final photoPath = await openProductCamera(context, targetAspectRatio: targetRatio);
                    if (photoPath != null && mounted) {
                      setState(() {
                        if (slot == 1) {
                          _imagePath = photoPath;
                        } else {
                          _imagePath2 = photoPath;
                        }
                      });
                      return;
                    }
                    if (photoPath == null && mounted) {
                      final picker = ImagePicker();
                      final XFile? image = await picker.pickImage(
                        source: ImageSource.camera,
                        imageQuality: 85,
                      );
                      if (image != null && mounted) {
                        final croppedPath = await navigator.push<String>(
                          MaterialPageRoute(
                            builder: (context) => PhotoCropDialog(
                              imagePath: image.path,
                              cropAspectRatio: targetRatio,
                            ),
                          ),
                        );
                        if (croppedPath != null && mounted) {
                          setState(() {
                            if (slot == 1) {
                              _imagePath = croppedPath;
                            } else {
                              _imagePath2 = croppedPath;
                            }
                          });
                        }
                      }
                    }
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Error taking photo: $e')),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library, color: colors.primary),
                title: Text('Choose from Gallery',
                    style: AppTypography.bodyLarge.copyWith(color: colors.foreground, fontWeight: FontWeight.w500)),
                onTap: () async {
                  navigator.pop();
                  try {
                    final double targetRatio = slot == 2 ? (9 / 16) : (16 / 9);
                    final picker = ImagePicker();
                    final XFile? image = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 85,
                    );
                    if (image != null && mounted) {
                      final croppedPath = await navigator.push<String>(
                        MaterialPageRoute(
                          builder: (context) => PhotoCropDialog(
                            imagePath: image.path,
                            cropAspectRatio: targetRatio,
                          ),
                        ),
                      );
                      if (croppedPath != null && mounted) {
                        setState(() {
                          if (slot == 1) {
                            _imagePath = croppedPath;
                          } else {
                            _imagePath2 = croppedPath;
                          }
                        });
                      }
                    }
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Error picking image: $e')),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.file_present, color: colors.primary),
                title: Text('Select File',
                    style: AppTypography.bodyLarge.copyWith(color: colors.foreground, fontWeight: FontWeight.w500)),
                onTap: () async {
                  navigator.pop();
                  try {
                    final double targetRatio = slot == 2 ? (9 / 16) : (16 / 9);
                    FilePickerResult? result =
                        await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['jpg', 'jpeg', 'png'],
                    );
                    if (result != null && result.files.single.path != null && mounted) {
                      final croppedPath = await navigator.push<String>(
                        MaterialPageRoute(
                          builder: (context) => PhotoCropDialog(
                            imagePath: result.files.single.path!,
                            cropAspectRatio: targetRatio,
                          ),
                        ),
                      );
                      if (croppedPath != null && mounted) {
                        setState(() {
                          if (slot == 1) {
                            _imagePath = croppedPath;
                          } else {
                            _imagePath2 = croppedPath;
                          }
                        });
                      }
                    }
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Error picking file: $e')),
                    );
                  }
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showAddCategorySheet(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: CategoryFormDialog(
            colors: colors,
            onSave: (newCategory) async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(context);
              final configRepo = ref.read(configRepositoryProvider);
              final currentCategories = await configRepo.getCategories();
              currentCategories.add(newCategory);
              await configRepo.saveCategories(currentCategories);
              setState(() {
                _selectedCategoryId = newCategory.id;
              });
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Category "${newCategory.name}" created successfully'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppColors>()!;
    final rawMaxMarkup = _maxAllowedMarkup;
    final maxMarkup = ((rawMaxMarkup / 5).floor() * 5).toDouble().clamp(5.0, 100.0);
    final divisions = ((maxMarkup - 5) / 5).round().clamp(1, 20);

    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final categories = categoriesAsync.value ?? mockCategoriesList;

    final productsAsync = ref.watch(productsStreamProvider);
    final allProducts = productsAsync.value ?? [];

    final brandsAsync = ref.watch(brandsStreamProvider);
    final brands = brandsAsync.value ?? _brands;

    // Sourced by selected category's own products
    final categoryProducts = _selectedCategoryId != null
        ? allProducts.where((p) => p.categoryId == _selectedCategoryId).toList()
        : <Product>[];

    final Set<String> brandSet = {};
    if (categoryProducts.isNotEmpty) {
      for (final p in categoryProducts) {
        final b = p.brand.trim();
        if (b.isNotEmpty) {
          brandSet.add(b);
        }
      }
    }

    // Fallback: show all brands only if the category has no products (or no category selected yet)
    if (brandSet.isEmpty) {
      brandSet.addAll(brands.map((b) => b.trim()).where((b) => b.isNotEmpty));
      for (final p in allProducts) {
        final b = p.brand.trim();
        if (b.isNotEmpty) {
          brandSet.add(b);
        }
      }
    }

    // Always preserve current selected brand so dropdown value remains valid
    if (_selectedBrand != null && _selectedBrand!.trim().isNotEmpty) {
      brandSet.add(_selectedBrand!.trim());
    }

    final List<String> availableBrands = brandSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final Set<String> existingSkus = allProducts
        .where((p) => widget.product == null || p.id != widget.product!.id)
        .map((p) => p.sku.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    Widget buildSliderLabels(double maxMarkup, AppColors colors) {
      final list = <double>[];
      for (double val = 5.0; val <= maxMarkup; val += 5.0) {
        list.add(val);
      }
      
      return Container(
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        child: Stack(
          children: list.map((val) {
            final double fraction = maxMarkup > 5.0 
                ? (val - 5.0) / (maxMarkup - 5.0) 
                : 0.0;
            final double alignX = 2 * fraction - 1;
            return Align(
              alignment: Alignment(alignX, 0),
              child: Text(
                val.toStringAsFixed(0),
                style: TextStyle(
                  fontSize: 7.0,
                  color: colors.mutedFg.withValues(alpha: 0.8),
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }).toList(),
        ),
      );
    }
    
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Container(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24 + MediaQueryData.fromView(View.of(context)).padding.bottom,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isEditing ? 'Edit Product' : 'Add Product',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: _handleBack,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              const Divider(),
              const SizedBox(height: 16),

                            Row(
                children: [
                  Expanded(
                    child: CompactDropdownFormField(
                      labelText: 'Category *',
                      prefixIcon: Icons.category_outlined,
                      value: categories.any((c) => c.id == _selectedCategoryId) ? _selectedCategoryId : null,
                      items: categories
                          .map((c) => CompactDropdownItem(value: c.id, label: c.name))
                          .toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedCategoryId = val;
                          if (val != null) {
                            final newCatProducts = allProducts.where((p) => p.categoryId == val).toList();
                            if (newCatProducts.isNotEmpty) {
                              final newCatBrands = newCatProducts
                                  .map((p) => p.brand.trim())
                                  .where((b) => b.isNotEmpty)
                                  .toSet();
                              if (_selectedBrand != null && !newCatBrands.contains(_selectedBrand!.trim())) {
                                _selectedBrand = null;
                                _brandController.clear();
                              }
                            }
                          }
                        });
                      },
                      validator: (val) => val == null ? 'Category is required' : null,
                      colors: colors,
                    ),
                  ),
                  if (_selectedCategoryId != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: Icon(Icons.edit, color: colors.primary, size: 20),
                      onPressed: () => _showEditCategorySheet(context, _selectedCategoryId!),
                      tooltip: 'Edit Category',
                    ),
                    IconButton(
                      icon: Icon(Icons.delete, color: colors.destructive, size: 20),
                      onPressed: () => _showDeleteCategoryDialog(context, _selectedCategoryId!),
                      tooltip: 'Delete Category',
                    ),
                  ],
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _showAddCategorySheet(context),
                  icon: const Icon(Icons.add_circle_outline, size: 16),
                  label: const Text('Add new category'),
                ),
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: _buildImageSlot(
                      context: context,
                      slotNumber: 1,
                      label: 'Photo 1 (16:9)',
                      imagePath: _imagePath,
                      onTap: () => _openFilePicker(slot: 1),
                      onRemove: () => setState(() => _imagePath = null),
                      colors: colors,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildImageSlot(
                      context: context,
                      slotNumber: 2,
                      label: 'Photo 2 (Portrait)',
                      imagePath: _imagePath2,
                      onTap: () => _openFilePicker(slot: 2),
                      onRemove: () => setState(() => _imagePath2 = null),
                      colors: colors,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Name *',
                  prefixIcon: Icon(Icons.shopping_bag_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (val) => (val == null || val.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: CompactDropdownFormField(
                      key: ValueKey('brand_${_selectedCategoryId ?? ''}_${_selectedBrand ?? ''}'),
                      labelText: 'Brand *',
                      prefixIcon: Icons.branding_watermark_outlined,
                      value: availableBrands.contains(_selectedBrand) ? _selectedBrand : null,
                      items: availableBrands
                          .map((b) => CompactDropdownItem(value: b, label: b))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedBrand = val;
                            _brandController.text = val;
                          });
                        }
                      },
                      validator: (val) => val == null ? 'Brand is required' : null,
                      colors: colors,
                    ),
                  ),
                  if (_selectedBrand != null && availableBrands.contains(_selectedBrand)) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: Icon(Icons.edit, color: colors.primary, size: 20),
                      onPressed: () => _showEditBrandDialog(context, _selectedBrand!),
                      tooltip: 'Edit Brand',
                    ),
                    IconButton(
                      icon: Icon(Icons.delete, color: colors.destructive, size: 20),
                      onPressed: () => _showDeleteBrandDialog(context, _selectedBrand!),
                      tooltip: 'Delete Brand',
                    ),
                  ],
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _showAddBrandDialog(context),
                  icon: const Icon(Icons.add_circle_outline, size: 16),
                  label: const Text('Add new brand'),
                ),
              ),
              const SizedBox(height: 12),

              SegmentedSkuField(
                controller: _skuController,
                colors: colors,
                existingSkus: existingSkus,
              ),
              const SizedBox(height: 12),

              // MRP Field
              TextFormField(
                controller: _mrpController,
                decoration: InputDecoration(
                  labelText: 'MRP (₹) *',
                  prefixIcon: Icon(Icons.currency_rupee_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onTap: () {
                  if (_mrpController.text == '0') {
                    _mrpController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _mrpController.text.length),
                    );
                  }
                },
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'MRP is required';
                  final parsed = double.tryParse(val);
                  if (parsed == null) return 'Enter a valid number';
                  if (parsed <= 0) return 'MRP must be greater than zero';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Cost Price Field
              TextFormField(
                controller: _costPriceController,
                decoration: InputDecoration(
                  labelText: 'Cost Price (₹) *',
                  prefixIcon: Icon(Icons.currency_rupee_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onTap: () {
                  if (_costPriceController.text == '0') {
                    _costPriceController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _costPriceController.text.length),
                    );
                  }
                },
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Cost Price is required';
                  final parsed = double.tryParse(val);
                  if (parsed == null) return 'Enter a valid number';
                  if (parsed < 0) return 'Cost Price cannot be negative';
                  final mrp = double.tryParse(_mrpController.text) ?? 0.0;
                  if (mrp > 0 && parsed > mrp) return 'Cost price cannot exceed MRP';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Markup Slider (dotted at 5 multiples, progress bar removed)
              Card(
                elevation: 0,
                color: colors.muted.withValues(alpha: 0.05),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Profit Markup', style: AppTypography.bodySmall.copyWith(color: colors.mutedFg)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.success.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${_markupPercent.toStringAsFixed(0)}% Markup',
                              style: AppTypography.labelSmall.copyWith(
                                color: colors.success,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: colors.success.withValues(alpha: 0.8),
                          inactiveTrackColor: colors.muted.withValues(alpha: 0.15),
                          thumbColor: colors.success,
                          overlayColor: colors.success.withValues(alpha: 0.1),
                          trackHeight: 1.5,
                          showValueIndicator: ShowValueIndicator.onDrag,
                          activeTickMarkColor: colors.success,
                          inactiveTickMarkColor: colors.muted.withValues(alpha: 0.5),
                          tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 3.0),
                        ),
                        child: Slider(
                          min: 5.0,
                          max: maxMarkup,
                          divisions: divisions,
                          value: _markupPercent.clamp(5.0, maxMarkup),
                          label: '${_markupPercent.toStringAsFixed(0)}%',
                          onChanged: _onMarkupSliderChanged,
                        ),
                      ),
                      const SizedBox(height: 2),
                      buildSliderLabels(maxMarkup, colors),
                      if (maxMarkup < 100.0) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Note: Markup capped at ${maxMarkup.toStringAsFixed(0)}% to stay within MRP.',
                            style: TextStyle(fontSize: 10, color: colors.warning, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Selling Price Field
              TextFormField(
                controller: _sellingPriceController,
                decoration: InputDecoration(
                  labelText: 'Selling Price (₹) *',
                  prefixIcon: Icon(Icons.currency_rupee_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onTap: () {
                  if (_sellingPriceController.text == '0') {
                    _sellingPriceController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _sellingPriceController.text.length),
                    );
                  }
                },
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Selling Price is required';
                  final parsed = double.tryParse(val);
                  if (parsed == null) return 'Enter a valid number';
                  if (parsed < 0) return 'Selling Price cannot be negative';
                  final cost = double.tryParse(_costPriceController.text) ?? 0.0;
                  if (parsed < cost) return 'Selling price cannot be less than cost price';
                  final mrp = double.tryParse(_mrpController.text) ?? 0.0;
                  if (mrp > 0 && parsed > mrp) return 'Selling price cannot exceed MRP';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      decoration: InputDecoration(
                        labelText: 'Stock *',
                        prefixIcon: Icon(Icons.inventory_outlined, color: colors.primary),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.number,
                      onTap: () {
                        if (_stockController.text == '0') {
                          _stockController.selection = TextSelection.fromPosition(
                            TextPosition(offset: _stockController.text.length),
                          );
                        }
                      },
                      onChanged: (val) {
                        String sanitized = val.replaceAll(RegExp(r'[^0-9]'), '');
                        sanitized = sanitized.replaceAll(RegExp(r'^0+'), '');
                        if (sanitized.isEmpty) {
                          sanitized = '0';
                        }
                        if (sanitized != val) {
                          _stockController.value = TextEditingValue(
                            text: sanitized,
                            selection: TextSelection.collapsed(offset: sanitized.length),
                          );
                        }
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Stock is required';
                        final parsed = int.tryParse(val);
                        if (parsed == null) return 'Enter a valid integer';
                        if (parsed < 0) return 'Stock cannot be negative';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: () {
                            final current = int.tryParse(_stockController.text) ?? 0;
                            if (current > 0) {
                              _stockController.text = (current - 1).toString();
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () {
                            final current = int.tryParse(_stockController.text) ?? 0;
                            _stockController.text = (current + 1).toString();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minStockController,
                      decoration: InputDecoration(
                        labelText: 'Min stock *',
                        prefixIcon: Icon(Icons.warning_amber_outlined, color: colors.primary),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.number,
                      onTap: () {
                        if (_minStockController.text == '0') {
                          _minStockController.selection = TextSelection.fromPosition(
                            TextPosition(offset: _minStockController.text.length),
                          );
                        }
                      },
                      onChanged: (val) {
                        String sanitized = val.replaceAll(RegExp(r'[^0-9]'), '');
                        sanitized = sanitized.replaceAll(RegExp(r'^0+'), '');
                        if (sanitized.isEmpty) {
                          sanitized = '0';
                        }
                        if (sanitized != val) {
                          _minStockController.value = TextEditingValue(
                            text: sanitized,
                            selection: TextSelection.collapsed(offset: sanitized.length),
                          );
                        }
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Min stock is required';
                        final parsed = int.tryParse(val);
                        if (parsed == null) return 'Enter a valid integer';
                        if (parsed < 0) return 'Min stock cannot be negative';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: () {
                            final current = int.tryParse(_minStockController.text) ?? 0;
                            if (current > 0) {
                              _minStockController.text = (current - 1).toString();
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () {
                            final current = int.tryParse(_minStockController.text) ?? 0;
                            _minStockController.text = (current + 1).toString();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Warranty Field with 0.5 incrementor (below Min stock)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _warrantyController,
                      decoration: InputDecoration(
                        labelText: 'Warranty (Years) *',
                        hintText: '0',
                        prefixIcon: Icon(Icons.verified_outlined, color: colors.primary),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onTap: () {
                        if (_warrantyController.text == '0') {
                          _warrantyController.selection = TextSelection.fromPosition(
                            TextPosition(offset: _warrantyController.text.length),
                          );
                        }
                      },
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Warranty is required';
                        final parsed = double.tryParse(val.trim());
                        if (parsed == null) return 'Enter a valid number';
                        if (parsed < 0) return 'Warranty cannot be negative';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: () {
                            final current = double.tryParse(_warrantyController.text) ?? 0.0;
                            if (current >= 0.5) {
                              final next = current - 0.5;
                              _warrantyController.text = (next % 1 == 0) ? next.toInt().toString() : next.toStringAsFixed(1);
                            } else if (current > 0) {
                              _warrantyController.text = '0';
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () {
                            final current = double.tryParse(_warrantyController.text) ?? 0.0;
                            final next = current + 0.5;
                            _warrantyController.text = (next % 1 == 0) ? next.toInt().toString() : next.toStringAsFixed(1);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Mfg Date Field
              TextFormField(
                controller: _mfgDateController,
                readOnly: true,
                onTap: () => _pickMfgDate(context, _mfgDateController),
                decoration: InputDecoration(
                  labelText: 'Mfg Date *',
                  hintText: 'JAN 2026',
                  prefixIcon: Icon(Icons.calendar_month_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (val) => (val == null || val.trim().isEmpty) ? 'Mfg date is required' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  prefixIcon: Icon(Icons.description_outlined, color: colors.primary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _handleBack,
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(140, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isSubmitting ? null : () async {
                      if (_formKey.currentState!.validate()) {
                        if (_selectedCategoryId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please select a category')),
                          );
                          return;
                        }

                        final sku = _skuController.text.trim();
                        if (existingSkus.contains(sku.toUpperCase())) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                _isEditing
                                    ? 'Cannot save: SKU "$sku" already exists on another product'
                                    : 'Cannot save: SKU "$sku" already exists in database',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }

                        if (_isSubmitting) return;
                        setState(() => _isSubmitting = true);

                        final repo = ref.read(productRepositoryProvider);
                        final name = _nameController.text.trim();
                        final brand = _brandController.text.trim();
                        final mrp = ((double.tryParse(_mrpController.text) ?? 0.0) * 100).round();
                        final costPrice = ((double.tryParse(_costPriceController.text) ?? 0.0) * 100).round();
                        final sellingPrice = ((double.tryParse(_sellingPriceController.text) ?? 0.0) * 100).round();
                        final stock = int.tryParse(_stockController.text) ?? 0;
                        final minimumStock = int.tryParse(_minStockController.text) ?? 0;
                        final categoryId = _selectedCategoryId!;
                        final description = _descriptionController.text.trim().isEmpty 
                            ? null 
                            : _descriptionController.text.trim();

                        final navigator = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);

                        try {
                          final mfgDate = _mfgDateController.text.trim().isNotEmpty
                              ? _mfgDateController.text.trim()
                              : 'JAN 2026';
                          final warranty =
                              double.tryParse(_warrantyController.text.trim()) ?? 0.0;
                          if (_isEditing) {
                            final updated = widget.product!.copyWith(
                              name: name,
                              brand: brand,
                              sku: sku,
                              mrp: mrp,
                              costPrice: costPrice,
                              sellingPrice: sellingPrice,
                              stock: stock,
                              minimumStock: minimumStock,
                              categoryId: categoryId,
                              description: description,
                              imageUrl: _imagePath,
                              imageUrl2: _imagePath2,
                              mfgDate: mfgDate,
                              warranty: warranty,
                              updatedAt: DateTime.now().toIso8601String(),
                            );
                            await repo.updateProduct(updated);
                          } else {
                            await repo.addProduct(
                              name: name,
                              brand: brand,
                              sku: sku,
                              costPrice: costPrice,
                              sellingPrice: sellingPrice,
                              mrp: mrp,
                              stock: stock,
                              categoryId: categoryId,
                              minimumStock: minimumStock,
                              description: description,
                              imageUrl: _imagePath,
                              imageUrl2: _imagePath2,
                              mfgDate: mfgDate,
                              warranty: warranty,
                            );
                          }
                          if (navigator.canPop()) {
                            navigator.pop();
                          }
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                _isEditing
                                    ? 'Product "$name" updated successfully'
                                    : 'Product "$name" added successfully',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                _isEditing
                                    ? 'Error updating product: $e'
                                    : 'Error adding product: $e',
                              ),
                            ),
                          );
                        } finally {
                          if (mounted) {
                            setState(() => _isSubmitting = false);
                          }
                        }
                      }
                    },
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(_isEditing ? 'Save Changes' : 'Add product'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}


Future<void> _pickMfgDate(BuildContext context, TextEditingController controller) async {
  final theme = Theme.of(context);
  final colors = theme.extension<AppColors>()!;
  final months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
  ];

  String currentMonth = 'JAN';
  int currentYear = 2026;
  final parts = controller.text.trim().split(RegExp(r'\s+'));
  if (parts.length >= 2) {
    final m = parts[0].toUpperCase();
    if (months.contains(m)) currentMonth = m;
    final y = int.tryParse(parts[1]);
    if (y != null && y >= 2015 && y <= 2040) currentYear = y;
  }

  int selectedYear = currentYear;
  String selectedMonth = currentMonth;

  await showModalBottomSheet(
    context: context,
    backgroundColor: colors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select Mfg Date',
                        style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Year Picker Bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () {
                            setModalState(() {
                              selectedYear--;
                            });
                          },
                        ),
                        Text(
                          '$selectedYear',
                          style: AppTypography.titleLarge.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () {
                            setModalState(() {
                              selectedYear++;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Month 4x3 Grid
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 2.0,
                    ),
                    itemCount: months.length,
                    itemBuilder: (context, idx) {
                      final month = months[idx];
                      final isSelected = month == selectedMonth;
                      return InkWell(
                        onTap: () {
                          setModalState(() {
                            selectedMonth = month;
                          });
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected ? colors.primary : colors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? colors.primary : colors.border,
                            ),
                          ),
                          child: Text(
                            month,
                            style: TextStyle(
                              color: isSelected ? colors.primaryFg : colors.foreground,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      controller.text = '$selectedMonth $selectedYear';
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Apply Mfg Date'),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildImageSlot({
  required BuildContext context,
  required int slotNumber,
  required String label,
  required String? imagePath,
  required VoidCallback onTap,
  required VoidCallback onRemove,
  required AppColors colors,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GestureDetector(
        onTap: onTap,
        child: Container(
          height: 110,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.05),
            border: Border.all(color: colors.border),
            borderRadius: BorderRadius.circular(12),
            image: imagePath != null && imagePath.isNotEmpty
                ? (imagePath.startsWith('assets/')
                    ? DecorationImage(
                        image: AssetImage(imagePath),
                        fit: BoxFit.cover,
                      )
                    : (imagePath.startsWith('http')
                        ? DecorationImage(
                            image: NetworkImage(imagePath),
                            fit: BoxFit.cover,
                          )
                        : DecorationImage(
                            image: FileImage(File(imagePath)),
                            fit: BoxFit.cover,
                          )))
                : null,
          ),
          child: imagePath == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined, size: 28, color: colors.primary),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: AppTypography.labelMedium.copyWith(
                        color: colors.foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap to add',
                      style: AppTypography.labelSmall.copyWith(
                        color: colors.mutedFg,
                        fontSize: 10,
                      ),
                    ),
                  ],
                )
              : Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.all(6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#$slotNumber',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
        ),
      ),
      if (imagePath != null) ...[
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.delete_outline, size: 13, color: colors.danger),
                  const SizedBox(width: 2),
                  Text(
                    'Remove',
                    style: AppTypography.labelSmall.copyWith(color: colors.danger, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ] else ...[
        const SizedBox(height: 4),
      ],
    ],
  );
}

