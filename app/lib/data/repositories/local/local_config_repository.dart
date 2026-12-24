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

  @override
  Future<void> savePlaces(List<Place> places) async {
    final raw = jsonEncode(places.map((p) {
      final map = p.toJson();
      map['weekday_id'] = p.weekdayId;
      return map;
    }).toList());
    await writeData('places', raw);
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
    final raw = jsonEncode(areas.map((a) {
      final map = a.toJson();
      map['place_id'] = a.placeId;
      return map;
    }).toList());
    await writeData('areas', raw);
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
    final raw = jsonEncode(categories.map((c) => c.toJson()).toList());
    await writeData('categories', raw);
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
    final raw = jsonEncode(productIds);
    await writeData('product_order_$categoryId', raw);
  }
}
