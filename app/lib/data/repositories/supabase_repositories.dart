import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' hide Category;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/customer.dart';
import '../models/outstanding.dart';
import '../models/activity.dart';
import '../models/weekday.dart';
import '../models/place.dart';
import '../models/area.dart';
import '../models/collection.dart';
import '../models/product.dart';
import '../models/sale.dart';
import '../models/sale_item.dart';
import '../models/location.dart';
import '../models/nominee.dart';
import '../models/id_proof.dart';
import 'customer_repository.dart';
import 'route_repository.dart';
import 'collection_repository.dart';
import 'sale_repository.dart';
import 'product_repository.dart';
import 'config_repository.dart';
import 'local_sqlite_repositories.dart';
import '../models/category.dart';
import '../../core/services/crash_logger.dart';
import '../../core/services/sync_worker.dart';
import '../../core/utils/uuid.dart';
import '../../core/utils/idempotency.dart';

part 'supabase/supabase_customer_repository.dart';
part 'supabase/supabase_route_repository.dart';
part 'supabase/supabase_collection_repository.dart';
part 'supabase/supabase_sale_repository.dart';
part 'supabase/supabase_product_repository.dart';
part 'supabase/supabase_config_repository.dart';

Future<String> _uploadFile(String bucket, String localPath, String remotePath) async {
  final client = Supabase.instance.client;
  if (localPath.startsWith('http://') || localPath.startsWith('https://')) {
    return localPath;
  }
  try {
    String cleanPath = localPath;
    if (cleanPath.startsWith('file://')) {
      cleanPath = Uri.parse(cleanPath).toFilePath();
    }
    final file = File(cleanPath);
    if (!await file.exists()) {
      if (kDebugMode) {
        debugPrint('Warning: local file does not exist at path: $cleanPath');
      }
      return localPath;
    }
    await client.storage.from(bucket).upload(
      remotePath,
      file,
      fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
    );
    final publicUrl = client.storage.from(bucket).getPublicUrl(remotePath);
    return '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';
  } catch (e, stackTrace) {
    if (kDebugMode) {
      debugPrint('Error uploading file to Supabase storage: $e');
    }
    unawaited(
      CrashLogger.instance.recordError(
        e,
        stackTrace,
        source: 'storage.upload',
        severity: 'ERROR',
        context: {'bucket': bucket},
      ),
    );
    return localPath;
  }
}

/// Wraps a live Supabase write so failures immediately update the cloud sync
/// indicator and persist to local SQLite `crash_logs` before rethrowing.
Future<T> _trackWrite<T>(String source, Future<T> Function() action) async {
  try {
    return await action();
  } catch (e, stack) {
    SyncErrorReporter.reportWriteError(source, e, stack);
    rethrow;
  }
}

Future<void> _deleteFile(String bucket, String publicUrl) async {
  final client = Supabase.instance.client;
  try {
    final uri = Uri.tryParse(publicUrl);
    if (uri == null) return;
    final pathSegments = uri.pathSegments;
    final bucketIdx = pathSegments.indexOf(bucket);
    if (bucketIdx != -1 && bucketIdx + 1 < pathSegments.length) {
      final relativePath = pathSegments.sublist(bucketIdx + 1).join('/');
      await client.storage.from(bucket).remove([relativePath]);
    }
  } catch (e, stackTrace) {
    if (kDebugMode) {
      debugPrint('Error deleting file from Supabase storage: $e');
    }
    unawaited(
      CrashLogger.instance.recordError(
        e,
        stackTrace,
        source: 'storage.delete',
        severity: 'WARN',
        context: {'bucket': bucket},
      ),
    );
  }
}

