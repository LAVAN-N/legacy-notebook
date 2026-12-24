part of '../local_sqlite_repositories.dart';

class LocalSqliteCollectionRepository implements CollectionRepository {
  @override
  Stream<List<Collection>> watchAllCollections() {
    return watchQuery(tables: ['collections'], query: _getAllCollections);
  }

  @override
  Future<List<Collection>> getAllCollections() => _getAllCollections();

  @override
  Future<List<Collection>> getCollectionsPage({int offset = 0, int limit = 100}) async {
    final all = await _getAllCollections();
    return all.skip(offset).take(limit).toList();
  }

  Future<List<Collection>> _getAllCollections() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('collections', orderBy: 'visit_datetime DESC');
    return maps.map((m) => Collection(
      id: m['id'] as String,
      customerId: m['customer_id'] as String,
      visitDatetime: DateTime.parse(m['visit_datetime'] as String).toLocal(),
      status: m['status'] as String,
      amount: (m['amount'] as num).toDouble(),
      reason: m['reason'] as String?,
      collectedBy: m['collected_by'] as String,
    )).toList();
  }

  @override
  Stream<List<Collection>> watchCollectionsForCustomerToday(String customerId) {
    return watchQuery(
      tables: ['collections'],
      query: () => getCollectionsForCustomerToday(customerId),
    );
  }

  @override
  Future<List<Collection>> getCollectionsForCustomerToday(String customerId) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.rawQuery('''
      SELECT * FROM collections 
      WHERE customer_id = ? 
      AND strftime('%Y-%m-%d', visit_datetime) = strftime('%Y-%m-%d', 'now', 'localtime')
      ORDER BY visit_datetime DESC
    ''', [customerId]);

    return maps.map((m) => Collection(
      id: m['id'] as String,
      customerId: m['customer_id'] as String,
      visitDatetime: DateTime.parse(m['visit_datetime'] as String).toLocal(),
      status: m['status'] as String,
      amount: (m['amount'] as num).toDouble(),
      reason: m['reason'] as String?,
      collectedBy: m['collected_by'] as String,
    )).toList();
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
    await IdempotencyLock.instance.run('save_collection_$customerId', () async {
      final db = await DatabaseHelper.instance.database;
      final collectionId = UuidUtils.generate();

      final adjustedAmount = (status == 'CARRY_FORWARD') ? 0.0 : amount;

      // Append allocations to reason
      String finalReason = reason ?? '';
      if (allocations != null && allocations.isNotEmpty) {
        finalReason += '&allocations=${jsonEncode(allocations)}';
      }

      final visitDate = (customDate ?? DateTime.now()).toUtc().toIso8601String();
      await db.transaction((txn) async {
        await txn.insert('collections', {
          'id': collectionId,
          'customer_id': customerId,
          'visit_datetime': visitDate,
          'status': status,
          'amount': adjustedAmount,
          'reason': finalReason,
          'collected_by': collectedBy,
        });

        if (allocations != null && allocations.isNotEmpty) {
          for (var entry in allocations.entries) {
            await txn.rawUpdate(
              'UPDATE sale_items SET collected_amount = collected_amount + ? WHERE id = ?',
              [entry.value, entry.key],
            );
          }
        }
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'collection',
        entityId: collectionId,
        operation: 'rpc_record_collection',
        payload: {
          'p_customer_id': customerId,
          'p_status': status,
          'p_amount': adjustedAmount.round(),
          'p_reason': finalReason,
          'p_collected_by': collectedBy,
          'p_payment_method': 'CASH',
          'p_payment_reference': null,
          'p_allocations': (allocations ?? const <String, int>{})
              .entries
              .map((e) => {'sale_item_id': e.key, 'amount': e.value})
              .toList(),
          'p_visit_datetime': visitDate,
        },
        idempotencyKey: 'record_collection_$collectionId',
      );

      TableBroadcaster.instance.notify('collections');
      TableBroadcaster.instance.notify('sale_items');
    });
  }

  @override
  Future<void> undoCollection(String collectionId) async {
    final db = await DatabaseHelper.instance.database;
    
    final List<Map<String, dynamic>> allocList = [];
    await db.transaction((txn) async {
      final maps = await txn.query('collections', where: 'id = ?', whereArgs: [collectionId]);
      if (maps.isNotEmpty) {
        final reason = maps.first['reason'] as String?;
        if (reason != null && reason.contains('&allocations=')) {
          try {
            final parts = reason.split('&allocations=');
            if (parts.length > 1) {
              final jsonStr = parts[1];
              final allocations = Map<String, dynamic>.from(jsonDecode(jsonStr));
              for (var entry in allocations.entries) {
                final amount = (entry.value as num).toInt();
                allocList.add({'sale_item_id': entry.key, 'amount': amount});
                await txn.rawUpdate(
                  'UPDATE sale_items SET collected_amount = MAX(0, collected_amount - ?) WHERE id = ?',
                  [amount, entry.key],
                );
              }
            }
          } catch (e) {
            // fail-silent
          }
        }
      }
      await txn.delete('collections', where: 'id = ?', whereArgs: [collectionId]);
    });

    final cancelledPending = await SyncOutboxService.instance.cancelPendingByEntity(
      entityType: 'collection',
      entityId: collectionId,
      operation: 'rpc_record_collection',
    );
    if (!cancelledPending) {
      await SyncOutboxService.instance.enqueue(
        entityType: 'collection',
        entityId: collectionId,
        operation: 'rpc_undo_collection',
        payload: {
          'p_collection_id': collectionId,
          'p_allocations': allocList,
        },
        idempotencyKey: 'undo_collection_$collectionId',
      );
    }

    TableBroadcaster.instance.notify('collections');
    TableBroadcaster.instance.notify('sale_items');
  }
}

// ─── SaleRepository ──────────────────────────────────────────

