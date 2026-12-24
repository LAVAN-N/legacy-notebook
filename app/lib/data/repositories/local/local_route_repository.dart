part of '../local_sqlite_repositories.dart';

class LocalSqliteRouteRepository implements RouteRepository {
  @override
  Future<List<Weekday>> getWeekdays() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('weekdays', orderBy: 'sort_order ASC');
    return maps.map((m) => Weekday(
      id: m['id'] as String,
      name: m['name'] as String,
      sortOrder: m['sort_order'] as int,
    )).toList();
  }

  @override
  Stream<List<Weekday>> watchWeekdays() {
    return watchQuery(tables: ['weekdays'], query: getWeekdays);
  }

  @override
  Future<List<Place>> getPlacesByWeekday(String weekdayId) async {
    final places = await LocalSqliteConfigRepository().getPlaces();
    return places.where((p) => p.weekdayId == weekdayId).toList();
  }

  @override
  Stream<List<Place>> watchPlacesByWeekday(String weekdayId) {
    return watchQuery(tables: ['config'], query: () => getPlacesByWeekday(weekdayId));
  }

  @override
  Future<List<Area>> getAreasByPlace(String placeId) async {
    final areas = await LocalSqliteConfigRepository().getAreas();
    return areas.where((a) => a.placeId == placeId).toList();
  }

  @override
  Stream<List<Area>> watchAreasByPlace(String placeId) {
    return watchQuery(tables: ['config'], query: () => getAreasByPlace(placeId));
  }

  @override
  Future<int> getCustomerCountForWeekday(String weekdayId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) FROM customers WHERE weekday_id = ?', [weekdayId]);
    return Sqflite.firstIntValue(res) ?? 0;
  }

  @override
  Future<int> getCustomerCountForPlace(String placeId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) FROM customers WHERE place_id = ?', [placeId]);
    return Sqflite.firstIntValue(res) ?? 0;
  }

  @override
  Future<int> getCustomerCountForArea(String areaId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) FROM customers WHERE area_id = ?', [areaId]);
    return Sqflite.firstIntValue(res) ?? 0;
  }

  int _sumTotal(List<Map<String, Object?>> rows) {
    if (rows.isEmpty) return 0;
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> getExpectedCollectionForWeekday(String weekdayId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(v.outstanding) AS total 
      FROM customer_outstanding_view v
      JOIN customers c ON c.id = v.customer_id
      WHERE c.weekday_id = ?
    ''', [weekdayId]);
    return _sumTotal(res);
  }

  @override
  Future<int> getExpectedCollectionForPlace(String placeId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(v.outstanding) AS total 
      FROM customer_outstanding_view v
      JOIN customers c ON c.id = v.customer_id
      WHERE c.place_id = ?
    ''', [placeId]);
    return _sumTotal(res);
  }

  @override
  Future<int> getExpectedCollectionForArea(String areaId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(v.outstanding) AS total 
      FROM customer_outstanding_view v
      JOIN customers c ON c.id = v.customer_id
      WHERE c.area_id = ?
    ''', [areaId]);
    return _sumTotal(res);
  }

  @override
  Future<int> getActualCollectionForWeekday(String weekdayId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(col.amount) AS total 
      FROM collections col
      JOIN customers c ON c.id = col.customer_id
      WHERE c.weekday_id = ? AND col.status IN ('PAYMENT', 'PARTIAL_PAYMENT')
    ''', [weekdayId]);
    return _sumTotal(res);
  }

  @override
  Future<int> getActualCollectionForPlace(String placeId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(col.amount) AS total 
      FROM collections col
      JOIN customers c ON c.id = col.customer_id
      WHERE c.place_id = ? AND col.status IN ('PAYMENT', 'PARTIAL_PAYMENT')
    ''', [placeId]);
    return _sumTotal(res);
  }

  @override
  Future<int> getActualCollectionForArea(String areaId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT SUM(col.amount) AS total 
      FROM collections col
      JOIN customers c ON c.id = col.customer_id
      WHERE c.area_id = ? AND col.status IN ('PAYMENT', 'PARTIAL_PAYMENT')
    ''', [areaId]);
    return _sumTotal(res);
  }

  @override
  Future<Place> addPlace({
    required String weekdayId,
    required String name,
  }) async {
    final configRepo = LocalSqliteConfigRepository();
    final places = await configRepo.getPlaces();
    final db = await DatabaseHelper.instance.database;
    final customerPlaceRows =
        await db.rawQuery('SELECT DISTINCT place_id FROM customers');

    final idPattern = RegExp(r'^p-(\d+)$');
    int maxId = 0;
    void checkId(String id) {
      final match = idPattern.firstMatch(id);
      if (match != null) {
        final val = int.tryParse(match.group(1) ?? '0') ?? 0;
        if (val > maxId) maxId = val;
      }
    }

    for (final p in places) {
      checkId(p.id);
    }
    for (final row in customerPlaceRows) {
      checkId(row['place_id']?.toString() ?? '');
    }
    final placeId = 'p-${maxId + 1}';
    
    int maxSortOrder = places.length - 1;
    try {
      final raw = await configRepo.readData('places');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map && item['sort_order'] is num) {
            final so = (item['sort_order'] as num).toInt();
            if (so > maxSortOrder) maxSortOrder = so;
          }
        }
      }
    } catch (_) {}
    final nextSortOrder = maxSortOrder + 1;

    final place = Place(id: placeId, weekdayId: weekdayId, name: name);
    places.add(place);
    await configRepo.savePlaces(places);
    await SyncOutboxService.instance.enqueue(
      entityType: 'place',
      entityId: place.id,
      operation: 'upsert',
      payload: {
        'id': place.id,
        'weekday_id': place.weekdayId,
        'name': place.name,
        'sort_order': nextSortOrder,
      },
      idempotencyKey: 'place_${place.id}_upsert_${UuidUtils.generate()}',
    );
    return place;
  }

  @override
  Future<Area> addArea({
    required String placeId,
    required String name,
  }) async {
    final configRepo = LocalSqliteConfigRepository();
    final areas = await configRepo.getAreas();
    final db = await DatabaseHelper.instance.database;
    final customerAreaRows =
        await db.rawQuery('SELECT DISTINCT area_id FROM customers');

    final idPattern = RegExp(r'^a-(\d+)$');
    int maxId = 0;
    void checkId(String id) {
      final match = idPattern.firstMatch(id);
      if (match != null) {
        final val = int.tryParse(match.group(1) ?? '0') ?? 0;
        if (val > maxId) maxId = val;
      }
    }

    for (final a in areas) {
      checkId(a.id);
    }
    for (final row in customerAreaRows) {
      checkId(row['area_id']?.toString() ?? '');
    }
    final areaId = 'a-${maxId + 1}';
    
    int maxSortOrder = areas.length - 1;
    try {
      final raw = await configRepo.readData('areas');
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map && item['sort_order'] is num) {
            final so = (item['sort_order'] as num).toInt();
            if (so > maxSortOrder) maxSortOrder = so;
          }
        }
      }
    } catch (_) {}
    final nextSortOrder = maxSortOrder + 1;

    final area = Area(id: areaId, placeId: placeId, name: name);
    areas.add(area);
    await configRepo.saveAreas(areas);
    await SyncOutboxService.instance.enqueue(
      entityType: 'area',
      entityId: area.id,
      operation: 'upsert',
      payload: {
        'id': area.id,
        'place_id': area.placeId,
        'name': area.name,
        'sort_order': nextSortOrder,
      },
      idempotencyKey: 'area_${area.id}_upsert_${UuidUtils.generate()}',
    );
    return area;
  }
}

// ─── CollectionRepository ────────────────────────────────────

