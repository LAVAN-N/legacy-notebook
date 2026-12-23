import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:legacy_notebook/core/services/crash_logger.dart';
import 'package:legacy_notebook/core/services/sync_outbox.dart';

Future<Database> _openInMemoryDb() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await db.execute('''
    CREATE TABLE sync_queue (
      id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      operation TEXT NOT NULL,
      payload TEXT NOT NULL,
      idempotency_key TEXT NOT NULL UNIQUE,
      status TEXT NOT NULL DEFAULT 'PENDING',
      retry_count INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE crash_logs (
      id TEXT PRIMARY KEY,
      severity TEXT NOT NULL DEFAULT 'ERROR',
      source TEXT NOT NULL,
      error_type TEXT,
      message TEXT NOT NULL,
      stack_trace TEXT,
      context TEXT NOT NULL DEFAULT '{}',
      occurred_at TEXT NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'PENDING',
      retry_count INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      synced_at TEXT
    )
  ''');
  return db;
}

void main() {
  group('isNetworkError', () {
    test('classifies transport errors as network errors', () {
      expect(isNetworkError(const SocketException('No route to host')), isTrue);
      expect(isNetworkError(TimeoutException('Request timed out')), isTrue);
      expect(isNetworkError(Exception('ClientException: Failed host lookup')),
          isTrue);
    });

    test('does not classify schema or state errors as network errors', () {
      expect(
          isNetworkError(StateError('column "dob" does not exist')), isFalse);
      expect(isNetworkError(ArgumentError('Advance exceeds total')), isFalse);
    });
  });

  group('CrashLogger', () {
    test('redacts bearer tokens, JWTs, and secrets and truncates long output',
        () {
      const raw =
          'Authorization: Bearer abc.def.ghi token=supersecret eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U';
      final sanitized = CrashLogger.sanitizeText(raw, maxLength: 100);
      expect(sanitized.contains('abc.def.ghi'), isFalse);
      expect(sanitized.contains('supersecret'), isFalse);
      expect(sanitized.contains('dozjgNryP4J3jVmNHl0w5N'), isFalse);
      expect(sanitized.contains('[REDACTED]'), isTrue);
    });

    test('records and reads back crash log entries in local SQLite', () async {
      final db = await _openInMemoryDb();
      final logger = CrashLogger(databaseProvider: () async => db);

      final id = await logger.recordError(
        StateError('boom with Bearer secret_token_123'),
        StackTrace.current,
        source: 'unit_test',
        severity: 'ERROR',
        context: {'screen': 'test_screen'},
      );

      expect(id, isNotNull);
      expect(await logger.getPendingCount(), 1);

      final recent = await logger.getRecentLogs();
      expect(recent.length, 1);
      expect(recent.first.id, id);
      expect(recent.first.syncStatus, 'PENDING');
      expect(recent.first.message.contains('secret_token_123'), isFalse);
      expect(recent.first.context['screen'], 'test_screen');

      await db.close();
    });
  });

  group('SyncOutboxService', () {
    test('deduplicates by idempotency key and processes FIFO', () async {
      final db = await _openInMemoryDb();
      final outbox = SyncOutboxService(databaseProvider: () async => db);

      await outbox.enqueue(
        entityType: 'collection',
        entityId: 'COL-1',
        operation: 'rpc_record_collection',
        payload: {'amount': 500},
        idempotencyKey: 'col_1_key',
      );
      // Duplicate key must be ignored.
      await outbox.enqueue(
        entityType: 'collection',
        entityId: 'COL-1',
        operation: 'rpc_record_collection',
        payload: {'amount': 500},
        idempotencyKey: 'col_1_key',
      );
      await Future.delayed(const Duration(milliseconds: 5));
      await outbox.enqueue(
        entityType: 'sale',
        entityId: 'SALE-2',
        operation: 'rpc_record_sale',
        payload: {'total_amount': 1200},
        idempotencyKey: 'sale_2_key',
      );

      expect(await outbox.getPendingCount(), 2);

      final processedIds = <String>[];
      final res = await outbox.processQueue((item) async {
        processedIds.add(item.entityId);
      });

      expect(processedIds, ['COL-1', 'SALE-2']);
      expect(res.synced, 2);
      expect(res.failed, 0);
      expect(res.remaining, 0);

      await db.close();
    });

    test('stops on network error and dead-letters after maxRetries', () async {
      final db = await _openInMemoryDb();
      final outbox = SyncOutboxService(databaseProvider: () async => db);

      await outbox.enqueue(
        entityType: 'customer',
        entityId: 'CU-1',
        operation: 'upsert',
        payload: {'id': 'CU-1'},
        idempotencyKey: 'cu_1_net',
      );
      await outbox.enqueue(
        entityType: 'customer',
        entityId: 'CU-2',
        operation: 'upsert',
        payload: {'id': 'CU-2'},
        idempotencyKey: 'cu_2_net',
      );

      // Network error must stop immediately after first item.
      final netRes = await outbox.processQueue(
        (_) async => throw const SocketException('offline'),
      );
      expect(netRes.failed, 1);
      expect(netRes.remaining, 2);

      // Non-network error retries until dead-lettered (FAILED).
      for (var i = 0; i < SyncOutboxService.maxRetries; i++) {
        await outbox.processQueue(
          (_) async => throw StateError('bad schema'),
        );
      }
      expect(await outbox.getPendingCount(), 0);
      expect(await outbox.getFailedCount(), 2);

      await db.close();
    });
  });
}
