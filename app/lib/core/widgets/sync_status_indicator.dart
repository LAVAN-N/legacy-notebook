import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import '../../data/providers.dart';
import '../services/crash_logger.dart';
import '../services/sync_outbox.dart';
import '../services/sync_pull_service.dart';
import '../services/sync_worker.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_spacing.dart';
import '../theme/app_radius.dart';

enum SyncStepStatus { pending, active, done, error }

class SyncStep {
  const SyncStep({
    required this.label,
    required this.status,
    this.detail,
  });

  final String label;
  final SyncStepStatus status;
  final String? detail;
}

enum SyncStatus { idle, synced, offline, error, syncing }

class SyncState {
  const SyncState({
    required this.status,
    required this.pendingCount,
    this.lastSyncedAt,
    this.lastError,
    this.steps = const [],
    this.outboxPending = 0,
    this.crashLogsPending = 0,
  });

  final SyncStatus status;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final List<SyncStep> steps;
  final int outboxPending;
  final int crashLogsPending;
}

/// Orchestrates Layer 3 sync (outbox push -> crash log upload -> live pull)
/// with honest error classification (network offline vs server/auth error).
class SyncStateNotifier extends StateNotifier<SyncState> {
  SyncStateNotifier(this._ref)
      : super(const SyncState(
          status: SyncStatus.idle,
          pendingCount: 0,
          steps: [
            SyncStep(label: 'Outbox queue', status: SyncStepStatus.pending),
            SyncStep(label: 'Crash logs', status: SyncStepStatus.pending),
            SyncStep(label: 'Cloud data', status: SyncStepStatus.pending),
          ],
        )) {
    SyncErrorReporter.onWriteError = reportWriteError;
    Future.microtask(syncAll);
  }

  @override
  void dispose() {
    if (SyncErrorReporter.onWriteError == reportWriteError) {
      SyncErrorReporter.onWriteError = null;
    }
    super.dispose();
  }

  final Ref _ref;
  final SyncWorker _worker = SyncWorker();
  bool _isSyncing = false;

