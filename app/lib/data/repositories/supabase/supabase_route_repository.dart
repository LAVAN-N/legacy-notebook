part of '../supabase_repositories.dart';

class SupabaseRouteRepository implements RouteRepository {
  final _client = Supabase.instance.client;
  final _local = LocalSqliteRouteRepository();

  @override
  Future<List<Weekday>> getWeekdays() async {
    try {
      final maps = await _client.from('weekdays').select().order('sort_order');
      return maps.map((w) => Weekday.fromJson({
        'id': w['id'],
        'name': w['name'],
        'sortOrder': w['sort_order'],
      })).toList();
    } catch (_) {
      return await _local.getWeekdays();
    }
  }

  @override
  Stream<List<Weekday>> watchWeekdays() {
    final controller = StreamController<List<Weekday>>();
    StreamSubscription? localSub;
    StreamSubscription? remoteSub;

    localSub = _local.watchWeekdays().listen((data) {
      if (!controller.isClosed) controller.add(data);
    });

    try {
      remoteSub = _client.from('weekdays').stream(primaryKey: ['id']).order('sort_order').listen(
        (list) {
          if (!controller.isClosed && list.isNotEmpty) {
            controller.add(list.map((w) => Weekday.fromJson({
              'id': w['id'],
              'name': w['name'],
              'sortOrder': w['sort_order'],
            })).toList());
          }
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
  Future<List<Place>> getPlacesByWeekday(String weekdayId) async {
    final places = await SupabaseConfigRepository().getPlaces();
    return places.where((p) => p.weekdayId == weekdayId).toList();
  }

  @override
  Stream<List<Place>> watchPlacesByWeekday(String weekdayId) {
    return SupabaseConfigRepository().watchPlaces().map(
      (places) => places.where((p) => p.weekdayId == weekdayId).toList()
    );
  }

  @override
  Future<List<Area>> getAreasByPlace(String placeId) async {
    final areas = await SupabaseConfigRepository().getAreas();
    return areas.where((a) => a.placeId == placeId).toList();
  }

  @override
  Stream<List<Area>> watchAreasByPlace(String placeId) {
    return SupabaseConfigRepository().watchAreas().map(
      (areas) => areas.where((a) => a.placeId == placeId).toList()
    );
  }

  @override
  Future<int> getCustomerCountForWeekday(String weekdayId) async {
    final maps = await _client.from('route_summary_view').select('customer_count').eq('weekday_id', weekdayId);
    return maps.fold<int>(0, (sum, row) => sum + ((row['customer_count'] as num?)?.toInt() ?? 0));
  }

  @override
  Future<int> getCustomerCountForPlace(String placeId) async {
    final maps = await _client.from('route_summary_view').select('customer_count').eq('place_id', placeId);
    return maps.fold<int>(0, (sum, row) => sum + ((row['customer_count'] as num?)?.toInt() ?? 0));
  }

  @override
  Future<int> getCustomerCountForArea(String areaId) async {
    final maps = await _client.from('route_summary_view').select('customer_count').eq('area_id', areaId);
    if (maps.isEmpty) return 0;
    return (maps.first['customer_count'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> getExpectedCollectionForWeekday(String weekdayId) async {
    final maps = await _client.from('route_summary_view').select('outstanding_amount').eq('weekday_id', weekdayId);
    return maps.fold<int>(0, (sum, row) => sum + ((row['outstanding_amount'] as num?)?.toInt() ?? 0));
  }

  @override
  Future<int> getExpectedCollectionForPlace(String placeId) async {
    final maps = await _client.from('route_summary_view').select('outstanding_amount').eq('place_id', placeId);
    return maps.fold<int>(0, (sum, row) => sum + ((row['outstanding_amount'] as num?)?.toInt() ?? 0));
  }

  @override
  Future<int> getExpectedCollectionForArea(String areaId) async {
    final maps = await _client.from('route_summary_view').select('outstanding_amount').eq('area_id', areaId);
    if (maps.isEmpty) return 0;
    return (maps.first['outstanding_amount'] as num?)?.toInt() ?? 0;
  }

  Future<int> _getActualCollectionByCustomerField(String field, String value) async {
    final customerMaps = await _client.from('customers').select('id').eq(field, value);
    final customerIds = customerMaps.map((c) => c['id'] as String).toList();
    if (customerIds.isEmpty) return 0;

    final maps = await _client
        .from('collections')
        .select('amount')
        .inFilter('status', ['PAYMENT', 'PARTIAL_PAYMENT'])
        .inFilter('customer_id', customerIds);
    return maps.fold<int>(0, (sum, row) => sum + ((row['amount'] as num?)?.toInt() ?? 0));
  }

  @override
  Future<int> getActualCollectionForWeekday(String weekdayId) =>
      _getActualCollectionByCustomerField('weekday_id', weekdayId);

  @override
  Future<int> getActualCollectionForPlace(String placeId) =>
      _getActualCollectionByCustomerField('place_id', placeId);

  @override
  Future<int> getActualCollectionForArea(String areaId) =>
      _getActualCollectionByCustomerField('area_id', areaId);

  @override
  Future<Place> addPlace({required String weekdayId, required String name}) async {
    return _trackWrite('route_add_place', () async {
      final configRepo = SupabaseConfigRepository();
      final places = await configRepo.getPlaces();

      final idPattern = RegExp(r'^p-(\d+)$');
      int maxId = 0;
      for (final p in places) {
        final match = idPattern.firstMatch(p.id);
        if (match != null) {
          final val = int.tryParse(match.group(1) ?? '0') ?? 0;
          if (val > maxId) {
            maxId = val;
          }
        }
      }
      final placeId = 'p-${maxId + 1}';

      final place = Place(id: placeId, weekdayId: weekdayId, name: name);
      places.add(place);
      await configRepo.savePlaces(places);
      return place;
    });
  }

  @override
  Future<Area> addArea({required String placeId, required String name}) async {
    return _trackWrite('route_add_area', () async {
      final configRepo = SupabaseConfigRepository();
      final areas = await configRepo.getAreas();

      final idPattern = RegExp(r'^a-(\d+)$');
      int maxId = 0;
      for (final a in areas) {
        final match = idPattern.firstMatch(a.id);
        if (match != null) {
          final val = int.tryParse(match.group(1) ?? '0') ?? 0;
          if (val > maxId) {
            maxId = val;
          }
        }
      }
      final areaId = 'a-${maxId + 1}';

      final area = Area(id: areaId, placeId: placeId, name: name);
      areas.add(area);
      await configRepo.saveAreas(areas);
      return area;
    });
  }
}

