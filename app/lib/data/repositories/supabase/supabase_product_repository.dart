part of '../supabase_repositories.dart';

class SupabaseProductRepository implements ProductRepository {
  final _client = Supabase.instance.client;

  @override
  Future<List<Product>> getProducts() async {
    final maps = await _client
        .from('product_stock_view')
        .select()
        .order('name')
        .limit(500);
    return maps.map((m) => Product.fromJson({
      'id': m['product_id'] ?? m['id'],
      'sku': m['sku'],
      'name': m['name'],
      'brand': m['brand'],
      'categoryId': m['category_id'],
      'minimumStock': m['minimum_stock'] ?? 5,
      'stock': m['current_stock'] ?? m['stock'] ?? 0,
      'costPrice': m['cost_price'] ?? 0,
      'sellingPrice': m['selling_price'] ?? 0,
      'mrp': m['mrp'] ?? 0,
      'imageUrl': m['image_url'],
      'imageUrl2': m['image_url2'],
      'description': m['description'],
      'mfgDate': m['mfg_date'] ?? 'JAN 2026',
      'warranty': (m['warranty'] as num?)?.toDouble() ?? 0.0,
      'updatedAt': m['updated_at'],
    })).toList();
  }

  @override
  Stream<List<Product>> watchProducts() {
    final controller = StreamController<List<Product>>();
    Future<void> reload() async {
      try {
        final list = await getProducts();
        if (!controller.isClosed) {
          controller.add(list);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    reload();

    final channel = _client.channel('products_stock_${DateTime.now().microsecondsSinceEpoch}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'products',
        callback: (p) => reload(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'inventory_transactions',
        callback: (p) => reload(),
      )
      ..subscribe();

    controller.onCancel = () async {
      await channel.unsubscribe();
      await _client.removeChannel(channel);
      await controller.close();
    };

    return controller.stream;
  }

  @override
  Future<Product?> getProductById(String id) async {
    final m = await _client
        .from('product_stock_view')
        .select()
        .eq('product_id', id)
        .maybeSingle();
    if (m == null) return null;
    return Product.fromJson({
      'id': m['product_id'] ?? m['id'],
      'sku': m['sku'],
      'name': m['name'],
      'brand': m['brand'],
      'categoryId': m['category_id'],
      'minimumStock': m['minimum_stock'] ?? 5,
      'stock': m['current_stock'] ?? m['stock'] ?? 0,
      'costPrice': m['cost_price'] ?? 0,
      'sellingPrice': m['selling_price'] ?? 0,
      'mrp': m['mrp'] ?? 0,
      'imageUrl': m['image_url'],
      'imageUrl2': m['image_url2'],
      'description': m['description'],
      'mfgDate': m['mfg_date'] ?? 'JAN 2026',
      'warranty': (m['warranty'] as num?)?.toDouble() ?? 0.0,
      'updatedAt': m['updated_at'],
    });
  }

  @override
  Future<List<String>> getBrandsByCategory(String categoryId) async {
    final response = await _client
        .from('products')
        .select('brand')
        .eq('category_id', categoryId)
        .order('brand', ascending: true);
    final list = (response as List)
        .map((r) => r['brand'] as String?)
        .where((b) => b != null && b.trim().isNotEmpty)
        .map((b) => b!.trim())
        .toSet()
        .toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  @override
  Stream<List<String>> watchBrandsByCategory(String categoryId) {
    final controller = StreamController<List<String>>();
    Future<void> reload() async {
      try {
        final list = await getBrandsByCategory(categoryId);
        if (!controller.isClosed) {
          controller.add(list);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    reload();

    final channel = _client.channel('category_brands_${categoryId}_${DateTime.now().microsecondsSinceEpoch}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'products',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'category_id',
          value: categoryId,
        ),
        callback: (p) => reload(),
      )
      ..subscribe();

    controller.onCancel = () async {
      await channel.unsubscribe();
      await _client.removeChannel(channel);
      await controller.close();
    };

    return controller.stream;
  }


  @override
  Future<Product> addProduct({
    required String name,
    required String brand,
    required String sku,
    required int costPrice,
    required int sellingPrice,
    required int mrp,
    required int stock,
    required String categoryId,
    required int minimumStock,
    String? description,
    String? imageUrl,
    String? imageUrl2,
    String mfgDate = 'JAN 2026',
    double warranty = 0.0,
    String? updatedAt,
  }) async {
    final result = await _trackWrite('product_add', () async {
      return IdempotencyLock.instance.run('add_product_${sku}_$name', () async {
      final productId = UuidUtils.generate();

      String? remoteUrl = imageUrl;
      if (imageUrl != null && imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
        final extension = imageUrl.split('.').last.split('?').first.toLowerCase();
        final remotePath = '$productId/photo_1_${DateTime.now().millisecondsSinceEpoch}.$extension';
        remoteUrl = await _uploadFile('product-photos', imageUrl, remotePath);
      }

      String? remoteUrl2 = imageUrl2;
      if (imageUrl2 != null && imageUrl2.isNotEmpty && !imageUrl2.startsWith('http')) {
        final extension = imageUrl2.split('.').last.split('?').first.toLowerCase();
        final remotePath = '$productId/photo_2_${DateTime.now().millisecondsSinceEpoch}.$extension';
        remoteUrl2 = await _uploadFile('product-photos', imageUrl2, remotePath);
      }

      final now = DateTime.now().toIso8601String();
      await _client.from('products').insert({
        'id': productId,
        'sku': sku,
        'name': name,
        'brand': brand,
        'category_id': categoryId,
        'cost_price': costPrice,
        'selling_price': sellingPrice,
        'mrp': mrp,
        'minimum_stock': minimumStock,
        'image_url': remoteUrl,
        'image_url2': remoteUrl2,
        'description': description,
        'mfg_date': mfgDate,
        'warranty': warranty,
        'updated_at': updatedAt ?? now,
      });

      if (stock > 0) {
        await _client.from('inventory_transactions').insert({
          'id': UuidUtils.generate(),
          'product_id': productId,
          'transaction_type': 'PURCHASE',
          'quantity': stock,
          'reference_id': 'INIT_PURCHASE',
          'remarks': 'Initial product add stock',
          'created_by': 'collector_local',
        });
      }

      final prod = await getProductById(productId);
      return prod!;
      });
    });
    if (result != null) return result;
    throw StateError('Duplicate addProduct request in flight');
  }

  @override
  Future<void> updateProduct(Product product) async {
    await _trackWrite('product_update', () async {
      await IdempotencyLock.instance.run('update_product_${product.id}', () async {
      final existing = await getProductById(product.id);
      if (existing != null) {
        final oldImageUrl = existing.imageUrl;
        final newImageUrl = product.imageUrl;
        if (oldImageUrl != null &&
            oldImageUrl.startsWith('http') &&
            (newImageUrl == null || newImageUrl.isEmpty || !newImageUrl.startsWith('http'))) {
          await _deleteFile('product-photos', oldImageUrl);
        }
        final oldImageUrl2 = existing.imageUrl2;
        final newImageUrl2 = product.imageUrl2;
        if (oldImageUrl2 != null &&
            oldImageUrl2.startsWith('http') &&
            (newImageUrl2 == null || newImageUrl2.isEmpty || !newImageUrl2.startsWith('http'))) {
          await _deleteFile('product-photos', oldImageUrl2);
        }
      }

      String? remoteUrl = product.imageUrl;
      if (remoteUrl != null && remoteUrl.isNotEmpty && !remoteUrl.startsWith('http')) {
        final extension = remoteUrl.split('.').last.split('?').first.toLowerCase();
        final remotePath = '${product.id}/photo_1_${DateTime.now().millisecondsSinceEpoch}.$extension';
        remoteUrl = await _uploadFile('product-photos', remoteUrl, remotePath);
      }

      String? remoteUrl2 = product.imageUrl2;
      if (remoteUrl2 != null && remoteUrl2.isNotEmpty && !remoteUrl2.startsWith('http')) {
        final extension = remoteUrl2.split('.').last.split('?').first.toLowerCase();
        final remotePath = '${product.id}/photo_2_${DateTime.now().millisecondsSinceEpoch}.$extension';
        remoteUrl2 = await _uploadFile('product-photos', remoteUrl2, remotePath);
      }

      await _client.from('products').update({
        'sku': product.sku,
        'name': product.name,
        'brand': product.brand,
        'category_id': product.categoryId,
        'cost_price': product.costPrice,
        'selling_price': product.sellingPrice,
        'mrp': product.mrp,
        'minimum_stock': product.minimumStock,
        'stock': product.stock,
        'image_url': remoteUrl,
        'image_url2': remoteUrl2,
        'description': product.description,
        'mfg_date': product.mfgDate,
        'warranty': product.warranty,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', product.id);

      // Calculate current stock from inventory_transactions in Supabase
      final stockRes = await _client
          .from('inventory_transactions')
          .select('transaction_type, quantity')
          .eq('product_id', product.id);

      int currentStock = 0;
      for (final tx in stockRes) {
        final type = tx['transaction_type'] as String?;
        final qty = (tx['quantity'] as num?)?.toInt() ?? 0;
        if (type == 'PURCHASE' || type == 'ADJUSTMENT') {
          currentStock += qty;
        } else if (type == 'SALE') {
          currentStock -= qty;
        }
      }

      final delta = product.stock - currentStock;
      if (delta != 0) {
        await _client.from('inventory_transactions').insert({
          'id': UuidUtils.generate(),
          'product_id': product.id,
          'transaction_type': 'ADJUSTMENT',
          'quantity': delta,
          'reference_id': 'MANUAL_EDIT',
          'remarks': 'Stock adjusted via edit product',
          'created_by': 'collector_local',
        });
      }
      });
    });
  }

  @override
  Future<void> renameBrand(String oldBrand, String newBrand) async {
    await _trackWrite('product_rename_brand', () async {
      await _client.from('products').update({'brand': newBrand}).eq('brand', oldBrand);
    });
  }
}

