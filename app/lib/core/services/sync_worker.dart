import 'package:supabase_flutter/supabase_flutter.dart';
import 'crash_logger.dart';
import 'sync_outbox.dart';

typedef SyncWriteErrorCallback = void Function(
  String source,
  Object error,
  StackTrace stackTrace,
);

/// Decoupled hook registered by `SyncStateNotifier` so repositories can report
/// live write failures without importing UI/Riverpod widgets.
class SyncErrorReporter {
  SyncErrorReporter._();

  static SyncWriteErrorCallback? onWriteError;

  static void reportWriteError(
    String source,
    Object error,
    StackTrace stackTrace,
  ) {
    final handler = onWriteError;
    if (handler != null) {
      handler(source, error, stackTrace);
    }
  }
}

/// Executes queued outbox mutations against Supabase using idempotent RPCs
/// and upserts. Extend switch cases as repositories move to local-first writes.
class SyncWorker {
  SyncWorker({
    SyncOutboxService? outbox,
    CrashLogger? crashLogger,
  })  : _outbox = outbox ?? SyncOutboxService.instance,
        _crashLogger = crashLogger ?? CrashLogger.instance;

  final SyncOutboxService _outbox;
  final CrashLogger _crashLogger;

  Future<void> _executeQueueItem(
    SyncQueueItem item,
    SupabaseClient client,
  ) async {
    switch (item.operation) {
      case 'upsert':
        await client
            .from(_tableForEntity(item.entityType))
            .upsert(item.payload, onConflict: 'id');
        break;
      case 'delete':
        await client
            .from(_tableForEntity(item.entityType))
            .delete()
            .eq('id', item.entityId);
        break;
      case 'rpc_record_sale':
        await client.rpc('record_sale', params: item.payload);
        break;
      case 'rpc_undo_sale':
        await client.rpc('undo_sale', params: item.payload);
        break;
      case 'rpc_record_collection':
        await client.rpc('record_collection', params: item.payload);
        break;
      case 'rpc_undo_collection':
        await client.rpc('undo_collection', params: item.payload);
        break;
      case 'rpc_return_product':
        await client.rpc('return_product', params: item.payload);
        break;
      default:
        throw UnsupportedError('Unknown sync operation: ${item.operation}');
    }
  }

  String _tableForEntity(String entityType) {
    switch (entityType) {
      case 'customer':
        return 'customers';
      case 'sale':
        return 'sales';
      case 'collection':
        return 'collections';
      case 'product':
        return 'products';
      case 'config':
        return 'config';
      default:
        throw UnsupportedError('Unknown sync entity type: $entityType');
    }
  }

  Future<({int synced, int failed, int remaining})> flushOutbox() async {
    final pending = await _outbox.getPendingCount();
    if (pending == 0) {
      return (synced: 0, failed: 0, remaining: 0);
    }
    final client = Supabase.instance.client;
    return _outbox.processQueue((item) => _executeQueueItem(item, client));
  }

  Future<({int uploaded, int remaining})> flushCrashLogs() async {
    return _crashLogger.syncPendingLogs();
  }

  Future<void> purgeOldRecords() async {
    await _outbox.purgeSyncedOlderThan(keepDays: 7);
    await _crashLogger.purgeOldSyncedLogs(keepDays: 30);
  }
}
