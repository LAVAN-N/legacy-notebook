import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/local/database_helper.dart';
import '../utils/uuid.dart';

class CrashLogEntry {
  const CrashLogEntry({
    required this.id,
    required this.severity,
    required this.source,
    this.errorType,
    required this.message,
    this.stackTrace,
    this.context = const {},
    required this.occurredAt,
    required this.syncStatus,
    this.retryCount = 0,
    this.lastError,
    this.syncedAt,
  });

  final String id;
  final String severity;
  final String source;
  final String? errorType;
  final String message;
  final String? stackTrace;
  final Map<String, Object?> context;
  final DateTime occurredAt;
  final String syncStatus;
  final int retryCount;
  final String? lastError;
  final DateTime? syncedAt;

  factory CrashLogEntry.fromMap(Map<String, Object?> map) {
    Map<String, Object?> parsedContext = const {};
    final rawCtx = map['context'] as String?;
    if (rawCtx != null && rawCtx.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCtx);
        if (decoded is Map) {
          parsedContext = Map<String, Object?>.from(decoded);
        }
      } catch (_) {}
    }

    return CrashLogEntry(
      id: map['id'] as String,
      severity: (map['severity'] as String?) ?? 'ERROR',
      source: (map['source'] as String?) ?? 'unknown',
      errorType: map['error_type'] as String?,
      message: (map['message'] as String?) ?? '',
      stackTrace: map['stack_trace'] as String?,
      context: parsedContext,
      occurredAt:
          DateTime.tryParse((map['occurred_at'] as String?) ?? '') ??
              DateTime.now(),
      syncStatus: (map['sync_status'] as String?) ?? 'PENDING',
      retryCount: (map['retry_count'] as num?)?.toInt() ?? 0,
      lastError: map['last_error'] as String?,
      syncedAt: map['synced_at'] != null
          ? DateTime.tryParse(map['synced_at'] as String)
          : null,
    );
  }
}

/// Persists uncaught errors and sync failures to local SQLite (`crash_logs`)
/// and idempotently uploads them to Supabase (`public.app_crash_logs`).
class CrashLogger {
  CrashLogger({Future<Database> Function()? databaseProvider})
      : _databaseProvider =
            databaseProvider ?? (() => DatabaseHelper.instance.database);

  static final CrashLogger instance = CrashLogger();

  static const int maxRetries = 5;
  static const int _maxMessageLength = 2000;
  static const int _maxStackLength = 12000;

  final Future<Database> Function() _databaseProvider;
  bool _isRecording = false;

  /// Strips JWTs, Bearer tokens, and obvious secret key/value pairs before
  /// writing logs locally or remotely.
  @visibleForTesting
  static String sanitizeText(String input, {int maxLength = _maxMessageLength}) {
    var out = input;
    out = out.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    out = out.replaceAll(
      RegExp(r'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}'),
      '[JWT_REDACTED]',
    );
    out = out.replaceAll(
      RegExp(
        r'(api[_-]?key|apikey|password|secret|token)\s*[:=]\s*[^\s,;"\x27}]+',
        caseSensitive: false,
      ),
      r'$1=[REDACTED]',
    );
    if (out.length > maxLength) {
      out = '${out.substring(0, maxLength)}…[truncated]';
    }
    return out;
  }

