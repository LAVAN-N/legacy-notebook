import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/local/database_helper.dart';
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

  Future<String> _uploadLocalCustomerPhoto(
    SupabaseClient client,
    String localPath,
    String remotePath,
  ) async {
    if (localPath.isEmpty ||
        localPath.startsWith('http://') ||
        localPath.startsWith('https://')) {
      return localPath;
    }
    final cleanPath = localPath.startsWith('file://')
        ? Uri.parse(localPath).toFilePath()
        : localPath;
    final file = File(cleanPath);
    if (!await file.exists()) return localPath;

    await client.storage.from('customer-photos').upload(
          remotePath,
          file,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
        );
    final publicUrl =
        client.storage.from('customer-photos').getPublicUrl(remotePath);
    return '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<void> _executeQueueItem(
    SyncQueueItem item,
    SupabaseClient client,
  ) async {
    switch (item.operation) {
      case 'upsert':
        final payload = Map<String, dynamic>.from(item.payload);
        if (item.entityType == 'customer') {
          payload['created_by'] ??= 'collector_local';
          final customerId = payload['id']?.toString() ?? item.entityId;
          final profileUrl = payload['profile_url']?.toString();
          if (profileUrl != null &&
              profileUrl.isNotEmpty &&
              !profileUrl.startsWith('http')) {
            final ext = profileUrl.split('.').last.split('?').first.toLowerCase();
            final remotePath = '$customerId/profile.$ext'.toLowerCase();
            payload['profile_url'] =
                await _uploadLocalCustomerPhoto(client, profileUrl, remotePath);
          }
          final placePhotos = payload['place_photos'];
          if (placePhotos is List) {
            final uploaded = <String>[];
            for (var i = 0; i < placePhotos.length; i++) {
              final p = placePhotos[i]?.toString() ?? '';
              if (p.isNotEmpty && !p.startsWith('http')) {
                final ext = p.split('.').last.split('?').first.toLowerCase();
                final remotePath = '$customerId/place_$i.$ext'.toLowerCase();
                uploaded.add(
                    await _uploadLocalCustomerPhoto(client, p, remotePath));
              } else if (p.isNotEmpty) {
                uploaded.add(p);
              }
            }
            payload['place_photos'] = uploaded;
          }
        }
        await client
            .from(_tableForEntity(item.entityType))
            .upsert(payload, onConflict: 'id');
        break;
      case 'delete':
        try {
          await client
              .from(_tableForEntity(item.entityType))
              .delete()
              .eq('id', item.entityId);
        } on PostgrestException catch (e, st) {
          if (e.code == '23503' &&
              (item.entityType == 'place' || item.entityType == 'area')) {
            await _crashLogger.recordError(
              e,
              st,
              source: 'sync_worker_delete_${item.entityType}',
              severity: 'WARNING',
            );
            break;
          }
          rethrow;
        }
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
      case 'inventory_transaction':
        return 'inventory_transactions';
      case 'place':
        return 'places';
      case 'area':
        return 'areas';
      case 'config':
        return 'config';
      default:
        throw UnsupportedError('Unknown sync entity type: $entityType');
    }
  }

  Future<({int synced, int failed, int remaining, String? firstError})>
      flushOutbox() async {
    // Re-enable any customer upserts that previously failed due to missing created_by.
    try {
      final db = await DatabaseHelper.instance.database;
      await db.rawUpdate(
        "UPDATE sync_queue SET status = 'PENDING', retry_count = 0 WHERE entity_type = 'customer' AND operation = 'upsert' AND status = 'FAILED'",
      );
    } catch (_) {}

    final pending = await _outbox.getPendingCount();
    if (pending == 0) {
      return (synced: 0, failed: 0, remaining: 0, firstError: null);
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
