part of '../local_sqlite_repositories.dart';

class LocalSqliteProductRepository implements ProductRepository {
  @override
  Future<List<Product>> getProducts() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.rawQuery('SELECT * FROM product_stock_view');

    return maps.map((m) => Product(
      id: m['product_id'] as String,
      sku: m['sku'] as String,
      name: m['name'] as String,
      brand: m['brand'] as String,
      categoryId: m['category_id'] as String,
      minimumStock: m['minimum_stock'] as int,
      stock: (m['current_stock'] as num).toInt(),
      costPrice: m['cost_price'] as int,
      sellingPrice: m['selling_price'] as int,
      mrp: m['mrp'] as int,
      imageUrl: m['image_url'] as String?,
      imageUrl2: m['image_url2'] as String?,
      description: m['description'] as String?,
      mfgDate: m['mfg_date'] as String? ?? 'JAN 2026',
      warranty: (m['warranty'] as num?)?.toDouble() ?? 0.0,
      updatedAt: m['updated_at'] as String?,
    )).toList();
  }

  @override
  Stream<List<Product>> watchProducts() {
    return watchQuery(tables: ['products', 'inventory_transactions'], query: getProducts);
  }

  @override
  Future<Product?> getProductById(String id) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.rawQuery(
      'SELECT * FROM product_stock_view WHERE product_id = ? LIMIT 1',
      [id],
    );
    if (maps.isEmpty) return null;
    final m = maps.first;
    return Product(
      id: m['product_id'] as String,
      sku: m['sku'] as String,
      name: m['name'] as String,
      brand: m['brand'] as String,
      categoryId: m['category_id'] as String,
      minimumStock: m['minimum_stock'] as int,
      stock: (m['current_stock'] as num).toInt(),
      costPrice: m['cost_price'] as int,
      sellingPrice: m['selling_price'] as int,
      mrp: m['mrp'] as int,
      imageUrl: m['image_url'] as String?,
      imageUrl2: m['image_url2'] as String?,
      description: m['description'] as String?,
      mfgDate: m['mfg_date'] as String? ?? 'JAN 2026',
      warranty: (m['warranty'] as num?)?.toDouble() ?? 0.0,
      updatedAt: m['updated_at'] as String?,
    );
  }

  @override
  Future<List<String>> getBrandsByCategory(String categoryId) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.rawQuery(
      'SELECT DISTINCT brand FROM products WHERE category_id = ? AND brand IS NOT NULL AND TRIM(brand) != "" ORDER BY brand COLLATE NOCASE ASC',
      [categoryId],
    );
    return maps.map((m) => m['brand'] as String).toList();
  }

  @override
  Stream<List<String>> watchBrandsByCategory(String categoryId) {
    return watchQuery(
      tables: ['products'],
      query: () => getBrandsByCategory(categoryId),
    );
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
    final result = await IdempotencyLock.instance.run('add_product_${sku}_$name', () async {
      final db = await DatabaseHelper.instance.database;
      final productId = UuidUtils.generate();
      final now = DateTime.now().toIso8601String();

      final productRow = {
        'id': productId,
        'sku': sku,
        'name': name,
        'brand': brand,
        'category_id': categoryId,
        'cost_price': costPrice,
        'selling_price': sellingPrice,
        'mrp': mrp,
        'minimum_stock': minimumStock,
        'stock': stock,
        'image_url': imageUrl,
        'image_url2': imageUrl2,
        'description': description,
        'mfg_date': mfgDate,
        'warranty': warranty,
        'updated_at': updatedAt ?? now,
      };
      Map<String, dynamic>? invTxRow;

      await db.transaction((txn) async {
        // 1. Insert product
        await txn.insert('products', productRow);

        // 2. Insert inventory purchase transaction for opening stock
        if (stock > 0) {
          invTxRow = {
            'id': UuidUtils.generate(),
            'product_id': productId,
            'transaction_type': 'PURCHASE',
            'quantity': stock,
            'reference_id': 'INIT_PURCHASE',
            'remarks': 'Initial product add stock',
            'created_by': 'collector_local',
            'created_at': DateTime.now().toIso8601String(),
          };
          await txn.insert('inventory_transactions', invTxRow!);
        }
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'product',
        entityId: productId,
        operation: 'upsert',
        payload: productRow,
      );
      if (invTxRow != null) {
        await SyncOutboxService.instance.enqueue(
          entityType: 'inventory_transaction',
          entityId: invTxRow!['id'].toString(),
          operation: 'upsert',
          payload: invTxRow!,
        );
      }

      TableBroadcaster.instance.notify('products');
      TableBroadcaster.instance.notify('inventory_transactions');

      final created = await getProductById(productId);
      return created!;
    });
    if (result != null) return result;
    return (await getProducts()).first;
  }

  @override
  Future<void> updateProduct(Product product) async {
    await IdempotencyLock.instance.run('update_product_${product.id}', () async {
      final db = await DatabaseHelper.instance.database;
      final updatedRow = {
        'id': product.id,
        'sku': product.sku,
        'name': product.name,
        'brand': product.brand,
        'category_id': product.categoryId,
        'cost_price': product.costPrice,
        'selling_price': product.sellingPrice,
        'mrp': product.mrp,
        'minimum_stock': product.minimumStock,
        'stock': product.stock,
        'image_url': product.imageUrl,
        'image_url2': product.imageUrl2,
        'description': product.description,
        'mfg_date': product.mfgDate,
        'warranty': product.warranty,
        'updated_at': DateTime.now().toIso8601String(),
      };
      Map<String, dynamic>? adjustmentRow;

      await db.transaction((txn) async {
        await txn.update('products', updatedRow,
            where: 'id = ?', whereArgs: [product.id]);

        // Calculate current stock from inventory transactions
        final stockRes = await txn.rawQuery('''
          SELECT COALESCE(SUM(
            CASE 
              WHEN transaction_type = 'PURCHASE' THEN quantity
              WHEN transaction_type = 'SALE' THEN -quantity
              WHEN transaction_type = 'ADJUSTMENT' THEN quantity
              ELSE 0 
            END
          ), 0) AS current_stock
          FROM inventory_transactions
          WHERE product_id = ?
        ''', [product.id]);

        final currentStock = (stockRes.first['current_stock'] as num?)?.toInt() ?? 0;
        final delta = product.stock - currentStock;

        if (delta != 0) {
          adjustmentRow = {
            'id': UuidUtils.generate(),
            'product_id': product.id,
            'transaction_type': 'ADJUSTMENT',
            'quantity': delta,
            'reference_id': 'MANUAL_EDIT',
            'remarks': 'Stock adjusted via edit product',
            'created_by': 'collector_local',
            'created_at': DateTime.now().toIso8601String(),
          };
          await txn.insert('inventory_transactions', adjustmentRow!);
        }
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'product',
        entityId: product.id,
        operation: 'upsert',
        payload: updatedRow,
        idempotencyKey: 'product_${product.id}_upsert_${UuidUtils.generate()}',
      );
      if (adjustmentRow != null) {
        await SyncOutboxService.instance.enqueue(
          entityType: 'inventory_transaction',
          entityId: adjustmentRow!['id'].toString(),
          operation: 'upsert',
          payload: adjustmentRow!,
        );
      }

      TableBroadcaster.instance.notify('products');
      TableBroadcaster.instance.notify('inventory_transactions');
    });
  }

  @override
  Future<void> renameBrand(String oldBrand, String newBrand) async {
    final db = await DatabaseHelper.instance.database;
    final affected = await db.query(
      'products',
      where: 'brand = ?',
      whereArgs: [oldBrand],
    );
    final now = DateTime.now().toIso8601String();
    await db.update(
      'products',
      {'brand': newBrand, 'updated_at': now},
      where: 'brand = ?',
      whereArgs: [oldBrand],
    );
    for (final row in affected) {
      final updated = Map<String, dynamic>.from(row)
        ..['brand'] = newBrand
        ..['updated_at'] = now;
      await SyncOutboxService.instance.enqueue(
        entityType: 'product',
        entityId: row['id'].toString(),
        operation: 'upsert',
        payload: updated,
        idempotencyKey: 'product_${row['id']}_upsert_${UuidUtils.generate()}',
      );
    }
    TableBroadcaster.instance.notify('products');
  }
}

