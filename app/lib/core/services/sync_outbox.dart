import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../data/local/database_helper.dart';
import '../utils/uuid.dart';

/// Returns true when [error] indicates a transport/connectivity problem rather
/// than a server-side validation, schema, or auth error.
bool isNetworkError(Object error) {
  if (error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is HandshakeException) {
    return true;
  }
  final msg = error.toString().toLowerCase();
  return msg.contains('socketexception') ||
      msg.contains('failed host lookup') ||
      msg.contains('network is unreachable') ||
      msg.contains('connection refused') ||
      msg.contains('connection reset') ||
      msg.contains('clientexception') ||
      msg.contains('timed out');
}

class SyncQueueItem {
  const SyncQueueItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.retryCount,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String operation;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final String status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory SyncQueueItem.fromMap(Map<String, Object?> map) {
    Map<String, dynamic> decodedPayload = const {};
    final rawPayload = map['payload'] as String?;
    if (rawPayload != null && rawPayload.isNotEmpty) {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        decodedPayload = Map<String, dynamic>.from(decoded);
      }
    }
    return SyncQueueItem(
      id: map['id'] as String,
      entityType: map['entity_type'] as String,
      entityId: map['entity_id'] as String,
      operation: map['operation'] as String,
      payload: decodedPayload,
      idempotencyKey: map['idempotency_key'] as String,
      status: (map['status'] as String?) ?? 'PENDING',
      retryCount: (map['retry_count'] as num?)?.toInt() ?? 0,
      lastError: map['last_error'] as String?,
      createdAt:
          DateTime.tryParse((map['created_at'] as String?) ?? '') ??
              DateTime.now(),
      updatedAt:
          DateTime.tryParse((map['updated_at'] as String?) ?? '') ??
              DateTime.now(),
    );
  }
}

/// Transactional Outbox backed by local SQLite (`sync_queue`).
/// Ensures writes are persisted locally in FIFO order with idempotency keys
/// and bounded retries when replayed to Supabase.
class SyncOutboxService {
  SyncOutboxService({Future<Database> Function()? databaseProvider})
      : _databaseProvider =
            databaseProvider ?? (() => DatabaseHelper.instance.database);

  static final SyncOutboxService instance = SyncOutboxService();

  static const int maxRetries = 5;

  final Future<Database> Function() _databaseProvider;

  /// Enqueues an operation idempotently. Duplicate [idempotencyKey] rows are
  /// ignored so repeated taps cannot produce duplicate remote mutations.
  Future<String> enqueue({
    required String entityType,
    required String entityId,
    required String operation,
    required Map<String, dynamic> payload,
    String? idempotencyKey,
  }) async {
    final db = await _databaseProvider();
    final id = UuidUtils.generate();
    final key = idempotencyKey ?? '${entityType}_${entityId}_$operation';
    final now = DateTime.now().toUtc().toIso8601String();

    await db.insert(
      'sync_queue',
      {
        'id': id,
        'entity_type': entityType,
        'entity_id': entityId,
        'operation': operation,
        'payload': jsonEncode(payload),
        'idempotency_key': key,
        'status': 'PENDING',
        'retry_count': 0,
        'created_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return id;
  }

  /// Removes a still-pending outbox item (e.g., when an offline-created sale
  /// or collection is undone locally before ever syncing to Supabase).
  /// Returns `true` if a pending item was cancelled.
  Future<bool> cancelPendingByEntity({
    required String entityType,
    required String entityId,
    required String operation,
  }) async {
    if (kIsWeb) return false;
    final db = await _databaseProvider();
    final deleted = await db.delete(
      'sync_queue',
      where: "entity_type = ? AND entity_id = ? AND operation = ? AND status = 'PENDING'",
      whereArgs: [entityType, entityId, operation],
    );
    return deleted > 0;
  }

  Future<int> getPendingCount() async {
    if (kIsWeb) return 0;
    try {
      final db = await _databaseProvider();
      final rows = await db.rawQuery(
        "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status IN ('PENDING', 'IN_PROGRESS') AND retry_count < ?",
        [maxRetries],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<int> getFailedCount() async {
    if (kIsWeb) return 0;
    try {
      final db = await _databaseProvider();
      final rows = await db.rawQuery(
        "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status = 'FAILED' OR retry_count >= ?",
        [maxRetries],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<List<SyncQueueItem>> getPendingItems({int limit = 50}) async {
    if (kIsWeb) return const [];
    final db = await _databaseProvider();
    final rows = await db.query(
      'sync_queue',
      where: "status IN ('PENDING', 'IN_PROGRESS') AND retry_count < ?",
      whereArgs: [maxRetries],
      orderBy: 'created_at ASC',
      limit: limit,
    );
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  /// Processes queued items in strict FIFO order. Stops at the first failure
  /// when [stopOnNetworkError] is true and [isNetworkError] matches.
  Future<({int synced, int failed, int remaining, String? firstError})>
      processQueue(
    Future<void> Function(SyncQueueItem item) executor, {
    bool stopOnNetworkError = true,
  }) async {
    if (kIsWeb) {
      return (synced: 0, failed: 0, remaining: 0, firstError: null);
    }
    final db = await _databaseProvider();
    final items = await getPendingItems();
    int synced = 0;
    int failed = 0;
    String? firstError;

    for (final item in items) {
      await db.update(
        'sync_queue',
        {
          'status': 'IN_PROGRESS',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [item.id],
      );

      try {
        await executor(item);
        await db.update(
          'sync_queue',
          {
            'status': 'SYNCED',
            'last_error': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [item.id],
        );
        synced++;
      } catch (e) {
        firstError ??=
            '${item.entityType}:${item.operation} -> ${e.toString()}';
        final nextRetry = item.retryCount + 1;
        final isDeadLetter = nextRetry >= maxRetries;
        await db.update(
          'sync_queue',
          {
            'status': isDeadLetter ? 'FAILED' : 'PENDING',
            'retry_count': nextRetry,
            'last_error': e.toString().length > 500
                ? e.toString().substring(0, 500)
                : e.toString(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [item.id],
        );
        failed++;
        if (stopOnNetworkError && isNetworkError(e)) {
          break;
        }
      }
    }

    final remaining = await getPendingCount();
    return (
      synced: synced,
      failed: failed,
      remaining: remaining,
      firstError: firstError,
    );
  }

  Future<int> purgeSyncedOlderThan({int keepDays = 7}) async {
    if (kIsWeb) return 0;
    final db = await _databaseProvider();
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(Duration(days: keepDays))
        .toIso8601String();
    return db.delete(
      'sync_queue',
      where: "status = 'SYNCED' AND updated_at < ?",
      whereArgs: [cutoff],
    );
  }
}