  Future<void> syncAll() async {
    if (_isSyncing || !mounted) return;
    _isSyncing = true;

    final tasks = <(String label, Future<String> Function() run)>[
      (
        'Outbox queue',
        () async {
          final res = await _worker.flushOutbox();
          if (res.failed > 0) {
            throw StateError(
              res.firstError != null
                  ? '${res.failed} queued write(s) failed: ${res.firstError}'
                  : '${res.failed} queued write(s) failed',
            );
          }
          return res.synced > 0 ? '${res.synced} pushed' : 'Clear';
        }
      ),
      (
        'Crash logs',
        () async {
          final res = await _worker.flushCrashLogs();
          return res.uploaded > 0 ? '${res.uploaded} sent' : 'Clear';
        }
      ),
      (
        'Cloud data',
        () async {
          if (!useSupabaseBackend) {
            final res = await SyncPullService.instance.pullAll();
            _ref.invalidate(customersStreamProvider);
            _ref.invalidate(salesStreamProvider);
            _ref.invalidate(collectionsStreamProvider);
            _ref.invalidate(productsStreamProvider);
            _ref.invalidate(placesStreamProvider);
            _ref.invalidate(areasStreamProvider);
            _ref.invalidate(categoriesStreamProvider);
            _ref.invalidate(brandsStreamProvider);
            _ref.invalidate(weekdaysStreamProvider);
            return '${res.customers} clients · ${res.products} products';
          }
          final customers =
              await _ref.read(customerRepositoryProvider).getAllCustomers();
          final sales =
              await _ref.read(saleRepositoryProvider).getAllSales();
          final collections =
              await _ref.read(collectionRepositoryProvider).getAllCollections();
          final products =
              await _ref.read(productRepositoryProvider).getProducts();
          _ref.invalidate(customersStreamProvider);
          _ref.invalidate(salesStreamProvider);
          _ref.invalidate(collectionsStreamProvider);
          _ref.invalidate(productsStreamProvider);
          return '${customers.length + sales.length + collections.length + products.length}';
        }
      ),
    ];

    final steps = [
      for (final t in tasks)
        SyncStep(label: t.$1, status: SyncStepStatus.pending),
    ];

    int failedCount = 0;
    bool sawNetworkError = false;
    String? firstError;

    try {
      for (var i = 0; i < tasks.length; i++) {
        if (!mounted) return;
        steps[i] = SyncStep(label: tasks[i].$1, status: SyncStepStatus.active);
        state = SyncState(
          status: SyncStatus.syncing,
          pendingCount: tasks.length - i,
          lastSyncedAt: state.lastSyncedAt,
          steps: List.unmodifiable(steps),
          outboxPending: state.outboxPending,
          crashLogsPending: state.crashLogsPending,
        );

        try {
          final detail = await tasks[i].$2();
          if (!mounted) return;
          steps[i] = SyncStep(
            label: tasks[i].$1,
            status: SyncStepStatus.done,
            detail: detail,
          );
        } catch (e, stack) {
          if (!mounted) return;
          failedCount++;
          final network = isNetworkError(e);
          if (network) sawNetworkError = true;
          firstError ??= network ? 'No internet connection' : e.toString();

          // Log non-crash-log sync errors locally so diagnostics persist.
          if (tasks[i].$1 != 'Crash logs') {
            unawaited(
              CrashLogger.instance.recordError(
                e,
                stack,
                source: 'sync_${tasks[i].$1.toLowerCase().replaceAll(' ', '_')}',
                severity: network ? 'WARNING' : 'ERROR',
              ),
            );
          }

          steps[i] = SyncStep(
            label: tasks[i].$1,
            status: SyncStepStatus.error,
            detail: network ? 'Offline' : 'Error',
          );
        }
      }

      if (failedCount == 0) {
        unawaited(_worker.purgeOldRecords());
      }

      final outboxPending = await SyncOutboxService.instance.getPendingCount();
      final crashPending = await CrashLogger.instance.getPendingCount();
      if (!mounted) return;

      final nextStatus = failedCount == 0
          ? SyncStatus.synced
          : (sawNetworkError ? SyncStatus.offline : SyncStatus.error);

      state = SyncState(
        status: nextStatus,
        pendingCount: failedCount,
        lastSyncedAt: failedCount == 0 ? DateTime.now() : state.lastSyncedAt,
        lastError: failedCount == 0 ? null : firstError,
        steps: List.unmodifiable(steps),
        outboxPending: outboxPending,
        crashLogsPending: crashPending,
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// Reports a live repository write failure to the sync indicator and local
  /// crash log store.
  void reportWriteError(
    String source,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    final network = isNetworkError(error);
    unawaited(
      CrashLogger.instance.recordError(
        error,
        stackTrace,
        source: source,
        severity: network ? 'WARNING' : 'ERROR',
      ),
    );
    state = SyncState(
      status: network ? SyncStatus.offline : SyncStatus.error,
      pendingCount: state.pendingCount + 1,
      lastSyncedAt: state.lastSyncedAt,
      lastError: network ? 'No internet connection' : error.toString(),
      steps: state.steps,
      outboxPending: state.outboxPending,
      crashLogsPending: state.crashLogsPending + 1,
    );
  }

  /// Marks an offline/pending change (used by mock repository).
  void incrementPending() {
    state = SyncState(
      status: SyncStatus.offline,
      pendingCount: state.pendingCount + 1,
      lastSyncedAt: state.lastSyncedAt,
      lastError: state.lastError,
      steps: state.steps,
      outboxPending: state.outboxPending + 1,
      crashLogsPending: state.crashLogsPending,
    );
  }
}

final syncProvider = StateNotifierProvider<SyncStateNotifier, SyncState>((ref) {
  return SyncStateNotifier(ref);
});

class SyncStatusIndicator extends ConsumerStatefulWidget {
  const SyncStatusIndicator({super.key});

  @override
  ConsumerState<SyncStatusIndicator> createState() =>
      _SyncStatusIndicatorState();
}

class _SyncStatusIndicatorState extends ConsumerState<SyncStatusIndicator> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (mounted) {
          unawaited(ref.read(syncProvider.notifier).syncAll());
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  String _formatLastSynced(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final now = DateTime.now();
    final isToday =
        now.year == dt.year && now.month == dt.month && now.day == dt.day;
    final timeStr = DateFormat('hh:mm a').format(dt);
    final diff = now.difference(dt);
    String relative;
    if (diff.inSeconds < 60) {
      relative = 'Just now';
    } else if (diff.inMinutes < 60) {
      relative = '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      relative = '${diff.inHours}h ago';
    } else {
      relative = '${diff.inDays}d ago';
    }
    return isToday
        ? '$relative ($timeStr)'
        : '${DateFormat('dd MMM').format(dt)}, $timeStr ($relative)';
  }

  (IconData icon, Color color, String title, String subtitle) _describe(
    SyncState syncState,
    AppColors colors,
  ) {
    switch (syncState.status) {
      case SyncStatus.idle:
        return (
          Icons.cloud_queue_rounded,
          colors.mutedFg,
          'Not synced yet',
          'Tap Sync Now to refresh',
        );
      case SyncStatus.synced:
        return (
          Icons.cloud_done_rounded,
          colors.success,
          'All data synced',
          'Outbox & crash logs clear',
        );
      case SyncStatus.offline:
        return (
          Icons.cloud_off_rounded,
          colors.warning,
          'Offline',
          '${syncState.pendingCount} ${syncState.pendingCount == 1 ? 'step' : 'steps'} waiting for network',
        );
      case SyncStatus.error:
        return (
          Icons.sync_problem_rounded,
          colors.danger,
          'Sync error',
          '${syncState.pendingCount} ${syncState.pendingCount == 1 ? 'step' : 'steps'} failed',
        );
      case SyncStatus.syncing:
        return (
          Icons.sync_rounded,
          colors.primary,
          'Syncing…',
          syncState.pendingCount > 0
              ? '${syncState.pendingCount} remaining'
              : 'Updating records',
        );
    }
  }

  Widget _buildStepIcon(SyncStepStatus status, AppColors colors) {
    switch (status) {
      case SyncStepStatus.done:
        return Icon(Icons.check_circle_rounded, size: 15, color: colors.success);
      case SyncStepStatus.error:
        return Icon(Icons.error_rounded, size: 15, color: colors.danger);
      case SyncStepStatus.active:
        return SizedBox(
          width: 13,
          height: 13,
          child: CircularProgressIndicator(
            strokeWidth: 1.8,
            color: colors.primary,
          ),
        );
      case SyncStepStatus.pending:
        return Icon(
          Icons.radio_button_unchecked_rounded,
          size: 15,
          color: colors.mutedFg.withValues(alpha: 0.7),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final syncState = ref.watch(syncProvider);
    final colors = context.colors;
    final (icon, color, _, _) = _describe(syncState, colors);

    return PopupMenuButton<void>(
      tooltip: '',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
      ),
      constraints: const BoxConstraints(minWidth: 250, maxWidth: 300),
      itemBuilder: (_) => [
        PopupMenuItem<void>(
          enabled: false,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          // Consumer keeps the open popover live in lockstep with the icon.
          child: Consumer(
            builder: (context, menuRef, _) {
              final liveState = menuRef.watch(syncProvider);
              final liveColors = context.colors;
              final (liveIcon, liveColor, title, subtitle) =
                  _describe(liveState, liveColors);
              final isSyncing = liveState.status == SyncStatus.syncing;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: liveColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(liveIcon, color: liveColor, size: 16),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTypography.labelMedium.copyWith(
                                color: liveColors.foreground,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSmall.copyWith(
                                color: liveColors.mutedFg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (liveState.steps.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Divider(
                        height: 1,
                        color: liveColors.border.withValues(alpha: 0.4)),
                    const SizedBox(height: AppSpacing.xs),
                    for (final step in liveState.steps)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              child: Center(
                                child: _buildStepIcon(step.status, liveColors),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                step.label,
                                style: AppTypography.labelSmall.copyWith(
                                  color: step.status == SyncStepStatus.pending
                                      ? liveColors.mutedFg
                                      : (step.status == SyncStepStatus.error
                                          ? liveColors.danger
                                          : liveColors.foreground),
                                  fontWeight:
                                      step.status == SyncStepStatus.active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (step.detail != null)
                              Text(
                                step.detail!,
                                style: AppTypography.labelSmall.copyWith(
                                  color: step.status == SyncStepStatus.error
                                      ? liveColors.danger
                                      : liveColors.mutedFg,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Divider(
                      height: 1,
                      color: liveColors.border.withValues(alpha: 0.4)),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 13, color: liveColors.mutedFg),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Last synced: ${_formatLastSynced(liveState.lastSyncedAt)}',
                          style: AppTypography.labelSmall.copyWith(
                            color: liveColors.foreground,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: isSyncing
                          ? null
                          : () => menuRef.read(syncProvider.notifier).syncAll(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.sync_rounded, size: 15),
                      label: Text(
                        isSyncing ? 'Syncing…' : 'Sync Now',
                        style: AppTypography.labelSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: syncState.status == SyncStatus.syncing
              ? RotationTransitionWidget(
                  key: const ValueKey('syncing'),
                  child: Icon(icon, color: color, size: 22),
                )
              : Icon(
                  icon,
                  color: color,
                  size: 22,
                  key: ValueKey(syncState.status),
                ),
        ),
      ),
    );
  }
}

class RotationTransitionWidget extends StatefulWidget {
  const RotationTransitionWidget({super.key, required this.child});
  final Widget child;

  @override
  State<RotationTransitionWidget> createState() =>
      _RotationTransitionWidgetState();
}

class _RotationTransitionWidgetState extends State<RotationTransitionWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: widget.child,
    );
  }
}