  /// Writes an error into local SQLite. Never throws or recurses.
  Future<String?> recordError(
    Object error,
    StackTrace? stackTrace, {
    required String source,
    String severity = 'ERROR',
    Map<String, Object?>? context,
  }) async {
    if (kIsWeb || _isRecording) return null;
    _isRecording = true;
    try {
      final db = await _databaseProvider();
      final id = UuidUtils.generate();
      final safeSeverity = const {'WARNING', 'ERROR', 'FATAL'}.contains(severity)
          ? severity
          : 'ERROR';
      final safeContext = <String, Object?>{
        'platform': kIsWeb ? 'web' : Platform.operatingSystem,
        'debug': kDebugMode,
        if (context != null) ...context,
      };

      await db.insert(
        'crash_logs',
        {
          'id': id,
          'severity': safeSeverity,
          'source': source,
          'error_type': error.runtimeType.toString(),
          'message': sanitizeText(error.toString(), maxLength: _maxMessageLength),
          'stack_trace': stackTrace != null
              ? sanitizeText(stackTrace.toString(), maxLength: _maxStackLength)
              : null,
          'context': jsonEncode(safeContext),
          'occurred_at': DateTime.now().toUtc().toIso8601String(),
          'sync_status': 'PENDING',
          'retry_count': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return id;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CrashLogger.recordError failed: $e');
      }
      return null;
    } finally {
      _isRecording = false;
    }
  }

  Future<int> getPendingCount() async {
    if (kIsWeb) return 0;
    try {
      final db = await _databaseProvider();
      final rows = await db.rawQuery(
        "SELECT COUNT(*) AS cnt FROM crash_logs WHERE sync_status != 'SYNCED' AND retry_count < ?",
        [maxRetries],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<List<CrashLogEntry>> getRecentLogs({int limit = 50}) async {
    if (kIsWeb) return const [];
    final db = await _databaseProvider();
    final rows = await db.query(
      'crash_logs',
      orderBy: 'occurred_at DESC',
      limit: limit,
    );
    return rows.map(CrashLogEntry.fromMap).toList();
  }

  /// Uploads pending local crash logs to `public.app_crash_logs` and marks
  /// them `SYNCED`. Returns `(uploaded, remaining)`.
  Future<({int uploaded, int remaining})> syncPendingLogs({
    SupabaseClient? client,
  }) async {
    if (kIsWeb) return (uploaded: 0, remaining: 0);
    final db = await _databaseProvider();
    final pendingRows = await db.query(
      'crash_logs',
      where: "sync_status != 'SYNCED' AND retry_count < ?",
      whereArgs: [maxRetries],
      orderBy: 'occurred_at ASC',
      limit: 50,
    );

    if (pendingRows.isEmpty) {
      return (uploaded: 0, remaining: 0);
    }

    final supabase = client ?? Supabase.instance.client;
    final userId = supabase.auth.currentUser?.id;
    int uploaded = 0;

    for (final raw in pendingRows) {
      final entry = CrashLogEntry.fromMap(raw);
      try {
        await supabase.from('app_crash_logs').upsert(
          {
            'id': entry.id,
            'user_id': userId,
            'severity': entry.severity,
            'source': entry.source,
            'error_type': entry.errorType,
            'message': entry.message,
            'stack_trace': entry.stackTrace,
            'context': entry.context,
            'occurred_at': entry.occurredAt.toUtc().toIso8601String(),
            'synced_at': DateTime.now().toUtc().toIso8601String(),
          },
          onConflict: 'id',
        );
        await db.update(
          'crash_logs',
          {
            'sync_status': 'SYNCED',
            'synced_at': DateTime.now().toUtc().toIso8601String(),
            'last_error': null,
          },
          where: 'id = ?',
          whereArgs: [entry.id],
        );
        uploaded++;
      } catch (e) {
        final nextRetry = entry.retryCount + 1;
        await db.update(
          'crash_logs',
          {
            'sync_status': nextRetry >= maxRetries ? 'FAILED' : 'PENDING',
            'retry_count': nextRetry,
            'last_error': sanitizeText(e.toString(), maxLength: 500),
          },
          where: 'id = ?',
          whereArgs: [entry.id],
        );
        // Stop draining immediately on first upload failure to preserve order
        // and avoid burning retries while offline.
        rethrow;
      }
    }

    final remaining = await getPendingCount();
    return (uploaded: uploaded, remaining: remaining);
  }

  Future<int> purgeOldSyncedLogs({int keepDays = 30}) async {
    if (kIsWeb) return 0;
    final db = await _databaseProvider();
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(Duration(days: keepDays))
        .toIso8601String();
    return db.delete(
      'crash_logs',
      where: "sync_status = 'SYNCED' AND occurred_at < ?",
      whereArgs: [cutoff],
    );
  }
}
