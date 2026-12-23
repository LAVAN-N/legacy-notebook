import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_spacing.dart';
import '../theme/app_radius.dart';

// Simple StateNotifier for mock sync status
class SyncStateNotifier extends StateNotifier<SyncState> {
  SyncStateNotifier()
      : super(SyncState(
          status: SyncStatus.synced,
          pendingCount: 0,
          lastSyncedAt: DateTime.now(),
        )) {
    // Periodically change state to simulate sync activity for UI/demo purposes
    _startDemoLoop();
  }

  void _startDemoLoop() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 15));
      if (!mounted) break;
      state = SyncState(
        status: SyncStatus.syncing,
        pendingCount: 3,
        lastSyncedAt: state.lastSyncedAt,
      );
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) break;
      state = SyncState(
        status: SyncStatus.synced,
        pendingCount: 0,
        lastSyncedAt: DateTime.now(),
      );
    }
  }

  void incrementPending() {
    state = SyncState(
      status: SyncStatus.offline,
      pendingCount: state.pendingCount + 1,
      lastSyncedAt: state.lastSyncedAt,
    );
    // Auto-resolve sync in 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        state = SyncState(
          status: SyncStatus.synced,
          pendingCount: 0,
          lastSyncedAt: DateTime.now(),
        );
      }
    });
  }
}

enum SyncStatus { synced, offline, syncing }

class SyncState {
  const SyncState({
    required this.status,
    required this.pendingCount,
    this.lastSyncedAt,
  });

  final SyncStatus status;
  final int pendingCount;
  final DateTime? lastSyncedAt;
}

final syncProvider = StateNotifierProvider<SyncStateNotifier, SyncState>((ref) {
  return SyncStateNotifier();
});

class SyncStatusIndicator extends ConsumerWidget {
  const SyncStatusIndicator({super.key});

  String _formatLastSynced(DateTime? dt) {
    if (dt == null) return 'Never synced';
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

  void _showSyncStatusSheet(BuildContext context, SyncState syncState) {
    final colors = context.colors;

    IconData icon;
    Color statusColor;
    String statusTitle;
    String statusSubtitle;

    switch (syncState.status) {
      case SyncStatus.synced:
        icon = Icons.sync_rounded;
        statusColor = colors.success;
        statusTitle = 'All changes synced';
        statusSubtitle = 'Your data is up to date.';
        break;
      case SyncStatus.offline:
        icon = Icons.sync_problem_rounded;
        statusColor = colors.warning;
        statusTitle = 'Offline';
        statusSubtitle =
            '${syncState.pendingCount} pending ${syncState.pendingCount == 1 ? 'change' : 'changes'} waiting to sync.';
        break;
      case SyncStatus.syncing:
        icon = Icons.sync_rounded;
        statusColor = colors.primary;
        statusTitle = 'Syncing…';
        statusSubtitle = syncState.pendingCount > 0
            ? 'Syncing ${syncState.pendingCount} pending ${syncState.pendingCount == 1 ? 'change' : 'changes'}.'
            : 'Updating records.';
        break;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: statusColor, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: AppTypography.titleMedium.copyWith(
                              color: colors.foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            statusSubtitle,
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.mutedFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: Icon(Icons.close, size: 20, color: colors.mutedFg),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded,
                        size: 16, color: colors.mutedFg),
                    const SizedBox(width: 8),
                    Text(
                      'Last synced: ',
                      style: AppTypography.bodySmall.copyWith(
                        color: colors.mutedFg,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _formatLastSynced(syncState.lastSyncedAt),
                        style: AppTypography.bodySmall.copyWith(
                          color: colors.foreground,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncProvider);
    final colors = context.colors;

    IconData icon;
    Color color;

    switch (syncState.status) {
      case SyncStatus.synced:
        icon = Icons.sync_rounded;
        color = colors.success;
        break;
      case SyncStatus.offline:
        icon = Icons.sync_problem_rounded;
        color = colors.warning;
        break;
      case SyncStatus.syncing:
        icon = Icons.sync_rounded;
        color = colors.primary;
        break;
    }

    return InkWell(
      onTap: () => _showSyncStatusSheet(context, syncState),
      borderRadius: BorderRadius.circular(20),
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
  State<RotationTransitionWidget> createState() => _RotationTransitionWidgetState();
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
