part of '../supabase_repositories.dart';

class SupabaseConfigRepository implements ConfigRepository {
  final _client = Supabase.instance.client;
  final _local = LocalSqliteConfigRepository();

  Future<String> _readData(String id) async {
    try {
      final res = await _client.from('config').select('data').eq('id', id).maybeSingle();
      if (res != null && res['data'] != null) {
        final encoded = jsonEncode(res['data']);
        await _local.writeData(id, encoded);
        return encoded;
      }
    } catch (_) {
      // Offline / network failure -> safe fallback to local SQLite cache
    }
    return await _local.readData(id);
  }

  Future<void> _writeData(String id, String dataJson) async {
    await _local.writeData(id, dataJson);
    try {
      final decoded = jsonDecode(dataJson);
      await _client.from('config').upsert({'id': id, 'data': decoded});
    } catch (_) {
      // Offline -> safe local-first write
    }
  }

  @override
  Future<List<Place>> getPlaces() async {
    try {
      final rows = await _client.from('places').select().order('sort_order');
      final places = rows.map((row) {
        final map = Map<String, dynamic>.from(row);
        if (map.containsKey('weekday_id')) {
          map['weekdayId'] = map['weekday_id'];
        }
        return Place.fromJson(map);
      }).toList();
      await _local.savePlaces(places);
      return places;
    } catch (_) {
      return _local.getPlaces();
    }
  }

  @override
  Stream<List<Place>> watchPlaces() {
    final controller = StreamController<List<Place>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchPlaces().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('places').stream(primaryKey: ['id']).order('sort_order').listen(
        (rows) async {
          final places = rows.map((row) {
            final map = Map<String, dynamic>.from(row);
            if (map.containsKey('weekday_id')) {
              map['weekdayId'] = map['weekday_id'];
            }
            return Place.fromJson(map);
          }).toList();
          await _local.savePlaces(places);
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> savePlaces(List<Place> places) async {
    await _local.savePlaces(places);
    try {
      final rows = [
        for (int i = 0; i < places.length; i++)
          {
            'id': places[i].id,
            'weekday_id': places[i].weekdayId,
            'name': places[i].name,
            'sort_order': i,
          }
      ];
      if (rows.isNotEmpty) {
        await _client.from('places').upsert(rows);
      }
    } catch (_) {}
  }

  @override
  Future<List<Area>> getAreas() async {
    try {
      final rows = await _client.from('areas').select().order('sort_order');
      final areas = rows.map((row) {
        final map = Map<String, dynamic>.from(row);
        if (map.containsKey('place_id')) {
          map['placeId'] = map['place_id'];
        }
        return Area.fromJson(map);
      }).toList();
      await _local.saveAreas(areas);
      return areas;
    } catch (_) {
      return _local.getAreas();
    }
  }

  @override
  Stream<List<Area>> watchAreas() {
    final controller = StreamController<List<Area>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchAreas().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('areas').stream(primaryKey: ['id']).order('sort_order').listen(
        (rows) async {
          final areas = rows.map((row) {
            final map = Map<String, dynamic>.from(row);
            if (map.containsKey('place_id')) {
              map['placeId'] = map['place_id'];
            }
            return Area.fromJson(map);
          }).toList();
          await _local.saveAreas(areas);
        },
        onError: (_) {},
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> saveAreas(List<Area> areas) async {
    await _local.saveAreas(areas);
    try {
      final rows = [
        for (int i = 0; i < areas.length; i++)
          {
            'id': areas[i].id,
            'place_id': areas[i].placeId,
            'name': areas[i].name,
            'sort_order': i,
          }
      ];
      if (rows.isNotEmpty) {
        await _client.from('areas').upsert(rows);
      }
    } catch (_) {}
  }

  @override
  Future<List<Category>> getCategories() async {
    final raw = await _readData('categories');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => Category.fromJson(item as Map<String, dynamic>)).toList();
  }

  @override
  Stream<List<Category>> watchCategories() {
    final controller = StreamController<List<Category>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchCategories().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('config').stream(primaryKey: ['id']).eq('id', 'categories').listen(
        (list) async {
          if (list.isNotEmpty && list.first['data'] is List) {
            final data = list.first['data'] as List;
            final categories = data.map((item) => Category.fromJson(item as Map<String, dynamic>)).toList();
            await _local.saveCategories(categories);
          }
        },
        onError: (_) {
          // Supabase offline / SocketException -> continue serving local SQLite data
        },
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> saveCategories(List<Category> categories) async {
    final raw = jsonEncode(categories.map((c) => c.toJson()).toList());
    await _writeData('categories', raw);
  }

  @override
  Future<List<String>> getBrands() async {
    final raw = await _readData('brands');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => item as String).toList();
  }

  @override
  Stream<List<String>> watchBrands() {
    final controller = StreamController<List<String>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchBrands().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('config').stream(primaryKey: ['id']).eq('id', 'brands').listen(
        (list) async {
          if (list.isNotEmpty && list.first['data'] is List) {
            final data = list.first['data'] as List;
            final brands = data.map((item) => item as String).toList();
            await _local.saveBrands(brands);
          }
        },
        onError: (_) {
          // Supabase offline / SocketException -> continue serving local SQLite data
        },
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> saveBrands(List<String> brands) async {
    final raw = jsonEncode(brands);
    await _writeData('brands', raw);
  }

  @override
  Future<List<String>> getProofTypes() async {
    final raw = await _readData('proof_types');
    final List decoded = jsonDecode(raw);
    return decoded.map((item) => item as String).toList();
  }

  @override
  Stream<List<String>> watchProofTypes() {
    final controller = StreamController<List<String>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchProofTypes().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('config').stream(primaryKey: ['id']).eq('id', 'proof_types').listen(
        (list) async {
          if (list.isNotEmpty && list.first['data'] is List) {
            final data = list.first['data'] as List;
            final proofTypes = data.map((item) => item as String).toList();
            await _local.saveProofTypes(proofTypes);
          }
        },
        onError: (_) {
          // Supabase offline / SocketException -> continue serving local SQLite data
        },
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> saveProofTypes(List<String> proofTypes) async {
    final raw = jsonEncode(proofTypes);
    await _writeData('proof_types', raw);
  }

  @override
  Future<List<String>> getProductOrder(String categoryId) async {
    final raw = await _readData('product_order_$categoryId');
    try {
      final List decoded = jsonDecode(raw);
      return decoded.map((item) => item as String).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Stream<List<String>> watchProductOrder(String categoryId) {
    final controller = StreamController<List<String>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchProductOrder(categoryId).listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('config').stream(primaryKey: ['id']).eq('id', 'product_order_$categoryId').listen(
        (list) async {
          if (list.isNotEmpty && list.first['data'] is List) {
            final data = list.first['data'] as List;
            final productIds = data.map((item) => item as String).toList();
            await _local.saveProductOrder(categoryId, productIds);
          }
        },
        onError: (_) {
          // Offline -> continue serving local SQLite data
        },
        cancelOnError: false,
      );
    } catch (_) {}

    controller.onCancel = () {
      localSub?.cancel();
      remoteSub?.cancel();
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> saveProductOrder(String categoryId, List<String> productIds) async {
    final raw = jsonEncode(productIds);
    await _writeData('product_order_$categoryId', raw);
  }
}
