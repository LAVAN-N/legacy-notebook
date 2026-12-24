part of '../supabase_repositories.dart';

class SupabaseCollectionRepository implements CollectionRepository {
  final _client = Supabase.instance.client;

  Collection _mapToCollection(Map<String, dynamic> c) {
    return Collection.fromJson({
      'id': c['id'],
      'customerId': c['customer_id'],
      'visitDatetime': c['visit_datetime'],
      'status': c['status'],
      'amount': c['amount'],
      'reason': c['reason'],
      'collectedBy': c['collected_by'],
    });
  }

  @override
  Stream<List<Collection>> watchAllCollections() {
    return _client
        .from('collections')
        .stream(primaryKey: ['id'])
        .order('visit_datetime', ascending: false)
        .limit(500)
        .map((list) => list.map(_mapToCollection).toList());
  }

  @override
  Future<List<Collection>> getAllCollections() async {
    final maps = await _client
        .from('collections')
        .select()
        .order('visit_datetime', ascending: false)
        .limit(500);
    return maps.map(_mapToCollection).toList();
  }

  @override
  Future<List<Collection>> getCollectionsPage({int offset = 0, int limit = 100}) async {
    final maps = await _client
        .from('collections')
        .select()
        .order('visit_datetime', ascending: false)
        .range(offset, offset + limit - 1);
    return maps.map(_mapToCollection).toList();
  }

  @override
  Stream<List<Collection>> watchCollectionsForCustomerToday(String customerId) {
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    return _client
        .from('collections')
        .stream(primaryKey: ['id'])
        .eq('customer_id', customerId)
        .order('visit_datetime', ascending: false)
        .limit(50)
        .map((list) => list
            .map(_mapToCollection)
            .where((c) => c.visitDatetime.toIso8601String().substring(0, 10) == todayStr)
            .toList());
  }

  @override
  Future<List<Collection>> getCollectionsForCustomerToday(String customerId) async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    final maps = await _client
        .from('collections')
        .select()
        .eq('customer_id', customerId)
        .gte('visit_datetime', startOfDay.toIso8601String())
        .lt('visit_datetime', endOfDay.toIso8601String())
        .order('visit_datetime', ascending: false)
        .limit(50);
    return maps.map((c) => Collection.fromJson({
      'id': c['id'],
      'customerId': c['customer_id'],
      'visitDatetime': c['visit_datetime'],
      'status': c['status'],
      'amount': c['amount'],
      'reason': c['reason'],
      'collectedBy': c['collected_by'],
    })).toList();
  }

  @override
  Future<void> saveCollection({
    required String customerId,
    required String status,
    required double amount,
    String? reason,
    required String collectedBy,
    DateTime? customDate,
    Map<String, int>? allocations,
  }) async {
    await _trackWrite('collection_save', () async {
      await IdempotencyLock.instance.run('save_collection_$customerId', () async {
        final date = customDate ?? DateTime.now();
        final int adjustedAmount = (status == 'CARRY_FORWARD') ? 0 : amount.round();

        String finalReason = reason ?? '';
        if (allocations != null && allocations.isNotEmpty) {
          finalReason += '&allocations=${jsonEncode(allocations)}';
        }

        final allocList = (allocations ?? const <String, int>{})
            .entries
            .map((e) => {'sale_item_id': e.key, 'amount': e.value})
            .toList();

        await _client.rpc('record_collection', params: {
          'p_customer_id': customerId,
          'p_status': status,
          'p_amount': adjustedAmount,
          'p_reason': finalReason,
          'p_collected_by': collectedBy,
          'p_payment_method': 'CASH',
          'p_payment_reference': null,
          'p_allocations': allocList,
          'p_visit_datetime': date.toUtc().toIso8601String(),
        });
      });
    });
  }

  @override
  Future<void> undoCollection(String collectionId) async {
    await _trackWrite('collection_undo', () async {
      final List<Map<String, dynamic>> allocList = [];
      final maps = await _client.from('collections').select('reason').eq('id', collectionId);
      if (maps.isNotEmpty) {
        final reason = maps.first['reason'] as String?;
        if (reason != null && reason.contains('&allocations=')) {
          try {
            final parts = reason.split('&allocations=');
            if (parts.length > 1) {
              final allocations = Map<String, dynamic>.from(jsonDecode(parts[1]));
              for (final entry in allocations.entries) {
                allocList.add({
                  'sale_item_id': entry.key,
                  'amount': (entry.value as num).toInt(),
                });
              }
            }
          } catch (_) {
            // Proceed with deleting collection even if legacy reason string is malformed
          }
        }
      }
      await _client.rpc('undo_collection', params: {
        'p_collection_id': collectionId,
        'p_allocations': allocList,
      });
    });
  }
}

