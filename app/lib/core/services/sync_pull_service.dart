import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/local/database_helper.dart';
import '../../data/repositories/local_sqlite_repositories.dart';

/// Hydrates local SQLite from Supabase in foreign-key order while preserving
/// any local rows that still have pending mutations in `sync_queue`.
class SyncPullService {
  SyncPullService._();
  static final SyncPullService instance = SyncPullService._();

  Future<({int customers, int sales, int collections, int products})>
      pullAll() async {
    final client = Supabase.instance.client;
    final db = await DatabaseHelper.instance.database;

    // Fetch remote datasets in parallel with bounded queries.
    final results = await Future.wait<dynamic>([
      client.from('weekdays').select().order('sort_order'),
      client.from('places').select().order('sort_order'),
      client.from('areas').select().order('sort_order'),
      client.from('config').select(),
      client.from('product_stock_view').select().order('name').limit(500),
      client.from('customers').select().order('id').limit(1000),
      client
          .from('sales')
          .select()
          .order('sale_datetime', ascending: false)
          .limit(500),
      client
          .from('sale_items')
          .select()
          .order('created_at', ascending: false)
          .limit(1500),
      client
          .from('collections')
          .select()
          .order('visit_datetime', ascending: false)
          .limit(500),
    ]);

    final weekdays = List<Map<String, dynamic>>.from(results[0] as List);
    final places = List<Map<String, dynamic>>.from(results[1] as List);
    final areas = List<Map<String, dynamic>>.from(results[2] as List);
    final configs = List<Map<String, dynamic>>.from(results[3] as List);
    final products = List<Map<String, dynamic>>.from(results[4] as List);
    final customers = List<Map<String, dynamic>>.from(results[5] as List);
    final sales = List<Map<String, dynamic>>.from(results[6] as List);
    final saleItems = List<Map<String, dynamic>>.from(results[7] as List);
    final collections = List<Map<String, dynamic>>.from(results[8] as List);

    // Protect rows with pending local mutations in sync_queue.
    final pendingRows = await db.query(
      'sync_queue',
      columns: ['entity_type', 'entity_id', 'operation'],
      where: "status IN ('PENDING', 'IN_PROGRESS')",
    );
    final pendingIds = <String>{
      for (final row in pendingRows)
        '${row['entity_type']}:${row['entity_id']}',
    };
    final pendingDeletedIds = <String>{
      for (final row in pendingRows)
        if (row['operation']?.toString() == 'delete')
          '${row['entity_type']}:${row['entity_id']}',
    };

    final remoteWeekdayIds = <String>{
      for (final w in weekdays) w['id'].toString(),
    };
    final remoteProductIds = <String>{
      for (final p in products) (p['product_id'] ?? p['id']).toString(),
    };
    final remoteCustomerIds = <String>{
      for (final c in customers) c['id'].toString(),
    };
    final remoteSaleIds = <String>{
      for (final s in sales) s['id'].toString(),
    };
    final remoteSaleItemIds = <String>{
      for (final si in saleItems) si['id'].toString(),
    };
    final remoteCollectionIds = <String>{
      for (final col in collections) col['id'].toString(),
    };

    await db.transaction((txn) async {
      // 1. Prune stale/mock rows first (reverse FK order) so UNIQUE constraints
      // like customers.customer_code never collide with old seeded mock rows.
      Future<void> deleteStale(
        String table,
        Set<String> keepIds,
        String entityType,
      ) async {
        final localRows = await txn.query(table, columns: ['id']);
        for (final row in localRows) {
          final id = row['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          if (!keepIds.contains(id) &&
              !pendingIds.contains('$entityType:$id')) {
            await txn.delete(table, where: 'id = ?', whereArgs: [id]);
          }
        }
      }

      await deleteStale('collections', remoteCollectionIds, 'collection');
      await deleteStale('sale_items', remoteSaleItemIds, 'sale');
      await deleteStale('sales', remoteSaleIds, 'sale');
      await deleteStale('customers', remoteCustomerIds, 'customer');

      // inventory_transactions references products(id) without ON DELETE CASCADE,
      // so prune rows for stale products before deleting those products.
      final localProducts = await txn.query('products', columns: ['id']);
      for (final row in localProducts) {
        final id = row['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        if (!remoteProductIds.contains(id) &&
            !pendingIds.contains('product:$id')) {
          await txn.delete(
            'inventory_transactions',
            where: 'product_id = ?',
            whereArgs: [id],
          );
          await txn.delete('sale_items', where: 'product_id = ?', whereArgs: [id]);
          await txn.delete('products', where: 'id = ?', whereArgs: [id]);
        }
      }

      // 2. Upsert remote rows in FK order.
      final batch = txn.batch();

      for (final w in weekdays) {
        batch.insert(
          'weekdays',
          {
            'id': w['id'].toString(),
            'name': w['name']?.toString() ?? '',
            'sort_order': (w['sort_order'] as num?)?.toInt() ?? 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      final mergedPlaces = await _mergePendingConfigList(
        txn: txn,
        configId: 'places',
        entityType: 'place',
        remoteItems: places,
        pendingIds: pendingIds,
        pendingDeletedIds: pendingDeletedIds,
      );
      final mergedAreas = await _mergePendingConfigList(
        txn: txn,
        configId: 'areas',
        entityType: 'area',
        remoteItems: areas,
        pendingIds: pendingIds,
        pendingDeletedIds: pendingDeletedIds,
      );

      batch.insert(
        'config',
        {'id': 'places', 'data': jsonEncode(mergedPlaces)},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      batch.insert(
        'config',
        {'id': 'areas', 'data': jsonEncode(mergedAreas)},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final cfg in configs) {
        final id = cfg['id'].toString();
        if (id == 'places' || id == 'areas') continue;
        if (pendingIds.contains('config:$id')) continue;
        final rawData = cfg['data'];
        batch.insert(
          'config',
          {
            'id': id,
            'data': rawData is String ? rawData : jsonEncode(rawData),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final p in products) {
        final id = (p['product_id'] ?? p['id']).toString();
        if (pendingIds.contains('product:$id')) continue;
        batch.insert(
          'products',
          {
            'id': id,
            'sku': p['sku']?.toString() ?? '',
            'name': p['name']?.toString() ?? '',
            'brand': p['brand']?.toString() ?? '',
            'category_id': p['category_id']?.toString() ?? '',
            'cost_price': (p['cost_price'] as num?)?.toInt() ?? 0,
            'selling_price': (p['selling_price'] as num?)?.toInt() ?? 0,
            'mrp': (p['mrp'] as num?)?.toInt() ?? 0,
            'minimum_stock': (p['minimum_stock'] as num?)?.toInt() ?? 5,
            'stock': ((p['current_stock'] ?? p['stock']) as num?)?.toInt() ?? 0,
            'image_url': p['image_url'],
            'image_url2': p['image_url2'],
            'description': p['description'],
            'mfg_date': p['mfg_date']?.toString() ?? 'JAN 2026',
            'warranty': (p['warranty'] as num?)?.toDouble() ?? 0.0,
            'updated_at': p['updated_at']?.toString(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final c in customers) {
        final id = c['id'].toString();
        if (pendingIds.contains('customer:$id')) continue;
        final weekdayId = c['weekday_id']?.toString() ?? '';
        if (remoteWeekdayIds.isNotEmpty &&
            !remoteWeekdayIds.contains(weekdayId)) {
          continue;
        }
        final placePhotos = c['place_photos'];
        final nominees = c['nominees'];
        final idProofs = c['id_proofs'];
        batch.insert(
          'customers',
          {
            'id': id,
            'customer_code': c['customer_code']?.toString() ?? '',
            'name': c['name']?.toString() ?? '',
            'phone': c['phone']?.toString() ?? '',
            'alternate_phone': c['alternate_phone']?.toString(),
            'address': c['address']?.toString() ?? '',
            'landmark': c['landmark']?.toString(),
            'profile_url': c['profile_url']?.toString(),
            'location_url': c['location_url']?.toString(),
            'latitude': (c['latitude'] as num?)?.toDouble(),
            'longitude': (c['longitude'] as num?)?.toDouble(),
            'weekday_id': weekdayId,
            'place_id': c['place_id']?.toString() ?? '',
            'area_id': c['area_id']?.toString() ?? '',
            'status': c['status']?.toString() ?? 'ACTIVE',
            'residence_type': c['residence_type']?.toString(),
            'years_at_address': (c['years_at_address'] as num?)?.toInt(),
            'place_photos': placePhotos is String
                ? placePhotos
                : jsonEncode(placePhotos ?? const []),
            'notes': c['notes']?.toString(),
            'created_by': c['created_by']?.toString() ?? 'supabase',
            'nominees': nominees is String
                ? nominees
                : jsonEncode(nominees ?? const []),
            'id_proofs': idProofs is String
                ? idProofs
                : jsonEncode(idProofs ?? const []),
            'credit': (c['credit'] as num?)?.toInt() ?? 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final s in sales) {
        final id = s['id'].toString();
        final customerId = s['customer_id']?.toString() ?? '';
        if (pendingIds.contains('sale:$id')) continue;
        if (!remoteCustomerIds.contains(customerId)) continue;
        batch.insert(
          'sales',
          {
            'id': id,
            'customer_id': customerId,
            'sale_datetime': s['sale_datetime']?.toString() ?? '',
            'sale_type': s['sale_type']?.toString() ?? 'READY',
            'total_amount': (s['total_amount'] as num?)?.toInt() ?? 0,
            'advance_amount': (s['advance_amount'] as num?)?.toInt() ?? 0,
            'financed_amount': (s['financed_amount'] as num?)?.toInt() ?? 0,
            'sold_by': s['sold_by']?.toString() ?? 'supabase',
            'remarks': s['remarks']?.toString(),
            'credit_charge_type': s['credit_charge_type']?.toString(),
            'credit_charge_value':
                (s['credit_charge_value'] as num?)?.toDouble() ?? 0.0,
            'credit_charge_amount':
                (s['credit_charge_amount'] as num?)?.toInt() ?? 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final si in saleItems) {
        final itemId = si['id']?.toString() ?? '';
        final saleId = si['sale_id']?.toString() ?? '';
        final productId = si['product_id']?.toString() ?? '';
        if (itemId.isEmpty) continue;
        if (pendingIds.contains('sale:$saleId')) continue;
        if (!remoteSaleIds.contains(saleId) ||
            !remoteProductIds.contains(productId)) {
          continue;
        }
        batch.insert(
          'sale_items',
          {
            'id': itemId,
            'sale_id': saleId,
            'product_id': productId,
            'quantity': (si['quantity'] as num?)?.toInt() ?? 1,
            'unit_price': (si['unit_price'] as num?)?.toInt() ?? 0,
            'total_price': (si['total_price'] as num?)?.toInt() ?? 0,
            'status': si['status']?.toString() ?? 'purchased',
            'collected_amount': (si['collected_amount'] as num?)?.toInt() ?? 0,
            'created_at': si['created_at']?.toString() ??
                DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final col in collections) {
        final id = col['id'].toString();
        final customerId = col['customer_id']?.toString() ?? '';
        if (pendingIds.contains('collection:$id')) continue;
        if (!remoteCustomerIds.contains(customerId)) continue;
        batch.insert(
          'collections',
          {
            'id': id,
            'customer_id': customerId,
            'visit_datetime': col['visit_datetime']?.toString() ?? '',
            'status': col['status']?.toString() ?? 'PAYMENT',
            'amount': (col['amount'] as num?)?.toDouble() ?? 0.0,
            'reason': col['reason']?.toString(),
            'collected_by': col['collected_by']?.toString() ?? 'supabase',
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await batch.commit(noResult: true);
    });

    for (final table in const [
      'weekdays',
      'config',
      'products',
      'customers',
      'sales',
      'sale_items',
      'collections',
    ]) {
      TableBroadcaster.instance.notify(table);
    }

    return (
      customers: customers.length,
      sales: sales.length,
      collections: collections.length,
      products: products.length,
    );
  }

  Future<List<Map<String, dynamic>>> _mergePendingConfigList({
    required Transaction txn,
    required String configId,
    required String entityType,
    required List<Map<String, dynamic>> remoteItems,
    required Set<String> pendingIds,
    required Set<String> pendingDeletedIds,
  }) async {
    final hasPending = pendingIds.any((k) => k.startsWith('$entityType:'));
    if (!hasPending) return remoteItems;

    final localRows = await txn.query(
      'config',
      columns: ['data'],
      where: 'id = ?',
      whereArgs: [configId],
    );
    final localById = <String, Map<String, dynamic>>{};
    if (localRows.isNotEmpty && localRows.first['data'] != null) {
      final decoded = jsonDecode(localRows.first['data'].toString());
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map) {
            final map = Map<String, dynamic>.from(item);
            final id = map['id']?.toString() ?? '';
            if (id.isNotEmpty) localById[id] = map;
          }
        }
      }
    }

    final merged = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    for (final remote in remoteItems) {
      final id = remote['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      if (pendingDeletedIds.contains('$entityType:$id')) continue;
      seenIds.add(id);
      if (pendingIds.contains('$entityType:$id') &&
          localById.containsKey(id)) {
        merged.add(localById[id]!);
      } else {
        merged.add(remote);
      }
    }

    for (final entry in localById.entries) {
      if (!seenIds.contains(entry.key) &&
          pendingIds.contains('$entityType:${entry.key}') &&
          !pendingDeletedIds.contains('$entityType:${entry.key}')) {
        merged.add(entry.value);
      }
    }
    return merged;
  }
}
