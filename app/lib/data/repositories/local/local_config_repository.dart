part of '../local_sqlite_repositories.dart';

class LocalSqliteConfigRepository implements ConfigRepository {
  Future<Database> _getDb() => DatabaseHelper.instance.database;

  Future<String> readData(String id) async {
    final db = await _getDb();
    final res = await db.query('config', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return '[]';
    return res.first['data'] as String;
  }

  Future<void> writeData(String id, String data) async {
    final db = await _getDb();
    await db.insert(
      'config',
      {'id': id, 'data': data},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    TableBroadcaster.instance.notify('config');
  }

  @override
  Future<List<Place>> getPlaces() async {
    final raw = await readData('places');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      if (map.containsKey('weekday_id')) {
        map['weekdayId'] = map['weekday_id'];
      }
      return Place.fromJson(map);
    }).toList();
  }

  @override
  Stream<List<Place>> watchPlaces() {
    return watchQuery(
      tables: ['config'],
      query: getPlaces,
    );
  }

  Future<List<Map<String, dynamic>>> _preserveSortOrders(
    String configKey,
    List<Map<String, dynamic>> items,
  ) async {
    final existingSortOrders = <String, int>{};
    int maxSortOrder = items.length - 1;
    try {
      final existingRaw = await readData(configKey);
      final decoded = jsonDecode(existingRaw);
      if (decoded is List) {
        for (final entry in decoded) {
          if (entry is Map && entry['id'] != null && entry['sort_order'] is num) {
            final so = (entry['sort_order'] as num).toInt();
            existingSortOrders[entry['id'].toString()] = so;
            if (so > maxSortOrder) maxSortOrder = so;
          }
        }
      }
    } catch (_) {}

    return [
      for (final map in items)
        () {
          final id = map['id']?.toString() ?? '';
          final existing = existingSortOrders[id];
          if (existing != null) {
            map['sort_order'] = existing;
          } else {
            maxSortOrder += 1;
            map['sort_order'] = maxSortOrder;
          }
          return map;
        }(),
    ];
  }

  @override
  Future<void> savePlaces(List<Place> places) async {
    final rawItems = places.map((p) {
      final map = p.toJson();
      map['weekday_id'] = p.weekdayId;
      return map;
    }).toList();
    final withSort = await _preserveSortOrders('places', rawItems);
    await writeData('places', jsonEncode(withSort));
  }

  @override
  Future<List<Area>> getAreas() async {
    final raw = await readData('areas');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      if (map.containsKey('place_id')) {
        map['placeId'] = map['place_id'];
      }
      return Area.fromJson(map);
    }).toList();
  }

  @override
  Stream<List<Area>> watchAreas() {
    return watchQuery(
      tables: ['config'],
      query: getAreas,
    );
  }

  @override
  Future<void> saveAreas(List<Area> areas) async {
    final rawItems = areas.map((a) {
      final map = a.toJson();
      map['place_id'] = a.placeId;
      return map;
    }).toList();
    final withSort = await _preserveSortOrders('areas', rawItems);
    await writeData('areas', jsonEncode(withSort));
  }

  @override
  Future<List<Category>> getCategories() async {
    final raw = await readData('categories');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => Category.fromJson(item as Map<String, dynamic>)).toList();
  }

  @override
  Stream<List<Category>> watchCategories() {
    return watchQuery(
      tables: ['config'],
      query: getCategories,
    );
  }

  @override
  Future<void> saveCategories(List<Category> categories) async {
    final encodedList = categories.map((c) => c.toJson()).toList();
    final raw = jsonEncode(encodedList);
    await writeData('categories', raw);
    await SyncOutboxService.instance.enqueue(
      entityType: 'config',
      entityId: 'categories',
      operation: 'upsert',
      payload: {'id': 'categories', 'data': encodedList},
      idempotencyKey: 'config_categories_upsert_${UuidUtils.generate()}',
    );
  }

  @override
  Future<List<String>> getBrands() async {
    final raw = await readData('brands');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => item as String).toList();
  }

  @override
  Stream<List<String>> watchBrands() {
    return watchQuery(
      tables: ['config'],
      query: getBrands,
    );
  }

  @override
  Future<void> saveBrands(List<String> brands) async {
    final raw = jsonEncode(brands);
    await writeData('brands', raw);
    await SyncOutboxService.instance.enqueue(
      entityType: 'config',
      entityId: 'brands',
      operation: 'upsert',
      payload: {'id': 'brands', 'data': brands},
      idempotencyKey: 'config_brands_upsert_${UuidUtils.generate()}',
    );
  }

  @override
  Future<List<String>> getProofTypes() async {
    final raw = await readData('proof_types');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => item as String).toList();
  }

  @override
  Stream<List<String>> watchProofTypes() {
    return watchQuery(
      tables: ['config'],
      query: getProofTypes,
    );
  }

  @override
  Future<void> saveProofTypes(List<String> proofTypes) async {
    final raw = jsonEncode(proofTypes);
    await writeData('proof_types', raw);
    await SyncOutboxService.instance.enqueue(
      entityType: 'config',
      entityId: 'proof_types',
      operation: 'upsert',
      payload: {'id': 'proof_types', 'data': proofTypes},
      idempotencyKey: 'config_proof_types_upsert_${UuidUtils.generate()}',
    );
  }

  @override
  Future<List<String>> getProductOrder(String categoryId) async {
    final raw = await readData('product_order_$categoryId');
    try {
      final List decoded = jsonDecode(raw);
      return decoded.map((item) => item as String).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Stream<List<String>> watchProductOrder(String categoryId) {
    return watchQuery(
      tables: ['config'],
      query: () => getProductOrder(categoryId),
    );
  }

  @override
  Future<void> saveProductOrder(String categoryId, List<String> productIds) async {
    final key = 'product_order_$categoryId';
    final raw = jsonEncode(productIds);
    await writeData(key, raw);
    await SyncOutboxService.instance.enqueue(
      entityType: 'config',
      entityId: key,
      operation: 'upsert',
      payload: {'id': key, 'data': productIds},
      idempotencyKey: 'config_${key}_upsert_${UuidUtils.generate()}',
    );
  }
}
