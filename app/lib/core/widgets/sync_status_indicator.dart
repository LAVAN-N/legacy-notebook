import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/app_spacing.dart';
import '../theme/app_radius.dart';

enum SyncStepStatus { pending, active, done }

class SyncStep {
  const SyncStep({required this.label, required this.status});
  final String label;
  final SyncStepStatus status;
}

// Simple StateNotifier for mock sync status
class SyncStateNotifier extends StateNotifier<SyncState> {
  static const List<String> _stepLabels = [
    'Customers',
    'Sales & ledger',
    'Collections',
  ];

  SyncStateNotifier()
      : super(SyncState(
          status: SyncStatus.synced,
          pendingCount: 0,
          lastSyncedAt: DateTime.now(),
          steps: _buildSteps(SyncStepStatus.done),
        )) {
    // Periodically change state to simulate sync activity for UI/demo purposes
    _startDemoLoop();
  }

  static List<SyncStep> _buildSteps(SyncStepStatus status) {
    return [
      for (final label in _stepLabels) SyncStep(label: label, status: status),
    ];
  }

  void _startDemoLoop() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 15));
      if (!mounted) break;
      for (var i = 0; i < _stepLabels.length; i++) {
        if (!mounted) return;
        final steps = [
          for (var j = 0; j < _stepLabels.length; j++)
            SyncStep(
              label: _stepLabels[j],
              status: j < i
                  ? SyncStepStatus.done
                  : (j == i ? SyncStepStatus.active : SyncStepStatus.pending),
            ),
        ];
        state = SyncState(
          status: SyncStatus.syncing,
          pendingCount: _stepLabels.length - i,
          lastSyncedAt: state.lastSyncedAt,
          steps: steps,
        );
        await Future.delayed(const Duration(milliseconds: 1200));
      }
      if (!mounted) break;
      state = SyncState(
        status: SyncStatus.synced,
        pendingCount: 0,
        lastSyncedAt: DateTime.now(),
        steps: _buildSteps(SyncStepStatus.done),
      );
    }
  }

  void incrementPending() {
    state = SyncState(
      status: SyncStatus.offline,
      pendingCount: state.pendingCount + 1,
      lastSyncedAt: state.lastSyncedAt,
      steps: _buildSteps(SyncStepStatus.pending),
    );
    // Auto-resolve sync in 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        state = SyncState(
          status: SyncStatus.synced,
          pendingCount: 0,
          lastSyncedAt: DateTime.now(),
          steps: _buildSteps(SyncStepStatus.done),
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
    this.steps = const [],
  });

  final SyncStatus status;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final List<SyncStep> steps;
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

  (IconData icon, Color color, String title, String subtitle) _describe(
    SyncState syncState,
    AppColors colors,
  ) {
    switch (syncState.status) {
      case SyncStatus.synced:
        return (
          Icons.cloud_done_rounded,
          colors.success,
          'All changes synced',
          'Data is up to date',
        );
      case SyncStatus.offline:
        return (
          Icons.cloud_off_rounded,
          colors.warning,
          'Offline',
          '${syncState.pendingCount} pending ${syncState.pendingCount == 1 ? 'change' : 'changes'}',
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
  Widget build(BuildContext context, WidgetRef ref) {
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
      constraints: const BoxConstraints(minWidth: 230, maxWidth: 280),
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
                                      : liveColors.foreground,
                                  fontWeight:
                                      step.status == SyncStepStatus.active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                ),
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
